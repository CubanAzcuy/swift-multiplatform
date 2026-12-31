@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
import UIKit
import XCTest

/// Colors follow the view's own traits, whatever the device is set to. Runs on simulators in light and in dark mode.
@MainActor
final class TraitTests: XCTestCase {
    func testRaisedSurfacesAlone() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("the Mac has no raised level")
        #endif
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first))
        window.rootViewController = UIViewController(); window.isHidden = false
        defer { window.isHidden = true }
        var background = Color.transparent
        let view = try XCTUnwrap(ComposeView(frame: CGRect(x: 0, y: 0, width: 50, height: 50)) { background = LocalColorScheme.current.background; Box(Modifier.fillMaxSize()) {} })
        view.traitOverrides.userInterfaceStyle = .dark
        window.rootViewController!.view.addSubview(view)
        func settle() { for _ in 0..<5 { RunLoop.main.run(until: Date().addingTimeInterval(0.03)); _ = view.captureImage() } }
        settle(); XCTAssertEqual(background.red, 0, accuracy: 0.01)
        view.traitOverrides.userInterfaceLevel = .elevated
        settle(); XCTAssertEqual(background.red, 28 / 255, accuracy: 0.01, "only the level changed")
    }

    #if !targetEnvironment(macCatalyst)
    func testDisabledSwitchColors() {
        func over(_ c: Color, _ ground: Float) -> [Float] { [c.red, c.green, c.blue].map { ($0 * c.alpha + ground * (1 - c.alpha)) * 255 } }
        for (style, ground, off, on) in [(UIUserInterfaceStyle.light, Float(1), [226, 226, 227] as [Float], [153, 227, 172] as [Float]), (.dark, 0, [35, 35, 37], [24, 105, 44])] {
            let c = ColorScheme.resolve(UITraitCollection(userInterfaceStyle: style))
            for (a, b) in zip(over(c.disabledSwitchTrackOff, ground) + over(c.disabledSwitchTrackOn, ground), off + on) { XCTAssertEqual(a, b, accuracy: 1) }
        }
    }
    #endif
}
