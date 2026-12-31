#if canImport(UIKit)
import UIKit
#endif
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

private let lorem = "The quick brown fox jumps over the lazy dog. Pack my box with five dozen liquor jugs, then sphinx of black quartz, judge my vow."

@Composable
func TextScreen() {
    let scroll = rememberScrollState()
    let clicks = remember { mutableStateOf(0) }
    let layoutInfo = remember { mutableStateOf("") }
    let measurer = rememberTextMeasurer()
    LaunchedEffect("scrollY") { _ in
        guard let y = ProcessInfo.processInfo.environment["MC_SCROLL_Y"].flatMap(Double.init) else { return }
        try? await Task.sleep(nanoseconds: 300_000_000)
        scroll.scrollTo(CGFloat(y))
    }
    Column(Modifier.fillMaxSize().padding(24).verticalScroll(scroll), spacing: 14) {
        ScreenHeader(title: "Text", subtitle: "AnnotatedString, TextAlign, overflow, lineHeight, links, emoji, TextMeasurer.")

        TextFieldsSection()

        Text("SelectionContainer (long-press, drag handles, Copy) and inline content", size: 13, fontWeight: .semiBold)
        SelectionContainer {
            Column(spacing: 4) {
                Text(buildAnnotatedString { b in
                    b.append("Long-press any word ")
                    b.appendInlineContent("star", alternateText: "[star]")
                    b.append(" then drag the handles across both paragraphs.")
                }, inlineContent: ["star": InlineTextContent(Placeholder(width: 1.2.em, height: 1.2.em, placeholderVerticalAlign: .textCenter)) { _ in
                    Icon(systemName: "star.fill", contentDescription: "star", pointSize: 16, tint: Color(1, 0.8, 0.2))
                }])
                Text("Second paragraph: selection continues here and Copy joins them with a newline.")
                DisableSelection { Text("DisableSelection: this line can't be selected.", color: .gray) }
            }
        }
        Text("basicMarquee (200 pt, starts immediately)", size: 13, fontWeight: .semiBold)
        Text("Breaking: this headline is far too long to fit, so it scrolls like a ticker ✦",
             modifier: Modifier.width(200).background(Color(0.15, 0.2, 0.3)).basicMarquee(repeatDelayMillis: 600, initialDelayMillis: 0), size: 16)

        Text("TextAlign (fillMaxWidth)", size: 13, fontWeight: .semiBold)
        for (name, a) in [("Start", TextAlign.start), ("Center", .center), ("End", .end)] {
            Text("Align \(name)", modifier: Modifier.fillMaxWidth().background(.both(Color(0.9, 0.9, 0.92), Color(0.2, 0.2, 0.25))), textAlign: a)
        }
        Text(lorem, modifier: Modifier.fillMaxWidth().background(.both(Color(0.9, 0.9, 0.92), Color(0.2, 0.2, 0.25))), textAlign: .justify)

        Text("Overflow", size: 13, fontWeight: .semiBold)
        Text(lorem, overflow: .ellipsis, maxLines: 2, onTextLayout: { r in
            let s = "lines \(r.lineCount), overflow \(r.hasVisualOverflow), ellipsized \(r.isLineEllipsized(r.lineCount - 1))"
            if layoutInfo.value != s { layoutInfo.value = s }
        })
        Text(layoutInfo.value, size: 12, color: Color(0.6, 0.6, 0.65))
        Text(lorem, overflow: .middleEllipsis, maxLines: 1)
        Text(lorem, overflow: .startEllipsis, maxLines: 1)
        Text("Short\nSecond paragraph cut", overflow: .ellipsis, maxLines: 1)
        Text(lorem, modifier: Modifier.width(200).background(.both(Color(0.9, 0.9, 0.92), Color(0.25, 0.15, 0.15))), softWrap: false)
        Text("minLines = 3", modifier: Modifier.background(.both(Color(0.9, 0.9, 0.92), Color(0.15, 0.2, 0.15))), minLines: 3)

        Text("Line height & letter spacing", size: 13, fontWeight: .semiBold)
        Text(lorem, modifier: Modifier.background(.both(Color(0.9, 0.9, 0.92), Color(0.2, 0.2, 0.25))), lineHeight: 30.sp)
        Text("Tracking +0.2em", letterSpacing: 0.2.em)
        Text("Tracking −1sp tight", letterSpacing: (-1).sp)

        Text("AnnotatedString", size: 13, fontWeight: .semiBold)
        Text(buildAnnotatedString { b in
            b.append("Plain, ")
            b.withStyle(SpanStyle(color: Color(1, 0.4, 0.4), fontWeight: .bold)) { $0.append("bold red, ") }
            b.withStyle(SpanStyle(fontStyle: .italic)) { $0.append("italic, ") }
            b.withStyle(SpanStyle(fontSize: 24.sp)) { $0.append("big, ") }
            b.withStyle(SpanStyle(textDecoration: .underline)) { $0.append("underline") }
            b.append(", ")
            b.withStyle(SpanStyle(textDecoration: .lineThrough)) { $0.append("strike") }
            b.append(", ")
            b.withStyle(SpanStyle(color: .black, background: Color(0.9, 0.8, 0.1))) { $0.append("highlight") }
            b.append(", E=mc")
            b.withStyle(SpanStyle(fontSize: 0.6.em, baselineShift: .superscript)) { $0.append("2") }
            b.append(", H")
            b.withStyle(SpanStyle(fontSize: 0.6.em, baselineShift: .subscript)) { $0.append("2") }
            b.append("O, ")
            b.withStyle(SpanStyle(fontFamily: .Monospace)) { $0.append("mono 0123") }
            b.append(", ")
            b.withStyle(SpanStyle(fontFeatureSettings: "smcp")) { $0.append("Small Caps") }
            b.append(", ")
            b.withStyle(SpanStyle(shadow: Shadow(color: Color(0.2, 0.6, 1), offset: CGPoint(x: 2, y: 2), blurRadius: 3))) { $0.append("shadow") }
        })
        Text(buildAnnotatedString { b in
            b.withStyle(ParagraphStyle(textAlign: .center)) { $0.append("Centered paragraph via ParagraphStyle") }
            b.withStyle(ParagraphStyle(textIndent: TextIndent(firstLine: 24.sp))) { $0.append("Indented paragraph: " + lorem) }
        }, modifier: Modifier.fillMaxWidth())

        ClickCountLabel(clicks)
        Text(buildAnnotatedString { b in
            b.append("Read the ")
            b.withLink(.Url("https://developer.android.com/jetpack/compose")) { $0.append("Compose docs") }
            b.append(" or ")
            b.withLink(.Clickable("count", styles: TextLinkStyles(style: SpanStyle(color: Color(0.4, 0.9, 0.5), fontWeight: .semiBold)),
                                  linkInteractionListener: { _ in clicks.value += 1 })) { $0.append("tap to count") }
            b.append(".")
        })

        Text("TextAutoSize, data detectors, LocaleList", size: 13, fontWeight: .semiBold)
        Row(spacing: 10) {
            Text("Auto-sized to fit this box", modifier: Modifier.size(150, 60).background(.both(Color(0.9, 0.9, 0.92), Color(0.2, 0.2, 0.25))),
                 autoSize: .StepBased(minFontSize: 8, maxFontSize: 40))
            Text("Short", modifier: Modifier.size(150, 60).background(.both(Color(0.9, 0.9, 0.92), Color(0.2, 0.2, 0.25))),
                 autoSize: .StepBased(minFontSize: 8, maxFontSize: 40))
        }
        Text(AnnotatedString("Call +1 (555) 010-9999 or visit apple.com/swift today.").withDetectedLinks())
        Row(spacing: 16) {
            Text(AnnotatedString("直 骨 誤 (ja)", spanStyles: [.init(SpanStyle(localeList: LocaleList("ja-JP")), start: 0, end: 5)]), size: 24)
            Text(AnnotatedString("直 骨 誤 (zh)", spanStyles: [.init(SpanStyle(localeList: LocaleList("zh-Hans")), start: 0, end: 5)]), size: 24)
        }

        Text("Emoji, fallback, RTL", size: 13, fontWeight: .semiBold)
        Text("Emoji 😀🎉👍🏽🇯🇵 inline with text ❤️")
        Text("日本語のテキストは折り返されます。中文字符也可以。한국어도 됩니다.")
        Text("שלום עולם — RTL paragraph aligns to the right by content", modifier: Modifier.fillMaxWidth())
        Text("مرحبا بالعالم", modifier: Modifier.fillMaxWidth(), textAlign: .start)

        Text("FlowRow weight + fillMaxRowHeight; ContextualFlowRow", size: 13, fontWeight: .semiBold)
        FlowRow(Modifier.fillMaxWidth(), horizontalArrangement: .spacedBy(6), verticalArrangement: .spacedBy(6)) {
            Text("fixed", modifier: Modifier.background(Color(0.3, 0.3, 0.6)).padding(6))
            Text("weight 1", modifier: Modifier.weight(1).background(Color(0.2, 0.5, 0.3)).padding(6))
            Text("weight 2", modifier: Modifier.weight(2).background(Color(0.5, 0.4, 0.2)).padding(6))
            Text("tall\nitem\nhere", modifier: Modifier.background(Color(0.4, 0.2, 0.4)).padding(6))
            Text("fill", modifier: Modifier.fillMaxRowHeight().background(Color(0.6, 0.2, 0.2)).padding(6))
        }
        ContextualFlowRow(itemCount: 14, Modifier.fillMaxWidth(), horizontalArrangement: .spacedBy(6),
                          verticalArrangement: .spacedBy(6), maxLines: 2) { scope, i in
            Text(scope.indexInLine == 0 ? "L\(scope.lineIndex) first #\(i)" : "#\(i)",
                 modifier: Modifier.background(scope.lineIndex == 0 ? Color(0.2, 0.4, 0.6) : Color(0.5, 0.3, 0.2)).padding(6))
        }

        Text("WindowInsets consumption (outer 20, inner asks 30 → pads 10)", size: 13, fontWeight: .semiBold)
        Box(Modifier.background(Color(0.5, 0.2, 0.2)).windowInsetsPadding(WindowInsets(left: 20, top: 20))) {
            Box(Modifier.background(Color(0.2, 0.5, 0.2)).windowInsetsPadding(WindowInsets(left: 30, top: 30))) {
                Text("inner", modifier: Modifier.background(Color(0.2, 0.2, 0.5)))
            }
        }

        Text("TextMeasurer + DrawScope.drawText", size: 13, fontWeight: .semiBold)
        Canvas(Modifier.fillMaxWidth().height(60).background(.both(Color(0.9, 0.9, 0.92), Color(0.15, 0.15, 0.2)))) { s in
            let r = measurer.measure("Measured & drawn on a Canvas",
                                     style: TextStyle(color: Color(1, 0.8, 0.3), fontSize: 20.sp, fontWeight: .bold))
            s.drawText(r, topLeft: CGPoint(x: (s.size.width - r.size.width) / 2, y: (s.size.height - r.size.height) / 2))
        }
    }
}

@Composable
func TextFieldsSection() {
    let name = rememberTextFieldState("")
    let notes = rememberTextFieldState("Multi-line field.\nReturn inserts a newline.")
    let password = rememberTextFieldState("")
    let code = rememberTextFieldState("")
    let legacy = remember { mutableStateOf("legacy value") }
    let firstFocus = remember { FocusRequester() }
    let codeFocus = remember { FocusRequester() }
    let tint = Theme.colors.tint
    LaunchedEffect("type") { _ in
        guard let text = ProcessInfo.processInfo.environment["MC_TYPE"] else { return }
        try? await Task.sleep(nanoseconds: 600_000_000)
        firstFocus.requestFocus()
        try? await Task.sleep(nanoseconds: 600_000_000)
        @MainActor func responder(_ v: UIView) -> UIView? {
            if v.isFirstResponder { return v }
            for s in v.subviews { if let r = responder(s) { return r } }
            return nil
        }
        guard let window = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first,
              let input = responder(window) as? UIKeyInput else { print("MC_TYPE: no responder"); return }
        for ch in text { input.insertText(String(ch)); try? await Task.sleep(nanoseconds: 30_000_000) }
        input.deleteBackward()
        print("MC_TYPE typed into \(type(of: input)): \(name.text)")
        input.insertText("\n")      // ImeAction.Next -> focus moves to the notes field
        try? await Task.sleep(nanoseconds: 300_000_000)
        guard let next = responder(window) as? UIKeyInput else { print("MC_TYPE: no responder after Next"); return }
        next.insertText("!")
        print("MC_TYPE after Next notes=\(notes.text.debugDescription)")
        password.edit { $0.append("hunter2") }
        // Through the input path, where the transformation applies: lowercase -> caps, max 6. `edit` goes past it.
        codeFocus.requestFocus()
        try? await Task.sleep(nanoseconds: 300_000_000)
        if let field = responder(window) as? UIKeyInput { for ch in "abcdefgh" { field.insertText(String(ch)) } }
        try? await Task.sleep(nanoseconds: 100_000_000)
        print("MC_TYPE password=\(password.text) code=\(code.text)")
    }
    let field: (TextFieldState, String, Modifier) -> Void = { _, _, _ in }
    _ = field
    Text("Text fields (\(name.text.count) chars)", size: 13, fontWeight: .semiBold)
    BasicTextField(state: name, modifier: Modifier.fillMaxWidth().focusRequester(firstFocus),
                   textStyle: TextStyle(color: LocalColorScheme.current.label, fontSize: 17.sp),
                   keyboardOptions: KeyboardOptions(capitalization: .words, imeAction: .next, textContentType: .name),
                   lineLimits: .singleLine,
                   decorator: { inner in
                       Box(Modifier.fillMaxWidth().background(.cardHigh, shape: Shape.rounded(10)).padding(12)) {
                           if name.text.isEmpty { Text("Name (single line, Next)", color: Color(0.5, 0.5, 0.55)) }
                           inner()
                       }
                   })
    BasicTextField(state: notes, modifier: Modifier.fillMaxWidth(), textStyle: TextStyle(color: LocalColorScheme.current.label, fontSize: 17.sp),
                   lineLimits: .MultiLine(minHeightInLines: 3, maxHeightInLines: 6),
                   decorator: { inner in
                       Box(Modifier.fillMaxWidth().background(.cardHigh, shape: Shape.rounded(10)).padding(12)) { inner() }
                   })
    BasicSecureTextField(state: password, modifier: Modifier.fillMaxWidth(), textStyle: TextStyle(color: LocalColorScheme.current.label, fontSize: 17.sp),
                         keyboardOptions: KeyboardOptions(imeAction: .done),
                         decorator: { inner in
                             Box(Modifier.fillMaxWidth().background(.cardHigh, shape: Shape.rounded(10)).padding(12)) {
                                 if password.text.isEmpty { Text("Password (secure, autofill)", color: Color(0.5, 0.5, 0.55)) }
                                 inner()
                             }
                         })
    BasicTextField(state: code, modifier: Modifier.fillMaxWidth().focusRequester(codeFocus),
                   inputTransformation: InputTransformations.maxLength(6).allCaps(),
                   textStyle: TextStyle(color: tint, fontSize: 22.sp, fontFamily: .Monospace, letterSpacing: 0.3.em),
                   keyboardOptions: KeyboardOptions(keyboardType: .ascii, imeAction: .done, textContentType: .oneTimeCode),
                   lineLimits: .singleLine,
                   decorator: { inner in
                       Box(Modifier.fillMaxWidth().background(.cardHigh, shape: Shape.rounded(10)).padding(12)) {
                           if code.text.isEmpty { Text("CODE (max 6, all caps)", color: Color(0.5, 0.5, 0.55)) }
                           inner()
                       }
                   })
    BasicTextField(value: legacy.value, onValueChange: { legacy.value = $0 }, modifier: Modifier.fillMaxWidth(),
                   textStyle: TextStyle(color: LocalColorScheme.current.label, fontSize: 17.sp), singleLine: true,
                   decorationBox: { inner in
                       Box(Modifier.fillMaxWidth().background(.cardHigh, shape: Shape.rounded(10)).padding(12)) { inner() }
                   })
    FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
        Button("Undo", style: .gray, enabled: notes.undoState.canUndo) { notes.undoState.undo() }
        Button("Redo", style: .gray, enabled: notes.undoState.canRedo) { notes.undoState.redo() }
        Button("Clear name", style: .gray) { name.clearText() }
        Button("Append", style: .gray) { notes.edit { $0.append(" +more") ; $0.placeCursorAtEnd() } }
    }
    Text("legacy: \(legacy.value)", size: 12, color: Color(0.6, 0.6, 0.65))
}

/// Reads the click count in its own restart scope, so a link tap recomposes only this label.
func ClickCountLabel(_ clicks: MutableState<Int>, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [clicks]) {
        Text("Links (\(clicks.value) clicks)", size: 13, fontWeight: .semiBold)
    }
}
