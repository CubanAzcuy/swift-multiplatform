#if canImport(UIKit)
import QuartzCore
import Metal

/// A slow start can leave one frame too many in the line for the screen. Every later frame then waits behind it, for as long as something
/// moves: 60 ms from a change to the screen instead of 44 (measured on an A14 iPad at 60 Hz). Leaving out one frame shortens the line, and
/// the screen shows no gap, as the waiting frame fills it.
///
/// Only at 60 Hz, where it was measured.
final class WaitingFrame: @unchecked Sendable {
    private let lock = NSLock()
    private var drawn = 0, late = 0
    private var interval: CFTimeInterval = 0
    private var leftOut: CFTimeInterval = -.infinity
    private var isTrying = false
    /// Until the next try. Longer each time it was of no use: while an app opens the line is long whatever we do. Once the line was short,
    /// five seconds: a frame left out now and then is not seen, one after the other would be.
    private var pause: CFTimeInterval = 1
    /// Tries that were of no use since the line was last short: a page that is only slow is left alone, also when it starts to move again.
    private var useless = 0
    /// For tests and measuring.
    private(set) var count = 0
    /// Tests: the next frame is left out.
    var leavesOutNext = false

    /// Looks at every eighth frame.
    func willPresent(_ drawable: CAMetalDrawable) {
        #if !targetEnvironment(simulator)
        drawn &+= 1
        guard drawn & 7 == 0 else { return }
        let t = CACurrentMediaTime()
        drawable.addPresentedHandler { [weak self] d in self?.wasShown(submitted: t, at: d.presentedTime) }
        #endif
    }

    func wasShown(submitted t: CFTimeInterval, at: CFTimeInterval) {
        lock.lock(); defer { lock.unlock() }
        guard at > 0, interval > 0 else { return }
        // 1.7 frames is as short as it gets, 2.7 with one waiting.
        guard at - t > interval * 2.2 else { late = 0; isTrying = false; pause = 5; useless = 0; return }
        late += 1
        if isTrying, late >= 4 { isTrying = false; useless += 1; pause = min(pause * 2, 320) }
    }

    func startsMoving() {
        lock.lock(); defer { lock.unlock() }
        // Not judged before the page stood still: short movements would each lose a frame for ever.
        if isTrying { useless += 1; pause = min(pause * 2, 320) }
        late = 0; isTrying = false
        if useless == 0 { pause = 1 }
    }

    /// Whether the frame that this tick would draw is best left out.
    func leavesOutFrame(now: CFTimeInterval, interval: CFTimeInterval) -> Bool {
        lock.lock(); defer { lock.unlock() }
        self.interval = interval
        if leavesOutNext { leavesOutNext = false; count += 1; return true }
        guard late >= 4, now - leftOut > pause, interval > 1 / 70, interval < 1 / 50 else { return false }
        late = 0; leftOut = now; isTrying = true; count += 1
        return true
    }
}
#endif
