import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformRuntime

/// Found by the audit's second pass; the numbers are its own.
@MainActor
final class AuditFindings2RuntimeTests: XCTestCase {
    /// 028-3
    func testAnUnnamedComposedModifierIsEqualToItselfAlone() {
        let a = Modifier.empty.composed { $0 }, b = Modifier.empty.composed { $0 }
        XCTAssertTrue(a == a)
        XCTAssertFalse(a == b)
    }

    /// 028-14
    func testNoTurnAndNoScaleAddNoLayer() {
        XCTAssertTrue(Modifier.empty.rotate(0) == Modifier.empty)
        XCTAssertTrue(Modifier.empty.scale(1) == Modifier.empty)
    }

    /// 006-10
    func testEqualTransitionsAreEqualHoweverTheyAreAdded() {
        XCTAssertTrue(EnterTransition.None + fadeIn() == fadeIn())
        XCTAssertTrue(fadeIn() + scaleIn() == scaleIn() + fadeIn())
        XCTAssertTrue(expandIn() == expandIn())
        XCTAssertFalse(fadeIn() == fadeIn(initialAlpha: 0.5))
    }

    /// 001-5
    func testAMatrixIsReadAndWrittenBySubscript() {
        var m = Matrix()
        m[1, 2] = 7
        XCTAssertEqual(m[1, 2], 7)
    }
}
