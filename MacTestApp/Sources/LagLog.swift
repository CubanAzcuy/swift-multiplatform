import UIKit
import SwiftMultiplatform
import SwiftMultiplatformCupertino

/// The black box: always on. When a frame comes late, Documents/lag.txt gets what it and the frames around it were doing.
/// Written only once nothing moves, so it costs no frames. `devicectl device copy from … --source Documents/lag.txt` fetches it.
@MainActor
final class LagLog {
    static let shared = LagLog()
    private var page = "", frames: [FrameTimings] = [], late: Set<Int> = [], touches: [(CFTimeInterval, String)] = []
    private let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("lag.txt")
    private let queue = DispatchQueue(label: "lag log", qos: .utility)
    /// Main thread time outside our frames since the last one: the longest stretch between two sleeps of the run loop.
    private var woke = CACurrentMediaTime(), longest = 0.0, ours = 0.0
    private var outside: [Double] = []

    private init() {
        // Keeps the last sessions: over 400 KB it starts again.
        if let size = try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int, size > 400_000 { try? FileManager.default.removeItem(at: url) }
        write("APP \(Date()) \(UIDevice.current.systemVersion) \(UIScreen.main.maximumFramesPerSecond) Hz\n")
        let o = CFRunLoopObserverCreateWithHandler(nil, CFRunLoopActivity.beforeWaiting.rawValue | CFRunLoopActivity.afterWaiting.rawValue, true, 2_000_001) { [weak self] _, a in
            MainActor.assumeIsolated {
                guard let self else { return }
                let now = CACurrentMediaTime()
                if a == .afterWaiting { self.woke = now; self.ours = 0 } else { self.longest = max(self.longest, now - self.woke - self.ours) }
            }
        }
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {                                      // nothing drew for a while: write
                guard let self, let l = self.frames.last, CACurrentMediaTime() - l.timestamp > 0.4 else { return }
                self.flush()
            }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), o, .commonModes)
        for (n, s) in [(UIApplication.didReceiveMemoryWarningNotification, "memory warning"), (ProcessInfo.thermalStateDidChangeNotification, "heat changed")] {
            NotificationCenter.default.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.note(s) } }
        }
    }
    func open(_ page: String) { flush(); self.page = page }
    func note(_ s: String) { write(String(format: "NOTE %.3f %@ heat %d\n", CACurrentMediaTime(), s, ProcessInfo.processInfo.thermalState.rawValue)) }

    func record(_ t: FrameTimings) {
        if t.resumedFromIdle { flush() }
        let i = frames.count
        if let p = frames.last, t.timestamp - p.timestamp > 1.5 * max(t.targetInterval, 1 / 120) { late.insert(i) }
        frames.append(t)
        outside.append(longest * 1000)
        longest = 0
        ours += t.cpuMs / 1000 + t.commitMs / 1000
        if frames.count >= 900 { flush() }
    }

    private func flush() {
        defer { frames.removeAll(keepingCapacity: true); outside.removeAll(keepingCapacity: true); late.removeAll() }
        guard frames.count > 20 || !late.isEmpty else { return }     // a hitch in a short redraw counts too
        var s = String(format: "MOVE %@ frames %d late %d heat %d low power %d\n", page, frames.count, late.count, ProcessInfo.processInfo.thermalState.rawValue,
                       ProcessInfo.processInfo.isLowPowerModeEnabled ? 1 : 0)
        var show = Set<Int>()
        for i in late { for k in max(0, i - 2)...min(frames.count - 1, i + 1) { show.insert(k) } }
        for i in show.sorted() {
            let t = frames[i], gap = i > 0 ? (t.timestamp - frames[i - 1].timestamp) * 1000 : 0
            s += String(format: "%@ #%d gap %.1f start %.1f anim %.1f recomp %.1f(%d) layout %.1f record %.1f(layers %d tex %d/%d glyphs %d %.1f) encode %.1f(drawable %.1f sched %.1f) commit %.1f gpu %.1f outside %.1f draws %d%@\n",
                        late.contains(i) ? "LATE" : "    ", i, gap, t.startDelayMs, t.frameClockMs, t.recomposeMs, t.recomposedScopes, t.layoutMs, t.recordMs, t.recordedLayers,
                        t.renderedOffscreenLayers, t.offscreenTexturesAllocated, t.rasterizedGlyphs, t.glyphRasterMs, t.encodeMs, t.drawableWaitMs, t.scheduleWaitMs, t.commitMs, t.gpuMs,
                        outside[i], t.drawCalls, t.gpuBlocked ? " BLOCKED" : t.presented ? "" : " (nothing drawn)")
        }
        write(s)
    }
    private func write(_ s: String) {
        queue.async { [url] in
            if let f = try? FileHandle(forWritingTo: url) { f.seekToEndOfFile(); f.write(Data(s.utf8)); try? f.close() }
            else { try? Data(s.utf8).write(to: url) }
        }
    }
}
