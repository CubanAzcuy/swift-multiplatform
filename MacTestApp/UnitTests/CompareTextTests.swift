import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// What the file by file comparison with Compose 1.13.1 found in foundation/text.
@MainActor
final class CompareTextTests: XCTestCase {
    private func type(_ s: TextFieldState, _ t: String) {
        let b = TextFieldBuffer(text: s.text, selection: s.selection)
        b.replace(b.selection.min, b.selection.max, t)
        s.commit(b, undoable: true, transformation: nil, merge: true)
    }

    // KeyMapping.kt: the shortcuts that were missing.
    func testKeyMapping() {
        func map(_ key: Key, shift: Bool = false, ctrl: Bool = false, alt: Bool = false) -> KeyCommand? {
            defaultKeyMapping.map(KeyEvent(key: key, type: .keyDown, shift: shift, ctrl: ctrl, alt: alt))
        }
        XCTAssertEqual(map(.Insert, ctrl: true), .COPY)
        XCTAssertEqual(map(.Insert, shift: true), .PASTE)
        XCTAssertEqual(map(.Y, ctrl: true), .REDO)
        XCTAssertEqual(map(.H, ctrl: true), .DELETE_PREV_CHAR)
        XCTAssertEqual(map(.Backslash, ctrl: true), .DESELECT)
        XCTAssertEqual(map(.Backspace, ctrl: true), .DELETE_PREV_WORD)
        XCTAssertEqual(map(.DirectionUp, shift: true, ctrl: true), .SELECT_PREV_PARAGRAPH)
        XCTAssertEqual(map(.Delete, alt: true), .DELETE_TO_LINE_END)
        XCTAssertNil(map(.A, alt: true))
    }

    func testParagraphBounds() {
        let t = "ab\ncd\n"
        XCTAssertEqual(t.getParagraphBoundary(4), TextRange(3, 5))
        XCTAssertEqual(t.findParagraphStart(2), 0)
        XCTAssertEqual(t.findParagraphEnd(3), 5)
        XCTAssertEqual(t.findParagraphStart(6), 6)
    }

    // TextUndoManager: typing merges, a new line and a paste elsewhere do not.
    func testUndoSteps() {
        let s = TextFieldState()
        type(s, "a"); type(s, "b"); type(s, "\n"); type(s, "c")
        s.undoState.undo(); XCTAssertEqual(s.text, "ab\n")
        s.undoState.undo(); XCTAssertEqual(s.text, "ab")
        s.undoState.undo(); XCTAssertEqual(s.text, "")
        XCTAssertFalse(s.undoState.canUndo)
        s.undoState.redo(); XCTAssertEqual(s.text, "ab")
        s.edit { $0.selection = TextRange(0) }
        type(s, "x")
        XCTAssertFalse(s.undoState.canRedo)
        s.undoState.undo(); XCTAssertEqual(s.text, "ab")
    }

    func testUndoHoldsAHundredStepsAndIsSaved() {
        let s = TextFieldState()
        for i in 0..<120 { s.edit { $0.append("\(i % 10)") } }
        let restored = TextFieldState()
        restored.restore(from: s.savedValue)
        var steps = 0
        while restored.undoState.canUndo && steps < 200 { restored.undoState.undo(); steps += 1 }
        // The stacks hold a hundred; the step kept aside pushes the oldest out when it joins them.
        XCTAssertEqual(steps, 100)
    }

    // ChangeTracker: a later change earlier in the text moves the ones behind it.
    func testChangesMoveAndMerge() {
        let b = TextFieldBuffer(text: "hello world", selection: TextRange(0))
        b.replace(6, 11, "there")
        b.replace(0, 0, "oh ")
        XCTAssertEqual(b.changes.changeCount, 2)
        XCTAssertEqual(b.changes.getRange(1), TextRange(9, 14))
        XCTAssertEqual(b.changes.getOriginalRange(1), TextRange(6, 11))
        b.replace(9, 10, "T")
        XCTAssertEqual(b.changes.changeCount, 2)
    }

    func testKeyboardActionScope() {
        var asked: [ImeAction] = []
        let actions = KeyboardActions(onDone: { $0.defaultKeyboardAction(.done) })
        KeyboardActionRunner.running({ asked.append($0) }) { actions.onDone?() }
        XCTAssertEqual(asked, [.done])
        XCTAssertNotNil(KeyboardActions(onAny: { _ in }).onSearch)
        XCTAssertEqual(KeyboardOptions.Default.copy(imeAction: .go).imeAction, .go)
    }

    // CodepointTransformation.kt: one dot for one code point, a new line in one line is a space.
    func testCodepointTransformations() {
        let (dots, map) = passwordCodepointTransformation("a\u{1F600}b", "*", reveal: -1)
        XCTAssertEqual(dots, "***")
        XCTAssertEqual(map?.toDisplay(3), 2); XCTAssertEqual(map?.toSource(2), 3); XCTAssertEqual(map?.toDisplay(4), 3)
        XCTAssertNil(passwordCodepointTransformation("abc", "*", reveal: 1).1)
        XCTAssertEqual(passwordCodepointTransformation("abc", "*", reveal: 1).0, "*b*")
        XCTAssertEqual(singleLineCodepointTransformation("a\nb"), "a b")
    }

    // UndoManager.kt and TextUndoManager.kt: a paste is a step of its own.
    func testAnEditThatNeverMerges() {
        let s = TextFieldState()
        type(s, "a")
        let b = TextFieldBuffer(text: s.text, selection: s.selection)
        b.replace(1, 1, "pasted")
        s.commit(b, undoable: true, transformation: nil, merge: false)
        type(s, "c")
        s.undoState.undo(); XCTAssertEqual(s.text, "apasted")
        s.undoState.undo(); XCTAssertEqual(s.text, "a")
    }

    // TextLinkScope.kt: a link takes the style of its state, over its own.
    func testLinkStateStyles() {
        let link = LinkAnnotation.Url("a", styles: TextLinkStyles(style: SpanStyle(fontWeight: .semiBold),
                                                                  pressedStyle: SpanStyle(fontStyle: .italic)))
        let text = AnnotatedString("go", linkAnnotations: [.init(link, start: 0, end: 2)])
        XCTAssertEqual(TextLinkScope.styled(text, [0: (false, false, false)]), text)
        let pressed = TextLinkScope.styled(text, [0: (false, false, true)]).linkAnnotations[0].item.styles?.style
        XCTAssertEqual(pressed, SpanStyle(fontWeight: .semiBold).merge(SpanStyle(fontStyle: .italic)))
    }

    // LinkStateInteractionSourceObserver.kt
    func testLinkStateObserver() {
        let o = LinkStateInteractionSourceObserver(MutableInteractionSource())
        let enter = HoverInteraction.Enter(), press = PressInteraction.Press(pressPosition: .zero)
        o.collect(enter); o.collect(press)
        XCTAssertTrue(o.isHovered && o.isPressed && !o.isFocused)
        o.collect(PressInteraction.Release(press: press))
        XCTAssertTrue(o.isHovered && !o.isPressed)
        o.collect(HoverInteraction.Exit(enter: enter))
        XCTAssertFalse(o.isHovered)
    }

    // TextAutoSize.kt: a minimum over the maximum is the maximum; an app's own search is asked.
    private struct Half: CustomTextAutoSize {
        func getFontSize(_ scope: any TextAutoSizeLayoutScope, constraints: Constraints, text: AnnotatedString) -> CGFloat {
            scope.performLayout(constraints, text, fontSize: 40).lineCount > 1 ? 20 : 40
        }
    }

    func testAutoSize() {
        XCTAssertEqual(TextAutoSize.StepBased(minFontSize: 30, maxFontSize: 20, stepSize: 1),
                       .stepBased(minFontSize: 20, maxFontSize: 20, stepSize: 1))
        let c = Constraints(minW: 0, maxW: 50, minH: 0, maxH: .infinity)
        let input = TextLayoutInput(text: AnnotatedString("wwwwwwww"), style: .Default, constraints: c)
        XCTAssertEqual(TextLayouter.shared.layout(input, autoSize: .Custom(Half())).layoutInput.style.size, 20)
        XCTAssertEqual(TextLayouter.shared.layout(input, autoSize: .StepBased(minFontSize: 30, maxFontSize: 20)).layoutInput.style.size, 20)
    }

    // SelectionState.kt: offsets are counted through the texts one after the other.
    func testSelectionStateOffsets() {
        XCTAssertEqual(SelectionState.anchor(forGlobalOffset: 7, lengths: [5, 4])?.index, 1)
        XCTAssertEqual(SelectionState.anchor(forGlobalOffset: 7, lengths: [5, 4])?.offset, 2)
        XCTAssertEqual(SelectionState.anchor(forGlobalOffset: 5, lengths: [5, 4])?.index, 0)
        XCTAssertNil(SelectionState.anchor(forGlobalOffset: 10, lengths: [5, 4]))
        XCTAssertEqual(SelectionState().selectedTexts, [])
    }

    // Paste and drop: a contentReceiver around a field gets the content first, the field the text of what is left.
    func testFieldContentGoesToContentReceiver() throws {
        var at: LayoutCoordinates?, got: [TransferableContent.Source] = [], takes = true
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                Box(Modifier.contentReceiver { got.append($0.source); return takes ? nil : $0 }) {
                    Box(Modifier.size(10, 10).onGloballyPositioned { at = $0 }) {}
                }
            }
            try t.waitForIdle()
            let configuration = try XCTUnwrap(at?.node?.receiveContentConfiguration())
            let entry = ClipEntry.withPlainText("a")
            var inserted: [String] = []
            let inserts = expectation(description: "the rest is inserted")
            receiveContent(configuration, TransferableContent(clipEntry: entry, clipMetadata: entry.clipMetadata, source: .clipboard)) { inserted.append($0) }
            XCTAssertEqual(got, [.clipboard])
            takes = false
            receiveContent(configuration, TransferableContent(clipEntry: entry, clipMetadata: entry.clipMetadata, source: .dragAndDrop)) { inserted.append($0); inserts.fulfill() }
            wait(for: [inserts], timeout: 5)
            XCTAssertEqual(inserted, ["a"])
        }
    }

    // TextStyleBuffer: styles move with edits as their ExpandPolicy says, and go with their text.
    func testTrackedStylesInTextFieldState() {
        let s = TextFieldState(initialText: "abcd"), bold = SpanStyle(fontWeight: .bold)
        s.edit { b in
            let r = b.addStyle(bold, range: TextRange(1, 3), expandPolicy: .InsideOnly)
            XCTAssertEqual(r.textRange, TextRange(1, 3))
            b.insert(3, "x"); XCTAssertEqual(r.textRange, TextRange(1, 3))
            b.insert(1, "y"); XCTAssertEqual(r.textRange, TextRange(2, 4))
            r.expandPolicy = .AtBoth
            b.insert(4, "z"); b.insert(2, "w"); XCTAssertEqual(r.textRange, TextRange(2, 6))
            XCTAssertEqual(b.getSpanStyles(TextRange(0, b.length)).count, 1)
        }
        func ranges() -> [[Int]] { s.textStyles.getSpanStyles(TextRange(0, s.text.utf16.count)).map { [$0.start, $0.end] } }
        XCTAssertEqual(ranges(), [[2, 6]])
        // A keyboard's buffer knows nothing of the styles; they move all the same. So does undo.
        let k = TextFieldBuffer(text: s.text, selection: TextRange(0))
        k.insert(0, "__")
        s.commit(k, undoable: true, transformation: nil)
        XCTAssertEqual(ranges(), [[4, 8]])
        s.undoState.undo()
        XCTAssertEqual(ranges(), [[2, 6]])
        s.edit { $0.delete(1, 7) }
        XCTAssertEqual(ranges(), [])
        s.edit { b in
            b.addStyle(bold, 0, 1)
            let r = b.addStyle(bold, range: TextRange(0, 1), expandPolicy: .AtEnd)
            XCTAssertTrue(b.removeStyle(r)); XCTAssertFalse(r.isValid)
            b.append("q"); b.replace(0, 1, "Z")
        }
        XCTAssertEqual(ranges(), [])
    }

    func testAnnotatedStringCaseKeepsRanges() {
        let us = Locale(identifier: "en_US")
        let s = AnnotatedString("straße ok", spanStyles: [.init(SpanStyle(fontWeight: .bold), start: 7, end: 9)])
        let up = s.toUpperCase(us)
        XCTAssertEqual(up.text, "STRASSE OK")
        XCTAssertEqual(up.spanStyles.map { [$0.start, $0.end] }, [[8, 10]])
        XCTAssertEqual(AnnotatedString("ab cd").capitalize(us).text, "Ab cd")
    }

    func testTextFieldValueAroundTheSelection() {
        let v = TextFieldValue(text: "hello", selection: TextRange(3, 1))
        XCTAssertEqual(v.getSelectedText().text, "el")
        XCTAssertEqual(v.getTextBeforeSelection(5).text, "h")
        XCTAssertEqual(v.getTextAfterSelection(.max).text, "lo")
        XCTAssertEqual(v.copy(text: "a").selection, TextRange(1, 1))
    }

    // TextContextMenuProvider / TextToolbar: a menu the app provides gets the system's items, with what they do.
    private final class AppMenu: TextContextMenuProvider, TextToolbar {
        var items: [TextContextMenuItem] = [], shown = 0, hidden = 0
        var copy: (() -> Void)?, cut: (() -> Void)?
        var status = TextToolbarStatus.Hidden
        func showTextContextMenu(_ dataProvider: TextContextMenuDataProvider) async {
            shown += 1
            items = dataProvider.data().components.compactMap { $0 as? TextContextMenuItem }
        }
        func showMenu(rect: CGRect, onCopyRequested: (() -> Void)?, onPasteRequested: (() -> Void)?, onCutRequested: (() -> Void)?,
                      onSelectAllRequested: (() -> Void)?) { shown += 1; copy = onCopyRequested; cut = onCutRequested; status = .Shown }
        func hide() { hidden += 1; status = .Hidden }
    }

    private func menuNode(_ value: ProvidedValue) throws -> LayoutNode {
        var at: LayoutCoordinates?, node: LayoutNode?
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                CompositionLocalProvider(value) {
                    Box(Modifier.size(10, 10).onGloballyPositioned { at = $0 }) {}
                }
            }
            try t.waitForIdle()
            node = at?.node              // coordinates know their node only while it is shown
        }
        return try XCTUnwrap(node)
    }

    func testAppTextContextMenu() async throws {
        let app = AppMenu()
        let node = try menuNode(LocalTextContextMenuToolbarProvider.provides(app))
        let requester = ToolbarRequester()
        var copied = 0, closed = 0
        requester.systemItems = { [textContextMenuSystemItem(.copy) { copied += 1 }] }
        requester.onClose = { closed += 1 }
        XCTAssertTrue(requester.show(node))
        for _ in 0..<20 where closed == 0 { await Task.yield() }
        XCTAssertEqual(app.shown, 1); XCTAssertEqual(closed, 1)
        XCTAssertEqual(app.items.map(\.label), ["Copy"])
        struct Session: TextContextMenuSession { func close() {} }
        app.items.first?.onClick(Session())
        XCTAssertEqual(copied, 1)
        XCTAssertFalse(node.showTextContextMenuOnSecondaryClick(.zero) { [] })
        XCTAssertFalse(ToolbarRequester().show(LayoutNode(kind: .box(.topStart, propagateMin: false))))
    }

    func testTextToolbar() throws {
        let app = AppMenu()
        let node = try menuNode(LocalTextToolbar.provides(app))
        let requester = ToolbarRequester()
        var copied = 0, closed = 0
        requester.systemItems = { [textContextMenuSystemItem(.copy) { copied += 1 }] }
        requester.onClose = { closed += 1 }
        XCTAssertTrue(requester.show(node))
        XCTAssertTrue(requester.show(node))
        XCTAssertEqual(app.shown, 1); XCTAssertNil(app.cut)
        app.copy?()
        XCTAssertEqual(copied, 1); XCTAssertEqual(closed, 1); XCTAssertEqual(app.hidden, 1)
    }

    // SpanStyle.kt and ParagraphStyle.kt: lerp.
    func testSpanAndParagraphStyleLerp() {
        let a = SpanStyle(fontSize: .sp(10), fontWeight: .W200), b = SpanStyle(fontSize: .sp(20), fontWeight: .W600, fontStyle: .italic)
        let m = lerp(a, b, 0.5)
        XCTAssertEqual(m.fontSize, .sp(15))
        XCTAssertEqual(m.fontWeight, .W400)
        XCTAssertEqual(m.fontStyle, .italic)
        XCTAssertNil(m.color)
        let p = lerp(ParagraphStyle(textAlign: .left, lineHeight: .sp(10)), ParagraphStyle(textAlign: .right, lineHeight: .sp(30)), 0.25)
        XCTAssertEqual(p.textAlign, .left)
        XCTAssertEqual(p.lineHeight, .sp(15))
    }

    // FontVariation.Settings.merge: the same axis is replaced in place.
    func testFontVariationMerge() {
        let s = FontVariation.Settings(FontVariation.weight(300), FontVariation.italic(0))
        let m = s.merge(FontVariation.weight(700), FontVariation.grade(10))
        XCTAssertEqual(m.settings.map(\.axisName), ["wght", "ital", "GRAD"])
        XCTAssertEqual(m.settings[0].value, 700)
    }

    // TextFieldState.commitEditAsUser: a move of the selection goes through the InputTransformation.
    func testTransformationSeesSelectionOnlyEdits() {
        final class Seen { var count = 0 }
        struct Count: InputTransformation {
            let seen: Seen
            func transformInput(original: TextFieldCharSequence, buffer: TextFieldBuffer) { seen.count += 1 }
        }
        let s = TextFieldState(initialText: "abc"), seen = Seen()
        s.commit(TextFieldBuffer(text: s.text, selection: TextRange(1)), undoable: false, transformation: Count(seen: seen))
        XCTAssertEqual(seen.count, 1)
        XCTAssertEqual(s.selection, TextRange(1))
    }

    // TextStyle.kt: lerp and the newer copy parameters; TextMeasurer.measure(placeholders:).
    func testTextStyleLerpAndCopy() {
        let a = TextStyle(fontSize: .sp(10), fontWeight: .W200), b = TextStyle(fontSize: .sp(20), fontWeight: .W600)
        let m = lerp(a, b, 0.5)
        XCTAssertEqual(m.size, 15)
        XCTAssertEqual(m.fontWeight, .W400)
        let c = a.copy(fontStyle: .italic, localeList: LocaleList("ja-JP"), lineBreak: .heading, hyphens: .auto)
        XCTAssertEqual(c.fontStyle, .italic)
        XCTAssertEqual(c.localeList, LocaleList("ja-JP"))
        XCTAssertEqual(c.paragraph.lineBreak, .heading)
        XCTAssertEqual(c.paragraph.hyphens, .auto)
    }

    func testMeasurePlaceholders() {
        let box = Placeholder(width: .sp(40), height: .sp(30), placeholderVerticalAlign: .center)
        let r = TextMeasurer().measure(AnnotatedString("a?b"), placeholders: [AnnotatedString.Range(box, start: 1, end: 2)])
        XCTAssertEqual(r.placeholderRects.count, 1)
        XCTAssertEqual(r.placeholderRects[0]?.width, 40)
    }

    // LineHeightStyle.Mode: minimum keeps the font's height where the line height is smaller.
    func testLineHeightMode() {
        func height(_ mode: LineHeightStyle.Mode) -> CGFloat {
            let style = TextStyle(fontSize: .sp(20), lineHeight: .sp(10),
                                  lineHeightStyle: LineHeightStyle(alignment: .center, trim: .none, mode: mode))
            return TextMeasurer().measure("a", style: style).size.height
        }
        // TextLayout.android.kt, getLineHeightPaddings: what a fixed line height cuts off the only line is padded back, the
        // bottom by the larger side (`lastDescentDiff = max(firstAscentDiff, abs(span.lastDescentDiff))`): up to a pixel more.
        XCTAssertEqual(height(.fixed), height(.minimum), accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(height(.fixed), height(.minimum))
    }

    // LineBreak: the three presets are Compose's combinations.
    func testLineBreakPresets() {
        XCTAssertEqual(LineBreak.Simple, LineBreak(strategy: .Simple, strictness: .Normal, wordBreak: .Default))
        XCTAssertEqual(LineBreak.Heading, LineBreak(strategy: .Balanced, strictness: .Loose, wordBreak: .Phrase))
        XCTAssertEqual(LineBreak.Paragraph.copy(strategy: .Simple).strictness, .Strict)
    }

    // TextForegroundStyle: a SolidColor is a colour, a gradient stays over a colour, a copied colour takes its place.
    func testBrushAndColorMerge() {
        let gradient = Brush.horizontalGradient([.red, .blue])
        #if os(Android) || os(Linux)
        // Color.kt: an sRGB colour keeps its alpha in eight bits, `(alpha * 255.0f + 0.5f).toInt()`.
        XCTAssertEqual(SpanStyle(brush: SolidColor(.red), alpha: 0.5).color?.a, 128 / 255)
        #else
        XCTAssertEqual(SpanStyle(brush: SolidColor(.red), alpha: 0.5).color?.a, 0.5)
        #endif
        XCTAssertNil(SpanStyle(brush: SolidColor(.red)).brush)
        let s = SpanStyle(brush: gradient, alpha: 0.5)
        XCTAssertNil(s.color)
        XCTAssertEqual(s.merge(SpanStyle(color: .green)).brush, gradient)
        XCTAssertNil(s.merge(SpanStyle(color: .green)).color)
        XCTAssertEqual(SpanStyle(color: .green).merge(s).brush, gradient)
        XCTAssertEqual(s.copy(color: .green).color, .green)
        XCTAssertNil(s.copy(color: .green).brush)
        XCTAssertEqual(s.copy(fontWeight: .bold).brush, gradient)
        let t = TextStyle(brush: gradient)
        XCTAssertEqual(t.merge(TextStyle(color: .green)).brush, gradient)
        XCTAssertNil(t.copy(color: .green).brush)
        XCTAssertEqual(TextStyle(color: .green).merge(t).brush, gradient)
        XCTAssertEqual(t.spanStyle.brush, gradient)
    }

    // TextGeometricTransform: scaleX widens what is measured, the caret offsets and the outlines a brush fills.
#if canImport(UIKit)
    func testScaleXAndSkewX() {
        func lay(_ transform: TextGeometricTransform?) -> TextLayoutResult {
            TextMeasurer().measure("HHHH", style: TextStyle(fontSize: .sp(20), textGeometricTransform: transform))
        }
        let plain = lay(nil), wide = lay(TextGeometricTransform(scaleX: 2)), slanted = lay(TextGeometricTransform(skewX: -0.5))
        XCTAssertEqual(wide.maxIntrinsicWidth, plain.maxIntrinsicWidth * 2, accuracy: 1)
        XCTAssertEqual(wide.getHorizontalPosition(2), plain.getHorizontalPosition(2) * 2, accuracy: 1)
        XCTAssertEqual(slanted.maxIntrinsicWidth, plain.maxIntrinsicWidth, accuracy: 0.5)
        let a = plain.glyphOutlines(line: 0, span: 0).boundingBoxOfPath, b = wide.glyphOutlines(line: 0, span: 0).boundingBoxOfPath
        XCTAssertEqual(b.width, a.width * 2, accuracy: 2)
        // A negative skew leans to the right, as Android's.
        XCTAssertGreaterThan(slanted.glyphOutlines(line: 0, span: 0).boundingBoxOfPath.maxX, a.maxX + 4)
        XCTAssertLessThan(a.maxY, plain.size.height + 0.5)
        XCTAssertGreaterThan(a.minY, -0.5)
    }
#endif

    // TextStringSimpleNode.draw: the brush wins, then the producer's colour, then the style's.
    func testColorProducerIsAskedWhileDrawing() {
        var color = Color.red, asked = 0
        var p = TextPayload(text: AnnotatedString("a"), style: TextStyle(color: .blue), color: .blue)
        XCTAssertEqual(p.drawColor(), .blue)
        p.colorProducer = { asked += 1; return color }
        XCTAssertEqual(p.drawColor(), .red)
        color = .green
        XCTAssertEqual(p.drawColor(), .green)
        XCTAssertEqual(asked, 2)
        color = .unspecified
        XCTAssertEqual(p.drawColor(), .blue)
    }

    func testBulletList() {
        let t = buildAnnotatedString { b in
            b.withBulletList { list in
                list.withBulletListItem { $0.append("one") }
                list.withBulletListItem { $0.append("two") }
            }
        }
        XCTAssertEqual(t.bulletAnnotations.map(\.start), [0, 3])
        XCTAssertEqual(t.paragraphStyles.first?.item.textIndent?.firstLine, .em(1))
        // A part keeps its bullet.
        XCTAssertEqual(t.subSequence(3, 6).bulletAnnotations.count, 1)
        // The mark and its padding take half of this indent: the text does not move further.
        XCTAssertEqual(bulletExtraIndent(t, 0, 3, indent: 20, fontSize: 20), 0)
        XCTAssertEqual(bulletExtraIndent(t, 0, 3, indent: 0, fontSize: 20), 10)
    }

    func testLineHeightAlignmentRatioAndUnspecifiedLineBreak() {
        XCTAssertEqual(LineHeightStyle.Alignment.Center, LineHeightStyle.Alignment(topRatio: 0.5))
        XCTAssertNil(ParagraphStyle(lineBreak: .Unspecified).lineBreak)
        XCTAssertEqual(ParagraphStyle(lineBreak: .Heading).merge(ParagraphStyle(lineBreak: .Unspecified)).lineBreak, .Heading)
    }

    func testParagraphQueries() {
        let p = Paragraph(text: "hello world", style: TextStyle(fontSize: .sp(16)), constraints: Constraints(maxW: 1000))
        XCTAssertEqual(p.lineCount, 1)
        XCTAssertEqual(p.width, 1000)
        XCTAssertEqual(p.getWordBoundary(7).start, 6)
        var boxes = [Float](repeating: 0, count: 20)
        p.fillBoundingBoxes(TextRange(0, 5), &boxes, 0)
        XCTAssertGreaterThan(boxes[16], boxes[0])
    }

    // FontSynthesis: a family with only a regular face gets widened letters for bold, unless that is turned off.
#if canImport(UIKit)
    func testBoldIsMadeUpForAFamilyWithoutABoldFace() {
        let regular = Font("Courier"), family = FontFamily(regular)
        XCTAssertTrue(FontSynthesis.All.synthesizesWeight(regular, .bold))
        XCTAssertFalse(FontSynthesis.All.synthesizesWeight(regular, .W500))
        XCTAssertFalse(FontSynthesis.Style.synthesizesWeight(regular, .bold))
        let drawn = FontSynthesis.None.synthesizeTypeface(regular, .bold, .italic)
        XCTAssertEqual(drawn.weight, .normal)
        XCTAssertFalse(drawn.italic)
        XCTAssertTrue(FontResolver.shared.fakesBold(family, .bold, italic: false, synthesis: nil))
        XCTAssertFalse(FontResolver.shared.fakesBold(family, .bold, italic: false, synthesis: FontSynthesis.None))
        XCTAssertFalse(FontResolver.shared.fakesBold(family, .normal, italic: false, synthesis: nil))
        XCTAssertEqual(SpanStyle(fontSynthesis: FontSynthesis.None).merge(SpanStyle()).fontSynthesis, FontSynthesis.None)
        XCTAssertEqual(TextStyle(fontSynthesis: FontSynthesis.Weight).spanStyle.fontSynthesis, FontSynthesis.Weight)
    }
#endif
}

extension CompareTextTests {
    // ClipboardUtils: the styles of a copied text come back, in the words of android.os.Parcel.
#if canImport(UIKit)
    /// Skia's blur: one soft shape with as much ink as the letters have, not several copies of them.
    func testATextShadowIsBlurred() throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            let blur = mutableStateOf(CGFloat(0))
            try t.setContent {
                Box(Modifier.fillMaxSize().background(.white), contentAlignment: .center) {
                    Text("I", style: TextStyle(color: .transparent, fontSize: .sp(80), shadow: Shadow(color: .black, offset: CGPoint(x: 0, y: 1), blurRadius: blur.value)))
                }
            }
            func ink() throws -> (all: Double, row: [Double]) {
                try t.waitForIdle()
                let image = try XCTUnwrap(try t.onRoot().captureToImage().cgImage), w = image.width, h = image.height
                var p = [UInt8](repeating: 0, count: w * h * 4)
                let c = try XCTUnwrap(CGContext(data: &p, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
                func dark(_ x: Int, _ y: Int) -> Double { Double(255 - Int(p[(y * w + x) * 4])) / 255 }
                var all = 0.0
                for y in 0..<h { for x in 0..<w { all += dark(x, y) } }
                return (all, (0..<w).map { dark($0, h / 2) })
            }
            let sharp = try ink()
            XCTAssertGreaterThan(sharp.row.max() ?? 0, 0.95)
            for radius: CGFloat in [2, 24] {
                blur.value = radius
                let soft = try ink()
                XCTAssertEqual(soft.all / sharp.all, 1, accuracy: 0.05, "ink at \(radius)")
                // Up to its middle the row only gets darker, then only lighter: no second letter.
                let top = try XCTUnwrap(soft.row.indices.max { soft.row[$0] < soft.row[$1] }), step = 1.5 / 255
                XCTAssertTrue((1...top).allSatisfy { soft.row[$0] >= soft.row[$0 - 1] - step }, "left at \(radius)")
                XCTAssertTrue((top + 1..<soft.row.count).allSatisfy { soft.row[$0] <= soft.row[$0 - 1] + step }, "right at \(radius)")
            }
            XCTAssertLessThan(try ink().row.max() ?? 1, 0.5, "a wide blur is faint")
        }
    }

    func testACopiedTextKeepsItsStyles() {
        XCTAssertEqual(AnnotatedString("a", spanStyles: [.init(SpanStyle(color: Color(1, 0, 0)), start: 0, end: 1)]).clipSpans,
                       [ClipSpan(start: 0, end: 1, value: "AQAAAAAAAAAAAP//")])
        let style = SpanStyle(color: Color(0xFF336699), fontSize: .sp(18), fontWeight: .bold, fontStyle: .italic, fontFeatureSettings: "smcp", letterSpacing: .em(0.5),
                              baselineShift: .superscript, background: Color(0x80FF0000), textDecoration: [.underline, .lineThrough],
                              shadow: Shadow(color: Color(0xFF000000), offset: CGPoint(x: 1, y: 2), blurRadius: 3))
        let text = AnnotatedString("Hello world", spanStyles: [.init(style, start: 0, end: 5), .init(SpanStyle(fontWeight: .light), start: 6, end: 11)])
        XCTAssertEqual(AnnotatedString(text.text, clipSpans: text.clipSpans), text)
        // Cut short, unknown or out of the text: what can be read is kept.
        XCTAssertEqual(AnnotatedString("ab", clipSpans: [ClipSpan(start: 0, end: 1, value: "AQAAAA=="), ClipSpan(start: 1, end: 9, value: "")]).spanStyles,
                       [.init(SpanStyle(), start: 0, end: 1)])
        let clipboard = PlatformClipboard(), before = clipboard.getClip()
        clipboard.setText(text)
        XCTAssertEqual(clipboard.getText(), "Hello world"); XCTAssertEqual(clipboard.getAnnotatedText(), text)
        clipboard.setText("plain")
        XCTAssertEqual(clipboard.getAnnotatedText(), AnnotatedString("plain"))
        clipboard.setClip(before)
    }
#endif
}

/// Pass 8.
@MainActor
final class CompareTextLinkTests: XCTestCase {
    // TextLinkScope.kt LinksComposables: a box for each link over its range, clickable, marked so that
    // accessibility services pass it by.
    func testEachLinkHasItsOwnNode() throws {
        var opened: [String] = []
        let text = AnnotatedString("go here or there", linkAnnotations: [
            .init(LinkAnnotation.Url("a", linkInteractionListener: { _ in opened.append("a") }), start: 3, end: 7),
            .init(LinkAnnotation.Url("b", linkInteractionListener: { _ in opened.append("b") }), start: 11, end: 16),
        ])
        try runComposeUiTest(size: CGSize(width: 300, height: 100)) { t in
            try t.setContent { BasicText(text) }
            try t.waitForIdle()
            let links = t.onAllNodes(.keyIsDefined(SemanticsProperties.LinkTestMarker), useUnmergedTree: true)
            try links.assertCountEquals(2)
            let first = try links[0].fetchSemanticsNode(), second = try links[1].fetchSemanticsNode()
            XCTAssertLessThan(first.boundsInRoot.maxX, second.boundsInRoot.minX)
            XCTAssertGreaterThan(first.boundsInRoot.width, 10)
            try links[1].performSemanticsAction()
            XCTAssertEqual(opened, ["b"])
        }
    }

    // LinkAnnotation.kt: a URL link with a listener is still a URL link, with and without styles of its own.
    func testUrlLinkListener() {
        let link = LinkAnnotation.Url("a", linkInteractionListener: { _ in })
        guard case .url(let url, _) = link else { return XCTFail() }
        XCTAssertEqual(url, "a")
        XCTAssertNotNil(link.linkInteractionListener)
        XCTAssertNil(LinkAnnotation.Url("a").linkInteractionListener)
        XCTAssertNotEqual(link, LinkAnnotation.Url("a"))
    }
}

extension CompareTextLinkTests {
    // TextFieldValue.kt: it holds the AnnotatedString, so the styles stay while the text does.
    func testTextFieldValueKeepsStyles() {
        let styled = AnnotatedString("hello", spanStyles: [.init(SpanStyle(fontWeight: .bold), start: 1, end: 4)])
        var v = TextFieldValue(annotatedString: styled, selection: TextRange(1, 3))
        XCTAssertEqual(v.text, "hello")
        XCTAssertEqual(v.getSelectedText().spanStyles.map { [$0.start, $0.end] }, [[0, 2]])
        XCTAssertEqual(v.copy(selection: TextRange(0)).annotatedString, styled)
        v.text = "hello"
        XCTAssertEqual(v.annotatedString, styled)
        v.text = "help"
        XCTAssertEqual(v.annotatedString, AnnotatedString("help"))
        XCTAssertEqual(VisualOutput(nil, styled: styled)?.shown("hello").0, styled)
        XCTAssertNil(VisualOutput(nil, styled: AnnotatedString("a")))
    }

    // VerbatimTtsSpan: the part is said sign by sign.
#if canImport(UIKit)
    func testSpokenLabel() {
        let text = AnnotatedString("code here", ttsAnnotations: [.init(VerbatimTtsAnnotation("AB"), start: 0, end: 4)])
        let spoken = text.spokenLabel()
        XCTAssertEqual(spoken.string, "AB here")
        XCTAssertEqual(spoken.attribute(.accessibilitySpeechSpellOut, at: 0, effectiveRange: nil) as? Bool, true)
    }
#endif

    func testMeasurerTakesDensityAndLocale() {
        let m = TextMeasurer()
        let style = TextStyle(fontSize: .sp(20))
        let one = m.measure("abc", style: style, density: Density(density: 1, fontScale: 1)).size
        let two = m.measure("abc", style: style, density: Density(density: 1, fontScale: 2)).size
        XCTAssertGreaterThan(two.width, one.width * 1.5, "sp text grows with the font scale, large sizes less (FontScaleConverterFactory)")
        XCTAssertEqual(m.measure("a", defaultLocaleList: LocaleList("ja")).layoutInput.style.localeList, LocaleList("ja"))
    }
}

extension CompareTextLinkTests {
    // LinkAnnotation.kt copy, and Html.android.kt's linkInteractionListener.
    func testLinkCopyAndHtmlListener() {
        let listened = LinkAnnotation.Url("a", linkInteractionListener: { _ in })
        XCTAssertEqual(listened.copy(), listened)
        XCTAssertNil(listened.copy(linkInteractionListener: .some(nil)).linkInteractionListener)
        XCTAssertEqual(listened.copy(url: "b").linkInteractionListener, listened.linkInteractionListener)
        XCTAssertNotNil(AnnotatedString.fromHtml("<a href=\"x\">y</a>", linkInteractionListener: { _ in }).linkAnnotations.first?.item.linkInteractionListener)
    }

    // OffsetMappingCalculator and calculateNextCursorPositionAndWedgeAffinity: added text has two sides.
    func testWedges() {
        // "123" shown as "(123) -".
        let b = TextFieldBuffer(text: "123", selection: TextRange(0))
        b.insert(0, "("); b.append(") -")
        let m = OffsetMap(edits: b.edits)
        XCTAssertEqual(m.toDisplayRange(0), TextRange(0, 1))
        XCTAssertEqual(m.toDisplayRange(3), TextRange(4, 7))
        XCTAssertEqual(m.toDisplayRange(1), TextRange(2))
        XCTAssertEqual(m.toSourceRange(6), TextRange(3))
        // Right from before ") -": over it, and after it.
        var next = m.nextCursor(5, from: 4)
        XCTAssertEqual(next.cursor, 7); XCTAssertEqual(next.end, true)
        next = m.nextCursor(6, from: 7)
        XCTAssertEqual(next.cursor, 4); XCTAssertEqual(next.end, false)
        // All of "ab" replaced by one letter: its inside is the whole of it.
        let r = TextFieldBuffer(text: "ab", selection: TextRange(0))
        r.replace(0, 2, "XYZ")
        let replaced = OffsetMap(edits: r.edits)
        XCTAssertEqual(replaced.toSourceRange(1), TextRange(0, 2))
        XCTAssertEqual(replaced.toDisplayRange(1), TextRange(0, 3))
    }

    // UndoManager of the value-based field: a snapshot every five seconds, or one forced.
    func testLegacyUndoHistory() {
        let h = LegacyUndoManager(maxStoredCharacters: 6)
        h.snapshotIfNeeded(TextFieldValue(text: "a"), now: 10_000)
        h.snapshotIfNeeded(TextFieldValue(text: "ab"), now: 11_000)
        XCTAssertFalse(h.canUndo, "within five seconds")
        h.snapshotIfNeeded(TextFieldValue(text: "abc"), now: 15_001)
        XCTAssertEqual(h.undo()?.text, "a")
        XCTAssertEqual(h.redo()?.text, "abc")
        h.forceNextSnapshot()
        h.snapshotIfNeeded(TextFieldValue(text: "abcd"), now: 15_002)
        // 1 + 3 + 4 characters are more than six: the oldest goes.
        XCTAssertEqual(h.undo()?.text, "abc")
        XCTAssertNil(h.undo())
    }

    // TextFieldState.Saver keeps the styles added to the text.
    func testSavedStyles() {
        let state = TextFieldState(initialText: "hello")
        state.edit { $0.addStyle(SpanStyle(fontWeight: .bold), 1, 3) }
        let restored = TextFieldState()
        restored.restore(from: state.savedValue)
        XCTAssertEqual(restored.text, "hello")
        XCTAssertEqual(restored.textStyles.getSpanStyles(TextRange(0, 5)), state.textStyles.getSpanStyles(TextRange(0, 5)))
        XCTAssertEqual(restored.textStyles.getSpanStyles(TextRange(0, 5)).count, 1)
    }
}

extension CompareTextTests {
    // SelectionContainer: the selection comes back with the page it is on (selectable ids and SelectionState.Saver).
    func testSelectionIsSavedWithItsPage() throws {
        let page = mutableStateOf("a")
        var state: SelectionState?
        try runComposeUiTest(size: CGSize(width: 200, height: 100)) { t in
            try t.setContent {
                let holder = rememberSaveableStateHolder()
                let shown = page.value
                holder.SaveableStateProvider(shown) {
                    if shown == "a" {
                        let s = rememberSelectionState()
                        state = s
                        SelectionContainer(state: s) { Column { Text("Alpha beta"); Text("gamma delta") } }
                    }
                }
            }
            try t.waitForIdle()
            state?.select(TextRange(6, 15))
            try t.waitForIdle()
            let selected = state?.selectedTexts.map(\.text)
            XCTAssertEqual(selected, ["beta", "gamma"])
            let first = state
            page.value = "b"
            try t.waitForIdle()
            page.value = "a"
            try t.waitForIdle()
            XCTAssertFalse(state === first)
            XCTAssertEqual(state?.selectedTexts.map(\.text), selected)
        }
    }
}

extension CompareTextTests {
    // HeightInLinesModifier: the first line, the middle ones as the second, the last one.
    func testHeightFromThreeLines() {
        XCTAssertEqual(heightFromThreeLines(21, 20, 22, 1), 21)
        XCTAssertEqual(heightFromThreeLines(21, 20, 22, 2), 43)
        XCTAssertEqual(heightFromThreeLines(21, 20, 22, 4), 83)
    }
}

extension CompareTextTests {
    // Html.android.kt reads with TagSoup: every named entity of HTML 4.
    func testHtmlEntities() {
        XCTAssertEqual(AnnotatedString.fromHtml("&alpha;&Omega;&hearts;&thetasym;&frasl;&nbsp;&apos;&yuml;&nosuch;").text,
                       "\u{3B1}\u{3A9}\u{2665}\u{3D1}\u{2044}\u{A0}'\u{FF}&nosuch;")
    }
}

extension CompareTextTests {
    // (Foundation itself shortens zh-Hant-TW to zh-TW, its likely script; one that is not the likely one stays.)
    // Locale.kt and LocaleList.kt: Locale objects out of the list, and Compose's language tag.
    func testLocaleListGivesLocales() {
        let list = LocaleList(Locale(identifier: "sr_Latn_RS"), Locale(identifier: "de-AT"))
        XCTAssertEqual(list.tags, ["sr-Latn-RS", "de-AT"])
        XCTAssertEqual(list.size, 2)
        XCTAssertEqual(list[1].toLanguageTag(), "de-AT")
        XCTAssertEqual(list[0].language.script?.identifier, "Latn")
        XCTAssertTrue(list.contains(Locale(identifier: "de_AT")))
        XCTAssertEqual(list, LocaleList("sr-Latn-RS,de-AT"))
    }
}

extension CompareTextTests {
    // AnnotatedString.annotations, mapAnnotations and StringAnnotation.
    func testMixedAnnotationsList() {
        let text = buildAnnotatedString {
            $0.append("abc")
            $0.addStyle(SpanStyle(fontWeight: .bold), start: 0, end: 1)
            $0.addStringAnnotation(tag: "t", annotation: "v", start: 1, end: 2)
        }
        XCTAssertEqual(text.annotations.count, 2)
        XCTAssertEqual(text.annotations[1].item.base as? StringAnnotation, StringAnnotation("v"))
        let moved = text.mapAnnotations { AnnotatedString.Range($0.item, start: $0.start, end: 3, tag: $0.tag) }
        XCTAssertEqual(moved.spanStyles.first?.end, 3)
        XCTAssertEqual(moved.getStringAnnotations(tag: "t", start: 2, end: 3).first?.item, "v")
        XCTAssertEqual(text.flatMapAnnotations { _ in [] }.annotations.count, 0)
    }
}

extension CompareTextTests {
    // TextAutoSize.StepBased with TextUnits: an em counts in the style's font size.
    func testAutoSizeInEm() {
        let input = TextLayoutInput(text: AnnotatedString("a"), style: TextStyle(size: 10),
                                    constraints: Constraints(minW: 0, maxW: 1000, minH: 0, maxH: 1000))
        let size = TextLayouter.shared.layout(input, autoSize: .StepBased(minFontSize: .em(1), maxFontSize: .em(3), stepSize: .sp(1))).layoutInput.style.size
        XCTAssertEqual(size, 30)
    }
}
