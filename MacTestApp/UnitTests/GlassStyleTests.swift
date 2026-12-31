import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformGlass

/// Glass styles laid over one another.
final class GlassStyleTests: XCTestCase {
    func testTheRegularLooksKeepWhatIsNotTheirs() {
        for look in [GlassStyle.regularLight, .regularDark, .regular] {
            let local = GlassStyle { $0.alpha(0.5); $0.backgroundColor(.red); $0.fallbackColor(.blue); $0.lightPosition(.topStart); $0.contrast(0.9) }
            let r = ResolvedGlassStyle.resolve(local: local, explicit: look, isDark: false), plain = ResolvedGlassStyle.resolve(local: GlassStyle(), explicit: look, isDark: false)
            XCTAssertEqual(r.alpha, 0.5); XCTAssertEqual(r.backgroundColor, .red); XCTAssertEqual(r.fallbackColor, .blue); XCTAssertEqual(r.lightPosition, .topStart)
            XCTAssertEqual(r.contrast, plain.contrast, "the look's own values are set anew")
        }
    }
}
