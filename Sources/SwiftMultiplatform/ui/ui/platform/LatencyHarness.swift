#if canImport(UIKit)
import UIKit
import os

// In-app touch-to-present latency harness. A touch handler records the touch timestamp
// (`touchBegan`), an interaction label when state changed (`markInteraction`), and the Metal
// drawable's presented handler fires when the frame actually hits the display, producing a
// `touchToPresentMs` sample. Signposts are always emitted; `NSLog("LATENCY …")` only when the
// `MC_LATENCY=1` environment variable is set (or `isLoggingEnabled` is toggled at runtime).
//
// Wiring (2 lines, done at the orchestrator join; ComposeView.swift is owned by T02):
//   in the touch handler:      LatencyHarness.shared.touchBegan()
//   after the drawable is created: LatencyHarness.shared.attachPresentedHandler(to: drawable)

/// Attach once per drawable: records a sample when the presented handler fires, matching the most
/// recent `touchBegan`/`markInteraction` pair.
@MainActor
public final class LatencyHarness {
    nonisolated public static let shared = LatencyHarness()

    public struct Sample {
        public let label: String
        public let touchToStateMs: Double
        public let touchToPresentMs: Double
        public let timestamp: CFTimeInterval
    }

    /// Runtime switch for the `LATENCY` NSLog (set `MC_LATENCY=1` in the environment instead).
    public var isLoggingEnabled = false
    public private(set) var samples: [Sample] = []

    private let signposter = OSSignposter(subsystem: "dev.swiftmultiplatform.perf", category: "Latency")
    /// Test-facing readouts of an in-flight interval.
    public var touchBeganTime: CFTimeInterval? { touchTime }
    public var pendingLabel: String { stateLabel }

    private var touchTime: CFTimeInterval?
    private var stateTime: CFTimeInterval?
    private var stateLabel = ""
    private var lastLoggedStateMs: Double = 0

    nonisolated private init() {}

    /// Records when a touch began (finger down) — the start of the latency interval.
    public func touchBegan(timestamp: CFTimeInterval = CACurrentMediaTime()) {
        touchTime = timestamp
    }

    /// Records when state changed in response to the touch (recomposition ran).
    public func markInteraction(_ label: String, now: CFTimeInterval = CACurrentMediaTime()) {
        stateTime = now
        stateLabel = label
    }

    /// Hooks the presentation / GPU completion of a Metal frame: on physical iOS/macOS devices uses
    /// `MTLDrawable.addPresentedHandler` (`presentedTime`); on the simulator falls back to command-buffer
    /// completion (`gpuEndTime` / `CACurrentMediaTime()`).
    public func attachPresentedHandler(to drawable: CAMetalDrawable, commandBuffer: MTLCommandBuffer? = nil) {
        guard let touched = touchTime else { return }      // no touch waits for its frame
        guard commandBuffer != nil || !Self.needsCommandBuffer else { return recordPresented(CACurrentMediaTime()) }
        attachPresentedHandler(to: drawable, commandBuffer: commandBuffer, touched: touched)
    }

    #if targetEnvironment(simulator)
    private static let needsCommandBuffer = true
    #else
    private static let needsCommandBuffer = false
    #endif

    /// From whichever thread encodes the frame, which was built after the touch at `touched`: only such a frame answers it.
    nonisolated func attachPresentedHandler(to drawable: CAMetalDrawable, commandBuffer: MTLCommandBuffer?, touched: CFTimeInterval) {
        #if !targetEnvironment(simulator)
        drawable.addPresentedHandler { [weak self] presentedDrawable in
            let presentedTime = presentedDrawable.presentedTime > 0
                ? presentedDrawable.presentedTime
                : CACurrentMediaTime()
            DispatchQueue.main.async {
                if self?.touchTime == touched { self?.recordPresented(presentedTime) }
            }
        }
        #else
        commandBuffer?.addCompletedHandler { [weak self] buf in
            let t = buf.gpuEndTime > 0 ? buf.gpuEndTime : CACurrentMediaTime()
            DispatchQueue.main.async {
                if self?.touchTime == touched { self?.recordPresented(t) }
            }
        }
        #endif
    }

    func recordPresented(_ presentedTime: CFTimeInterval) {
        guard let touch = touchTime else { return }
        let touchToPresentMs = (presentedTime - touch) * 1000
        let touchToStateMs = stateTime.map { ($0 - touch) * 1000 } ?? 0
        let sample = Sample(label: stateLabel, touchToStateMs: touchToStateMs,
                            touchToPresentMs: touchToPresentMs, timestamp: touch)
        samples.append(sample)
        if samples.count > 128 { samples.removeFirst(samples.count - 128) }
        lastLoggedStateMs = touchToStateMs
        touchTime = nil
        stateTime = nil
        stateLabel = ""

        signposter.emitEvent("DrawablePresented", "touchToPresentMs: \(touchToPresentMs, format: .fixed(precision: 2))")
        if isLoggingEnabled || ProcessInfo.processInfo.environment["MC_LATENCY"] == "1" {
            NSLog("LATENCY phase=frame-presented touchToStateMs=%.2f touchToPresentMs=%.2f", touchToStateMs, touchToPresentMs)
        }
    }

    /// Clears the ring buffer and any in-flight interval.
    public func reset() {
        samples.removeAll()
        touchTime = nil
        stateTime = nil
        stateLabel = ""
        lastLoggedStateMs = 0
    }
}
#endif
