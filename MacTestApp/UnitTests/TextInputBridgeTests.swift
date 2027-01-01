#if DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

final class TextInputBridgeTests: XCTestCase {
#if canImport(UIKit)
    /// Shake to undo and the three-finger gestures use the first responder's UndoManager.
    func testUndoManagerForwardsToTextFieldUndo() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 200)) { t in
            var state: TextFieldState?
            try t.setContent {
                let s = rememberTextFieldState()
                state = s
                BasicTextField(state: s, modifier: Modifier.testTag("field").fillMaxWidth())
            }
            try t.onNodeWithTag("field").performTextInput("hello")
            try t.waitForIdle()
            XCTAssertEqual(state?.text, "hello")
            let view = try XCTUnwrap(t.view)
            let host = try XCTUnwrap(view.subviews.compactMap { $0 as? TextInputHostView }.first)
            let um = try XCTUnwrap(host.undoManager)
            XCTAssertTrue(um.canUndo)
            XCTAssertEqual(um.undoMenuItemTitle, "Undo Typing")
            um.undo()
            try t.waitForIdle()
            XCTAssertEqual(state?.text, "")
            XCTAssertTrue(um.canRedo)
            um.redo()
            try t.waitForIdle()
            XCTAssertEqual(state?.text, "hello")
        }
    }
#endif

    struct PhoneFormat: OutputTransformation {
        func transformOutput(_ buffer: TextFieldBuffer) {
            if buffer.length >= 3 { buffer.insert(3, ") "); buffer.insert(0, "(") }
        }
    }

#if canImport(UIKit)
    func testOutputTransformationOffsetMapping() throws {
        let b = TextFieldBuffer(text: "1234567", selection: TextRange(7))
        PhoneFormat().transformOutput(b)
        XCTAssertEqual(b.text, "(123) 4567")
        let m = OffsetMap(edits: b.edits)
        XCTAssertEqual(m.toDisplay(0), 1, "after the inserted '('")
        XCTAssertEqual(m.toDisplay(3), 6, "after ') '")
        XCTAssertEqual(m.toDisplay(7), 10)
        XCTAssertEqual(m.toSource(10), 7)
        XCTAssertEqual(m.toSource(5), 3, "inside inserted text maps to the insertion point")
        XCTAssertEqual(m.toSource(0), 0)
        // In a field: the caret is drawn after the last digit of the display text.
        try runComposeUiTest(size: CGSize(width: 300, height: 80)) { t in
            var layout: TextLayoutResult?
            try t.setContent {
                let s = rememberTextFieldState("1234567")
                BasicTextField(state: s, modifier: Modifier.testTag("f").fillMaxWidth(), onTextLayout: { layout = $0 },
                               outputTransformation: PhoneFormat())
            }
            try t.onNodeWithTag("f").performTextInput("")
            try t.onNodeWithTag("f").performTextInputSelection(7, 7)
            try t.waitForIdle()
            XCTAssertEqual(layout?.layoutInput.text.text, "(123) 4567")
            let view = try XCTUnwrap(t.view)
            let host = try XCTUnwrap(view.subviews.compactMap { $0 as? TextInputHostView }.first)
            let caret = host.caretRect(for: TextPos(7))
            let expected = try XCTUnwrap(layout).getCursorRect(10)
            XCTAssertEqual(caret.minX - expected.minX, host.client!.inputTextOrigin.x, accuracy: 1)
        }
    }
#endif

    func testFontVariationSettings() {
        let f = Font("SF Pro", variationSettings: FontVariation.Settings(FontVariation.weight(650), FontVariation.width(80),
                                                                         FontVariation.Setting("CUST", 2)))
        XCTAssertEqual(f.variationSettings, ["wght": 650, "wdth": 80, "CUST": 2])
        let g = FontVariation.Settings(weight: .bold, style: .italic)
        XCTAssertEqual(g.settings.map(\.axisName), ["wght", "ital"])
        XCTAssertEqual(g.settings.map(\.value), [700, 1])
    }

#if canImport(UIKit)
    func testSuggestionsHaveTheirOwnSwitch() {
        final class Field: PlatformTextInputClient {
            var inputText = "", inputSelection = NSRange(), inputMarked: NSRange?, inputEditable = true, inputSecure = false, inputSingleLine = true
            var inputOptions = KeyboardOptions.Default, inputLayout: TextLayoutResult?, inputTextOrigin = CGPoint.zero
            var inputCanUndo = false, inputCanRedo = false
            func inputReplace(_ range: NSRange, _ text: String, selection: NSRange, marked: NSRange?, typing: Bool) {}
            func inputSetSelection(_ range: NSRange) {}
            func inputImeAction() {}
            func inputUndo() {}
            func inputRedo() {}
        }
        let host = TextInputHostView(), field = Field()
        host.client = field
        func traits(_ o: KeyboardOptions, secure: Bool = false) -> [Int] {
            field.inputOptions = o; field.inputSecure = secure
            return [host.autocorrectionType.rawValue, host.spellCheckingType.rawValue, host.inlinePredictionType.rawValue]
        }
        // default 0, no 1, yes 2
        XCTAssertEqual(traits(.Default), [0, 0, 0])
        XCTAssertEqual(traits(KeyboardOptions(autoCorrectEnabled: false)), [1, 1, 0])
        XCTAssertEqual(traits(KeyboardOptions(autoCorrectEnabled: false, showsSuggestions: true)), [1, 2, 0])
        XCTAssertEqual(traits(KeyboardOptions(showsSuggestions: false)), [1, 1, 1])
        XCTAssertEqual(traits(KeyboardOptions(showsSuggestions: true), secure: true), [1, 1, 1])
        XCTAssertEqual(KeyboardOptions().merge(KeyboardOptions(showsSuggestions: false)).showsSuggestions, false)
    }

    #if os(Android) || os(Linux)   // Material's fields are there only
    /// Return in a one line Material field with no action of its own runs `onDone`, as in Compose.
    func testMaterialOneLineFieldHasDone() throws {
        var done = 0
        let actions = KeyboardActions(onDone: { _ in done += 1 })
        let fields: [() -> Void] = [
            { SwiftMultiplatformMaterial3.TextField(value: "a", onValueChange: { _ in }, modifier: Modifier.testTag("field"), keyboardActions: actions, singleLine: true) },
            { SwiftMultiplatformMaterial3.TextField(value: TextFieldValue(text: "a"), onValueChange: { _ in }, modifier: Modifier.testTag("field"), keyboardActions: actions, singleLine: true) },
            { SwiftMultiplatformMaterial3.OutlinedTextField(value: "a", onValueChange: { _ in }, modifier: Modifier.testTag("field"), keyboardActions: actions, singleLine: true) },
            { SwiftMultiplatformMaterial3.OutlinedTextField(value: TextFieldValue(text: "a"), onValueChange: { _ in }, modifier: Modifier.testTag("field"), keyboardActions: actions, singleLine: true) },
        ]
        for field in fields {
            try runComposeUiTest(size: CGSize(width: 300, height: 120)) { t in
                try t.setContent { field() }
                try t.onNodeWithTag("field").performTextInput("")
                try t.waitForIdle()
                try XCTUnwrap(t.view).textInputService.host.insertText("\n")
                try t.waitForIdle()
            }
        }
        XCTAssertEqual(done, 4)
    }
    #endif

    /// A keyboard may take a character back and type it again before the next frame (Korean does, as it builds syllables):
    /// the app's text must end as the field's, not one edit behind.
    func testValueFieldsTellEveryEdit() throws {
        var text = mutableStateOf("ㅎ"), value = mutableStateOf(TextFieldValue(text: "ㅎ", selection: TextRange(1)))
        let tag = Modifier.testTag("field").width(280)
        var fields: [(String, () -> String, () -> Void)] = [
            ("BasicTextField, value", { value.value.text }, { BasicTextField(value: value.value, onValueChange: { value.value = $0 }, modifier: tag) }),
        ]
        #if os(Android) || os(Linux)   // Material's fields are there only
        fields += [
            ("TextField, String", { text.value }, { SwiftMultiplatformMaterial3.TextField(value: text.value, onValueChange: { text.value = $0 }, modifier: tag) }),
            ("TextField, value", { value.value.text }, { SwiftMultiplatformMaterial3.TextField(value: value.value, onValueChange: { value.value = $0 }, modifier: tag) }),
            ("OutlinedTextField, String", { text.value }, { SwiftMultiplatformMaterial3.OutlinedTextField(value: text.value, onValueChange: { text.value = $0 }, modifier: tag) }),
            ("OutlinedTextField, value", { value.value.text }, { SwiftMultiplatformMaterial3.OutlinedTextField(value: value.value, onValueChange: { value.value = $0 }, modifier: tag) })
        ]
        #endif
        for (name, told, field) in fields {
            text = mutableStateOf("ㅎ"); value = mutableStateOf(TextFieldValue(text: "ㅎ", selection: TextRange(1)))
            try runComposeUiTest(size: CGSize(width: 300, height: 120)) { t in
                try t.setContent { field() }
                try t.onNodeWithTag("field").performTextInput("")
                try t.onNodeWithTag("field").performTextInputSelection(1, 1)
                try t.waitForIdle()
                let host = try XCTUnwrap(t.view).textInputService.host
                host.deleteBackward(); host.insertText("ㅎ")
                try t.waitForIdle()
                XCTAssertEqual(told(), "ㅎ", name)
                XCTAssertEqual(host.client?.inputText, "ㅎ", name)
            }
        }
    }

    /// The space bar's trackpad: the field knows where the floating cursor is, and draws it in its own color.
    func testFloatingCursor() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 80)) { t in
            try t.setContent {
                let s = rememberTextFieldState("one two three")
                BasicTextField(state: s, modifier: Modifier.testTag("field").fillMaxWidth().background(Color.white),
                               textStyle: TextStyle(size: 20), cursorBrush: .solid(Color(1, 0, 0)))
            }
            try t.onNodeWithTag("field").performTextInput("")
            try t.waitForIdle()
            let host = try XCTUnwrap(t.view).textInputService.host
            let field = try XCTUnwrap(host.client as? TextFieldController)
            let at = field.onScreen(CGPoint(x: 260, y: 10))
            host.beginFloatingCursor(at: field.onScreen(CGPoint(x: 20, y: 10)))
            host.updateFloatingCursor(at: at)
            try t.waitForIdle()
            XCTAssertEqual(field.floating.value, at)
            XCTAssertGreaterThan(try redFarRight(t), 0, "the floating cursor")
            host.endFloatingCursor()
            try t.waitForIdle()
            XCTAssertNil(field.floating.value)
            XCTAssertEqual(try redFarRight(t), 0)
        }
        let size = CGSize(width: 100, height: 40)
        XCTAssertEqual(TextFieldController.floatingCaret(at: CGPoint(x: 50, y: 20), height: 20, in: size), CGRect(x: 49, y: 10, width: 2, height: 20))
        XCTAssertEqual(TextFieldController.floatingCaret(at: CGPoint(x: -30, y: 90), height: 20, in: size), CGRect(x: -1, y: 20, width: 2, height: 20))
        XCTAssertEqual(TextFieldController.floatingCaret(at: CGPoint(x: 300, y: -5), height: 20, in: size), CGRect(x: 99, y: 0, width: 2, height: 20))
    }

    /// The farthest right that is red: far past the text only the floating cursor can be.
    private func redFarRight(_ t: ComposeUiTest) throws -> Int {
        guard let (px, w, h) = GoldenSnapshot.rgba(try t.onNodeWithTag("field").captureToImage()) else { return 0 }
        var red = 0
        for y in 0..<h { for x in (w * 2 / 3)..<w {
            let i = (y * w + x) * 4
            if px[i] > 200 && px[i + 1] < 80 && px[i + 2] < 80 { red += 1 }
        } }
        return red
    }

    func testSpellCheckUnderlinesMisspelledWords() throws {
        let ranges = SpellChecker.shared.misspelled("Thiss is wrng okay")
        XCTAssertEqual(ranges.map { $0.location }, [0, 9])
        try runComposeUiTest(size: CGSize(width: 300, height: 80)) { t in
            try t.setContent {
                let s = rememberTextFieldState()
                BasicTextField(state: s, modifier: Modifier.testTag("field").fillMaxWidth().background(Color.white),
                               textStyle: TextStyle(size: 20))
            }
            try t.onNodeWithTag("field").performTextInput("Thiss is wrng okay")
            try t.waitForIdle()
            let img = try t.onNodeWithTag("field").captureToImage()
            guard let (px, w, h) = GoldenSnapshot.rgba(img) else { return XCTFail("no pixels") }
            var red = 0
            for y in 0..<h { for x in 0..<w {
                let i = (y * w + x) * 4
                if px[i] > 200 && px[i + 1] < 120 && px[i + 2] < 120 { red += 1 }
            } }
            XCTAssertGreaterThan(red, 10, "red spell-check dots drawn")
        }
    }
#endif
}
#endif
