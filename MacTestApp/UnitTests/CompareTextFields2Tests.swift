import UIKit
import XCTest
@testable import SwiftMultiplatform

/// TextFieldSelectionManager, TextFieldBuffer, TextFieldSelectionState, Html and the rest of the text gap list.
@MainActor
final class CompareTextFields2Tests: XCTestCase {
    /// Cut and paste of a value-based field keep the styles around what they change, and the pasted text its own.
    func testReplacingKeepsStyles() {
        let bold = SpanStyle(fontWeight: .bold), italic = SpanStyle(fontStyle: .italic)
        let text = AnnotatedString("abcdef", spanStyles: [.init(bold, start: 0, end: 6)])
        let cut = text.replacing(2, 4, with: AnnotatedString(""))
        XCTAssertEqual(cut.text, "abef")
        XCTAssertEqual(cut.spanStyles.map { [$0.start, $0.end] }, [[0, 2], [2, 4]])
        let pasted = text.replacing(1, 1, with: AnnotatedString("XY", spanStyles: [.init(italic, start: 0, end: 2)]))
        XCTAssertEqual(pasted.text, "aXYbcdef")
        XCTAssertEqual(pasted.spanStyles.filter { $0.item == italic }.map { [$0.start, $0.end] }, [[1, 3]])
    }
}
