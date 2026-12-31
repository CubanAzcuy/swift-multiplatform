import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
import UIKit

/// Reads the real Core Animation objects UIKit uses for its controls and transitions (iOS simulator: Catalyst
/// uses the Mac idiom), so the Cupertino components can use the exact springs and curves. Prints
/// `NATIVE_MOTION <name> <keyPath> <description>` lines; the measured constants live in cupertino/Motion.swift.
@MainActor
final class NativeMotionProbeTests: XCTestCase {
    private var window: UIWindow!

    override func setUp() {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
    }
    override func tearDown() { window.isHidden = true; window = nil }

    static func describe(_ a: CAAnimation) -> String {
        var parts: [String] = [String(describing: type(of: a))]
        parts.append(String(format: "dur=%.4f", a.duration))
        if let s = a as? CASpringAnimation {
            parts.append(String(format: "mass=%.4f stiffness=%.4f damping=%.4f v0=%.4f settling=%.4f",
                                s.mass, s.stiffness, s.damping, s.initialVelocity, s.settlingDuration))
            let zeta = s.damping / (2 * sqrt(s.stiffness * s.mass))
            parts.append(String(format: "zeta=%.4f k/m=%.4f", zeta, s.stiffness / s.mass))
        }
        if let tf = a.timingFunction {
            var c = [Float](repeating: 0, count: 2), d = [Float](repeating: 0, count: 2)
            tf.getControlPoint(at: 1, values: &c); tf.getControlPoint(at: 2, values: &d)
            parts.append(String(format: "curve=(%.3f,%.3f,%.3f,%.3f)", c[0], c[1], d[0], d[1]))
        }
        if let b = a as? CABasicAnimation {
            parts.append("from=\(b.fromValue.map { "\($0)" } ?? "nil") to=\(b.toValue.map { "\($0)" } ?? "nil")")
        }
        if let k = a as? CAKeyframeAnimation { parts.append("keyframes=\(k.values?.count ?? 0) times=\(k.keyTimes ?? [])") }
        if let g = a as? CAAnimationGroup { parts.append("group[\((g.animations ?? []).map(describe).joined(separator: " | "))]") }
        return parts.joined(separator: " ")
    }

    /// Every animation on `layer` and its sublayers.
    static func animations(_ layer: CALayer, _ depth: Int = 0) -> [(String, String)] {
        var out: [(String, String)] = []
        for k in layer.animationKeys() ?? [] {
            if let a = layer.animation(forKey: k) {
                let kp = (a as? CAPropertyAnimation)?.keyPath ?? k
                out.append(("\(depth):\(type(of: layer.delegate.map { $0 } as Any)):\(kp)", describe(a)))
            }
        }
        for s in layer.sublayers ?? [] { out += animations(s, depth + 1) }
        return out
    }

    private func dump(_ name: String, _ layers: [CALayer]) -> Int {
        var n = 0
        for l in layers { for (k, d) in Self.animations(l) { print("NATIVE_MOTION \(name) \(k) \(d)"); n += 1 } }
        return n
    }

    func testSwitch() {
        let s = UISwitch(); s.frame.origin = CGPoint(x: 50, y: 100)
        window.rootViewController!.view.addSubview(s)
        window.layoutIfNeeded()
        print("NATIVE_SIZE UISwitch \(s.bounds.size)")
        s.setOn(true, animated: true)
        _ = dump("switch.on", [s.layer])   // iOS 26: the switch thumb animates outside Core Animation (sampled in NativeMotionSampleTests)
    }

    func testSegmentedControl() {
        let s = UISegmentedControl(items: ["One", "Two", "Three"]); s.selectedSegmentIndex = 0
        s.frame = CGRect(x: 20, y: 100, width: 300, height: 32)
        window.rootViewController!.view.addSubview(s)
        window.layoutIfNeeded()
        print("NATIVE_SIZE UISegmentedControl intrinsic \(s.intrinsicContentSize)")
        UIView.performWithoutAnimation { s.selectedSegmentIndex = 0 }
        // Programmatic changes don't animate; a touch-driven change does: simulate via sendActions after
        // setting inside an animation block the control itself uses.
        s.selectedSegmentIndex = 2
        _ = dump("segmented.select", [s.layer])
    }

    func testNavigationPush() {
        let nav = UINavigationController(rootViewController: UIViewController())
        nav.viewControllers[0].view.backgroundColor = .white
        window.rootViewController = nav
        window.layoutIfNeeded()
        let next = UIViewController(); next.view.backgroundColor = .lightGray; next.title = "Detail"
        nav.pushViewController(next, animated: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        XCTAssertGreaterThan(dump("nav.push", [window.layer]), 0)
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        nav.popViewController(animated: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        _ = dump("nav.pop", [window.layer])
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        print("NATIVE_SIZE navbar \(nav.navigationBar.frame)")
    }

    func testSheet() {
        let root = window.rootViewController!
        let sheet = UIViewController(); sheet.view.backgroundColor = .white
        if let p = sheet.sheetPresentationController { p.detents = [.medium(), .large()]; p.prefersGrabberVisible = true }
        root.present(sheet, animated: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.03))
        XCTAssertGreaterThan(dump("sheet.present", [window.layer]), 0)
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        if let p = sheet.sheetPresentationController {
            p.animateChanges { p.selectedDetentIdentifier = .large }
            RunLoop.main.run(until: Date().addingTimeInterval(0.03))
            _ = dump("sheet.detent", [window.layer])
        }
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        sheet.dismiss(animated: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.03))
        _ = dump("sheet.dismiss", [window.layer])
        RunLoop.main.run(until: Date().addingTimeInterval(1))
    }

    func testAlert() {
        let a = UIAlertController(title: "Title", message: "Message", preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default))
        window.rootViewController!.present(a, animated: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.03))
        XCTAssertGreaterThan(dump("alert.present", [window.layer]), 0)
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        print("NATIVE_SIZE alert \(a.view.frame)")
        a.dismiss(animated: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.03))
        _ = dump("alert.dismiss", [window.layer])
        RunLoop.main.run(until: Date().addingTimeInterval(1))
    }

    func testActionSheet() {
        let a = UIAlertController(title: nil, message: nil, preferredStyle: .actionSheet)
        a.addAction(UIAlertAction(title: "Delete", style: .destructive)); a.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        window.rootViewController!.present(a, animated: true)
        RunLoop.main.run(until: Date().addingTimeInterval(0.03))
        _ = dump("actionsheet.present", [window.layer])
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        a.dismiss(animated: true)
        RunLoop.main.run(until: Date().addingTimeInterval(1))
    }

    func testUIViewDefaultsAndKeyboardCurve() throws {
        let v = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        window.rootViewController!.view.addSubview(v)
        UIView.animate(withDuration: 0.25) { v.center.x = 200 }
        _ = dump("uiview.animate", [v.layer])
        UIView.animate(withDuration: 0.25, delay: 0, options: UIView.AnimationOptions(rawValue: 7 << 16)) { v.center.x = 50 }
        _ = dump("keyboard.curve7", [v.layer])
        let spring = try XCTUnwrap(v.layer.animationKeys()?.compactMap { v.layer.animation(forKey: $0) as? CASpringAnimation }.last)
        guard case let .spring(damping, stiffness, _) = CupertinoMotion.keyboard else { return XCTFail("the keyboard's motion is a spring") }
        XCTAssertEqual(spring.stiffness / spring.mass, CGFloat(stiffness), accuracy: 0.5)
        XCTAssertEqual(spring.damping / (2 * sqrt(spring.stiffness * spring.mass)), CGFloat(damping), accuracy: 0.01)
        UIView.animate(withDuration: 0.5, delay: 0, usingSpringWithDamping: 1, initialSpringVelocity: 0) { v.center.x = 120 }
        _ = dump("uiview.spring", [v.layer])
    }

    func testControlSizes() {
        let slider = UISlider(); slider.sizeToFit()
        let stepper = UIStepper(); stepper.sizeToFit()
        let progress = UIProgressView(progressViewStyle: .default); progress.sizeToFit()
        let spinner = UIActivityIndicatorView(style: .medium); spinner.sizeToFit()
        let large = UIActivityIndicatorView(style: .large); large.sizeToFit()
        let page = UIPageControl(); page.numberOfPages = 5; page.sizeToFit()
        let field = UITextField(); field.borderStyle = .roundedRect; field.text = "x"; field.sizeToFit()
        let search = UISearchBar(); search.sizeToFit()
        let tab = UITabBar(); tab.sizeToFit()
        let toolbar = UIToolbar(); toolbar.sizeToFit()
        for (n, v) in [("slider", slider), ("stepper", stepper), ("progress", progress), ("spinner.medium", spinner),
                       ("spinner.large", large), ("pageControl", page), ("textField.rounded", field), ("searchBar", search),
                       ("tabBar", tab), ("toolbar", toolbar)] as [(String, UIView)] {
            print("NATIVE_SIZE \(n) \(v.bounds.size)")
        }
        for (n, s) in [("filled", UIButton.Configuration.filled()), ("gray", .gray()), ("tinted", .tinted()), ("plain", .plain())] {
            for (sn, size) in [("mini", UIButton.Configuration.Size.mini), ("small", .small), ("medium", .medium), ("large", .large)] {
                var c = s; c.title = "Button"; c.buttonSize = size
                let b = UIButton(configuration: c); b.sizeToFit()
                print("NATIVE_SIZE button.\(n).\(sn) \(b.bounds.size) font=\(b.titleLabel?.font.pointSize ?? 0) weight=\(String(describing: b.titleLabel?.font.fontDescriptor.object(forKey: .traits)))")
            }
        }
    }
}
