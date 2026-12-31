#if DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// The iOS half of the typing comparison (Android's is Platforms/Android/MiniApp/bench/.../Typing.kt): a keyboard's
/// calls go to a real UITextView and to our field, and text, selection and marked text must agree after every one.
final class TypingParityTests: XCTestCase {
#if canImport(UIKit)
    private enum Op: CustomStringConvertible {
        case insert(String), backspace, mark(String, NSRange), unmark, select(Int, Int), replace(Int, Int, String)
        var description: String {
            switch self {
            case .insert(let s): return "insert \(s.debugDescription)"
            case .backspace: return "backspace"
            case .mark(let s, let r): return "mark \(s.debugDescription) \(r.location)+\(r.length)"
            case .unmark: return "unmark"
            case .select(let a, let b): return "select \(a)..\(b)"
            case .replace(let a, let b, let s): return "replace \(a)..\(b) \(s.debugDescription)"
            }
        }
    }
#endif
    /// SplitMix64: the same steps in every run.
    private struct Steps: RandomNumberGenerator {
        var s: UInt64
        mutating func next() -> UInt64 {
            s &+= 0x9E3779B97F4A7C15
            var z = s
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }

#if canImport(UIKit)
    private func range(_ i: UITextInput, _ a: Int, _ b: Int) -> UITextRange? {
        guard let s = i.position(from: i.beginningOfDocument, offset: a), let e = i.position(from: i.beginningOfDocument, offset: b) else { return nil }
        return i.textRange(from: s, to: e)
    }
    private func text(_ i: UITextInput) -> String { i.textRange(from: i.beginningOfDocument, to: i.endOfDocument).flatMap { i.text(in: $0) } ?? "" }
    private func apply(_ op: Op, to i: UITextInput) {
        switch op {
        case .insert(let s): i.insertText(s)
        case .backspace: i.deleteBackward()
        case .mark(let s, let r): i.setMarkedText(s, selectedRange: r)
        case .unmark: i.unmarkText()
        case .select(let a, let b): i.selectedTextRange = range(i, a, b)
        case .replace(let a, let b, let s): if let r = range(i, a, b) { i.replace(r, withText: s) }
        }
    }
    private func describe(_ i: UITextInput) -> String {
        func offsets(_ r: UITextRange?) -> String {
            guard let r, !r.isEmpty || r == i.selectedTextRange else { return "none" }
            return "\(i.offset(from: i.beginningOfDocument, to: r.start))..\(i.offset(from: i.beginningOfDocument, to: r.end))"
        }
        let sel = i.selectedTextRange.map { "\(i.offset(from: i.beginningOfDocument, to: $0.start))..\(i.offset(from: i.beginningOfDocument, to: $0.end))" } ?? "none"
        let marked = i.markedTextRange.flatMap { $0.isEmpty ? nil : offsets($0) } ?? "none"
        return "\(text(i).debugDescription) selection \(sel) marked \(marked)"
    }
    /// A step both can take: offsets never fall inside a character.
    private func randomOp(_ g: inout Steps, _ text: String, marked: Bool) -> Op {
        let words = ["a", "the ", "Hello", " ", "x\ny", "👋", "é", "e\u{301}", "👨‍👩‍👧", "12", "word word", "日本", "مرحبا ", "שלום"]
        var cuts = text.indices.map { $0.utf16Offset(in: text) }; cuts.append(text.utf16.count)
        let w = words.randomElement(using: &g)!, p = cuts.randomElement(using: &g)!, q = cuts.randomElement(using: &g)!
        switch Int.random(in: 0..<10, using: &g) {
        case 0...2: return .insert(w)
        case 3, 4: return .backspace
        case 5, 6:     // a keyboard may select a clause inside the marked text
            var marks = w.indices.map { $0.utf16Offset(in: w) }; marks.append(w.utf16.count)
            let m = marks.randomElement(using: &g)!, n = marks.randomElement(using: &g)!
            return .mark(w, NSRange(location: min(m, n), length: abs(m - n)))
        case 7: return marked ? .unmark : .select(p, p)
        case 8: return marked ? .unmark : .select(min(p, q), max(p, q))
        default: return marked ? .unmark : .replace(min(p, q), max(p, q), w)
        }
    }

    func testTheSameTypingAsUITextView() throws {
        try runComposeUiTest(size: CGSize(width: 320, height: 400)) { t in
            let start = "Hello brave new world"
            try t.setContent {
                let s = rememberTextFieldState(start)
                BasicTextField(state: s, modifier: Modifier.testTag("field").fillMaxWidth())
            }
            try t.onNodeWithTag("field").performTextInput("")
            try t.waitForIdle()
            let ours = try XCTUnwrap(try XCTUnwrap(t.view).subviews.compactMap { $0 as? TextInputHostView }.first)
            let native = UITextView(frame: CGRect(x: 0, y: 0, width: 320, height: 400))
            native.autocorrectionType = .no; native.spellCheckingType = .no; native.smartQuotesType = .no
            native.smartDashesType = .no; native.smartInsertDeleteType = .no; native.autocapitalizationType = .none
            native.text = start
            var log: [String] = [], different = 0, g = Steps(s: 7)
            for i in [native, ours] as [UITextInput] { apply(.select(5, 5), to: i) }
            for n in 0..<400 {
                let op = randomOp(&g, text(native), marked: native.markedTextRange?.isEmpty == false)
                let before = describe(native)
                apply(op, to: native); apply(op, to: ours)
                try t.waitForIdle()
                let a = describe(native), b = describe(ours)
                guard a != b else { continue }
                different += 1
                if log.count < 12 { log.append("\(n) \(op)\n  before \(before)\n  UITextView \(a)\n  ours       \(b)") }
                // Start again from the same text, so one difference is counted once.
                for i in [native, ours] as [UITextInput] {
                    i.unmarkText()
                    apply(.replace(0, text(i).utf16.count, "Again and again"), to: i); apply(.select(5, 5), to: i)
                }
            }
            XCTAssertEqual(different, 0, "\(different) of 400 steps differ:\n" + log.joined(separator: "\n"))
        }
    }
#endif
}
#endif
