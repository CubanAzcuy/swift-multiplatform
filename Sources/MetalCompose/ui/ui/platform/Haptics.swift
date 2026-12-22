#if canImport(UIKit)
import UIKit

/// Shared, pre-warmed feedback generators. Creating a generator and firing it cold makes the first haptic
/// of a session start the Taptic engine synchronously on the main thread (a visible hitch on the first
/// toggle/segment/picker tap). The host prepares these at launch and on every touch-down, as UIKit
/// controls do.
@MainActor
public enum Haptics {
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

    public static func selection() { selectionGenerator.selectionChanged(); selectionGenerator.prepare() }
    public static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        let g = impactGenerator(style); g.impactOccurred(); g.prepare()
    }
    public static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        notificationGenerator.notificationOccurred(type); notificationGenerator.prepare()
    }
}
#endif
