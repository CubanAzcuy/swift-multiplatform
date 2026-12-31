// SPDX-License-Identifier: Apache-2.0
// A press shows a growing circle that fades after the finger has left, as Compose's CommonRipple draws it.
#if os(Linux) && canImport(SwiftMultiplatformSkia)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformMaterial3

final class SkiaRippleTests: XCTestCase {
    func testAPressIsDrawnAndGoesAway() {
        MainActor.assumeIsolated {
            let host = SkiaHost(width: 200, height: 200, density: 1) {
                MaterialTheme {
                    Box(Modifier.empty.size(200, 200).background(.white)) { Box(Modifier.empty.size(100, 100).clickable(interactionSource: nil, indication: ripple(color: .black)) {}) {} }
                }
            }
            defer { host.close() }
            host.advance(200)
            XCTAssertEqual(host.pixel(50, 50), 0xFFFFFFFF)
            let finger = AndroidFinger(id: 1, x: 50, y: 50, pressure: 1, type: .touch)
            host.view.touch(.down, changed: 1, [finger], uptimeMs: 5000)
            host.advance(400)
            let pressed = host.pixel(50, 50) & 255
            XCTAssertLessThan(pressed, 245, "the press shows"); XCTAssertGreaterThan(pressed, 180, "as a tint")
            XCTAssertEqual(host.pixel(150, 50), 0xFFFFFFFF, "and stays inside")
            host.view.touch(.up, changed: 1, [finger], uptimeMs: 5400)
            host.advance(1000)
            XCTAssertEqual(host.pixel(50, 50), 0xFFFFFFFF, "gone again")
        }
    }
}
#endif
