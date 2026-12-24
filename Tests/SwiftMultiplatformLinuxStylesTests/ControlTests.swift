/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: the controls' states change by touch and by key, in every look.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import XCTest
@testable import SwiftMultiplatformLinuxStyles
@testable import SwiftMultiplatform

@MainActor
final class ControlTests: XCTestCase {
    func testSwitchAndCheckboxInEveryLook() {
        for look in LinuxStyle.allCases {
            var on = false, checked = false
            let host = HeadlessHost {
                LinuxTheme(style: look) {
                    Column {
                        LinuxSwitch(on, modifier: Modifier.empty.padding(10)) { on = $0 }
                        LinuxCheckbox(checked, "Box") { checked = $0 }
                    }
                }
            }
            host.tap(22, 20)
            host.tap(8, look == .breeze || look == .mintY ? 60 : 63)
            XCTAssertTrue(on, "\(look) switch")
            XCTAssertTrue(checked, "\(look) check box")
            host.close()
        }
    }

    func testKeys() {
        XCTAssertEqual(stepped(5, .DirectionRight, 0...10, step: 1, page: 5), 6)
        XCTAssertEqual(stepped(5, .PageDown, 0...10, step: 1, page: 7), 0)
        XCTAssertEqual(stepped(5, .MoveEnd, 0...10, step: 1, page: 5), 10)
        XCTAssertNil(stepped(5, .Enter, 0...10, step: 1, page: 5))
    }
}
#endif
