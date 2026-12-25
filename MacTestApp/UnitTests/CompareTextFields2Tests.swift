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

    /// Markup TagSoup accepts.
    func testMalformedHtml() {
        XCTAssertEqual(AnnotatedString.fromHtml("<p>one<p>two").text, "one\ntwo\n")
        XCTAssertEqual(AnnotatedString.fromHtml("<div><p>a</div>b").text, "a\nb")
        XCTAssertEqual(AnnotatedString.fromHtml("<h1>a<p>b</p>").text, "a\nb\n")
        XCTAssertEqual(AnnotatedString.fromHtml("Tom &amp Jerry &copy 2026 &ampx; &nope; &#150;").text, "Tom & Jerry \u{A9} 2026 &ampx; &nope; \u{2013}")
        XCTAssertEqual(AnnotatedString.fromHtml("<?xml version=\"1.0\"?>x").text, "x")
        XCTAssertEqual(AnnotatedString.fromHtml("<style>a<b>{}</style>y").text, "a<b>{}y")
        let link = AnnotatedString.fromHtml("<a title=it's href=http://example.com/a>here</a> after")
        XCTAssertEqual(link.text, "here after")
        XCTAssertEqual(link.getLinkAnnotations(start: 0, end: link.length).map { [$0.start, $0.end] }, [[0, 4]])
        let crossed = AnnotatedString.fromHtml("<b>a<i>b</b>c</i>")
        XCTAssertEqual(crossed.text, "abc")
        XCTAssertEqual(crossed.spanStyles.map { [$0.start, $0.end] }.sorted { $0[0] < $1[0] }, [[0, 2], [1, 3]])
    }

    /// PlaceholderVerticalAlign: Top is against the line, TextTop against the text's font (AndroidParagraph).
    func testPlaceholderAgainstLineAndText() {
        let style = TextStyle(fontSize: .sp(20), lineHeight: .sp(60), lineHeightStyle: LineHeightStyle(alignment: .center, trim: .none))
        func top(_ align: PlaceholderVerticalAlign) -> CGFloat {
            let box = Placeholder(width: .sp(10), height: .sp(10), placeholderVerticalAlign: align)
            let r = TextMeasurer().measure(AnnotatedString("a?b"), style: style, placeholders: [AnnotatedString.Range(box, start: 1, end: 2)])
            return r.placeholderRects[0]?.minY ?? -1
        }
        XCTAssertEqual(top(.top), 0, accuracy: 0.5)
        XCTAssertGreaterThan(top(.textTop), 10)
        XCTAssertEqual(top(.bottom), 50, accuracy: 0.5)
        XCTAssertLessThan(top(.textBottom), 40)
        XCTAssertEqual(top(.center), 25, accuracy: 0.5)
    }

    /// LineHeightStyle trims at the edges of every ParagraphStyle range, not at hard breaks.
    func testTrimAtEveryParagraph() {
        let style = TextStyle(fontSize: .sp(10), lineHeight: .sp(40), lineHeightStyle: LineHeightStyle(alignment: .center, trim: .both))
        func height(_ text: AnnotatedString) -> CGFloat { TextMeasurer().measure(text, style: style).size.height }
        let one = height(AnnotatedString("a")), hard = height(AnnotatedString("a\nb"))
        let two = height(AnnotatedString("ab", paragraphStyles: [.init(ParagraphStyle(textAlign: .start), start: 0, end: 1),
                                                              .init(ParagraphStyle(textAlign: .start), start: 1, end: 2)]))
        XCTAssertEqual(two, 2 * one, accuracy: 1)
        XCTAssertGreaterThan(hard, two + 5)
    }
}
