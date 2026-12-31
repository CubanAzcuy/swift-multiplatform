import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Typing with an input method (Japanese, Chinese, Korean, dictation): the same calls UIKit's keyboard makes, on UITextView and on our
/// field. `ImeUITests` types on the real keyboards.
@MainActor
final class ImeTests: XCTestCase {
    private func R(_ a: Int, _ b: Int) -> NSRange { NSRange(location: a, length: b) }
#if canImport(UIKit)
    private func at(_ v: UITextInput, _ a: Int, _ b: Int) -> UITextRange {
        v.textRange(from: v.position(from: v.beginningOfDocument, offset: a)!, to: v.position(from: v.beginningOfDocument, offset: b)!)!
    }
    private func look(_ v: UITextInput) -> String {
        func r(_ x: UITextRange?) -> String { x.map { "\(v.offset(from: v.beginningOfDocument, to: $0.start))+\(v.offset(from: $0.start, to: $0.end))" } ?? "-" }
        return "[\(v.text(in: at(v, 0, v.offset(from: v.beginningOfDocument, to: v.endOfDocument))) ?? "")] selected \(r(v.selectedTextRange)) marked \(r(v.markedTextRange))"
    }

    private func field(_ start: String = "abc", caret: Int = 1, transformation: InputTransformation? = nil, singleLine: Bool = false, options: KeyboardOptions = .Default, cursor: Brush? = nil,
                       _ body: @escaping (ComposeUiTest, TextFieldState, TextInputHostView) throws -> Void) throws {
        let state = TextFieldState(initialText: start, initialSelection: TextRange(caret))
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Column {
                    BasicTextField(state: state, modifier: Modifier.size(280, 60).testTag("field"), inputTransformation: transformation, keyboardOptions: options,
                                   lineLimits: singleLine ? .singleLine : .Default, cursorBrush: cursor)
                    BasicTextField(state: rememberTextFieldState(), modifier: Modifier.size(280, 60).testTag("other"))
                }
            }
            try t.onNodeWithTag("field").requestFocus(); try t.waitForIdle()
            state.edit { $0.selection = TextRange(caret) }; state.undoState.clearHistory(); try t.waitForIdle()
            try body(t, state, try XCTUnwrap(t.view).textInputService.host)
        }
    }

    /// Every step leaves the same text, selection and marked range as in UITextView.
    func testSameAsUITextView() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("compares with iOS")
        #else
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let w = UIWindow(windowScene: scene); w.rootViewController = UIViewController(); w.makeKeyAndVisible(); defer { w.isHidden = true }
        let kana: [(UITextInput) -> Void] = [{ $0.setMarkedText("に", selectedRange: self.R(1, 0)) }, { $0.setMarkedText("にほん", selectedRange: self.R(3, 0)) }]
        let cases: [(String, [(UITextInput) -> Void])] = [
            ("clause chosen", kana + [{ $0.setMarkedText("日本", selectedRange: self.R(0, 2)) }]),
            ("kept", kana + [{ $0.setMarkedText("日本", selectedRange: self.R(2, 0)) }, { $0.unmarkText() }]),
            ("inserted", kana + [{ $0.insertText("日本") }, { $0.insertText("語") }]),
            ("over a selection", [{ $0.selectedTextRange = self.at($0, 0, 2) }] + kana + [{ $0.insertText("日") }]),
            ("deleted", kana + [{ $0.deleteBackward() }]),
            ("emptied", kana + [{ $0.setMarkedText("", selectedRange: self.R(0, 0)) }]),
            ("nil", kana + [{ $0.setMarkedText(nil, selectedRange: self.R(0, 0)) }]),
            ("caret before", kana + [{ $0.selectedTextRange = self.at($0, 0, 0) }]),
            ("caret inside", kana + [{ $0.selectedTextRange = self.at($0, 2, 2) }]),
            ("replaced elsewhere", kana + [{ $0.replace(self.at($0, 0, 1), withText: "XY") }]),
            ("an earlier word corrected", [{ $0.selectedTextRange = self.at($0, 3, 3) }, { $0.replace(self.at($0, 0, 1), withText: "XY") }]),
            ("hangul", [{ $0.setMarkedText("ㅎ", selectedRange: self.R(1, 0)) }, { $0.setMarkedText("한", selectedRange: self.R(1, 0)) }, { $0.unmarkText() }, { $0.setMarkedText("ㄱ", selectedRange: self.R(1, 0)) }]),
            ("pinyin", [{ $0.setMarkedText("ni", selectedRange: self.R(2, 0)) }, { $0.setMarkedText("ni hao", selectedRange: self.R(6, 0)) }, { $0.insertText("你好") }]),
        ]
        for (name, steps) in cases {
            let native = UITextView(frame: CGRect(x: 20, y: 100, width: 280, height: 60))
            w.rootViewController!.view.addSubview(native); native.becomeFirstResponder(); native.text = "abc"; native.selectedRange = R(1, 0)
            defer { native.removeFromSuperview() }
            var wanted: [String] = []
            for s in steps { s(native); wanted.append(look(native)) }
            try field { _, _, host in
                for (i, s) in steps.enumerated() { s(host); XCTAssertEqual(self.look(host), wanted[i], "\(name), step \(i)") }
            }
        }
        #endif
    }
#endif

#if canImport(UIKit)
    /// An emoji of several parts, a flag and a Korean syllable are each one character for the cursor and for delete.
    func testCharactersOfSeveralParts() throws {
        for one in ["👍🏽", "👨‍👩‍👧‍👦", "👩🏻‍💻", "🇱🇻", "1️⃣", "한", "\u{1112}\u{1161}\u{11AB}"] {
            let n = (one as NSString).length
            try field("a" + one + "b", caret: 1 + n) { _, state, host in
                let left = try XCTUnwrap(host.position(from: TextPos(1 + n), in: .left, offset: 1))
                XCTAssertEqual(host.offset(from: host.beginningOfDocument, to: left), 1, one)
                for (p, d, a) in [(1 + n, UITextLayoutDirection.left, 1), (1, .right, 1)] {
                    let r = try XCTUnwrap(host.characterRange(byExtending: TextPos(p), in: d))
                    XCTAssertEqual(host.offset(from: host.beginningOfDocument, to: r.start), a, one)
                    XCTAssertEqual(host.offset(from: r.start, to: r.end), n, one)
                }
                host.deleteBackward()
                XCTAssertEqual(state.text, "ab", one); XCTAssertEqual(state.selection, TextRange(1), one)
            }
        }
    }

    /// Apple's Korean keyboard marks nothing: it takes the syllable back and types it again as it grows, also over to the next one.
    func testKoreanSyllablesAreRebuilt() throws {
        try field("", caret: 0) { _, state, host in
            host.insertText("ㅎ")
            for s in ["하", "한"] { host.deleteBackward(); host.insertText(s) }
            XCTAssertEqual(state.text, "한")
            host.deleteBackward(); host.insertText("하"); host.insertText("나")
            XCTAssertEqual(state.text, "하나"); XCTAssertEqual(state.selection, TextRange(2)); XCTAssertNil(state.composition)
        }
    }

    /// One undo takes back the whole word, not the kana it was made from; while composing it takes back what is there so far.
    func testUndo() throws {
        try field { _, state, host in
            host.setMarkedText("に", selectedRange: self.R(1, 0)); host.setMarkedText("にほん", selectedRange: self.R(3, 0)); host.insertText("日本")
            state.undoState.undo()
            XCTAssertEqual(state.text, "abc"); XCTAssertEqual(state.selection, TextRange(1))
            state.undoState.redo(); XCTAssertEqual(state.text, "a日本bc")
            state.undoState.undo()
            host.setMarkedText("に", selectedRange: self.R(1, 0)); host.unmarkText()
            XCTAssertEqual(state.text, "aにbc"); XCTAssertTrue(state.undoState.canUndo, "kept as it stands is an edit too")
            host.setMarkedText("ほ", selectedRange: self.R(1, 0))
            state.undoState.undo()
            XCTAssertEqual(state.text, "aにbc"); XCTAssertNil(state.composition)
            state.undoState.undo(); XCTAssertEqual(state.text, "abc")
        }
    }

    /// Rules for the text apply to the finished word, seen as one edit; not while it is composed.
    func testTransformation() throws {
        final class Rule: InputTransformation {
            var seen: [String] = []
            func transformInput(original: TextFieldCharSequence, buffer: TextFieldBuffer) {
                seen.append("\(original.text)>\(buffer.asCharSequence())")
                if buffer.length > 5 { buffer.revertAllChanges() }
            }
        }
        let rule = Rule()
        try field(transformation: rule) { _, state, host in
            host.setMarkedText("にほんご", selectedRange: self.R(4, 0))
            XCTAssertEqual(state.text, "aにほんごbc"); XCTAssertEqual(rule.seen, [])
            host.setMarkedText("日本", selectedRange: self.R(2, 0)); host.unmarkText()
            XCTAssertEqual(state.text, "a日本bc"); XCTAssertEqual(rule.seen, ["abc>a日本bc"])
            host.setMarkedText("ご", selectedRange: self.R(1, 0)); host.insertText("語")
            XCTAssertEqual(state.text, "a日本bc", "too long: back to where the word began"); XCTAssertNil(state.composition)
        }
    }

    /// Leaving the field, its action key and text set by the app end the composing; a stuck mark would lock out the app's own value.
    func testEndsComposing() throws {
        try field { t, state, host in
            host.setMarkedText("にほん", selectedRange: self.R(3, 0))
            try t.onNodeWithTag("other").requestFocus(); try t.waitForIdle()
            XCTAssertNil(state.composition); XCTAssertEqual(state.text, "aにほんbc")
        }
        try field(singleLine: true, options: KeyboardOptions(imeAction: .done)) { t, state, host in
            host.setMarkedText("にほん", selectedRange: self.R(3, 0)); host.insertText("\n")
            XCTAssertNil(state.composition); XCTAssertEqual(state.text, "aにほんbc")
        }
        try field { _, state, host in
            host.setMarkedText("にほん", selectedRange: self.R(3, 0))
            state.setTextAndPlaceCursorAtEnd("new")
            XCTAssertNil(host.markedTextRange); XCTAssertEqual(state.text, "new")
        }
    }
#endif

#if canImport(UIKit)
    /// The arrows, Tab and Escape choose candidates while composing and work as usual again afterwards.
    func testKeysBelongToTheInputMethod() throws {
        try field { _, _, host in
            let arrows = { (host.keyCommands ?? []).contains { $0.input == UIKeyCommand.inputDownArrow } }
            XCTAssertTrue(arrows())
            host.setMarkedText("にほん", selectedRange: self.R(3, 0)); XCTAssertFalse(arrows())
            host.unmarkText(); XCTAssertTrue(arrows())
        }
    }

    func testKeyboardForLanguage() {
        let have: [String?] = [nil, "en-US", "zh-Hant", "zh-Hans", "ja-JP", "ko-KR"]
        func mode(_ t: String...) -> Int? { TextInputHostView.mode(for: t, among: have) }
        XCTAssertEqual(mode("ja"), 4); XCTAssertEqual(mode("en-GB"), 1); XCTAssertEqual(mode("zh-Hans"), 3); XCTAssertEqual(mode("fr", "ko"), 5); XCTAssertNil(mode("fr"))
        XCTAssertEqual(KeyboardOptions.Default.merge(KeyboardOptions(hintLocales: LocaleList("ja"))).hintLocales, LocaleList("ja"))
    }

    func testMarks() throws {
        XCTAssertEqual(TextMarks.composing(size: 17, lineBottom: 20.29, mac: false).lowerBound, 17.29, accuracy: 0.01)
        XCTAssertEqual(TextMarks.composing(size: 28, lineBottom: 33.41, mac: false).upperBound, 31.41, accuracy: 0.01)
        let a = TextMarks.spelling(size: 17, width: 64), b = TextMarks.spelling(size: 28, width: 103)
        XCTAssertEqual(a.count, 16); XCTAssertEqual(a.first, 2, accuracy: 0.01); XCTAssertEqual(b.diameter, 4, accuracy: 0.01); XCTAssertEqual(b.first, 4, accuracy: 0.01)
        try field("", caret: 0, cursor: .solid(Color(1, 0, 0))) { t, _, host in      // the cursor is as blue as the line
            func blue() throws -> Int {
                let cg = try XCTUnwrap(t.onNodeWithTag("field").captureToImage().cgImage)
                var d = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
                CGContext(data: &d, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
                return stride(from: 0, to: d.count, by: 4).filter { d[$0] < 30 && d[$0 + 1] > 100 && d[$0 + 2] > 220 && d[$0 + 3] > 200 }.count
            }
            host.setMarkedText("にほんご", selectedRange: self.R(4, 0)); try t.waitForIdle()
            XCTAssertGreaterThan(try blue(), 100, "underlined while composing")
            host.unmarkText(); try t.waitForIdle()
            XCTAssertEqual(try blue(), 0)
        }
    }
#endif
}
