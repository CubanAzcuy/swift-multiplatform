import XCTest
import UIKit
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformRuntime

/// Found by the audit, second round, controls and gestures; the numbers are its own.
@MainActor
final class AuditFindings2ControlsTests: XCTestCase {
    /// 009-29
    func testAToolbarItemThatAppearsGoesWhereItIsComposed() {
        let entries = ToolbarEntries()
        func put(_ key: Int) { entries.upsert(ToolbarEntry(key: key, kind: .items({}))) }
        put(1); put(3)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        put(0); put(1); put(2); put(3)
        XCTAssertEqual(entries.list.map(\.key), [0, 1, 2, 3])
    }

    /// 009-31, 009-32
    func testArrangementsInRightToLeft() {
        XCTAssertEqual(Arrangement.start.arrange(100, [10, 20], .rtl), [90, 70])
        XCTAssertEqual(Arrangement.Absolute.left.arrange(100, [10, 20], .rtl), [0, 10])
        // The group stays on the left, its items in right-to-left order.
        XCTAssertEqual(Arrangement.aligned(AbsoluteAlignment.Left).arrange(100, [10, 20], .rtl), [20, 0])
    }
}
