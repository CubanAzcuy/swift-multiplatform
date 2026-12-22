#if canImport(UIKit)
import UIKit
import UIKit.UIGestureRecognizerSubclass

/// "Show touches" (like iOS screen recording / Android's Show taps): a translucent dot under each finger,
/// which grows on touch-down and fades on lift. Driven by a passive recognizer that never recognizes,
/// so it sees touches during scrolls and never blocks other gestures.
final class TouchIndicatorRecognizer: UIGestureRecognizer {
    weak var overlay: TouchIndicatorView?
    override init(target: Any?, action: Selector?) {
        super.init(target: target, action: action)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }
    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) { touches.forEach { overlay?.begin($0) } }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) { touches.forEach { overlay?.move($0) } }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { touches.forEach { overlay?.end($0) }; finishIfIdle(event) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { touches.forEach { overlay?.end($0) }; finishIfIdle(event) }
    private func finishIfIdle(_ event: UIEvent) {
        let active = event.allTouches?.contains { $0.phase != .ended && $0.phase != .cancelled } ?? false
        if !active { state = .failed }
    }
}

final class TouchIndicatorView: UIView {
    private var dots: [ObjectIdentifier: CALayer] = [:]
    static let size: CGFloat = 44

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }
    required init?(coder: NSCoder) { fatalError() }

    func begin(_ t: UITouch) {
        let d = CALayer()
        d.bounds = CGRect(x: 0, y: 0, width: Self.size, height: Self.size)
        d.cornerRadius = Self.size / 2
        d.backgroundColor = UIColor(white: 0.5, alpha: 0.35).cgColor
        d.borderColor = UIColor(white: 1, alpha: 0.8).cgColor
        d.borderWidth = 1.5
        CATransaction.begin(); CATransaction.setDisableActions(true)
        d.position = t.location(in: self)
        layer.addSublayer(d)
        CATransaction.commit()
        let grow = CABasicAnimation(keyPath: "transform.scale")
        grow.fromValue = 0.5; grow.toValue = 1; grow.duration = 0.12
        d.add(grow, forKey: "grow")
        dots[ObjectIdentifier(t)] = d
    }
    func move(_ t: UITouch) {
        guard let d = dots[ObjectIdentifier(t)] else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        d.position = t.location(in: self)
        CATransaction.commit()
    }
    func end(_ t: UITouch) {
        guard let d = dots.removeValue(forKey: ObjectIdentifier(t)) else { return }
        CATransaction.begin()
        CATransaction.setAnimationDuration(0.25)
        CATransaction.setCompletionBlock { d.removeFromSuperlayer() }
        d.opacity = 0
        d.transform = CATransform3DMakeScale(1.3, 1.3, 1)
        CATransaction.commit()
    }
}
#endif
