import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformRuntime

/// Found by the audit; the numbers are its own.
@MainActor
final class AuditFindingsRuntimeTests: XCTestCase {
    /// 010-21
    func testAScrollStateBeforeItsLayoutStaysAtZeroOrAbove() {
        let s = ScrollState()
        s.scrollBy(-10)
        XCTAssertEqual(s.value, 0)
    }

    /// 028-2
    func testAPopupFollowsAnAlignmentRuleOfItsOwn() {
        let corner = Alignment(align: { size, space, _ in CGPoint(x: space.width - size.width, y: space.height - size.height) })
        let at = alignmentOffsetPosition(corner, .zero, anchor: CGRect(x: 10, y: 10, width: 100, height: 50), layoutDirection: .ltr,
                                         content: CGSize(width: 20, height: 10))
        XCTAssertEqual(at.0, 90)
        XCTAssertEqual(at.1, 50)
    }
}
