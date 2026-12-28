#if canImport(UIKit)
import UIKit

// Apple TV: cards, posters, tabs as a sidebar, the search page and fields without a look of their own.
// Measured with SwiftUI on tvOS 26 at 1920 x 1080 (docs/TV_NATIVE_MEASUREMENTS.md).

// MARK: Cards and posters

extension TV {
    static let cardRadius: CGFloat = 24, cardGrown: CGFloat = 0.1
    /// Where the finger rests on the remote, -1…1 from the middle: what has the focus leans after it.
    static let tilt = mutableStateOf(CGPoint.zero)
    static let tiltDegrees: CGFloat = 5
}

#if os(tvOS)
/// Where the finger is on the remote, beside the swipes that move the focus.
final class TVTilt: NSObject, UIGestureRecognizerDelegate {
    static func add(to view: UIView) -> TVTilt {
        let t = TVTilt(), g = UIPanGestureRecognizer(target: t, action: #selector(moved(_:)))
        g.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.indirect.rawValue)]
        g.cancelsTouchesInView = false; g.delegate = t
        view.addGestureRecognizer(g)
        return t
    }
    @objc private func moved(_ g: UIPanGestureRecognizer) {
        guard !CupertinoMotion.reduceMotion, let v = g.view, g.state == .began || g.state == .changed else { return settle() }
        way?.cancel()
        let d = g.translation(in: v)
        TV.tilt.value = Self.lean(d, in: v.bounds.size)
    }
    /// A half of the screen's way is the whole lean.
    static func lean(_ d: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: max(-1, min(1, 2 * d.x / max(1, size.width))), y: max(-1, min(1, 2 * d.y / max(1, size.height))))
    }
    private var way: Task<Void, Never>?
    private func settle() {
        way?.cancel()
        way = Task { @MainActor in
            while !Task.isCancelled, abs(TV.tilt.value.x) + abs(TV.tilt.value.y) > 0.01 {
                TV.tilt.value = CGPoint(x: TV.tilt.value.x * 0.8, y: TV.tilt.value.y * 0.8)
                try? await Task.sleep(nanoseconds: 16_000_000)
            }
            if !Task.isCancelled { TV.tilt.value = .zero }
        }
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}
#endif

extension Modifier {
    /// Grows by a tenth with the remote's focus, leans after the finger and gives way to a press.
    __consuming func tvLift(_ f: TVFocus) -> Modifier {
        graphicsLayer {
            let g = CGFloat(f.grow.value), k = 1 + TV.cardGrown * g * (1 - 0.6 * CGFloat(f.press.value))
            $0.scaleX = k; $0.scaleY = k
            guard g > 0 else { return }
            let t = TV.tilt.value
            $0.rotationX = -t.y * TV.tiltDegrees * g; $0.rotationY = t.x * TV.tiltDegrees * g
        }
    }
    /// The light on it, brightest at the top, and its bright edge.
    __consuming func tvShine(_ f: TVFocus, strength: Float) -> Modifier {
        drawWithContent { s in
            s.drawContent()
            let g = f.grow.value
            guard g > 0 else { return }
            let t = TV.tilt.value
            s.drawRoundRect(.radialGradient([Color(1, 1, 1, strength * g), Color(1, 1, 1, 0)], center: CGPoint(x: (0.4 + 0.3 * t.x) * s.size.width, y: (-0.15 + 0.3 * t.y) * s.size.height), radius: s.size.width * 0.42),
                            size: s.size, cornerRadius: TV.cardRadius)
            s.drawContinuousRing(Color(1, 1, 1, 0.22 * g), topLeft: .zero, size: s.size, radii: SIMD4(repeating: Float(TV.cardRadius)), width: 2)
        }
    }
    __consuming func tvCardShadow(_ f: TVFocus) -> Modifier {
        drawBehind { s in
            let g = f.grow.value
            if g > 0 { s.drawRoundShadow(Color(0, 0, 0, 0.5 * g), rect: CGRect(origin: .zero, size: s.size).offsetBy(dx: 0, dy: 16).insetBy(dx: 10, dy: 10), radius: 14, soft: 44) }
        }
    }
}

/// `ButtonStyle.card`: the content brings its own padding.
func TVCardButton(modifier: Modifier, enabled: Bool, isLoading: Bool = false, callback: Callback, file: StaticString, line: UInt, column: UInt, content: @escaping (Color, FontWeight?) -> Void) {
    let dark = LocalColorScheme.current.isDark, f = rememberTVFocus(callback, file: file, line: line, column: column)
    Box((enabled ? modifier.clickable(callback, role: .button) : modifier).tvLift(f).tvCardShadow(f).tvShine(f, strength: 0.075)
            .drawBehind { s in
                let g = f.grow.value
                s.drawContinuousRect(dark ? Color(1, 1, 1, 0.098 + 0.152 * g) : Color(1, 1, 1, 0.55 + 0.4 * g), topLeft: .zero, size: s.size, cornerRadius: TV.cardRadius)
            }.clip(.continuous(TV.cardRadius)), contentAlignment: .center) {
        Box(Modifier.graphicsLayer { $0.alpha = isLoading ? 0 : 1 }) { content(TV.label(dark, enabled: enabled), nil) }
        if isLoading { ActivityIndicator(style: .medium, color: TV.label(dark, enabled: enabled)) }
    }
}

/// SwiftUI's `Button { } label: { Image; Text }` with `.buttonStyle(.borderless)` as an Apple TV shows it: a picture with its title below.
/// With the remote's focus the picture grows, shines and leans after the finger, and the title makes room.
public func PosterButton(_ title: String? = nil, modifier: Modifier = .empty, enabled: Bool = true,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                         action: @escaping () -> Void, image: @escaping () -> Void) {
    let press = rememberCallback(file: file, line: line, column: column, action), f = rememberTVFocus(press, file: file, line: line, column: column)
    let height = remember(file: file, line: line, column: column) { Ref(CGFloat(0)) }, tv = TV.isOn, typography = LocalTypography.current
    let base = modifier.semantics(mergeDescendants: true) { _ in }
    Column(enabled ? base.clickable(press, role: .button) : base, spacing: tv ? 26 : 8, horizontalAlignment: .center) {
        Box((tv ? Modifier.empty.tvLift(f).tvCardShadow(f).tvShine(f, strength: 0.2) : .empty).onSizeChanged { height.value = $0.height }
                .clip(.continuous(tv ? TV.cardRadius : 12)).graphicsLayer { $0.alpha = enabled ? 1 : 0.4 }) { image() }
        if let title {
            Text(title, modifier: Modifier.graphicsLayer { $0.translationY = tv ? height.value * TV.cardGrown / 2 * CGFloat(f.grow.value) : 0 },
                 style: tv ? typography.body : typography.subheadline, color: LocalColorScheme.current.label.copy(alpha: enabled ? 1 : 0.4), maxLines: 1)
        }
    }
}

// MARK: Tabs

/// The tab bar goes up with what is scrolled in the page below it.
final class TVBarScroll: NestedScrollConnection {
    let y = mutableStateOf(CGFloat(0))
    /// Where the page starts: a list that starts there too goes on to the edge of the screen when scrolled.
    let top: CGFloat
    init(top: CGFloat) { self.top = top }
    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        if consumed.y != 0 { y.value = min(0, y.value + consumed.y) }
        return .zero
    }
    /// How far above its own top the scroller of `node` shows its content.
    static func reach(of node: LayoutNode?) -> CGFloat {
        guard let node else { return 0 }
        var n = node.parent
        while let cur = n {
            for case let s as NestedScrollNode in cur.allModifierNodes { if let c = s.connection as? TVBarScroll { return abs(node.frame.minY - c.top) < 1 ? c.top : 0 } }
            n = cur.parent
        }
        return 0
    }
    func reset() { if y.value != 0 { y.value = 0 } }
}

/// `TabViewStyle.sidebarAdaptable`: a card of rows on the left while it has the focus, the chosen tab's name while the page has it.
func TVSidebarFrame(entries: [TabRegistry.Entry], selection: Binding<Int>, ground: Color, modifier: Modifier, file: StaticString, line: UInt, column: UInt, content: @escaping () -> Void) {
    let dark = LocalColorScheme.current.isDark, selected = selection.wrappedValue, typography = LocalTypography.current, focus = LocalFocusManager.current
    let chosen = remember(file: file, line: line, column: column) { mutableStateOf(0) }
    var calls: [Callback] = []
    for i in entries.indices { key(i) { calls.append(rememberCallback(file: file, line: line, column: column) { selection.wrappedValue = i; chosen.value += 1 }) } }
    let open = calls.contains { $0.isFocused }
    let side = remember(file: file, line: line, column: column) { NodeAnchor() }, bar = remember(file: file, line: line, column: column) { FocusRequester() }
    let rtl = LocalLayoutDirection.current == .rtl
    let shown = animateValueAsState(Float(open ? 1 : 0), converter: .float, animationSpec: .spring(dampingRatio: 1, stiffness: 300), file: file, line: line, column: column)
    let scroll = remember(file: file, line: line, column: column) { TVBarScroll(top: 119) }
    // From anywhere in the page, left leads to the chosen tab.
    SideEffect { for c in calls { c.remoteArea = open ? nil : side } }
    BackHandler(enabled: !open, file: file, line: line, column: column) { bar.requestFocus() }
    // Select chooses a tab and goes into its page.
    LaunchedEffect(chosen.value, file: file, line: line, column: column) { _ in
        guard chosen.value > 0 else { return }
        try? await Task.sleep(nanoseconds: 60_000_000)
        focus.moveFocus(rtl ? .left : .right)       // out of the sidebar, which stands at the start
    }
    LaunchedEffect(selected, file: file, line: line, column: column &+ 1) { _ in scroll.reset() }
    Box(modifier.fillMaxSize().background(ground)) {
        Box(Modifier.fillMaxSize().padding(top: 119).consumeWindowInsets(WindowInsets.systemBars.only(.top)).nestedScroll(scroll)
                .graphicsLayer { $0.alpha = 1 - 0.4 * CGFloat(shown.value) }) {
            CompositionLocalProvider(LocalStatusBarCleared.provides(true), LocalSheetBarInset.provides(0), content: content)
        }
        if entries.indices.contains(selected) {
            Row(Modifier.zIndex(1).padding(start: 36, top: 56).height(48).graphicsLayer { $0.alpha = 1 - CGFloat(shown.value); $0.translationY = scroll.y.value }
                    .semantics { $0.hideFromAccessibility() }, spacing: 10, verticalAlignment: .center) {
                Icon(systemName: rtl ? "chevron.compact.right" : "chevron.compact.left", contentDescription: nil, pointSize: 26, weight: .semibold, tint: TV.ink(dark))
                Row(Modifier.fillMaxHeight().glassEffect(.regular, in: .rounded(percent: 50)).padding(horizontal: 18), spacing: 12, verticalAlignment: .center) {
                    Icon(systemName: entries[selected].systemImage, contentDescription: nil, pointSize: typography.caption1.size, weight: .medium, tint: TV.ink(dark))
                    Text(entries[selected].title, style: typography.caption1, fontWeight: .semiBold, color: TV.ink(dark), maxLines: 1)
                }
            }
        }
        Box(Modifier.zIndex(2).width(410).fillMaxHeight().then(NodeAnchor.Element(anchor: side))) {
            Column(Modifier.padding(start: 35, top: 35).width(340).graphicsLayer {
                        let k = CGFloat(shown.value)
                        $0.alpha = k; $0.scaleX = 0.7 + 0.3 * k; $0.scaleY = 0.7 + 0.3 * k; $0.transformOrigin = TransformOrigin(rtl ? 1 : 0, 0)
                    }
                    .tvCard(56, dark: dark).padding(start: 19, top: 25, end: 19, bottom: 19)
                    .semantics { $0.collectionInfo = CollectionInfo(rowCount: entries.count, columnCount: 1) }, spacing: 10) {
                for (i, e) in entries.enumerated() {
                    key(i) {
                        if let s = e.section, i == 0 || entries[i - 1].sectionID != e.sectionID || entries[i - 1].section != s {
                            Box(Modifier.height(69).padding(start: 35, top: 6), contentAlignment: .centerStart) { Text(s, style: typography.caption1, fontWeight: .bold, color: TV.ink(dark, 0.35), maxLines: 1) }
                        }
                        let on = i == selected, f = rememberTVFocus(calls[i], file: file, line: line, column: column), here = calls[i].isFocused
                        let ink = here ? Color(0, 0, 0) : TV.ink(dark)
                        let m = Modifier.fillMaxWidth().height(TV.height).then(on ? Modifier.focusRequester(bar) : .empty)
                            .tvPlatter(f, dark: false, rest: on ? TV.ink(dark, 0.12) : nil)
                        // Closed, only the chosen one can be reached.
                        Row((open || on ? m.clickable(calls[i], role: .tab) : m).semantics { $0.role = .tab; $0.selected = on },
                            verticalAlignment: .center) {
                            Box(Modifier.width(66), contentAlignment: .center) { Icon(systemName: e.systemImage, contentDescription: nil, pointSize: typography.caption1.size, weight: .medium, tint: ink) }
                            Text(e.title, style: typography.caption1, fontWeight: .medium, color: ink, maxLines: 1)
                        }
                    }
                }
            }
        }
    }
}

// MARK: Search

/// The rows of letters: one for each alphabet of the person's languages, the Latin one, and the digits.
enum TVLetters {
    struct Row: Equatable { let name: String, keys: [String] }
    static func rows(_ languages: [String]) -> [Row] {
        var rows: [Row] = []
        for l in languages + ["en"] {
            let locale = Locale(identifier: l)
            // Languages without an alphabet (Chinese, Japanese) are typed in Latin letters here.
            guard let set = (locale as NSLocale).object(forKey: .exemplarCharacterSet) as? CharacterSet else { continue }
            var letters = (0x61...0x10FF).compactMap(Unicode.Scalar.init).filter { set.contains($0) && $0.properties.isAlphabetic && $0.properties.lowercaseMapping == String($0) }.map(String.init)
            guard (20...45).contains(letters.count) else { continue }
            letters.sort { $0.compare($1, locale: locale) == .orderedAscending }
            let name = letters.prefix(3).joined().uppercased(with: locale)
            // One row for each script: the first language's letters.
            if !rows.contains(where: { $0.keys.contains(letters[0]) }) { rows.append(Row(name: name, keys: letters)) }
        }
        if rows.isEmpty { rows = [Row(name: "ABC", keys: "abcdefghijklmnopqrstuvwxyz".map(String.init))] }
        return rows + [Row(name: "123", keys: "1234567890-/:;()$&@.,?!'".map(String.init))]
    }
}

/// The top of a page with `Searchable`: the text, a row of letters and the suggestions. The page's own content, the results, stands below.
func TVSearch(text: Binding<String>, prompt: String, tokens: Binding<[String]>? = nil, scopes: ([String], Binding<Int>)? = nil, suggestions: (() -> Void)?, onSubmit: (() -> Void)?, file: StaticString, line: UInt, column: UInt) {
    let dark = LocalColorScheme.current.isDark, typography = LocalTypography.current, value = text.wrappedValue, gray = TV.ink(dark, 0.6)
    let rows = remember(file: file, line: line, column: column) { TVLetters.rows(Locale.preferredLanguages) }
    let page = remember(file: file, line: line, column: column) { mutableStateOf(0) }
    let now = rows[page.value % rows.count], next = rows[(page.value + 1) % rows.count], digits = now.name == "123"
    let first = remember(file: file, line: line, column: column) { FocusRequester() }
    LaunchedEffect(0, file: file, line: line, column: column) { _ in first.requestFocus() }        // the search starts at the letters
    let keys = now.keys, width = min(digits ? 58 : 54, max(34, (onSubmit == nil ? 1404 : 1264) / CGFloat(max(1, keys.count))))
    Column(Modifier.fillMaxWidth().semantics { $0.collectionInfo = CollectionInfo(rowCount: 1, columnCount: keys.count + (onSubmit == nil ? 3 : 4)) }) {
        // Stands in the title's row.
        Row(Modifier.fillMaxWidth().height(66).padding(horizontal: 24).semantics(mergeDescendants: true) { $0.editableText = value; $0.contentDescription = prompt },
            spacing: 34, verticalAlignment: .center) {
            Icon(systemName: "magnifyingglass", contentDescription: nil, pointSize: 50, weight: .medium, tint: gray)
            Text(value.isEmpty ? prompt : value, style: typography.title2, fontWeight: .semiBold, color: value.isEmpty ? TV.ink(dark, 0.3) : gray, overflow: .ellipsis, maxLines: 1)
        }
        Row(Modifier.fillMaxWidth().padding(start: 37, top: 30).height(78), verticalAlignment: .center) {
            TVKey(next.name, width: 59, boxed: true) { page.value += 1 }
            Spacer(Modifier.width(30))
            TVKey("SPACE", width: 89, boxed: true) { text.wrappedValue += " " }
            Spacer(Modifier.width(29))
            for k in keys { key(k) { TVKey(k, width: width, modifier: k == keys[0] ? .focusRequester(first) : .empty) { text.wrappedValue += k } } }
            Spacer(Modifier.width(10))
            TVKey("Delete", symbol: "delete.left.fill", width: 60) { if !text.wrappedValue.isEmpty { text.wrappedValue.removeLast() } }
            if let onSubmit {
                Spacer(Modifier.width(30))
                TVKey("SEARCH", width: 110, boxed: true) { onSubmit() }
            }
        }
        // tvOS has neither: the scopes stand under the letters, a token is a button that takes it away.
        if let (titles, selection) = scopes, !titles.isEmpty {
            Box(Modifier.fillMaxWidth().padding(top: 30), contentAlignment: .center) { SegmentedControl(selection: selection, segments: titles) }
        }
        if let tokens, !tokens.wrappedValue.isEmpty {
            Row(Modifier.fillMaxWidth().padding(top: 30).height(66), spacing: 16, verticalAlignment: .center) {
                CompositionLocalProvider(LocalTVSuggestions.provides(true)) {
                    for (i, t) in tokens.wrappedValue.enumerated() {
                        key(t) { Button("\(t)  \u{2715}") { if tokens.wrappedValue.indices.contains(i) { tokens.wrappedValue.remove(at: i) } } }
                    }
                }
            }
        }
        if let suggestions {
            Row(Modifier.fillMaxWidth().padding(top: 36).height(66), spacing: 16, verticalAlignment: .center) { CompositionLocalProvider(LocalTVSuggestions.provides(true), content: suggestions) }
        }
        Box(Modifier.fillMaxWidth().padding(top: suggestions == nil ? 34 : 41, bottom: 20)) { Box(Modifier.fillMaxWidth().height(1).background(TV.ink(dark, 0.35))) {} }
    }
}
/// Among a search's suggestions a button is a capsule with larger text.
let LocalTVSuggestions = staticCompositionLocalOf { false }

private func TVKey(_ label: String, symbol: String? = nil, width: CGFloat, boxed: Bool = false, modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, action: @escaping () -> Void) {
    let dark = LocalColorScheme.current.isDark, press = rememberCallback(file: file, line: line, column: column, action), f = rememberTVFocus(press, file: file, line: line, column: column)
    let here = press.isFocused, ink = here ? Color(0, 0, 0) : boxed ? (dark ? Color(0.13, 0.15, 0.17) : Color(1, 1, 1)) : TV.ink(dark, 0.6)
    Box(modifier.width(width).height(78).clickable(press, role: .button).semantics(mergeDescendants: true) { if symbol != nil { $0.contentDescription = label } }
            .drawBehind { s in
                let r = CGRect(origin: .zero, size: s.size)
                if here { s.drawTVPlatter(boxed ? r.insetBy(dx: -8, dy: 12) : r.insetBy(dx: (r.width - 66) / 2, dy: 0), radius: 16, shown: f.grow.value, dark: false) }
                else if boxed { s.drawContinuousRect(TV.ink(dark, 0.6), topLeft: CGPoint(x: 0, y: 20), size: CGSize(width: r.width, height: 38), cornerRadius: 8) }
            }, contentAlignment: .center) {
        Box(Modifier.graphicsLayer { let k = 1 + (boxed ? 0.1 : 0.25) * CGFloat(f.grow.value); $0.scaleX = k; $0.scaleY = k }) {
            if let symbol { Icon(systemName: symbol, contentDescription: nil, pointSize: 36, tint: ink) }
            else { Text(label, style: TextStyle(size: boxed ? 20 : 46), fontWeight: boxed ? .medium : .normal, color: ink, maxLines: 1) }
        }
    }
}

// MARK: BasicTextField

/// `BasicTextField` with the remote: no look of its own, select opens the TV's keyboard. What is typed goes through the field's transformation.
func TVBasicField(state: TextFieldState, modifier: Modifier, enabled: Bool, readOnly: Bool, inputTransformation: InputTransformation?, textStyle: TextStyle,
                  keyboardOptions: KeyboardOptions, onKeyboardAction: KeyboardActionHandler?, lineLimits: TextFieldLineLimits, decorator: TextFieldDecorator?,
                  outputTransformation: OutputTransformation?, mask: Character?, onValueChange: ((TextFieldState) -> Void)?, interactionSource: MutableInteractionSource?,
                  file: StaticString, line: UInt, column: UInt) {
    let host = LocalView.current, value = state.text
    let shown: String
    if let mask { shown = String(repeating: String(mask), count: value.count) }
    else if let visual = outputTransformation as? VisualOutput { shown = visual.shown(value).0.text }
    else if let transformation = outputTransformation {
        let b = TextFieldBuffer(text: value, selection: state.selection)
        transformation.transformOutput(b)
        shown = b.text
    } else { shown = value }
    let press = rememberCallback(file: file, line: line, column: column) { [weak host] in
        guard let host else { return }
        TVKeyboard.open(in: host, text: state.text, placeholder: "", secure: mask != nil, options: keyboardOptions) { typed, returned in
            if typed != state.text {
                let b = TextFieldBuffer(text: state.text, selection: state.selection, composition: nil)
                b.replace(0, b.length, typed); b.placeCursorAtEnd()
                state.commit(b, undoable: true, transformation: inputTransformation)
                onValueChange?(state)
            }
            if returned { onKeyboardAction?({}) }
        }
    }
    let base = modifier.semantics(mergeDescendants: true) {
        $0.editableText = shown
        if mask != nil { $0.password() }
        if !enabled { $0.disabled() }
    }
    let inner = { Text(shown, modifier: .fillMaxWidth(), style: textStyle, overflow: .ellipsis, maxLines: lineLimits == .singleLine ? 1 : .max) }
    // Focus and the select button are told to the app's source, as the phone's field tells them.
    let pressable = interactionSource.map {
        base.clickable(interactionSource: $0, indication: nil, file: file, line: line, column: column, onClick: press.fn)
    } ?? base.clickable(press)
    Box(enabled && !readOnly ? pressable : base) { if let decorator { decorator(inner) } else { inner() } }
}
#endif
