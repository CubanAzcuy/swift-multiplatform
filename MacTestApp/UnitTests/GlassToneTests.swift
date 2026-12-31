@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
import UIKit
import XCTest

/// `.glassEffect` shapes and what lies on them turn dark or light by their backdrop (SwiftUI, iPadOS 26.5).
final class GlassToneTests: XCTestCase {
    private func settle(_ t: ComposeUiTest) throws { for _ in 0..<12 { t.mainClock.advanceTimeBy(50); RunLoop.main.run(until: Date().addingTimeInterval(0.03)); _ = t.view?.captureImage(redrawAll: true) }; try t.waitForIdle() }

    private func inks(_ glass: Glass, size: CGSize, ground: Color, dark: Bool = false, container: Bool = false) throws -> (label: Color, scheme: Bool) {
        var got = (label: Color.transparent, scheme: false)
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            t.view?.overrideUserInterfaceStyle = dark ? .dark : .light
            try t.setContent {
                Box(Modifier.fillMaxSize().background(ground), contentAlignment: .center) {
                    let shape = { Box(Modifier.empty.size(size.width, size.height).glassEffect(glass)) { got = (LocalContentColor.current, LocalColorScheme.current.isDark) } }
                    if container { GlassEffectContainer { shape() } } else { shape() }
                }
            }
            t.view?.overrideUserInterfaceStyle = dark ? .dark : .light
            try t.waitForIdle()              // the view hears of it now, and the frames after it measure the backdrop
            XCTAssertEqual(t.view?.traitCollection.userInterfaceStyle, dark ? .dark : .light)
            try self.settle(t)
        }
        return got
    }

    func testInkFollowsTheBackdrop() throws {
        #if !targetEnvironment(macCatalyst)
        let black = Color(0, 0, 0), white = Color(1, 1, 1), small = CGSize(width: 120, height: 64), large = CGSize(width: 120, height: 66)
        for (what, glass) in [("plain", Glass.regular), ("interactive", .regular.interactive()), ("tinted", .regular.tint(Color(1, 0, 0)))] {
            for container in [false, true] {
                let turned = try inks(glass, size: small, ground: black, container: container)
                XCTAssertTrue(turned.scheme && turned.label.red > 0.9, "\(what), container \(container): light glass over black turns dark")
                XCTAssertFalse(try inks(glass, size: small, ground: white, container: container).scheme, "\(what): stays light over white")
            }
        }
        XCTAssertFalse(try inks(.regular, size: large, ground: black).scheme, "65 pt and more keeps to the appearance")
        XCTAssertFalse(try inks(.clear, size: small, ground: black).scheme, "clear glass doesn't turn")
        XCTAssertTrue(try inks(.regular, size: small, ground: black, dark: true).scheme, "dark glass stays dark over black")
        XCTAssertFalse(try inks(.regular, size: small, ground: white, dark: true).scheme, "dark glass over white turns light")
        #else
        throw XCTSkip("the Mac's glass keeps its ink")
        #endif
    }

    /// Turning, tinting or switching the glass off keeps what its content remembers.
    func testContentKeepsItsState() throws {
        let step = mutableStateOf(0)
        var made = 0
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                let s = step.value
                Box(Modifier.empty.size(60).glassEffect(s == 1 ? .regular.tint(Color(1, 0, 0)) : s == 2 ? .clear : .regular, isEnabled: s != 3)) {
                    _ = remember { made += 1; return made }
                }
            }
            for i in 1...4 { step.value = i; try t.waitForIdle() }
        }
        XCTAssertEqual(made, 1)
    }
}
