#if canImport(UIKit)
import UIKit

// Picker (segmented, menu, inline, wheel), SegmentedControl, Menu, ContextMenu.

// MARK: - Presence (keep content composed while it animates out)

/// Animates 0 → 1 when `visible` turns on and 1 → 0 when it turns off; `isComposed` stays true until the exit
/// finishes. The progress state is read in draw/layer lambdas.
public final class PresenceState {
    public let progress: Animatable<Float>
    let composed: MutableState<Bool>
    init(_ visible: Bool) {
        progress = Animatable(visible ? 1 : 0, converter: .float)
        composed = mutableStateOf(visible)
    }
    public var isComposed: Bool { composed.value }
    public var value: CGFloat { CGFloat(progress.asState.value) }
}

public func rememberPresence(_ visible: Bool, enter: AnimationSpec, exit: AnimationSpec? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> PresenceState {
    let p = remember(file: file, line: line, column: column) { PresenceState(visible) }
    LaunchedEffect(visible, file: file, line: line, column: column) { _ in
        if visible {
            if !p.composed.value { p.composed.value = true }
            await p.progress.animateTo(1, animationSpec: enter)
        } else {
            await p.progress.animateTo(0, animationSpec: exit ?? enter)
            if p.progress.value <= 0.001 { p.composed.value = false }
        }
    }
    return p
}

// MARK: - Segmented control

/// UISegmentedControl / SwiftUI `.pickerStyle(.segmented)`: 32 pt high. iOS 26: the solid selection pill is
/// decoupled from a Liquid Glass lens that lifts under the finger, travels between segments (on the
/// segmented spring for taps, 1:1 with the finger for drags, stretching with the drag velocity and
/// jello-wobbling when it stops or reverses) and condenses back into the pill, which cross-fades in at the
/// destination segment. Fills the available width.
public func SegmentedControl(selection: some BindingConvertible<Int>, segments: [String], modifier: Modifier = .empty,
                             enabled: Bool = true,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = selection.binding
    let selected = b.wrappedValue
    let colors = LocalColorScheme.current
    let n = max(1, segments.count)
    let width = remember(file: file, line: line, column: column) { mutableStateOf(CGFloat(1)) }
    let latest = rememberUpdatedState(b, file: file, line: line, column: column)
    // iOS 26: pressing or dragging the selection lifts it into a clear Liquid Glass lens that travels with
    // the finger; the solid pill fades out where it was and back in where the lens settles.
    let lens = rememberLiquidLens(.segmentedPill, file: file, line: line, column: column)
    // The lens' resting place in segment-index units; the lens itself follows it on its spring.
    let pos = remember(file: file, line: line, column: column) { mutableStateOf(Float(b.wrappedValue)) }
    // An unselected segment under the finger: its label dims, and nothing else happens until the finger lifts.
    let touched = remember(file: file, line: line, column: column) { mutableStateOf(-1) }
    // Dark: the third label color over the track (UISegmentedControl, iOS 26.5), so it follows raised surfaces.
    let lensColor = colors.isDark ? colors.tertiaryLabel.copy(alpha: colors.isHighContrast ? 0.38 : 0.3) : Color(1, 1, 1)
    let h = CupertinoMetrics.segmentedHeight
    let highContrast = colors.isHighContrast
    func segWidth() -> CGFloat { max(1, width.value / CGFloat(n)) }
    func index(at x: CGFloat) -> Int { max(0, min(n - 1, Int(x / segWidth()))) }
    @MainActor func moveLens(to p: Float, pastEnd: CGFloat = 0, flight: Bool = false) {
        lens.moveTarget(by: CGFloat(p - pos.value) * segWidth(), pastEnd: pastEnd, flight: flight)
        pos.value = p
    }

    // Selection changing outside a gesture (semantics, external state): the lens flies to the new segment.
    LaunchedEffect(selected, file: file, line: line, column: column) { _ in
        guard pos.value != Float(selected) else { return }
        lens.flash()
        moveLens(to: Float(selected), flight: true)
    }

    var m = (enabled ? modifier : modifier.alpha(0.5)).fillMaxWidth().height(h)      // disabled dims all of it
        .onSizeChanged { width.value = $0.width }
        .drawWithContent { s in
            s.drawCapsule(colors.tertiaryFill, size: s.size)
            let segW = s.size.width / CGFloat(n)
            let rest = CGSize(width: segW - 4, height: h - 4)
            let l = CGFloat(lens.lift.asState.value)
            // The solid pill turns into the lens and back in place: both share its position and its swing.
            let r = lens.rect(center: CGPoint(x: (CGFloat(pos.value) + 0.5) * segW, y: h / 2), restSize: rest)
            if l < 0.995 { s.drawCapsule(lensColor.copy(alpha: lensColor.alpha * Float(1 - max(0, l))), topLeft: r.origin, size: r.size) }
            guard l > 0.005 else { s.drawContent(); return }
            drawSoftShadow(s, r.origin, r.size, radius: r.height / 2, strength: 0.4 * l)
            s.drawLiquidLensGlass(state: lens, rect: r, part: .track, dark: colors.isDark)
            s.drawContent()
            s.drawLiquidLensGlass(state: lens, rect: r, part: .edge, dark: colors.isDark, highContrast: highContrast)
        }
    if enabled {
        // One gesture, as UISegmentedControl. On the selected segment, touch-down lifts the lens and a drag takes it along.
        // On another one its label dims (the dimming follows the finger) and the lens flies there on finger-up.
        // Nothing is selected before the finger lifts.
        m = m.pointerInput("segmented") { s in
            s.claimGestures(.horizontal)
            let slop = s.viewConfiguration.touchSlop
            try await s.awaitEachGesture { g in
                let down = try await g.awaitFirstDown(requireUnconsumed: false)
                let hold = ControlHold(s, claims: .horizontal, down: down)
                defer { hold.end() }
                var moved = false, cancelled = false, onLens = false
                var over = 0
                assumeMainActor {
                    over = index(at: down.position.x)
                    onLens = over == latest.value.value
                    if onLens { lens.press() } else { touched.value = over }
                }
                while true {
                    let e = try await hold.next(g, dragging: moved)
                    guard let ch = e.changes.first(where: { $0.id == down.id }) else { cancelled = true; break }
                    if !ch.pressed {
                        if ch.isConsumed { cancelled = true }                 // a scroller took it: nothing was chosen
                        break
                    }
                    if !moved {
                        if ch.isConsumed { cancelled = true; break }          // a scroller took it
                        let d = CGPoint(x: ch.position.x - down.position.x, y: ch.position.y - down.position.y)
                        let move = hold.decide(d, touchSlop: slop)
                        if move == .scroll { cancelled = true; break }
                        moved = move == .drag
                    }
                    if moved {
                        ch.consume()
                        assumeMainActor {
                            let sw = segWidth(), x = ch.position.x
                            let inside = max(0.5 * sw, min((CGFloat(n) - 0.5) * sw, x))
                            let i = index(at: inside)
                            if i != over {                                    // crossed a boundary: tick once
                                over = i
                                CupertinoHaptics.selection()
                            }
                            if onLens { moveLens(to: Float(inside / sw - 0.5), pastEnd: x - inside) }
                            else { touched.value = i == latest.value.value ? -1 : i }
                        }
                    }
                }
                assumeMainActor {
                    touched.value = -1
                    let sel = latest.value.value, target = cancelled ? sel : over
                    if onLens { lens.release() } else if target != sel { lens.flash() }
                    moveLens(to: Float(target), flight: true)
                    if target != sel {
                        latest.value.wrappedValue = target
                        if !moved { CupertinoHaptics.selection() }
                    }
                }
            }
        }
    }
    // UISegmentedControl's labels stay 13 pt whatever the text size setting.
    let label = TextStyle(size: 13)
    Row(m.semantics { $0.collectionInfo = CollectionInfo(rowCount: 1, columnCount: n) }, verticalAlignment: .center) {
        for (i, title) in segments.enumerated() {
            let isSel = i == selected
            Box(Modifier.weight(1).fillMaxHeight()
                    .graphicsLayer { $0.alpha = touched.value == i ? 0.45 : 1 }
                    .semantics {
                        $0.role = .tab; $0.selected = isSel; $0.contentDescription = title
                        $0.onClick { latest.value.wrappedValue = i; return true }
                    },
                contentAlignment: .center) {
                Text(title, style: label, fontWeight: isSel ? .semibold : .medium, color: colors.label, maxLines: 1)
            }
        }
    }
}

// MARK: - Picker

public enum PickerStyle: Equatable {
    /// A button showing the selection; tapping opens a menu (SwiftUI's default on iOS).
    case menu
    case segmented
    /// Rows with a checkmark (inside a List/Form section).
    case inline
    /// The native UIPickerView wheel (hosted).
    case wheel
}

/// SwiftUI's `Picker(_:selection:) { ForEach(options) { Text($0).tag($0) } }`, with the options passed as a
/// list: `Picker("Flavor", selection: $flavor, options: Flavor.allCases, style: .menu) { $0.name }`.
public func Picker<T: Hashable>(_ title: String, selection: some BindingConvertible<T>, options: [T],
                                style: PickerStyle = .menu, modifier: Modifier = .empty, enabled: Bool = true,
                                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                optionLabel: @escaping (T) -> String) {
    let b = selection.binding
    let current = b.wrappedValue
    let colors = LocalColorScheme.current
    switch style {
    case .segmented:
        let idx = Binding<Int>(get: { options.firstIndex(of: b.value) ?? 0 }, set: { b.wrappedValue = options[$0] })
        SegmentedControl(selection: idx, segments: options.map(optionLabel), modifier: modifier, enabled: enabled,
                         file: file, line: line, column: column)
    case .menu:
        Row(modifier.fillMaxWidth(), spacing: 8, verticalAlignment: .center) {
            Text(title, modifier: Modifier.weight(1))
            Menu(items: options.map { o in
                MenuItem(optionLabel(o), isChecked: o == current) { b.wrappedValue = o }
            }, modifier: Modifier.semantics { $0.contentDescription = title; $0.stateDescription = optionLabel(current) },
                 enabled: enabled, file: file, line: line, column: column) {
                Row(spacing: 4, verticalAlignment: .center) {
                    Text(optionLabel(current), color: enabled ? currentTint : colors.tertiaryLabel, maxLines: 1)
                    Icon(systemName: "chevron.up.chevron.down", contentDescription: nil, pointSize: 13, weight: .medium,
                         tint: enabled ? currentTint : colors.tertiaryLabel)
                }
            }
        }
    case .inline:
        Column(modifier.fillMaxWidth()) {
            for (i, o) in options.enumerated() {
                if i > 0 { Divider() }
                Row(Modifier.fillMaxWidth().heightIn(min: CupertinoMetrics.listRowHeight - 2 * 11)
                        .clickable(enabled: enabled) { b.wrappedValue = o }
                        .semantics { $0.selected = o == current }
                        .padding(vertical: 11), verticalAlignment: .center) {
                    Text(optionLabel(o), modifier: Modifier.weight(1))
                    if o == current {
                        Icon(systemName: "checkmark", contentDescription: nil, pointSize: 17, weight: .semibold, tint: currentTint)
                    }
                }
            }
        }
    case .wheel:
        let titles = options.map(optionLabel)
        let idx = options.firstIndex(of: current) ?? 0
        UIKitView(factory: { NativeWheel() }, modifier: modifier.fillMaxWidth().height(216),
                  update: { w in
                      w.set(titles: titles, selected: idx) { i in b.wrappedValue = options[i] }
                  }, file: file, line: line, column: column)
    }
}

/// UIPickerView hosted in Compose (the wheel's physics and haptics are the system's).
final class NativeWheel: UIPickerView, UIPickerViewDataSource, UIPickerViewDelegate {
    private var titles: [String] = []
    private var onSelect: ((Int) -> Void)?
    init() { super.init(frame: .zero); dataSource = self; delegate = self }
    required init?(coder: NSCoder) { fatalError() }
    func set(titles: [String], selected: Int, onSelect: @escaping (Int) -> Void) {
        self.onSelect = onSelect
        if titles != self.titles { self.titles = titles; reloadAllComponents() }
        if selectedRow(inComponent: 0) != selected { selectRow(selected, inComponent: 0, animated: window != nil) }
    }
    func numberOfComponents(in pickerView: UIPickerView) -> Int { 1 }
    func pickerView(_ p: UIPickerView, numberOfRowsInComponent c: Int) -> Int { titles.count }
    func pickerView(_ p: UIPickerView, titleForRow row: Int, forComponent c: Int) -> String? { titles[row] }
    func pickerView(_ p: UIPickerView, didSelectRow row: Int, inComponent c: Int) { onSelect?(row) }
}

// MARK: - Menu

/// A menu entry (UIAction / SwiftUI `Button` inside `Menu`). Use `.divider` between groups.
public struct MenuItem {
    public var title: String
    public var systemImage: String?
    public var role: ButtonRole?
    public var isChecked: Bool
    public var isDisabled: Bool
    public var isDivider: Bool
    public var action: () -> Void
    public init(_ title: String, systemImage: String? = nil, role: ButtonRole? = nil, isChecked: Bool = false,
                isDisabled: Bool = false, action: @escaping () -> Void) {
        self.title = title; self.systemImage = systemImage; self.role = role; self.isChecked = isChecked
        self.isDisabled = isDisabled; isDivider = false; self.action = action
    }
    public static var divider: MenuItem {
        var m = MenuItem("", action: {}); m.isDivider = true; return m
    }
}

/// SwiftUI's `Menu("Title", systemImage:) { … }`: a tint-colored button that opens a menu.
public func Menu(_ title: String, systemImage: String? = nil, items: [MenuItem], modifier: Modifier = .empty,
                 enabled: Bool = true,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let colors = LocalColorScheme.current
    Menu(items: items, modifier: modifier, enabled: enabled, file: file, line: line, column: column) {
        Row(spacing: 6, verticalAlignment: .center) {
            if let systemImage {
                Icon(systemName: systemImage, contentDescription: nil, pointSize: 17, tint: enabled ? currentTint : colors.tertiaryLabel)
            }
            if !title.isEmpty { Text(title, color: enabled ? currentTint : colors.tertiaryLabel) }
        }
    }
}

/// `Menu { items } label: { … }`. The menu scales out of the label (critical spring, as UIKit's
/// presentation spring) and closes on selection or a tap outside.
public func Menu(items: [MenuItem], modifier: Modifier = .empty, enabled: Bool = true,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, label: @escaping () -> Void) {
    let open = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let labelHeight = remember(file: file, line: line, column: column) { mutableStateOf(CGFloat(0)) }
    let pressed = rememberCallback(file: file, line: line, column: column) { open.value = true }
    Box(modifier.onSizeChanged { labelHeight.value = $0.height }
            .graphicsLayer { $0.alpha = pressed.isPressed ? 0.4 : 1 }
            .clickable(pressed, enabled: enabled, role: .dropdownList)) {
        label()
        MenuPopup(items: items, isPresented: open.binding, offset: CGPoint(x: 0, y: labelHeight.value + 6),
                  file: file, line: line, column: column)
    }
}

/// The menu platter, shown at `offset` from the parent's top-leading corner while `isPresented`.
public func MenuPopup(items: [MenuItem], isPresented: some BindingConvertible<Bool>, offset: CGPoint = .zero,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = isPresented.binding
    // Enter: scale 0.25 → 1 on the snappy spring, anchored toward the trigger corner. Exit: 0.18 s
    // ease-out fade + scale to 0.92.
    let presence = rememberPresence(b.wrappedValue, enter: CupertinoMotion.snappy, exit: tween(durationMillis: 180, easing: EaseOut),
                                    file: file, line: line, column: column)
    guard presence.isComposed else { return }
    let colors = LocalColorScheme.current
    let typography = LocalTypography.current
    let glass = CupertinoMetrics.isGlass
    let platter = colors.isDark ? Color(0.17, 0.17, 0.18, 0.98) : Color(0.98, 0.98, 0.98, 0.98)
    let closing = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    LaunchedEffect(b.wrappedValue, file: file, line: line, column: column) { _ in closing.value = !b.wrappedValue }
    // Finger scrub: the hovered row highlights immediately (with a selection tick when it changes).
    let hovered = remember(file: file, line: line, column: column) { mutableStateOf(-1) }
    let rowHeights = remember(file: file, line: line, column: column) { mutableStateOf([CGFloat](repeating: 0, count: items.count)) }
    func row(at y: CGFloat) -> Int {
        var acc = CGFloat(6)                                   // the platter's vertical padding
        for (i, hgt) in rowHeights.value.enumerated() {
            if y < acc + hgt { return i }
            acc += hgt
        }
        return -1
    }
    Popup(alignment: .topStart, offset: offset, onDismissRequest: { b.wrappedValue = false },
          file: file, line: line, column: column) {
        var platterModifier = Modifier.width(250)
            .graphicsLayer {
                let p = presence.value
                let reduce = CupertinoMotion.reduceMotion
                if closing.value {
                    $0.alpha = p
                    $0.scaleX = reduce ? 1 : 0.92 + 0.08 * p
                    $0.scaleY = $0.scaleX
                } else {
                    $0.alpha = min(1, p * 1.5)
                    $0.scaleX = reduce ? 1 : 0.25 + 0.75 * p
                    $0.scaleY = $0.scaleX
                }
                $0.transformOrigin = TransformOrigin(0.1, 0)
            }
            .shadow(24, shape: .continuous(22), color: Color(0, 0, 0, 0.25))
        if glass {
            platterModifier = platterModifier.glassEffect(.continuous(22))
        } else {
            platterModifier = platterModifier.background(platter, shape: .continuous(22))
        }
        Column(platterModifier
                .clip(.continuous(22))
                .padding(vertical: 6)
                .semantics { $0.paneTitle = "Menu" }
                .pointerInput("menu-scrub") { s in
                    try await s.awaitEachGesture { g in
                        let down = try await g.awaitFirstDown(requireUnconsumed: false)
                        defer { assumeMainActor { hovered.value = -1 } }
                        while true {
                            let e = try await g.awaitPointerEvent()
                            guard let ch = e.changes.first(where: { $0.id == down.id }) else { break }
                            if !ch.pressed { break }
                            guard ch.position.x >= 0, ch.position.x <= 250 else { continue }
                            let i = row(at: ch.position.y)
                            guard i >= 0, i < items.count else { continue }
                            if items[i].isDivider || items[i].isDisabled { continue }
                            assumeMainActor {
                                if hovered.value != i {
                                    hovered.value = i
                                    CupertinoHaptics.selection()
                                }
                            }
                        }
                    }
                }) {
            for (i, item) in items.enumerated() {
                if item.isDivider {
                    Box(Modifier.fillMaxWidth().height(8)
                            .onSizeChanged { var hs = rowHeights.value; hs[i] = $0.height; rowHeights.value = hs }
                            .background(colors.isDark ? Color(0, 0, 0, 0.25) : Color(0, 0, 0, 0.06))) {}
                    continue
                }
                let color = item.isDisabled ? colors.tertiaryLabel : (item.role == .destructive ? colors.red : colors.label)
                let hasChecks = items.contains { $0.isChecked }
                Box(Modifier.onSizeChanged { var hs = rowHeights.value; hs[i] = $0.height; rowHeights.value = hs }) {
                    MenuRow(item: item, color: color, showsCheckColumn: hasChecks, typography: typography, colors: colors,
                            isHovered: hovered.value == i,
                            file: file, line: line, column: column) {
                        b.wrappedValue = false
                        item.action()
                    }
                }
            }
        }
    }
}

func MenuRow(item: MenuItem, color: Color, showsCheckColumn: Bool, typography: Typography, colors: ColorScheme,
             isHovered: Bool = false,
             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, onSelect: @escaping () -> Void) {
    let cb = rememberCallback(file: file, line: line, column: column, onSelect)
    Row(Modifier.fillMaxWidth().heightIn(min: 44)
            .drawBehind { s in if cb.isPressed || isHovered { s.drawRect(colors.fill) } }
            .clickable(cb, enabled: !item.isDisabled, role: .button)
            .semantics { if item.isChecked { $0.selected = true } }
            .padding(horizontal: 16, vertical: 11), spacing: 10, verticalAlignment: .center) {
        if showsCheckColumn {
            Box(Modifier.width(16)) {
                if item.isChecked {
                    Icon(systemName: "checkmark", contentDescription: nil, pointSize: 15, weight: .semibold, tint: color)
                }
            }
        }
        Text(item.title, modifier: Modifier.weight(1), style: typography.body, color: color, maxLines: 2)
        if let img = item.systemImage {
            Icon(systemName: img, contentDescription: nil, pointSize: 17, tint: color)
        }
    }
}

/// SwiftUI's `.contextMenu { … }`: long-press lifts the content (scale 1.03, haptic) and opens the menu
/// below it. With `preview:`, the lifted content is replaced by a custom preview composable rendered in a
/// rounded card (`continuous(20)`, shadow 24, scale 0.94 → 1.0 spring) above the action platter, as
/// `UIContextMenuConfiguration`'s `previewProvider`.
public func ContextMenu(items: [MenuItem], modifier: Modifier = .empty, preview: (() -> Void)? = nil,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let colors = LocalColorScheme.current
    let open = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let size = remember(file: file, line: line, column: column) { mutableStateOf(CGSize(width: 1, height: 0)) }
    let lift = animateValueAsState(Float(open.value ? 1 : 0), converter: .float, animationSpec: CupertinoMotion.alert,
                                   file: file, line: line, column: column)
    Box(modifier.onSizeChanged { size.value = $0 }
            .graphicsLayer { $0.scaleX = 1 + 0.04 * CGFloat(lift.value); $0.scaleY = 1 + 0.04 * CGFloat(lift.value) }
            .pointerInput("context-menu") { s in
                try await s.detectTapGestures(onLongPress: { _ in
                    CupertinoHaptics.impact(.medium)
                    open.value = true
                })
            }
            .semantics { s in
                s.onLongClick(label: "Show menu") { open.value = true; return true }
            }) {
        content()
        if let preview {
            // The custom preview replaces the lifted content, above the glass action platter.
            let presence = rememberPresence(open.value, enter: CupertinoMotion.snappy,
                                            exit: tween(durationMillis: 180, easing: EaseOut),
                                            file: file, line: line, column: column)
            if presence.isComposed {
                Popup(alignment: .topStart, offset: .zero, onDismissRequest: { open.value = false },
                      file: file, line: line, column: column) {
                    Box(Modifier.size(size.value.width, size.value.height)
                            .graphicsLayer {
                                let p = presence.value
                                $0.alpha = p
                                let scale = 0.94 + 0.06 * p
                                $0.scaleX = CupertinoMotion.reduceMotion ? 1 : scale
                                $0.scaleY = $0.scaleX
                                $0.transformOrigin = TransformOrigin(0.5, 0.5)
                            }
                            .background(colors.background, shape: .continuous(20))
                            .shadow(24, shape: .continuous(20), color: Color(0, 0, 0, 0.25))
                            .clip(.continuous(20))
                            .clickable(interactionSource: nil, indication: nil, role: .button) { open.value = false }) {
                        preview()
                    }
                }
            }
        }
        MenuPopup(items: items, isPresented: open.binding, offset: CGPoint(x: 0, y: size.value.height + 8),
                  file: file, line: line, column: column)
    }
}
#endif
