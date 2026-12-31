import XCTest
import SwiftMultiplatform
import SwiftMultiplatformCupertino

final class TextLayoutStrategyTests: XCTestCase {
    private func layout(_ text: String, width: CGFloat, _ p: ParagraphStyle) -> TextLayoutResult {
        var style = TextStyle.Default
        style.size = 17
        style.paragraph = p
        return TextLayouter.shared.layout(TextLayoutInput(text: AnnotatedString(text), style: style,
                                                          constraints: Constraints(maxW: width)))
    }

#if canImport(UIKit)
    func testHyphensAutoBreaksInsideLongWords() {
        let text = "Hello internationalization world"
        let plain = layout(text, width: 175, ParagraphStyle(hyphens: .none))
        let hyph = layout(text, width: 175, ParagraphStyle(hyphens: .auto))
        let ns = text as NSString
        // Some line of the hyphenated layout ends between two letters.
        let midWord = (0..<hyph.lineCount - 1).contains { i in
            let e = hyph.getLineEnd(i)
            guard e > 0, e < ns.length else { return false }
            let set = CharacterSet.letters
            return set.contains(UnicodeScalar(ns.character(at: e - 1))!) && set.contains(UnicodeScalar(ns.character(at: e))!)
        }
        XCTAssertTrue(midWord, "a word was hyphenated")
        XCTAssertLessThanOrEqual(hyph.lineCount, plain.lineCount)
        // Offsets still round-trip on a hyphenated line.
        let o = hyph.getLineEnd(0) - 1
        XCTAssertEqual(hyph.getLineForOffset(o), 0)
        XCTAssertGreaterThan(hyph.getHorizontalPosition(o), 0)
    }
#endif

#if !os(Linux)      // SkParagraph breaks greedily: Compose for desktop has no balanced headings either
    func testHeadingIsBalanced() {
        let text = "A reasonably long heading that wraps onto exactly two lines here"
        let greedy = layout(text, width: 330, ParagraphStyle(lineBreak: .simple))
        let balanced = layout(text, width: 330, ParagraphStyle(lineBreak: .heading))
        XCTAssertEqual(greedy.lineCount, balanced.lineCount)
        func spread(_ l: TextLayoutResult) -> CGFloat {
            let w = (0..<l.lineCount).map { l.getLineWidth($0) }
            return (w.max() ?? 0) - (w.min() ?? 0)
        }
        XCTAssertLessThan(spread(balanced), spread(greedy), "lines are closer in width")
    }
#endif

#if canImport(UIKit)
    func testParagraphAvoidsSingleWordLastLine() {
        // Width chosen so the greedy break leaves "end." alone on the last line.
        let text = "The quick brown fox jumps over the lazy dog and then it is the end."
        var width: CGFloat = 200
        var greedy = layout(text, width: width, ParagraphStyle(lineBreak: .simple))
        for w in stride(from: 160, through: 320, by: 2) {
            let g = layout(text, width: CGFloat(w), ParagraphStyle(lineBreak: .simple))
            let last = (text as NSString).substring(from: g.getLineStart(g.lineCount - 1))
            if g.lineCount > 1, last.split(separator: " ").count == 1 { width = CGFloat(w); greedy = g; break }
        }
        let lastGreedy = (text as NSString).substring(from: greedy.getLineStart(greedy.lineCount - 1))
        XCTAssertEqual(lastGreedy.split(separator: " ").count, 1, "no width leaves one word alone: nothing is tried")
        let hq = layout(text, width: width, ParagraphStyle(lineBreak: .paragraph))
        let lastHQ = (text as NSString).substring(from: hq.getLineStart(hq.lineCount - 1))
        XCTAssertGreaterThan(lastHQ.split(separator: " ").count, 1, lastHQ)
    }
#endif

    /// No line starts inside an emoji of several code points, nor with a Japanese full stop.
    func testEmojiAndKinsokuBreaks() {
        let text = "これは長い文章です。\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467}これは長い文章です。", units = Array(text.utf16)
        let starts = Set(text.indices.map { $0.utf16Offset(in: text) })
        let l = layout(text, width: 60, ParagraphStyle(lineBreak: .paragraph))
        XCTAssertGreaterThan(l.lineCount, 2)
        for i in 1..<l.lineCount {
            let s = l.getLineStart(i)
            XCTAssertNotEqual(units[s], 0x3002, "a line starts with a full stop")
            XCTAssertTrue(starts.contains(s), "a line starts inside a character, at \(s)")
        }
    }
}
