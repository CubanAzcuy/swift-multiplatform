#if canImport(UIKit) && !os(tvOS) && !targetEnvironment(macCatalyst)
import UIKit
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// The compact date picker wants 2 points more once it is in a window. Without them it shows 12/22/26 for Dec 22, 2026.
@MainActor
final class DatePickerWidthTests: XCTestCase {
    private func all<T: UIView>(_ type: T.Type, in v: UIView) -> [T] { ((v as? T).map { [$0] } ?? []) + v.subviews.flatMap { all(type, in: $0) } }

    func testTheDateIsWrittenOut() throws {
        let date = mutableStateOf(Date(timeIntervalSince1970: 1_797_984_000))
        try runComposeUiTest(size: CGSize(width: 402, height: 200)) { t in
            try t.setContent { DatePicker("Date", selection: date) }
            t.mainClock.advanceTimeBy(500)
            _ = try t.onRoot().captureToImage()
            let picker = try XCTUnwrap(all(UIDatePicker.self, in: try XCTUnwrap(t.view)).first)
            picker.layoutIfNeeded()
            let wanted = picker.sizeThatFits(.zero).width, texts = all(UILabel.self, in: picker).compactMap(\.text)
            XCTAssertGreaterThanOrEqual(picker.bounds.width, wanted, "\(texts)")
            XCTAssertTrue(texts.contains { $0.contains("Dec") }, "\(texts)")
        }
    }
}
#endif
