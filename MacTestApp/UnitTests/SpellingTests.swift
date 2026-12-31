import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Underlined misspellings, and the replacements a tap on one offers.
@MainActor
final class SpellingTests: XCTestCase {
    private let sentence = "I will recieve teh letter"

    override func setUpWithError() throws {
        #if canImport(UIKit)
        try XCTSkipUnless(Locale.preferredLanguages.first?.hasPrefix("en") == true, "needs an English spelling checker")
        #endif
    }

    private final class Field {
        let state: TextFieldState
        let focus = FocusRequester()
        var layout: TextLayoutResult?
        init(_ text: String) { state = TextFieldState(initialText: text) }
    }

#if canImport(UIKit)
    private final class Animator: NSObject, UIEditMenuInteractionAnimating {
        func addAnimations(_ animations: @escaping () -> Void) {}
        func addCompletion(_ completion: @escaping () -> Void) {}
    }

    private func host(_ t: ComposeUiTest) throws -> TextInputHostView {
        try XCTUnwrap(t.view?.subviews.compactMap { $0 as? TextInputHostView }.first)
    }
#endif

    private func run(_ f: Field, options: KeyboardOptions = .Default, secure: Bool = false, focused: Bool = true,
                     _ body: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 390, height: 200)) { t in
            try t.setContent {
                let m = Modifier.focusRequester(f.focus).testTag("field").fillMaxWidth().background(Color.white)
                if secure {
                    BasicSecureTextField(state: f.state, modifier: m, textStyle: TextStyle(size: 20),
                                         onTextLayout: { f.layout = $0 }, textObfuscationMode: .visible)
                } else {
                    BasicTextField(state: f.state, modifier: m, textStyle: TextStyle(size: 20), keyboardOptions: options,
                                   onTextLayout: { f.layout = $0 })
                }
            }
            if focused { XCTAssertTrue(f.focus.requestFocus()); try t.waitForIdle() }
            try body(t)
        }
    }

#if canImport(UIKit)
    /// The word's rects in the field (it has no padding: its text starts at its origin).
    private func rects(_ t: ComposeUiTest, _ f: Field, _ word: String) throws -> [CGRect] {
        let r = (f.state.text as NSString).range(of: word)
        return try XCTUnwrap(f.layout).getSelectionRects(r.location, NSMaxRange(r))
    }
#endif

#if canImport(UIKit)
    private func tap(_ t: ComposeUiTest, _ f: Field, _ word: String, times: Int = 1) throws {
        let r = try XCTUnwrap(rects(t, f, word).first)
        let origin = try t.onNodeWithTag("field").fetchSemanticsNode().boundsInRoot.origin
        let p = CGPoint(x: origin.x + r.midX, y: origin.y + r.midY)
        try t.onRoot().performTouchInput { s in
            for _ in 0..<times { s.down(p); s.advanceEventTime(40); s.up(); s.advanceEventTime(60) }
        }
        try t.waitForIdle()
    }
#endif

#if canImport(UIKit)
    private func selected(_ f: Field) -> String {
        (f.state.text as NSString).substring(with: NSRange(location: f.state.selection.min, length: f.state.selection.length))
    }

    private func menu(_ t: ComposeUiTest) throws -> [UIAction] {
        let h = try host(t)
        let menu = h.editMenuInteraction(UIEditMenuInteraction(delegate: h),
                                         menuFor: UIEditMenuConfiguration(identifier: nil, sourcePoint: .zero), suggestedActions: [])
        return (menu?.children ?? []).compactMap { $0 as? UIAction }
    }

    /// The x positions (points, in the field) of red underline pixels.
    private func redColumns(_ t: ComposeUiTest) throws -> [CGFloat] {
        let img = try t.onNodeWithTag("field").captureToImage()
        let (px, w, h) = try XCTUnwrap(GoldenSnapshot.rgba(img))
        let width = try t.onNodeWithTag("field").fetchSemanticsNode().boundsInRoot.width
        var out: [CGFloat] = []
        for x in 0..<w where (0..<h).contains(where: { y in
            let i = (y * w + x) * 4
            return px[i] > 200 && px[i + 1] < 120 && px[i + 2] < 120
        }) { out.append(CGFloat(x) * width / CGFloat(w)) }
        return out
    }
#endif

#if canImport(UIKit)
    private func assertUnderlined(_ t: ComposeUiTest, _ f: Field, _ words: [String], line: UInt = #line) throws {
        let red = try redColumns(t)
        var spans: [CGRect] = []
        for word in words {
            let r = try XCTUnwrap(rects(t, f, word).first)
            XCTAssertTrue(red.contains { $0 >= r.minX && $0 <= r.maxX }, "no underline under \(word)", line: line)
            spans.append(r)
        }
        let stray = red.filter { x in !spans.contains { x >= $0.minX - 2 && x <= $0.maxX + 2 } }
        XCTAssertTrue(stray.isEmpty, "red outside \(words) at \(stray)", line: line)
    }
#endif

#if canImport(UIKit)
    func testUnderlinesOnlyTheMisspelledWords() throws {
        let f = Field(sentence)
        try run(f) { t in try assertUnderlined(t, f, ["recieve", "teh"]) }
    }
#endif

#if canImport(UIKit)
    /// The replaced range is counted in UTF-16 units: after an emoji of many it is still the word.
    func testReplacementAfterAnEmoji() throws {
        let f = Field("\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467} I will recieve teh letter")
        try run(f) { t in
            try tap(t, f, "teh")
            try XCTUnwrap(try menu(t).first { $0.title == "the" }).performWithSender(nil, target: nil)
            try t.waitForIdle()
            XCTAssertEqual(f.state.text, "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467} I will recieve the letter")
        }
    }
#endif

#if canImport(UIKit)
    func testTypedWordIsUnderlinedOnceTheCaretLeavesIt() throws {
        let f = Field(sentence)
        try run(f) { t in
            let h = try host(t)
            for ch in " adress" { h.insertText(String(ch)); try t.waitForIdle() }
            try assertUnderlined(t, f, ["recieve", "teh"])
            h.insertText(" "); try t.waitForIdle()
            try assertUnderlined(t, f, ["recieve", "teh", "adress"])
        }
    }
#endif

#if canImport(UIKit)
    func testTapSelectsTheWordAndOffersReplacements() throws {
        let f = Field(sentence)
        try run(f) { t in
            try tap(t, f, "teh")
            XCTAssertEqual(selected(f), "teh")
            XCTAssertNotNil(try host(t).client?.inputCorrections)
            let titles = try menu(t).map(\.title)
            XCTAssertTrue(titles.contains("the"), "\(titles)")
            XCTAssertLessThanOrEqual(titles.count, 3)
            // Highlighted red, where the selection tint is blue.
            let img = try t.onNodeWithTag("field").captureToImage()
            let (px, w, h) = try XCTUnwrap(GoldenSnapshot.rgba(img))
            let r = try XCTUnwrap(rects(t, f, "teh").first)
            let x = Int((r.minX + 0.5) * CGFloat(w) / 390), i = (min(h - 1, 2) * w + x) * 4
            XCTAssertGreaterThan(Int(px[i]), Int(px[i + 2]) + 20, "red highlight")
        }
    }
#endif

#if canImport(UIKit)
    func testOnlyTheReplacementMenuClosingEndsTheCorrection() throws {
        let f = Field(sentence)
        try run(f) { t in
            try tap(t, f, "teh")
            let h = try host(t), id = try XCTUnwrap(h.correctionMenu)
            func dismiss(_ identifier: String?) {
                h.editMenuInteraction(UIEditMenuInteraction(delegate: h), willDismissMenuFor:
                    UIEditMenuConfiguration(identifier: identifier as NSString?, sourcePoint: .zero), animator: Animator())
            }
            dismiss(nil)
            XCTAssertNotNil(h.client?.inputCorrections, "an older menu")
            dismiss(id)
            XCTAssertNil(h.client?.inputCorrections)
        }
    }

    func testChoosingReplacesTheWordAndUndoRestoresIt() throws {
        let f = Field(sentence)
        try run(f) { t in
            try tap(t, f, "teh")
            let the = try XCTUnwrap(try menu(t).first { $0.title == "the" })
            the.performWithSender(nil, target: nil)
            try t.waitForIdle()
            XCTAssertEqual(f.state.text, "I will recieve the letter")
            XCTAssertEqual(f.state.selection, TextRange(18))
            XCTAssertNil(try host(t).client?.inputCorrections)
            try host(t).undoManager?.undo()
            try t.waitForIdle()
            XCTAssertEqual(f.state.text, sentence)
        }
    }

    func testReplacementCallsOnValueChangeOnce() throws {
        var values: [String] = [], value = mutableStateOf(sentence), layout: TextLayoutResult?
        let focus = FocusRequester()
        try runComposeUiTest(size: CGSize(width: 390, height: 200)) { t in
            try t.setContent {
                BasicTextField(value: value.value, onValueChange: { values.append($0); value.value = $0 },
                               modifier: Modifier.focusRequester(focus).testTag("field").fillMaxWidth(),
                               textStyle: TextStyle(size: 20), onTextLayout: { layout = $0 })
            }
            XCTAssertTrue(focus.requestFocus()); try t.waitForIdle()
            let f = Field(sentence); f.layout = layout
            try tap(t, f, "teh")
            values = []
            try XCTUnwrap(try menu(t).first { $0.title == "the" }).performWithSender(nil, target: nil)
            try t.waitForIdle()
            XCTAssertEqual(values, ["I will recieve the letter"])
        }
    }

    func testTapOnACorrectWordOnlyPlacesTheCaret() throws {
        let f = Field(sentence)
        try run(f) { t in
            try tap(t, f, "will")
            XCTAssertTrue(f.state.selection.collapsed)
            XCTAssertNil(try host(t).client?.inputCorrections)
        }
    }

    func testTapInAnUnfocusedFieldOnlyFocuses() throws {
        let f = Field(sentence)
        try run(f, focused: false) { t in
            try tap(t, f, "teh")
            XCTAssertTrue(f.state.selection.collapsed)
            XCTAssertNil(try host(t).client?.inputCorrections)
        }
    }

    func testNoSpellingWithAutocorrectOffOrSecure() throws {
        for secure in [false, true] {
            let f = Field(sentence)
            try run(f, options: KeyboardOptions(autoCorrectEnabled: false), secure: secure) { t in
                XCTAssertTrue(try redColumns(t).isEmpty, "secure \(secure)")
                try tap(t, f, "teh")
                XCTAssertTrue(f.state.selection.collapsed, "secure \(secure)")
                XCTAssertNil(try host(t).client?.inputCorrections)
            }
        }
    }

    func testDoubleTapSelectsTheWordNormally() throws {
        let f = Field(sentence)
        try run(f) { t in
            try tap(t, f, "teh", times: 2)
            XCTAssertEqual(selected(f), "teh")
            XCTAssertNil(try host(t).client?.inputCorrections)
            XCTAssertFalse(try menu(t).map(\.title).contains("the"))
        }
    }
#endif
}
