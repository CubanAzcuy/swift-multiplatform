#if canImport(UIKit)
import QuartzCore
import Metal

/// Diagnostics: when each frame was handed to the screen and when it was shown. Off until someone asks for a report.
final class PresentTracker: @unchecked Sendable {
    private let lock = NSLock()
    private var shown: [(at: CFTimeInterval, latency: CFTimeInterval)] = []
    var isOn = false

    func willPresent(_ drawable: CAMetalDrawable) {
        #if !targetEnvironment(simulator)
        let t = CACurrentMediaTime()
        drawable.addPresentedHandler { [weak self] d in self?.wasShown(submitted: t, at: d.presentedTime) }
        #endif
    }

    func wasShown(submitted t: CFTimeInterval, at: CFTimeInterval) {
        lock.lock(); defer { lock.unlock() }
        guard at > 0 else { return }
        shown.append((at, at - t))
        if shown.count > 240 { shown.removeFirst(120) }
    }

    /// Since the last call: frames shown, gaps of more than one and a half 60 Hz frames between them (longer pauses are
    /// not counted: nothing moved), and the average and longest time from drawing to showing, ms.
    func takeReport() -> (shown: Int, gaps: Int, latency: Double, worst: Double) {
        lock.lock(); defer { lock.unlock() }
        let s = shown.sorted { $0.at < $1.at }
        shown.removeAll()
        let d = zip(s, s.dropFirst()).map { $1.at - $0.at }
        let l = s.map { $0.latency * 1000 }
        return (s.count, d.filter { $0 > 0.025 && $0 < 0.12 }.count, l.isEmpty ? 0 : l.reduce(0, +) / Double(l.count), l.max() ?? 0)
    }
}
#endif
