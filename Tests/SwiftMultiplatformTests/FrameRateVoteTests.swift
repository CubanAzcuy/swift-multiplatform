/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: which elements ask for a frame rate, and when.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import XCTest
@testable import SwiftMultiplatform

@MainActor
final class FrameRateVoteTests: XCTestCase {
    /// One that stands still asks for nothing while another is drawn; its own fade or drawing does.
    func testOnlyWhatChangesVotes() {
        let slow = mutableStateOf(Float(1)), other = mutableStateOf(Float(1)), ink = mutableStateOf(false)
        var rates: [Float] = []
        let host = HeadlessHost(width: 200, height: 200) {
            Column {
                Box(Modifier.empty.preferredFrameRate(30).graphicsLayer { $0.alpha = Double(slow.value) }.size(50, 50)
                    .drawBehind { $0.drawRect(ink.value ? Color(255, 0, 0) : Color(0, 0, 255)) })
                Box(Modifier.empty.graphicsLayer { $0.alpha = Double(other.value) }.size(50, 50).background(Color(0, 255, 0)))
            }
        }
        host.settle()
        host.view.preferFrameRate = { rates.append($0) }
        other.value = 0.5; host.frame(); host.frame()
        XCTAssertFalse(rates.contains(30), "\(rates)")
        slow.value = 0.5; host.frame()
        XCTAssertEqual(rates.last, 30, "\(rates)")
        other.value = 0.6; host.frame()
        XCTAssertTrue(rates.last?.isNaN == true, "\(rates)")
        ink.value = true; host.frame()
        XCTAssertEqual(rates.last, 30, "\(rates)")
        host.close()
    }
}
#endif
