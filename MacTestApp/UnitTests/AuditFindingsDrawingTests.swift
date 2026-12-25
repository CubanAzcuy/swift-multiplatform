import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformRuntime

/// Drawing, text and platform findings of the audit of 2026-12-25; the numbers are its own.
@MainActor
final class AuditFindingsDrawingTests: XCTestCase {
    /// 023-9
    func testAColourOutsideSRGBStaysItselfThroughInterpolation() {
        let wide = Color(-0.2, 1.05, -0.1, 1)
        let c = lerp(wide, wide, 0)
        XCTAssertEqual(c.r, wide.r, accuracy: 0.01)
        XCTAssertEqual(c.b, wide.b, accuracy: 0.01)
    }

    /// 024-32
    func testACommentInsideTheUniformsMovesNothing() {
        let (fields, _) = RuntimeShader.parseUniforms("struct Uniforms {\n    float time; // seconds\n    float2 size;\n};")
        XCTAssertEqual(fields.count, 2)
        XCTAssertEqual(fields["size"]?.offset, 8)
    }

    /// 027-3
    func testMinLinesAreAsTallAsThatManyLines() {
        let style = TextStyle(fontSize: .sp(20), lineHeight: .sp(30))
        let one = TextLayouter.shared.layout(TextLayoutInput(text: AnnotatedString("a"), style: style, minLines: 3, constraints: Constraints()))
        let three = TextLayouter.shared.layout(TextLayoutInput(text: AnnotatedString("a\nb\nc"), style: style, constraints: Constraints()))
        XCTAssertEqual(one.size.height, three.size.height, accuracy: 1)
    }

    /// 027-20
    func testMergingTheDefaultStyleChangesNothing() {
        let title = TextStyle(size: 34, role: .bold)
        let merged = title.merge(TextStyle.Default)
        XCTAssertEqual(merged.size, 34)
        XCTAssertEqual(merged.role.weight, title.role.weight)
    }
}
