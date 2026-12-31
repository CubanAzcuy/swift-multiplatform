#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

/// Native iOS motion, measured from UIKit on iOS 26.5 (MacTestApp NativeMotionProbeTests /
/// NativeMotionSampleTests: Core Animation objects read from real controls, plus frame-sampled fits of the
/// presentation layers). Compose springs have mass 1; UIKit's `mass m, stiffness k, damping c` maps to
/// stiffness k/m, damping ratio c / (2·√(k·m)).
public enum CupertinoMotion {
    /// UIAlertController present/dismiss: CASpringAnimation mass 1, stiffness 522.35, damping 45.71 (critical).
    public static let alert = AnimationSpec.spring(dampingRatio: 1, stiffness: 522.35, visibilityThreshold: 0.001)
    /// Alert appears from this scale (transform 1.2 → 1) while fading in.
    public static let alertInitialScale: CGFloat = 1.2
    /// A full-screen cover coming and going (filmed on SwiftUI, iOS 26.5: critical, response 0.34 s), progress 0...1.
    public static let cover = AnimationSpec.spring(dampingRatio: 1, stiffness: 333.33, visibilityThreshold: 0.001)
    /// An alert leaving: it only fades (filmed: critical, response 0.25 s).
    public static let alertDismiss = AnimationSpec.spring(dampingRatio: 1, stiffness: 620, visibilityThreshold: 0.001)
    /// Sheet presentation edge (sampled fit: ζ 0.94, k 273; settles ≈ 0.37 s).
    public static let sheetPresent = AnimationSpec.spring(dampingRatio: 0.94, stiffness: 273, visibilityThreshold: 0.5)   // points
    /// Sheet detent change: CASpringAnimation stiffness 333.33, critically damped (response 0.344 s).
    public static let sheetDetent = AnimationSpec.spring(dampingRatio: 1, stiffness: 333.33, visibilityThreshold: 0.5)   // points
    /// UIKit's system spring for presentations and the keyboard (curve 7): mass 3, stiffness 1000, damping 500.
    public static let keyboard = AnimationSpec.spring(dampingRatio: 4.5644, stiffness: 333.33, visibilityThreshold: 0.5)   // points
    /// UINavigationController push/pop (iOS 26, sampled: ζ 1.17, k 750; settles ≈ 0.28 s).
    public static let navigation = AnimationSpec.spring(dampingRatio: 1.17, stiffness: 750, visibilityThreshold: 0.0005)
    /// Outgoing page parallax during a push: 121 of 402 pt.
    public static let navigationParallax: CGFloat = 0.3
    /// UISegmentedControl selection lens (sampled: ζ 0.85, k 247; 0.6 % overshoot).
    public static let segmented = AnimationSpec.spring(dampingRatio: 0.85, stiffness: 247, visibilityThreshold: 0.002)   // segment index units
    /// UISwitch thumb (sampled: critical, k ≈ 448; response 0.30 s).
    public static let toggle = AnimationSpec.spring(dampingRatio: 1, stiffness: 448, visibilityThreshold: 0.001)
    /// `UIView.animate(withDuration:usingSpringWithDamping: 1, …)` 0.5 s: critical, stiffness 341.
    public static let viewSpring = AnimationSpec.spring(dampingRatio: 1, stiffness: 341, visibilityThreshold: 0.001)
    /// UIView.animate's default curve (UIViewAnimationCurveEaseInOut): (0.42, 0, 0.58, 1).
    public static let easeInOut = Easing(0.42, 0, 0.58, 1)
    public static func easeInOut(_ seconds: Double) -> AnimationSpec {
        tween(durationMillis: Int(seconds * 1000), easing: easeInOut)
    }
    /// SwiftUI's default `.spring` / `.smooth` (iOS 17+): response 0.5, no bounce.
    public static let smooth = AnimationSpec.spring(duration: 0.5, bounce: 0)
    /// SwiftUI `.snappy`: response 0.5, bounce 0.15. `.bouncy`: bounce 0.3.
    public static let snappy = AnimationSpec.spring(duration: 0.5, bounce: 0.15)
    public static let bouncy = AnimationSpec.spring(duration: 0.5, bounce: 0.3)
    /// Press feedback (highlight in, quick).
    public static let press = AnimationSpec.spring(dampingRatio: 1, stiffness: 1200, visibilityThreshold: 0.001)
    /// UISwitch track color: a short ease when the state commits (decoupled from the thumb). [Estimate ~0.22 s]
    public static let switchTrack = tween(durationMillis: 220, easing: EaseInOut)

    /// Reduce Motion: presentations cross-fade instead of sliding/scaling.
    public static var reduceMotion: Bool { UIAccessibility.isReduceMotionEnabled }
}

/// iOS metrics, measured from UIKit on iOS 26.5 (NativeMetricsProbeTests). `isGlass` selects the iOS 26
/// (Liquid Glass) geometry; earlier systems use the classic values.
public enum CupertinoMetrics {
    public static var isGlass: Bool {
        if #available(iOS 26, tvOS 26, *) { return true } else { return false }
    }
    // Switch: 63×28 track, 37×24 thumb (iOS 26); 51×31, 27 thumb (earlier).
    static var switchSize: CGSize { isGlass ? CGSize(width: 63, height: 28) : CGSize(width: 51, height: 31) }
    static var switchThumb: CGSize { isGlass ? CGSize(width: 37, height: 24) : CGSize(width: 27, height: 27) }
    // Slider: 6 pt track, 37×24 thumb (iOS 26); 4 pt track, 28 pt thumb (earlier). Height 34.
    static var sliderTrack: CGFloat { isGlass ? 6 : 4 }
    static var sliderThumb: CGSize { isGlass ? CGSize(width: 37, height: 24) : CGSize(width: 28, height: 28) }
    // Segmented: 32 high (31 intrinsic), selection inset 2, labels 13 pt (selected medium).
    static let segmentedHeight: CGFloat = 32
    // Stepper 94×32.
    static let stepperSize = CGSize(width: 94, height: 32)
    // SwiftUI's inset grouped List: 16 pt side margins, 16 pt cell padding, 52 pt rows with a 1 pt separator (iOS 26;
    // 20, 44 and a hairline earlier), separators inset 16 at both ends (56 with an icon), header 17 semibold secondary,
    // footer 13 secondary. UITableView keeps 20 pt margins and 53 pt rows.
    static var listRowHeight: CGFloat { isGlass ? 52 : 44 }
    static var listSectionRadius: CGFloat { isGlass ? 26 : 10 }
    // On a wide page of an iPad both are 20. Read them in composition.
    static var listMargin: CGFloat { isGlass && !Pad.isRoomy ? 16 : 20 }
    static var listPadding: CGFloat { Pad.isRoomy ? 20 : 16 }
    // Navigation bar 54 (iOS 26; 44 earlier) + 52 large title.
    static var navBarHeight: CGFloat { isGlass ? 54 : 44 }
    static let largeTitleHeight: CGFloat = 52
    // Alert: 320 wide, radius 34, 30 pt text inset, 48 pt capsule buttons (iOS 26); 270, radius 14 earlier.
    static var alertWidth: CGFloat { isGlass ? 320 : 270 }
    static var alertRadius: CGFloat { isGlass ? 34 : 14 }
}

/// UIKit-style haptics (UISwitch, UISegmentedControl and pickers emit selection feedback).
public enum CupertinoHaptics {
    public static func selection() { MainActor.assumeIsolated { Haptics.selection() } }
    public static func impact(_ style: HapticImpactStyle = .light) {
        MainActor.assumeIsolated { Haptics.impact(style) }
    }
    public static func notify(_ type: HapticNotificationType) {
        MainActor.assumeIsolated { Haptics.notify(type) }
    }
}

/// SwiftUI's `SensoryFeedback`.
public enum SensoryFeedback: Equatable, Sendable {
    case success, warning, error, selection, increase, decrease, start, stop, alignment, levelChange
    case impact(weight: Weight = .medium, intensity: Double = 1)
    public enum Weight: Equatable, Sendable { case light, medium, heavy }
    public static let impact = SensoryFeedback.impact()

    @MainActor func perform() {
        switch self {
        case .success: Haptics.notify(.success)
        case .warning: Haptics.notify(.warning)
        case .error: Haptics.notify(.error)
        case .selection, .alignment, .levelChange, .increase, .decrease: Haptics.selection()
        case .start, .stop: Haptics.impact(.light)
        case .impact(let w, let i): Haptics.impact(w == .light ? .light : w == .heavy ? .heavy : .medium, intensity: CGFloat(min(1, max(0, i))))
        }
    }
}

/// SwiftUI's `.sensoryFeedback(_:trigger:)`: plays `feedback` whenever `trigger` changes (not on first
/// appearance). UIKit buttons don't vibrate on their own; this is how an iOS app adds a haptic to one.
struct SensoryFeedbackElement: ModifierNodeElement {
    let feedback: SensoryFeedback
    let trigger: AnyHashable
    func create() -> SensoryFeedbackNode { SensoryFeedbackNode(feedback, trigger) }
    func update(_ node: SensoryFeedbackNode) {
        node.feedback = feedback
        if node.reused { node.reused = false; node.trigger = trigger }       // a lazy row now shows another item: nothing happened
        if node.trigger != trigger { node.trigger = trigger; MainActor.assumeIsolated { feedback.perform() } }
    }
    static func == (a: Self, b: Self) -> Bool { a.feedback == b.feedback && a.trigger == b.trigger }
    func hash(into h: inout Hasher) { h.combine(trigger) }
}
final class SensoryFeedbackNode: ModifierNode {
    var feedback: SensoryFeedback
    var trigger: AnyHashable
    var reused = false
    init(_ f: SensoryFeedback, _ t: AnyHashable) { feedback = f; trigger = t }
    override func onReset() { reused = true }
}

public extension Modifier {
    __consuming func sensoryFeedback(_ feedback: SensoryFeedback, trigger: some Hashable) -> Modifier {
        then(SensoryFeedbackElement(feedback: feedback, trigger: AnyHashable(trigger)))
    }
}
#endif
