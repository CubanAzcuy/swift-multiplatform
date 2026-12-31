/*
 * Copyright 2020 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: DesktopScrollable.desktop.kt's MacOSCocoaConfig, in Swift, on NSEvent's scroll events
// instead of AWT's (the wheel's smoothing is MouseWheelScrollingLogic.swift). The touchpad does what NSScrollView does
// with the event's phase and momentumPhase.
#if targetEnvironment(macCatalyst)
import UIKit
import SwiftMultiplatformRuntime

enum MacOSCocoaConfig {
    /// Points for one line of the wheel (Compose's 10 dp). The system has already made a fast wheel give more lines.
    static let lineSize: CGFloat = 10
    static func calculateMouseWheelScroll(_ lines: CGFloat) -> CGFloat { lines * lineSize }
    /// AWT's test for a smooth wheel: parts of a line.
    static func isPreciseWheelScroll(_ lines: CGFloat) -> Bool { abs(lines - lines.rounded()) > 0.001 }
}

/// NSEvent.Phase.
struct MacScrollPhase: OptionSet, Equatable {
    let rawValue: UInt
    static let began = MacScrollPhase(rawValue: 1), stationary = MacScrollPhase(rawValue: 2), changed = MacScrollPhase(rawValue: 4)
    static let ended = MacScrollPhase(rawValue: 8), cancelled = MacScrollPhase(rawValue: 16), mayBegin = MacScrollPhase(rawValue: 32)
}

/// What a scroll event of AppKit's says. The deltas are AppKit's: positive moves the content right and down.
struct MacScrollEvent {
    /// scrollingDeltaX/Y, AppKit's points.
    var scrolling = CGPoint.zero
    /// deltaX/Y, lines.
    var lines = CGPoint.zero
    /// hasPreciseScrollingDeltas: a touchpad or a Magic Mouse.
    var precise = false
    var phase: MacScrollPhase = []
    var momentum: MacScrollPhase = []
    /// The view's points for one of AppKit's: more than 1 in a window scaled to match the iPad.
    var scale: CGFloat = 1
    /// Milliseconds.
    var time = 0.0

    /// How far to scroll, in the view's points, positive toward the end.
    var points: CGPoint {
        if precise { return CGPoint(x: -scrolling.x * scale, y: -scrolling.y * scale) }
        return CGPoint(x: -MacOSCocoaConfig.calculateMouseWheelScroll(lines.x) * scale,
                       y: -MacOSCocoaConfig.calculateMouseWheelScroll(lines.y) * scale)
    }
    /// A wheel's event that goes there at once, without the smoothing.
    var immediate: Bool {
        precise || MacOSCocoaConfig.isPreciseWheelScroll(lines.x) || MacOSCocoaConfig.isPreciseWheelScroll(lines.y)
    }
}

/// The scrolling of one view's touchpad and wheel.
@MainActor
final class MacScroll {
    private weak var view: ComposeView?
    /// The wheel's scroll that is under way (MouseWheelScrollingLogic.swift).
    private var wheel: DesktopWheelScroll?
    private var ticking: Task<Void, Never>?
    /// What the fingers on the touchpad move.
    private var chain: ScrollChain?
    /// What the momentum after them moves, and whether it has begun.
    private var glide: ScrollChain?
    private var gliding = false
    /// The page a resting finger stopped.
    private var held: ScrollChain?
    /// Where the fingers' scroll began: AppKit sends all of it there.
    private var start = CGPoint.zero
    /// Something under `start` scrolls, so the whole gesture is ours.
    private var takes = false
    private var velocityTracker = DifferentialVelocityTracker()
    private var last = 0.0

    init(_ view: ComposeView) { self.view = view }

    /// True when the event is used here and UIKit is not to have it.
    func handle(_ e: MacScrollEvent, at p: CGPoint) -> Bool {
        guard let view else { return false }
        view.layoutBeforeInput()
        if !e.momentum.isEmpty { return momentum(e, view) }
        if e.phase.isEmpty { return turn(e, at: p, view) }
        return fingers(e, at: p, view)
    }

    private func front(_ p: CGPoint, _ view: ComposeView) -> LayoutNode { view.overlayNodes.last { $0.frame.contains(p) } ?? view.rootNode }

    private func scrolls(_ p: CGPoint, _ view: ComposeView) -> Bool {
        let root = front(p, view)
        return root.scrollable(at: p, vertical: true) != nil || root.scrollable(at: p, vertical: false) != nil
    }

    /// The pointerInput handlers hear it first; true when one of them took it.
    private func offer(_ delta: CGPoint, at p: CGPoint, time: Double, consumed: Bool = false, _ view: ComposeView) -> Bool {
        delta != .zero && view.pointerDispatcher.scroll(at: p, delta: delta, uptime: Int64(time), consumed: consumed)
    }

    // MARK: Touchpad

    private func fingers(_ e: MacScrollEvent, at p: CGPoint, _ view: ComposeView) -> Bool {
        if e.phase.contains(.mayBegin) {
            stop()
            start = p
            takes = scrolls(p, view)
            let root = front(p, view), clock = view.recomposer.frameClock
            held = ScrollChain.hold(root.scrollChain(at: p, vertical: true), clock: clock)
                ?? ScrollChain.hold(root.scrollChain(at: p, vertical: false), clock: clock)
            return takes
        }
        if e.phase.contains(.began) {
            wheel?.stop(); wheel = nil
            endGlide()
            chain?.release(velocity: 0); chain = nil
            start = p
            takes = scrolls(p, view)
        }
        let delta = e.points
        if offer(delta, at: start, time: e.time, view) { return true }
        if chain == nil, delta != .zero { begin(delta, view) }
        if let chain {
            let d = NonTouchScrollingLogic.component(delta, vertical: chain.vertical)
            velocityTracker.addDelta(Int64(e.time), CGPoint(x: d, y: 0))
            if d != 0 { chain.dispatchDrag(d) }
        }
        if e.phase.contains(.ended) || e.phase.contains(.cancelled) { lift() }
        return takes
    }

    /// The first movement says which way; the other is taken when nothing scrolls that way.
    private func begin(_ delta: CGPoint, _ view: ComposeView) {
        let root = front(start, view)
        var vertical = abs(delta.y) >= abs(delta.x)
        var entries = root.scrollChain(at: start, vertical: vertical)
        if entries.isEmpty { vertical.toggle(); entries = root.scrollChain(at: start, vertical: vertical) }
        guard let c = ScrollChain(entries: entries, vertical: vertical, clock: view.recomposer.frameClock) else { return }
        c.isNonTouch = true
        c.begin()
        held?.handOver(); held = nil
        chain = c
        velocityTracker = DifferentialVelocityTracker()
    }

    /// The fingers left. A stretched end springs back and the momentum is not heard; a pager settles by the fingers' speed;
    /// anything else waits for the momentum, which is the system's glide.
    private func lift() {
        held?.letGo(); held = nil
        guard let c = chain else { return }
        chain = nil
        if c.flingBehavior is PagerSnapFlingBehavior || c.flingBehavior is SnapFlingBehavior {
            c.release(velocity: velocityTracker.calculateVelocity().x)
            return
        }
        let stretched = c.overscroll?.isInProgress == true
        c.release(velocity: 0)
        if !stretched { glide = c }
    }

    private func momentum(_ e: MacScrollEvent, _ view: ComposeView) -> Bool {
        guard let c = glide else { return takes }
        let delta = e.points
        if offer(delta, at: start, time: e.time, view) { return true }
        if e.momentum.contains(.began) { c.begin(); gliding = true; last = 0 }
        guard gliding else { return takes }
        let d = NonTouchScrollingLogic.component(delta, vertical: c.vertical)
        if d != 0 { c.dispatchDrag(d) }
        if c.overscroll?.isInProgress == true {
            // It ran into an end: the bounce has it from here, with the speed it arrived at.
            let dt = last > 0 ? max(e.time - last, 8) : 16
            c.release(velocity: d * 1000 / CGFloat(dt))
            glide = nil; gliding = false
        } else if e.momentum.contains(.ended) || e.momentum.contains(.cancelled) {
            c.release(velocity: 0)
            glide = nil; gliding = false
        }
        last = e.time
        return takes
    }

    // MARK: Wheel

    private func turn(_ e: MacScrollEvent, at p: CGPoint, _ view: ComposeView) -> Bool {
        let delta = e.points, root = front(p, view)
        let takenOver = wheel.map { NonTouchScrollingLogic.takesOver($0.chain, at: p, on: root) } ?? false
        if offer(delta, at: p, time: e.time, consumed: takenOver, view), !takenOver { return true }
        let ours = scrolls(p, view)
        let vertical = takenOver ? wheel!.vertical : abs(delta.y) >= abs(delta.x)
        let d = NonTouchScrollingLogic.component(delta, vertical: vertical)
        guard d != 0 else { return ours }
        if !takenOver {
            guard let c = NonTouchScrollingLogic.chain(at: p, on: root, vertical: vertical, delta: d, clock: view.recomposer.frameClock) else { return ours }
            wheel?.stop()
            wheel = DesktopWheelScroll(c, vertical: vertical)
        }
        wheel?.add(d, precise: e.immediate, now: e.time)
        run()
        return true
    }

    /// Carries the wheel's scroll on by frames.
    private func run() {
        guard ticking == nil else { return }
        ticking = Task { @MainActor [weak self] in
            while let clock = self?.view?.recomposer.frameClock {
                _ = await clock.awaitFrame()
                guard let self, let w = self.wheel, w.step(CACurrentMediaTime() * 1000) else { break }
            }
            self?.wheel = nil
            self?.ticking = nil
        }
    }

    /// Only a momentum that has begun holds the scroll.
    private func endGlide() {
        if gliding { glide?.release(velocity: 0) }
        glide = nil; gliding = false
    }

    /// Ends what still moves.
    private func stop() {
        wheel?.stop(); wheel = nil
        chain?.release(velocity: 0); chain = nil
        endGlide()
    }
}

/// The app's scroll events, taken before AppKit hands them on: UIKit's pan doesn't say their phases.
/// (AppKit isn't linked on Catalyst: found by name.)
@MainActor
final class MacScrollEvents {
    static let shared = MacScrollEvents()
    private enum Kind { static let moved = 5, wheel = 22 }              // NSEvent.EventType
    private var monitor: Any?
    /// The view the pointer is over, where in it, and its AppKit window.
    private weak var over: ComposeView?
    private var point = CGPoint.zero
    private weak var window: NSObject?
    private weak var lastWindow: NSObject?
    /// The view the fingers on the touchpad began on: the rest of the gesture and its momentum are its own.
    private weak var gesture: ComposeView?

    /// The pointer is at `p` of `view`, or has left it.
    func hover(_ view: ComposeView, _ p: CGPoint?) {
        install()
        if let p { over = view; point = p; window = lastWindow } else if over === view { over = nil }
    }

    private func install() {
        guard monitor == nil, let events = NSClassFromString("NSEvent") as? NSObject.Type else { return }
        let add = NSSelectorFromString("addLocalMonitorForEventsMatchingMask:handler:")
        guard events.responds(to: add) else { return }
        typealias Add = @convention(c) (AnyObject, Selector, UInt64, @escaping @convention(block) (NSObject) -> NSObject?) -> Unmanaged<AnyObject>?
        monitor = unsafeBitCast(events.method(for: add), to: Add.self)(events, add, 1 << Kind.moved | 1 << Kind.wheel) { e in
            MainActor.assumeIsolated { MacScrollEvents.shared.takes(e) } ? nil : e
        }?.takeUnretainedValue()
    }

    private func takes(_ event: NSObject) -> Bool {
        let sent = event.value(forKey: "window") as? NSObject
        guard event.value(forKey: "type") as? Int == Kind.wheel else { lastWindow = sent; return false }
        var e = MacScrollEvent()
        e.precise = event.value(forKey: "hasPreciseScrollingDeltas") as? Bool ?? false
        e.scrolling = CGPoint(x: number(event, "scrollingDeltaX"), y: number(event, "scrollingDeltaY"))
        e.lines = CGPoint(x: number(event, "deltaX"), y: number(event, "deltaY"))
        e.phase = MacScrollPhase(rawValue: event.value(forKey: "phase") as? UInt ?? 0)
        e.momentum = MacScrollPhase(rawValue: event.value(forKey: "momentumPhase") as? UInt ?? 0)
        e.time = CACurrentMediaTime() * 1000
        let here = window == nil || sent === window ? over : nil
        let view: ComposeView?
        if e.phase.isEmpty && e.momentum.isEmpty {
            view = here
        } else {
            if e.phase.contains(.began) || e.phase.contains(.mayBegin) { gesture = here.flatMap { hits($0) ? $0 : nil } }
            view = gesture
        }
        guard let view, e.momentum.isEmpty && e.phase.isEmpty ? hits(view) : true else { return false }
        e.scale = scale(of: view, in: sent)
        return view.macScroll.handle(e, at: point)
    }

    private func number(_ event: NSObject, _ key: String) -> CGFloat { CGFloat((event.value(forKey: key) as? NSNumber)?.doubleValue ?? 0) }

    /// A native view in or over the content keeps its events.
    private func hits(_ view: ComposeView) -> Bool {
        guard let w = view.window, let hit = w.hitTest(view.convert(point, to: w), with: nil), hit.isDescendant(of: view) else { return false }
        return hit === view || view.interopContainer(of: hit) == nil
    }

    private func scale(of view: ComposeView, in window: NSObject?) -> CGFloat {
        guard let ui = view.window?.bounds.width, let frame = window?.value(forKeyPath: "contentView.frame") as? NSValue,
              frame.cgRectValue.width > 0 else { return 1 }
        return ui / frame.cgRectValue.width
    }
}
#endif
