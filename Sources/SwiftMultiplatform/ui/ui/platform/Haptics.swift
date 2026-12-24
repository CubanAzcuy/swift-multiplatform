#if canImport(UIKit)
import UIKit

#if os(tvOS)
// An Apple TV has no haptics: the calls stay, so shared code compiles, and do nothing.
public enum HapticImpactStyle { case light, medium, heavy, soft, rigid }
public enum HapticNotificationType { case success, warning, error }
@MainActor
public enum Haptics {
    public static func prepare() {}
    public static var onFeedback: ((String) -> Void)?
    public static func selection() {}
    public static func impact(_ style: HapticImpactStyle = .light, intensity: CGFloat = 1) {}
    public static func notify(_ type: HapticNotificationType) {}
}
#else
public typealias HapticImpactStyle = UIImpactFeedbackGenerator.FeedbackStyle
public typealias HapticNotificationType = UINotificationFeedbackGenerator.FeedbackType

/// Shared, pre-warmed feedback generators. Creating a generator and firing it cold makes the first haptic
/// of a session start the Taptic engine synchronously on the main thread (a visible hitch on the first
/// toggle/segment/picker tap). The host prepares these at launch and on every touch-down, as UIKit
/// controls do.
@MainActor
public enum Haptics {
    /// Hears about every feedback that is asked for, played or not: for tests and for devices without a Taptic Engine (iPad, Mac).
    public static var onFeedback: ((String) -> Void)?
    private static let selectionGenerator = UISelectionFeedbackGenerator()
    private static var impactGenerators: [UIImpactFeedbackGenerator.FeedbackStyle: UIImpactFeedbackGenerator] = [:]
    private static let notificationGenerator = UINotificationFeedbackGenerator()

    static func impactGenerator(_ style: UIImpactFeedbackGenerator.FeedbackStyle) -> UIImpactFeedbackGenerator {
        if let g = impactGenerators[style] { return g }
        let g = UIImpactFeedbackGenerator(style: style)
        impactGenerators[style] = g
        return g
    }

    /// Wakes the engine so the next haptic fires without latency (cheap; call on touch-down).
    public static func prepare() {
        selectionGenerator.prepare()
        impactGenerator(.light).prepare()
        impactGenerator(.medium).prepare()
    }

    public static func selection() { onFeedback?("selection"); selectionGenerator.selectionChanged(); selectionGenerator.prepare() }
    /// `intensity` 0...1, SwiftUI's `.impact(weight:intensity:)`.
    public static func impact(_ style: HapticImpactStyle = .light, intensity: CGFloat = 1) {
        onFeedback?("impact \(name(style))" + (intensity < 1 ? " at \(Int((intensity * 100).rounded())) %" : ""))
        let g = impactGenerator(style); g.impactOccurred(intensity: intensity); g.prepare()
    }
    private static func name(_ s: HapticImpactStyle) -> String {
        switch s { case .light: return "light"; case .medium: return "medium"; case .heavy: return "heavy"; case .soft: return "soft"; case .rigid: return "rigid"; @unknown default: return "?" }
    }
    public static func notify(_ type: HapticNotificationType) {
        onFeedback?(type == .success ? "success" : type == .warning ? "warning" : "error")
        notificationGenerator.notificationOccurred(type); notificationGenerator.prepare()
    }
}
#endif
#endif
