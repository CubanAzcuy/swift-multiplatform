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
    /// The words the controls bring follow the language; one without a translation is English.
    func testWordsInTheUsersLanguage() {
        let before = LinuxStrings.language
        defer { LinuxStrings.language = before }
        for (language, today, month, more) in [("de", "Heute", "Dezember 2026", "Größe erhöhen"), ("fr", "Aujourd’hui", "décembre 2026", "Augmenter Größe"),
                                              ("en", "Today", "December 2026", "More Größe"), ("xx", "Today", "December 2026", "More Größe")] {
            LinuxStrings.language = language
            let host = HeadlessHost {
                LinuxTheme(style: .breeze) { LinuxCalendar(LinuxDate(2026, 12, 29)) { _ in } }
            }
            XCTAssertTrue(host.shows(today), "\(language): \(host.dump())")
            XCTAssertTrue(host.shows(month), "\(language): \(host.dump())")
            host.close()
            XCTAssertEqual(linuxText("More %@", "Größe"), more)
        }
        for (english, words) in LinuxStrings.words { XCTAssertEqual(words.count, LinuxStrings.languages.count, english) }
    }

    func testSwitchAndCheckboxInEveryLook() {
        for look in LinuxStyle.allCases {
            let on = mutableStateOf(false), checked = mutableStateOf(false)
            let host = HeadlessHost {
                LinuxTheme(style: look) {
                    Column {
                        LinuxSwitch(on.value, modifier: Modifier.empty.padding(10)) { on.value = $0 }
                        LinuxCheckbox(checked.value, "Box") { checked.value = $0 }
                    }
                }
            }
            host.tap(22, 20)
            host.tap(8, look == .breeze || look == .mintY ? 60 : 63)
            XCTAssertTrue(on.value, "\(look) switch")
            XCTAssertTrue(checked.value, "\(look) check box")
            // And off again, with the controls composed anew.
            host.advance(100)
            host.tap(22, 20)
            host.tap(8, look == .breeze || look == .mintY ? 60 : 63)
            XCTAssertFalse(on.value, "\(look) switch off")
            XCTAssertFalse(checked.value, "\(look) check box off")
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
