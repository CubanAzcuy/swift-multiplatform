#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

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
/// On the Mac it is AppKit's flat selector, as wide as its labels; `material: .glass` (or `LocalControlMaterial`) gives it the glass, without wobble.
/// A hardware keyboard enters it at the selected segment; `focusRequester` asks for that focus from code (in keyboard mode, as for any button).
public func SegmentedControl(selection: some BindingConvertible<Int>, segments: [String], modifier: Modifier = .empty,
                             enabled: Bool = true, material: ControlMaterial? = nil, focusRequester: FocusRequester? = nil,
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = selection.binding
    if TV.isOn { return TVSegments(selection: b, segments: segments, modifier: modifier, enabled: enabled, focusRequester: focusRequester, file: file, line: line, column: column) }
    let mac = Mac.isOn, macSize = LocalControlSize.current
    if mac, (material ?? LocalControlMaterial.current) != .glass || !Mac.isActive { return MacSegments(selection: b, segments: segments, modifier: modifier, enabled: enabled, focusRequester: focusRequester, file: file, line: line, column: column) }
    let selected = b.wrappedValue
    let colors = LocalColorScheme.current
    let n = max(1, segments.count)
    let width = remember(file: file, line: line, column: column) { mutableStateOf(CGFloat(1)) }
    let latest = rememberUpdatedState(b, file: file, line: line, column: column)
    // iOS 26: pressing or dragging the selection lifts it into a clear Liquid Glass lens that travels with
    // the finger; the solid pill fades out where it was and back in where the lens settles.
    let lens = rememberLiquidLens(mac ? .macPill : .segmentedPill, file: file, line: line, column: column)
    // The lens' resting place in segment-index units; the lens itself follows it on its spring.
    let pos = remember(file: file, line: line, column: column) { mutableStateOf(Float(b.wrappedValue)) }
    // An unselected segment under the finger: its label dims, and nothing else happens until the finger lifts.
    let touched = remember(file: file, line: line, column: column) { mutableStateOf(-1) }
    // Dark: the third label color over the track (UISegmentedControl, iOS 26.5), so it follows raised surfaces.
    let lensColor = mac ? Mac.ink(colors.isDark, colors.isDark ? 0.16 : 0.1) : colors.isDark ? colors.tertiaryLabel.copy(alpha: colors.isHighContrast ? 0.38 : 0.3) : Color(1, 1, 1)
    let h = mac ? Mac.height(macSize) : CupertinoMetrics.segmentedHeight
    let highContrast = colors.isHighContrast
    func segWidth() -> CGFloat { max(1, width.value / CGFloat(n)) }
    // Positions count along the text; from the left on the screen they are the other way round where it runs from the right.
    let rtl = LocalLayoutDirection.current == .rtl
    func fromLeft(_ p: CGFloat) -> CGFloat { rtl ? CGFloat(n - 1) - p : p }
    func index(at x: CGFloat) -> Int { Int(fromLeft(CGFloat(max(0, min(n - 1, Int(x / segWidth())))))) }
    @MainActor func moveLens(to p: Float, pastEnd: CGFloat = 0, flight: Bool = false) {
        lens.moveTarget(by: (rtl ? -1 : 1) * CGFloat(p - pos.value) * segWidth(), pastEnd: pastEnd, flight: flight)
        pos.value = p
    }

    // Selection changing outside a gesture (semantics, external state): the lens flies to the new segment.
    LaunchedEffect(selected, file: file, line: line, column: column) { _ in
        guard pos.value != Float(selected) else { return }
        lens.flash()
        moveLens(to: Float(selected), flight: true)
    }

    let sized = enabled ? modifier : modifier.opacity(0.5)      // disabled dims all of it
    var m = mac ? sized.width(.max).height(h).macGlass(.regular, in: .capsule, dark: colors.isDark) : sized.fillMaxWidth().height(h)
    // The glass control is one focus stop: the ring is around it and the arrows change the selection.
    if let focusRequester { m = m.focusRequester(focusRequester) }
    m = m.keyControl(.rounded(percent: 50), enabled: enabled, adjust: { key in
            let i = latest.value.value, to: Int
            switch key { case .by(let k): to = i + k; case .start: to = 0; case .end: to = n - 1; case .page: return }
            if to != i, (0..<n).contains(to) { latest.value.wrappedValue = to }
        })
        .onSizeChanged { width.value = $0.width }
        .drawWithContent { s in
            if !mac { s.drawCapsule(colors.tertiaryFill, size: s.size) }
            let segW = s.size.width / CGFloat(n)
            let rest = CGSize(width: segW - 4, height: h - 4)
            let l = CGFloat(lens.lift.asState.value)
            // The solid pill turns into the lens and back in place: both share its position and its swing.
            let r = lens.rect(center: CGPoint(x: (fromLeft(CGFloat(pos.value)) + 0.5) * segW, y: h / 2), restSize: rest)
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
        m = m.pointerInput("segmented", n, rtl) { s in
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
                            if onLens { moveLens(to: Float(fromLeft(inside / sw - 0.5)), pastEnd: x - inside) }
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
    let label = TextStyle(size: mac ? Mac.fontSize(macSize) : 13), ink = mac ? Mac.label(colors.isDark, enabled: true) : colors.label
    Row(m.semantics { $0.collectionInfo = CollectionInfo(rowCount: 1, columnCount: n) }, verticalAlignment: .center) {
        for (i, title) in segments.enumerated() {
            let isSel = i == selected
            Box(Modifier.weight(1).fillMaxHeight().padding(horizontal: mac ? Mac.sidePadding(macSize) : 0)
                    .graphicsLayer { $0.alpha = touched.value == i ? 0.45 : 1 }
                    .semantics {
                        $0.role = .tab; $0.selected = isSel; $0.contentDescription = title
                        if enabled { $0.onClick { latest.value.wrappedValue = i; return true } } else { $0.disabled() }
                    },
                contentAlignment: .center) {
                Text(title, style: label, fontWeight: mac ? nil : isSel ? .semibold : .medium, color: ink, maxLines: 1)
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
    /// A row that opens a page with the options (in a `NavigationStack`).
    case navigationLink
    /// The native UIPickerView wheel (hosted).
    case wheel
    /// Round buttons under each other (Mac; `.inline` on iOS).
    case radioGroup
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
    let mac = Mac.isOn
    if TV.isOn, style != .segmented {
        return TVPicker(title, options: options.map(optionLabel), selected: options.firstIndex(of: current), inline: style == .inline || style == .radioGroup, modifier: modifier, enabled: enabled,
                        file: file, line: line, column: column) { b.wrappedValue = options[$0] }
    }
    switch style {
    case .segmented where mac:
        MacLabeled(title, modifier: modifier) {
            SegmentedControl(selection: Binding<Int>(get: { options.firstIndex(of: b.value) ?? 0 }, set: { b.wrappedValue = options[$0] }),
                             segments: options.map(optionLabel), enabled: enabled, file: file, line: line, column: column)
        }
    case .menu where mac:
        MacLabeled(title, modifier: modifier) {
            Menu(items: options.map { o in MenuItem(optionLabel(o), isChecked: o == current) { b.wrappedValue = o } },
                 modifier: Modifier.semantics { $0.contentDescription = title; $0.stateDescription = optionLabel(current) },
                 enabled: enabled, buttonPadding: 0, popUp: true, file: file, line: line, column: column) {
                MacPopUpFace(optionLabel(current), options: options.map(optionLabel), enabled: enabled)
            }
        }
    case .inline where mac, .radioGroup where mac:
        Row(modifier, spacing: 8) {
            if !title.isEmpty { MacLabel { Text(title) } }
            Column(spacing: 6) {                            // rows 22 apart
                for (i, o) in options.enumerated() {
                    key(i) {
                        MacCheckRow(on: o == current, modifier: .empty, enabled: enabled, radio: true, tint: currentTint, accessibilityLabel: optionLabel(o),
                                    file: file, line: line, column: column, toggle: { b.wrappedValue = o }) { Text(optionLabel(o)) }
                    }
                }
            }
        }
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
                 enabled: enabled, buttonPadding: 7, file: file, line: line, column: column) {
                Row(spacing: 4, verticalAlignment: .center) {
                    Text(optionLabel(current), color: enabled ? currentTint : colors.tertiaryLabel, maxLines: 1)
                    Icon(systemName: "chevron.up.chevron.down", contentDescription: nil, pointSize: 13, weight: .medium,
                         tint: enabled ? currentTint : colors.tertiaryLabel)
                }
            }
        }
    case .inline where CupertinoMetrics.isGlass && LocalListContext.current?.outsideSections == true, .radioGroup where CupertinoMetrics.isGlass && LocalListContext.current?.outsideSections == true:
        // Straight in a list: a section of its own, headed by the title (SwiftUI, iOS 26.5).
        Section(title.isEmpty ? nil : title, modifier: modifier, file: file, line: line, column: column) {
            PickerRows(current: current, selection: b, options: options, enabled: enabled, file: file, line: line, column: column, optionLabel: optionLabel)
        }
    case .inline where CupertinoMetrics.isGlass && LocalListContext.current?.inSection == true, .radioGroup where CupertinoMetrics.isGlass && LocalListContext.current?.inSection == true:
        // In a section: a row with the title, then one per option.
        if !title.isEmpty { ListRow(title: title, enabled: true, role: nil, file: file, line: line, column: column) }
        PickerRows(current: current, selection: b, options: options, enabled: enabled, file: file, line: line, column: column, optionLabel: optionLabel)
    case .navigationLink where !TV.isOn && LocalNavigationController.current != nil:
        NavigationLink(title, value: optionLabel(current), modifier: modifier, enabled: enabled, file: file, line: line, column: column) {
            let nav = LocalNavigationController.current
            NavigationTitle(title, displayMode: .inline)
            List {
                Section {
                    PickerRows(current: b.value, selection: Binding(get: { b.value }, set: { v in b.wrappedValue = v; MainActor.assumeIsolated { nav?.pop() } }), options: options, enabled: true,
                               file: file, line: line, column: column, optionLabel: optionLabel)
                }
            }
        }
    case .inline, .radioGroup, .navigationLink:
        Column(modifier.fillMaxWidth()) {
            for (i, o) in options.enumerated() {
                if i > 0 { Divider() }
                Row(Modifier.fillMaxWidth().heightIn(min: CupertinoMetrics.listRowHeight - 2 * 11)
                        .clickable(enabled: enabled, role: .radioButton) { b.wrappedValue = o }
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
        #if os(tvOS) || targetEnvironment(macCatalyst)
        // A TV and a Mac have no wheel: SwiftUI has no such style there, and UIPickerView stops a Mac app.
        Picker(title, selection: b, options: options, style: .menu, modifier: modifier, enabled: enabled, file: file, line: line, column: column, optionLabel: optionLabel)
        #else
        let titles = options.map(optionLabel)
        let idx = options.firstIndex(of: current) ?? 0
        UIKitView(factory: { NativeWheel() }, modifier: modifier.fillMaxWidth().height(216),
                  update: { w in
                      w.set(titles: titles, selected: idx) { i in b.wrappedValue = options[i] }
                  }, file: file, line: line, column: column)
        #endif
    }
}

/// One row per option of an inline picker, the chosen one ticked.
private func PickerRows<T: Hashable>(current: T, selection b: Binding<T>, options: [T], enabled: Bool,
                                     file: StaticString, line: UInt, column: UInt, optionLabel: @escaping (T) -> String) {
    for (i, o) in options.enumerated() {
        key(i) {
            ListRow(title: optionLabel(o), modifier: Modifier.semantics { $0.selected = o == current }, enabled: enabled,
                    file: file, line: line, column: column, onClick: { b.wrappedValue = o }, trailing: {
                        if o == current {
                            Icon(systemName: "checkmark", contentDescription: nil, pointSize: 17, weight: .semibold, tint: currentTint)
                        }
                    })
        }
    }
}

#if !os(tvOS)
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
#endif

// MARK: - Menu

/// A menu entry (UIAction / SwiftUI `Button` inside `Menu`; with `isChecked`, a `Toggle` or a `Picker`'s option). `.divider`,
/// `.section`, `.menu` (a submenu) and `.controlGroup` are SwiftUI's `Divider`, `Section`, `Menu` in a `Menu` and `ControlGroup`.
public struct MenuItem {
    public var title: String
    /// The second text of a `Button`'s label.
    public var subtitle: String?
    public var systemImage: String?
    public var role: ButtonRole?
    public var isChecked: Bool
    public var isDisabled: Bool
    public var isDivider: Bool
    public var action: () -> Void
    /// Its keys in the menu bar (`CommandMenu`).
    public var shortcut: KeyboardShortcut?
    /// What a submenu, section or control group holds.
    public var children: [MenuItem] = []
    enum Kind { case action, submenu, section, controlGroup, header, back, palette }
    var kind = Kind.action
    public init(_ title: String, subtitle: String? = nil, systemImage: String? = nil, role: ButtonRole? = nil, isChecked: Bool = false,
                isDisabled: Bool = false, shortcut: KeyboardShortcut? = nil, action: @escaping () -> Void) {
        self.shortcut = shortcut; self.title = title; self.subtitle = subtitle; self.systemImage = systemImage; self.role = role; self.isChecked = isChecked
        self.isDisabled = isDisabled; isDivider = false; self.action = action
    }
    public static var divider: MenuItem {
        var m = MenuItem("", action: {}); m.isDivider = true; return m
    }
    private static func group(_ kind: Kind, _ title: String, _ image: String? = nil, _ items: [MenuItem]) -> MenuItem {
        var m = MenuItem(title, systemImage: image, action: {}); m.kind = kind; m.children = items; return m
    }
    public static func menu(_ title: String, systemImage: String? = nil, items: [MenuItem]) -> MenuItem { group(.submenu, title, systemImage, items) }
    public static func section(_ title: String = "", items: [MenuItem]) -> MenuItem { group(.section, title, nil, items) }
    public static func controlGroup(_ items: [MenuItem]) -> MenuItem { group(.controlGroup, "", nil, items) }

    /// SwiftUI's `Picker` with `.pickerStyle(.palette)` in a menu: symbols side by side, the chosen one on a gray square.
    public static func palette<T: Hashable>(_ title: String = "", selection: some BindingConvertible<T>, options: [T], systemImage: (T) -> String, label: (T) -> String) -> MenuItem {
        let b = selection.binding, now = b.wrappedValue
        return group(.palette, title, nil, options.map { o in MenuItem(label(o), systemImage: systemImage(o), isChecked: o == now) { b.wrappedValue = o } })
    }

    /// Submenus at every depth as sections: for a place where no second platter can open.
    static func asSections(_ items: [MenuItem]) -> [MenuItem] {
        items.map { var i = $0; if i.kind == .submenu { i.kind = .section }; i.children = asSections(i.children); return i }
    }

    /// The other way up, inside sections too: the first item stays next to the button.
    static func upward(_ items: [MenuItem]) -> [MenuItem] {
        items.reversed().map { var i = $0; if i.kind == .section { i.children = upward(i.children) }; return i }
    }

    /// The rows of a menu: sections become their title and rows between dividers. Menus that can't open a submenu or show a
    /// control group (Mac, TV, before iOS 26) get those as sections too.
    static func rows(_ items: [MenuItem], whole: Bool) -> [MenuItem] {
        var out: [MenuItem] = [], closed = false
        for item in items {
            let isSection = item.kind == .section || !whole && (item.kind == .submenu || item.kind == .controlGroup || item.kind == .palette)
            if (isSection || closed), !item.isDivider, out.last?.isDivider == false { out.append(.divider) }
            closed = isSection
            if item.kind == .palette, !isSection, !item.title.isEmpty { var h = MenuItem(item.title, action: {}); h.kind = .header; out.append(h) }
            guard isSection else { out.append(item); continue }
            if whole, !item.title.isEmpty { var h = MenuItem(item.title, action: {}); h.kind = .header; out.append(h) }
            out += rows(item.children, whole: whole)
        }
        return out
    }
}

/// SwiftUI's `.menuOrder(_:)`: `.automatic` puts the first item next to the button, so a menu that opens upward is reversed.
public enum MenuOrder: Equatable { case automatic, fixed }

/// SwiftUI's `Menu("Title", systemImage:) { … }`: a tint-colored button that opens a menu.
public func Menu(_ title: String, systemImage: String? = nil, items: [MenuItem], modifier: Modifier = .empty,
                 enabled: Bool = true, menuOrder: MenuOrder = .automatic,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let colors = LocalColorScheme.current, mac = Mac.isOn
    if TV.isOn {
        return TVMenuButton(items: MenuItem.rows(items, whole: false), file: file, line: line, column: column) { open in
            Button(title, systemImage: systemImage, modifier: modifier, enabled: enabled, file: file, line: line, column: column, onClick: open)
        }
    }
    let inBar = LocalBarMenuHost.current != nil
    Menu(items: items, modifier: inBar ? modifier.fillMaxHeight() : modifier, enabled: enabled, menuOrder: menuOrder, file: file, line: line, column: column) {
        if mac { return MacPopUpFace(title, systemImage: systemImage, enabled: enabled) }
        if inBar { return BarMenuFace(title, systemImage: systemImage, enabled: enabled) }
        Row(spacing: 6, verticalAlignment: .center) {
            if let systemImage {
                Icon(systemName: systemImage, contentDescription: nil, pointSize: 17, tint: enabled ? currentTint : colors.tertiaryLabel)
            }
            if !title.isEmpty { Text(title, color: enabled ? currentTint : colors.tertiaryLabel) }
        }
    }
}

/// A menu's button in a glass bar: the symbol (or else the title) in the label colour, as `ToolbarButton` draws it.
private func BarMenuFace(_ title: String, systemImage: String?, enabled: Bool) {
    let colors = LocalColorScheme.current
    let color = enabled ? GlassInk.label(colors.isDark, symbol: systemImage != nil) : colors.tertiaryLabel
    Box(Modifier.fillMaxHeight().padding(horizontal: systemImage == nil ? ToolbarGroupMetrics.textPadding : ToolbarGroupMetrics.itemPadding), contentAlignment: .center) {
        if let systemImage {
            let up = remember(systemImage) { ToolbarGroupMetrics.capCentering(systemImage) }
            Icon(systemName: systemImage, contentDescription: title, modifier: Modifier.offset(y: up), pointSize: BarText.size, weight: .medium, scale: .large, tint: color)
        } else {
            Text(title, style: LocalTypography.current.body, color: color)
        }
    }
}

/// `Menu { items } label: { … }`. The menu scales out of the label (critical spring, as UIKit's
/// presentation spring) and closes on selection or a tap outside.
public func Menu(items: [MenuItem], modifier: Modifier = .empty, enabled: Bool = true, menuOrder: MenuOrder = .automatic,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, label: @escaping () -> Void) {
    Menu(items: items, modifier: modifier, enabled: enabled, buttonPadding: 0, menuOrder: menuOrder, file: file, line: line, column: column, label: label)
}

/// `buttonPadding`: how far the button reaches above and below its label; the menu covers all of it.
/// `popUp`: a pop-up button's menu, whose chosen item opens over the button (Mac).
/// `inBar`: a button of the navigation bar, whose menu moves as SwiftUI's bar menus do.
func Menu(items: [MenuItem], modifier: Modifier, enabled: Bool, buttonPadding: CGFloat, popUp: Bool = false, menuOrder: MenuOrder = .automatic, inBar: Bool = false,
          file: StaticString, line: UInt, column: UInt, label: @escaping () -> Void) {
    if TV.isOn {
        return TVMenuButton(items: MenuItem.rows(items, whole: false), file: file, line: line, column: column) { open in
            Button(action: open, modifier: modifier, enabled: enabled, file: file, line: line, column: column, label: label)
        }
    }
    let open = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let labelHeight = remember(file: file, line: line, column: column) { mutableStateOf(CGFloat(0)) }
    let pressed = rememberCallback(file: file, line: line, column: column) { open.value = true }
    let motion = remember(file: file, line: line, column: column) { MenuMotion() }
    let anchor = remember(file: file, line: line, column: column) { NodeAnchor() }
    let mac = Mac.isOn, side = Mac.sidePadding(LocalControlSize.current)
    let track = remember(file: file, line: line, column: column) { MacMenuTrack() }
    // In a glass bar the whole capsule turns into the menu, not only this button.
    let bar = LocalBarMenuHost.current
    motion.bar = inBar || bar != nil
    motion.capsule = bar != nil
    Box(modifier.onSizeChanged { labelHeight.value = $0.height }
            .then(NodeAnchor.Element(anchor: anchor))
            // The button turns into its menu: it is gone while the menu is there.
            .graphicsLayer {
                if mac || bar != nil { return }
                let label = motion.label
                // Still dimmed after the finger is up, until the glass takes over.
                $0.alpha = min(pressed.isPressed || open.value ? 0.4 : 1, label.alpha)
                $0.scaleX = label.scale; $0.scaleY = label.scale
            }
            .clickable(pressed, enabled: enabled, role: .dropdownList)
            .then(mac && enabled ? Modifier.pointerInput("mac-menu-button") { s in
                try await s.openMacMenu(track, secondary: false, origin: { anchor.frame?.origin }) { _ in open.value = true }
            } : .empty)) {
        if let bar { SideEffect { if open.value, bar.motion.value !== motion { bar.motion.value = motion } } }
        label()
        if mac {
            return MacMenu(items: MenuItem.rows(items, whole: false), isPresented: open.binding, at: { anchor.frame.map { popUp ? .over($0, textInset: side) : .below($0) } }, track: track,
                           file: file, line: line, column: column)
        }
        if CupertinoMetrics.isGlass {
            return GlassMenu(items: items, order: menuOrder, isPresented: open.binding, motion: motion, button: {
                guard let n = bar?.anchor.layoutNode ?? anchor.layoutNode else { return (.zero, .zero) }
                var root = n
                while let p = root.parent { root = p }
                return (n.shownRect(n.frame).insetBy(dx: 0, dy: bar == nil ? -buttonPadding : 0), root.frame.size)
            }, file: file, line: line, column: column)
        }
        MenuPopup(items: MenuItem.rows(items, whole: false), isPresented: open.binding, offset: CGPoint(x: 0, y: labelHeight.value + 6),
                  file: file, line: line, column: column)
    }
}

/// The menu platter, shown at `offset` from the parent's top-leading corner while `isPresented`.
public func MenuPopup(items: [MenuItem], isPresented: some BindingConvertible<Bool>, offset: CGPoint = .zero,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = isPresented.binding
    if TV.isOn {
        let anchor = remember(file: file, line: line, column: column) { NodeAnchor() }
        Box(Modifier.size(0, 0).then(NodeAnchor.Element(anchor: anchor))) {}
        return TVMenu(items: MenuItem.rows(items, whole: false), isPresented: b, anchor: anchor, file: file, line: line, column: column)
    }
    if Mac.isOn {
        let anchor = remember(file: file, line: line, column: column) { NodeAnchor() }
        Box(Modifier.size(0, 0).then(NodeAnchor.Element(anchor: anchor))) {}
        return MacMenu(items: MenuItem.rows(items, whole: false), isPresented: b, at: { anchor.frame.map { .point(CGPoint(x: $0.minX + offset.x, y: $0.minY + offset.y)) } },
                       file: file, line: line, column: column)
    }
    if CupertinoMetrics.isGlass {
        let motion = remember(file: file, line: line, column: column) { MenuMotion() }
        return GlassMenu(items: items, isPresented: b, motion: motion, offset: offset, file: file, line: line, column: column)
    }
    let items = MenuItem.rows(items, whole: false)
    // Before iOS 26. Enter: scale 0.25 → 1 on the snappy spring, anchored toward the trigger corner. Exit: 0.18 s
    // ease-out fade + scale to 0.92.
    let presence = rememberPresence(b.wrappedValue, enter: CupertinoMotion.snappy, exit: tween(durationMillis: 180, easing: EaseOut),
                                    file: file, line: line, column: column)
    guard presence.isComposed else { return }
    let colors = LocalColorScheme.current
    let typography = LocalTypography.current
    let platter = colors.isDark ? Color(0.17, 0.17, 0.18, 0.98) : Color(0.98, 0.98, 0.98, 0.98)
    let closing = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    LaunchedEffect(b.wrappedValue, file: file, line: line, column: column) { _ in closing.value = !b.wrappedValue }
    // Finger scrub: the hovered row highlights immediately (with a selection tick when it changes).
    let hovered = remember(file: file, line: line, column: column) { mutableStateOf(-1) }
    let rowHeights = remember(file: file, line: line, column: column) { mutableStateOf([Int: CGFloat]()) }
    func row(at y: CGFloat) -> Int {
        var acc = CGFloat(6)                                   // the platter's vertical padding
        for i in items.indices {
            let hgt = rowHeights.value[i] ?? 0
            if y < acc + hgt { return i }
            acc += hgt
        }
        return -1
    }
    // For the gesture, which goes on when the open menu gets other items.
    let latest = rememberUpdatedState((items: items, row: row), file: file, line: line, column: column)
    Popup(alignment: .topStart, offset: offset, onDismissRequest: { b.wrappedValue = false }, properties: PopupProperties(focusable: true),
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
        platterModifier = platterModifier.background(platter, shape: .continuous(22))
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
                            let (items, row) = latest.value, i = row(ch.position.y)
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

/// How an iOS 26 menu comes out of its button, fitted to films of SwiftUI's (iOS 26.5): the glass grows on one spring, moves to
/// its place on a livelier one, and what's in it swells a little past its size.
final class MenuMotion {
    let size = Animatable(Float(0), converter: .float), place = Animatable(Float(0), converter: .float), swell = Animatable(Float(0), converter: .float)
    /// Closing, the glass and what's in it fade together, long before they have shrunk.
    let fade = Animatable(Float(1), converter: .float)
    let composed = mutableStateOf(false), closing = mutableStateOf(false)
    static let sizeSpec = AnimationSpec.spring(dampingRatio: 0.75, stiffness: 410, visibilityThreshold: 0.001)
    static let placeSpec = AnimationSpec.spring(dampingRatio: 0.5, stiffness: 620, visibilityThreshold: 0.001)
    static let swellSpec = AnimationSpec.spring(dampingRatio: 0.4, stiffness: 460, visibilityThreshold: 0.001)
    static let closeSpec = AnimationSpec.spring(dampingRatio: 1, stiffness: 230, visibilityThreshold: 0.001)
    static let fadeSpec = tween(durationMillis: 110, easing: LinearEasing)
    /// A bar button's menu is slower and doesn't run past its place; closing, its glass goes back to being the capsule
    /// (films of SwiftUI's, iOS 26.5).
    var bar = false, capsule = false, back = false
    static let barSizeSpec = AnimationSpec.spring(dampingRatio: 0.72, stiffness: 250, visibilityThreshold: 0.001)
    static let barPlaceSpec = AnimationSpec.spring(dampingRatio: 0.85, stiffness: 280, visibilityThreshold: 0.001)
    static let barSwellSpec = AnimationSpec.spring(dampingRatio: 0.5, stiffness: 260, visibilityThreshold: 0.001)
    static let barCloseSpec = AnimationSpec.spring(dampingRatio: 0.85, stiffness: 300, visibilityThreshold: 0.001)
    /// What the glass shrinks to and grows from.
    func start(_ button: CGRect) -> CGSize { capsule && closing.value ? button.size : Self.bubble }
    /// The bubble the menu starts as.
    static let bubble = CGSize(width: 36, height: 64)

    /// How solid the glass is.
    var shown: CGFloat { closing.value ? bar ? min(1, max(0, CGFloat(size.asState.value) * 8)) : CGFloat(fade.asState.value) : min(1, max(0, CGFloat(size.asState.value) * 4)) }
    /// The button's label goes at once, and comes back growing from half its size.
    var label: (alpha: CGFloat, scale: CGFloat) {
        let s = min(1, max(0, CGFloat(size.asState.value)))
        return closing.value ? (max(0, 1 - 2 * s), CupertinoMotion.reduceMotion ? 1 : 1 - 0.5 * s) : (max(0, 1 - 4 * s), 1)
    }

    /// The glass on its way from `button` to `menu`, its corners, and the scale of what's in it.
    func now(button: CGRect, menu: CGRect) -> (rect: CGRect, radius: CGFloat, scale: CGFloat) {
        if CupertinoMotion.reduceMotion { return (menu, MenuLook.radius, 1) }
        let s = CGFloat(size.asState.value), p = CGFloat(place.asState.value), c = CGFloat(swell.asState.value)
        func mix(_ a: CGFloat, _ b: CGFloat, _ f: CGFloat) -> CGFloat { a + (b - a) * f }
        let from = start(button)
        let w = max(1, mix(min(from.width, menu.width), menu.width, s)), h = max(1, mix(min(from.height, menu.height), menu.height, s))
        let rect = CGRect(x: mix(button.midX, menu.midX, p) - w / 2, y: mix(button.midY, menu.midY, p) - h / 2, width: w, height: h)
        if closing.value { return (rect, min(min(w, h) / 2, MenuLook.radius), w / max(1, menu.width)) }
        return (rect, min(min(w, h) / 2, MenuLook.radius + 60 * max(0, 1 - s)), mix(0.75, 1, c))
    }

    /// Where a menu of `size` goes: over its button, from the edge that is further from the middle of the screen; centered on it if there's room.
    static func rect(size: CGSize, button: CGRect, in window: CGSize, safe: EdgeInsets, bar: Bool = false, back: Bool = false) -> CGRect {
        let margin: CGFloat = 8
        var x = button.midX - size.width / 2
        // Measured at the screen's edge: 9.2 pt on an iPhone, 8 on an iPad.
        let barMargin: CGFloat = size.width < 240 ? 8 : 9.17
        // A bar button's menu goes to the screen's margin, past the button's own edge.
        if x + size.width > window.width - margin { x = (bar ? window.width - barMargin : min(button.maxX, window.width - margin)) - size.width }
        // The back button's keeps the button's own edge.
        if x < margin { x = bar && !back ? barMargin : max(button.minX, margin) }
        let y = opensUp(button, in: window) ? button.maxY - size.height : button.minY
        return CGRect(x: max(margin, min(x, window.width - margin - size.width)),
                      y: max(safe.top, min(y, window.height - safe.bottom - size.height)), width: size.width, height: size.height)
    }
    static func opensUp(_ button: CGRect, in window: CGSize) -> Bool { button.midY > window.height / 2 }
}

/// Measured on SwiftUI, iOS 26.5.
enum MenuLook {
    static let width: CGFloat = 250, radius: CGFloat = 32, padding: CGFloat = 10, gap: CGFloat = 21, row: CGFloat = 42
    /// A button's menu on a black page is 15 of 255 in the dark, a context menu's platter 25.
    static func veil(_ dark: Bool, raised: Bool = false) -> Color { dark ? raised ? Color(0.1, 0.1, 0.108, 0.9) : Color(0.066, 0.066, 0.068, 0.9) : Color(0.976, 0.976, 0.98, 0.9) }
    static func line(_ dark: Bool) -> Color { dark ? Color(1, 1, 1, 0.08) : Color(0, 0, 0, 0.08) }
    static func highlight(_ dark: Bool) -> Color { dark ? Color(1, 1, 1, 0.14) : Color(0, 0, 0, 0.064) }
    /// Behind a context menu, light and dark alike.
    static let dim = Color(23 / 255, 19 / 255, 42 / 255, 0.212)
}

/// Opening and closing a glass menu.
private func runMenu(_ motion: MenuMotion, _ visible: Bool, _ scope: TaskScope, file: StaticString, line: UInt, column: UInt) {
    LaunchedEffect(visible, file: file, line: line, column: column) { _ in
        if visible {
            motion.closing.value = false
            motion.fade.snapTo(1)
            // SwiftUI's bar button stays pressed two frames longer.
            if motion.bar { try? await Task.sleep(nanoseconds: 33_000_000); if Task.isCancelled { return } }
            motion.composed.value = true
            _ = scope.launch { await motion.place.animateTo(1, animationSpec: motion.bar ? MenuMotion.barPlaceSpec : MenuMotion.placeSpec) }
            _ = scope.launch { await motion.swell.animateTo(1, animationSpec: motion.bar ? MenuMotion.barSwellSpec : MenuMotion.swellSpec) }
            await motion.size.animateTo(1, animationSpec: motion.bar ? MenuMotion.barSizeSpec : MenuMotion.sizeSpec)
        } else if motion.composed.value {
            motion.closing.value = true
            let spec = motion.bar ? MenuMotion.barCloseSpec : MenuMotion.closeSpec
            _ = scope.launch { await motion.place.animateTo(0, animationSpec: spec) }
            _ = scope.launch { await motion.swell.animateTo(0, animationSpec: spec) }
            if motion.bar {
                await motion.size.animateTo(0, animationSpec: spec)
            } else {
                _ = scope.launch { await motion.size.animateTo(0, animationSpec: spec) }
                await motion.fade.animateTo(0, animationSpec: MenuMotion.fadeSpec)
            }
            // The page can be touched again while the label is still growing back.
            if motion.closing.value { motion.composed.value = false }
        }
    }
}

/// The open submenu: which row of the menu it came from, and that row's top in the menu.
private final class Submenu {
    /// Fitted to a film of SwiftUI's (iOS 26.5): the glass grows out of the row, the header rises faster, the menu behind fades slowly.
    let grow = Animatable(Float(0), converter: .float), lift = Animatable(Float(0), converter: .float), dim = Animatable(Float(0), converter: .float)
    let composed = mutableStateOf(false)
    static let growSpec = AnimationSpec.spring(dampingRatio: 1, stiffness: 400, visibilityThreshold: 0.001)
    static let liftSpec = AnimationSpec.spring(dampingRatio: 1, stiffness: 580, visibilityThreshold: 0.001)
    static let dimSpec = AnimationSpec.spring(dampingRatio: 1, stiffness: 100, visibilityThreshold: 0.001)
    let row = mutableStateOf(-1)
    var last = -1, top: CGFloat = 0, frame = CGRect.zero
    let motion = MenuMotion()
    init() { assumeMainActor { motion.size.snapTo(1); motion.place.snapTo(1); motion.swell.snapTo(1) } }
}

/// What a menu measures, which follows the text size and the device (SwiftUI, iOS 26.5).
struct MenuSizes {
    var width: CGFloat, padding: CGFloat = 10, gap: CGFloat = 21, row: CGFloat, size: CGFloat
    /// Where the text begins and where the check mark and symbol are centered, from the menu's leading edge: with both columns,
    /// with check marks only, with symbols only, with neither.
    var textBoth: CGFloat, textChecks: CGFloat, textIcons: CGFloat, text: CGFloat = 28, check: CGFloat, iconBoth: CGFloat, icon: CGFloat
    var trailing: CGFloat = 27, rule: CGFloat = 24, icons = true, pad = false
    static func current() -> MenuSizes {
        let type = LocalTypography.current, pad = Pad.isWide, size = pad ? type.subheadline.size : type.body.size
        let line = UIFont.systemFont(ofSize: size).lineHeight
        // Rows are about two lines of their text high: 42 at the default size, 38 on an iPad.
        let row = 2 * line + 1.5
        if pad {
            let k = size / 15
            return MenuSizes(width: 223, padding: 8, gap: 17, row: max(row, 38 * k), size: size, textBoth: 67.5 * k, textChecks: 32 * k, textIcons: 54.5 * k,
                             text: 20 * k, check: 21.5 * k, iconBoth: 45 * k, icon: 32.5 * k, trailing: 20.5, rule: 20, pad: true)
        }
        // Accessibility sizes: as wide as the screen but 16 a side, and no symbols.
        if LocalConfiguration.current.contentSizeCategory.isAccessibilityCategory {
            let t = 62 + (size - 40) * 11 / 13
            return MenuSizes(width: LocalConfiguration.current.screenWidthDp - 32, row: row, size: size, textBoth: t, textChecks: t, textIcons: 28,
                             check: 44 + (size - 40) * 9 / 13, iconBoth: 0, icon: 0, trailing: 34, icons: false)
        }
        // Measured at 14, 17 and 23 pt.
        func at(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat) -> CGFloat { size < 17 ? b + (b - a) * (size - 17) / 3 : b + (c - b) * (size - 17) / 6 }
        let check = at(25, 27, 32)
        return MenuSizes(width: 250, row: max(row, 2 * line + 1.5), size: size, textBoth: at(71, 79, 99), textChecks: check + 16.5 * size / 17,
                         textIcons: 64 * size / 17, check: check, iconBoth: at(49.5, 55, 67), icon: 40 * size / 17)
    }
}

/// The menu a bar's back button turns into.
func BackMenu(items: [MenuItem], isPresented b: Binding<Bool>, motion: MenuMotion, anchor: NodeAnchor) {
    GlassMenu(items: items, order: .fixed, isPresented: b, motion: motion, button: {
        // Not as shown: held, the button is swollen.
        guard let r = anchor.frame, let n = anchor.layoutNode else { return (.zero, .zero) }
        var root = n
        while let p = root.parent { root = p }
        return (CGRect(x: r.midX - 22, y: r.midY - 22, width: 44, height: 44), root.frame.size)
    }, file: #fileID, line: #line, column: #column)
}

/// The menu itself. With `button` (its rectangle and the window's size, both in root points) it covers the button; else it's at `offset` from its parent.
private func GlassMenu(items: [MenuItem], order: MenuOrder = .automatic, isPresented b: Binding<Bool>, motion: MenuMotion, button: (() -> (CGRect, CGSize))? = nil,
                       offset: CGPoint = .zero, file: StaticString, line: UInt, column: UInt) {
    let visible = b.wrappedValue
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let sub = remember(file: file, line: line, column: column &+ 11) { Submenu() }
    runMenu(motion, visible, scope, file: file, line: line, column: column)
    LaunchedEffect(visible, file: file, line: line, column: column &+ 12) { _ in if visible { sub.row.value = -1 } }
    guard motion.composed.value else { return }
    guard let button else {
        return Popup(alignment: .topStart, offset: offset, onDismissRequest: { b.wrappedValue = false }, properties: PopupProperties(focusable: true), file: file, line: line, column: column) {
            // No room for a second platter around a popup: submenus are sections here.
            GlassMenuPlatter(items: MenuItem.rows(MenuItem.asSections(items), whole: true),
                             isPresented: b, motion: motion, button: { CGRect(x: $0.width * 0.3, y: 0, width: 1, height: 1) },
                             file: file, line: line, column: column)
        }
    }
    // Where the button is when the menu opens: which way it goes also decides the order of the items.
    let (rect, window) = remember(file: file, line: line, column: column) { button() }
    let up = MenuMotion.opensUp(rect, in: window)
    let safe = WindowInsets.safeDrawing
    // At the top the menu may begin with the safe area, as a bar button's does.
    let insets = EdgeInsets(top: safe.top, bottom: safe.bottom + 8)
    let sizes = MenuSizes.current()
    let place = remember(file: file, line: line, column: column) { Ref(CGRect.zero) }
    let rows = MenuItem.rows(up && order == .automatic ? MenuItem.upward(items) : items, whole: true)
    let open = sub.row.value >= 0
    LaunchedEffect(open, file: file, line: line, column: column &+ 13) { _ in
        if open {
            sub.composed.value = true
            _ = scope.launch { await sub.lift.animateTo(1, animationSpec: Submenu.liftSpec) }
            _ = scope.launch { await sub.dim.animateTo(1, animationSpec: Submenu.dimSpec) }
            // SwiftUI's header starts first: the glass grows 70 ms later.
            try? await Task.sleep(nanoseconds: 70_000_000)
            if Task.isCancelled { return }
            await sub.grow.animateTo(1, animationSpec: Submenu.growSpec)
        } else if sub.composed.value {
            _ = scope.launch { await sub.lift.animateTo(0, animationSpec: Submenu.liftSpec) }
            _ = scope.launch { await sub.dim.animateTo(0, animationSpec: Submenu.growSpec) }
            await sub.grow.animateTo(0, animationSpec: Submenu.growSpec)
            if sub.row.value < 0 { sub.composed.value = false }
        }
    }
    if open { sub.last = sub.row.value }
    FullWindowOverlay(onDismissRequest: { b.wrappedValue = false }, file: file, line: line, column: column) {
        Box(Modifier.fillMaxSize().onTap { _ in b.wrappedValue = false }) {
            Box(Modifier.layout { measurable, constraints in
                let free = up ? rect.maxY - insets.top : constraints.maxH - insets.bottom - rect.minY
                // At accessibility sizes a menu stops at 520 of an 874 pt window and scrolls.
                let room = sizes.icons ? free : min(free, constraints.maxH * 0.595)
                let p = measurable.measure(Constraints(minW: 0, maxW: constraints.maxW, minH: 0, maxH: max(sizes.row * 3, room)))
                let r = MenuMotion.rect(size: CGSize(width: p.width, height: p.height), button: rect, in: CGSize(width: constraints.maxW, height: constraints.maxH), safe: insets, bar: motion.bar, back: motion.back)
                place.value = r
                return layout(constraints.maxW, constraints.maxH) { _ in p.place(x: r.minX, y: r.minY) }
            }) {
                // Under a submenu the menu steps back.
                Box(Modifier.graphicsLayer { $0.scaleX = 1 - 0.03 * CGFloat(sub.dim.asState.value); $0.scaleY = $0.scaleX; $0.transformOrigin = TransformOrigin(0.5, 0) }) {
                    GlassMenuPlatter(items: rows, isPresented: b, motion: motion, button: { _ in rect.offsetBy(dx: -place.value.minX, dy: -place.value.minY) },
                                     dim: { CGFloat(sub.dim.asState.value) }, onSubmenu: { i, top in sub.top = top; sub.row.value = i }, file: file, line: line, column: column)
                }
            }
            let i = sub.last
            if sub.composed.value, i >= 0, i < rows.count, rows[i].kind == .submenu {
                var header = rows[i]; header.kind = .back
                let content = [header, .divider] + MenuItem.rows(MenuItem.asSections(rows[i].children), whole: true)
                Box(Modifier.layout { measurable, constraints in
                    let p = measurable.measure(Constraints(minW: 0, maxW: constraints.maxW, minH: 0, maxH: max(0, constraints.maxH - insets.top - insets.bottom)))
                    // Its header lands on the row it came from, 8 pt higher (SwiftUI, iOS 26.5).
                    let y = max(insets.top, min(place.value.minY + sub.top - sizes.padding - 8, constraints.maxH - insets.bottom - p.height))
                    return layout(constraints.maxW, constraints.maxH) { _ in p.place(x: place.value.minX, y: y) }
                }) {
                    // It grows out of the row it came from, which becomes its header and rises 8 pt.
                    Box(Modifier.graphicsLayer {
                        $0.alpha = min(1, max(0, CGFloat(sub.grow.asState.value) * 6))
                        $0.translationY = 8 * (1 - CGFloat(sub.lift.asState.value))
                    }) {
                        GlassMenuPlatter(items: content, isPresented: b, motion: sub.motion, button: { CGRect(origin: .zero, size: $0) },
                                         grows: { CGFloat(sub.grow.asState.value) }, onBack: { sub.row.value = -1 }, file: file, line: line, column: column)
                    }
                }
            }
        }
    }
}

/// `button`: the button's rectangle in the platter's own points, for the platter's size.
private func GlassMenuPlatter(items: [MenuItem], isPresented b: Binding<Bool>, motion: MenuMotion, button: @escaping (CGSize) -> CGRect,
                              dim: @escaping () -> CGFloat = { 0 }, raised: Bool = false, grows: (() -> CGFloat)? = nil, onSubmenu: @escaping (Int, CGFloat) -> Void = { _, _ in }, onBack: @escaping () -> Void = {},
                              file: StaticString, line: UInt, column: UInt) {
    let colors = LocalColorScheme.current, dark = colors.isDark
    let contrast: Float = UIAccessibility.isDarkerSystemColorsEnabled ? 1 : 0
    let hovered = remember(file: file, line: line, column: column) { mutableStateOf(-1) }
    // Dark glass lights up around the finger.
    let finger = remember(file: file, line: line, column: column &+ 1) { mutableStateOf(Optional<CGPoint>.none) }
    let rows = remember(file: file, line: line, column: column) { Ref([Int: CGFloat]()) }
    let scroll = rememberScrollState(file: file, line: line, column: column)
    scroll.bounceBehavior = .basedOnSize
    let platter = remember(file: file, line: line, column: column) { Ref(CGSize(width: 1, height: 1)) }
    let sizes = MenuSizes.current()
    func now() -> (rect: CGRect, radius: CGFloat, scale: CGFloat) {
        guard let grows, !CupertinoMotion.reduceMotion else { return motion.now(button: button(platter.value), menu: CGRect(origin: .zero, size: platter.value)) }
        let full = platter.value, start = min(full.height, sizes.row + 2 * sizes.padding), h = start + (full.height - start) * grows()
        return (CGRect(x: 0, y: 0, width: full.width, height: h), min(h / 2, MenuLook.radius), 1)
    }
    func height(_ i: Int) -> CGFloat { items[i].isDivider ? sizes.gap : rows.value[i] ?? sizes.row }
    func top(_ i: Int) -> CGFloat { (0..<i).reduce(sizes.padding - scroll.value) { $0 + height($1) } }
    func row(at y: CGFloat) -> Int? {
        var end = sizes.padding - scroll.value
        for (i, item) in items.enumerated() {
            end += height(i)
            if y < end { return item.isDivider || item.isDisabled || item.kind == .header || item.kind == .controlGroup || item.kind == .palette || y < sizes.padding ? nil : i }
        }
        return nil
    }
    func select(_ i: Int) {
        switch items[i].kind {
        case .submenu: onSubmenu(i, top(i))
        case .back: onBack()
        default: b.wrappedValue = false; items[i].action()
        }
    }
    let plain = items.filter { $0.kind != .controlGroup && $0.kind != .palette }
    let hasChecks = plain.contains { $0.isChecked }, hasIcons = sizes.icons && plain.contains { $0.systemImage != nil }
    // An iPad's bar menu is a point wider than one in a list.
    let width = sizes.width + (sizes.pad && hasChecks && hasIcons ? 13 : 0) + (sizes.pad && motion.bar ? 1 : 0)
    // For the gesture, which goes on when the open menu gets other items.
    let latest = rememberUpdatedState((row: row, select: select, width: width), file: file, line: line, column: column)
    Column(Modifier.empty.width(width).onSizeChanged { platter.value = $0 }
            .drawBehind { s in
                let n = now()
                var g = GlassSpec(rect: .zero, radii: Shape.continuous(n.radius).radii(for: n.rect.size), blur: 10, refraction: min(14, n.rect.height * 0.2),
                                  bezel: 16, tint: MenuLook.veil(dark, raised: raised), saturation: 1.35, highlight: dark ? 0.2 : 0.16, dispersion: 0.05, dark: dark,
                                  highContrast: contrast, rimWidth: 1)
                g.barShadow(1.4)
                g.alpha = Float(motion.shown)
                g.adaptsToSetting = true
                s.drawGlass(g, topLeft: n.rect.origin, size: n.rect.size)
            }
            // The glass cuts off what's in it; what's in it keeps its proportions.
            .graphicsLayer { g in
                let n = now(), size = platter.value
                g.scaleX = n.rect.width / max(1, size.width); g.scaleY = n.rect.height / max(1, size.height)
                g.translationX = n.rect.midX - size.width / 2; g.translationY = n.rect.midY - size.height / 2
                g.clip = true
                g.shape = .continuous(n.radius / max(0.05, g.scaleX))
            }
            .drawBehind { s in
                guard dark, let p = finger.value, s.size.width > 0, s.size.height > 0 else { return }
                s.drawRect(Brush.radialGradient([Color(1, 1, 1, 0.13), Color(1, 1, 1, 0)], center: p, radius: 140))
            }
            .graphicsLayer { g in
                let n = now(), size = platter.value, back = 1 - 0.5 * dim()
                g.scaleX = n.scale * size.width / max(1, n.rect.width); g.scaleY = n.scale * size.height / max(1, n.rect.height)
                // A growing submenu uncovers its rows from the top: they stay where they are.
                if grows != nil { g.translationY = (size.height / 2 - n.rect.midY) * size.height / max(1, n.rect.height) }
                if motion.closing.value {
                    let s = min(1, max(0, CGFloat(motion.size.asState.value)))
                    g.alpha = (motion.bar ? max(0, 2 * s - 1) : motion.shown) * back
                    if motion.bar, s < 0.95, !CupertinoMotion.reduceMotion { g.renderEffect = BlurEffect((1 - s) * 7, (1 - s) * 7, .decal) }
                    return
                }
                let hidden = 1 - min(1, max(0, CGFloat(motion.size.asState.value)))
                g.alpha = (1 - hidden * hidden) * back
                if hidden > 0.05, !CupertinoMotion.reduceMotion { g.renderEffect = BlurEffect(hidden * 7, hidden * 7, .decal) }
            }
            .onTap { _ in }
            .semantics { $0.paneTitle = "Menu" }
            .pointerInput("menu-scrub") { s in
                try await s.awaitEachGesture { g in
                    let down = try await g.awaitFirstDown(requireUnconsumed: false)
                    let first = assumeMainActor { () -> Int? in
                        finger.value = down.position
                        return latest.value.row(down.position.y)
                    }
                    defer { assumeMainActor { hovered.value = -1; finger.value = nil } }
                    while true {
                        let e = try await g.awaitPointerEvent()
                        guard let ch = e.changes.first(where: { $0.id == down.id }) else { break }
                        if ch.isConsumed, scroll.maxValue > 0 { break }        // a scroll: nothing is chosen
                        let (row, select, width) = latest.value, inside = ch.position.x >= 0 && ch.position.x <= width
                        // Sliding to another row and letting go there chooses it (the row under the first touch chooses itself).
                        if !ch.pressed {
                            assumeMainActor { if inside, let i = row(ch.position.y), i == hovered.value, i != first { select(i) } }
                            break
                        }
                        assumeMainActor {
                            finger.value = ch.position
                            guard inside, let i = row(ch.position.y) else { hovered.value = -1; return }
                            guard hovered.value != i else { return }
                            let slid = hovered.value >= 0 || i != first
                            hovered.value = i
                            if slid { CupertinoHaptics.selection() }
                        }
                    }
                }
            }
            .verticalScroll(scroll)
            .padding(vertical: sizes.padding)) {
        for (i, item) in items.enumerated() {
            key(i) {
                if item.isDivider {
                    Box(Modifier.fillMaxWidth().height(sizes.gap).drawBehind { s in
                        s.drawRect(MenuLook.line(dark), topLeft: CGPoint(x: sizes.rule, y: (s.size.height - 1) / 2), size: CGSize(width: s.size.width - 2 * sizes.rule, height: 1))
                    }) {}
                } else if item.kind == .header {
                    Box(Modifier.fillMaxWidth().onSizeChanged { rows.value[i] = $0.height }.semantics { $0.heading() }
                            .padding(start: hasChecks ? sizes.textChecks : sizes.text, top: sizes.pad ? 4.5 : 2, end: sizes.trailing, bottom: sizes.pad ? 5 : 11)) {
                        Text(item.title, style: sizes.pad ? LocalTypography.current.caption1 : LocalTypography.current.footnote, fontWeight: .semiBold,
                             color: colors.secondaryLabel, maxLines: 1)
                    }
                } else if item.kind == .palette {
                    MenuPalette(items: item.children, onHeight: { rows.value[i] = $0 }, file: file, line: line, column: column) { c in
                        b.wrappedValue = false
                        c.action()
                    }
                } else if item.kind == .controlGroup {
                    MenuControlGroup(items: item.children, sizes: sizes, onHeight: { rows.value[i] = $0 }, file: file, line: line, column: column) { c in
                        b.wrappedValue = false
                        c.action()
                    }
                } else {
                    GlassMenuRow(item: item, sizes: sizes, hasChecks: hasChecks, hasIcons: hasIcons, isHovered: hovered.value == i, onHeight: { rows.value[i] = $0 },
                                 file: file, line: line, column: column) { select(i) }
                }
            }
        }
    }
}

/// `.palette`: symbols the same way apart from each other and from the menu's edges, 38 pt squares (measured on an iPad).
private func MenuPalette(items: [MenuItem], onHeight: @escaping (CGFloat) -> Void, file: StaticString, line: UInt, column: UInt, onSelect: @escaping (MenuItem) -> Void) {
    let colors = LocalColorScheme.current, cell: CGFloat = 38
    Box(Modifier.fillMaxWidth().onSizeChanged { onHeight($0.height) }.padding(bottom: 16)) {
        Layout(Modifier.fillMaxWidth().height(cell), content: {
            for (i, item) in items.enumerated() {
                key(i) {
                    let cb = rememberCallback(file: file, line: line, column: column) { onSelect(item) }
                    Box(Modifier.size(cell).drawBehind { s in
                            if item.isChecked || cb.isPressed { s.drawRoundRect(MenuLook.highlight(colors.isDark), size: s.size, cornerRadius: 7) }
                        }.clickable(cb, role: .button).semantics(mergeDescendants: true) { $0.contentDescription = item.title; $0.selected = item.isChecked }, contentAlignment: .center) {
                        if let image = item.systemImage { Icon(systemName: image, contentDescription: nil, pointSize: 15, tint: colors.label) }
                    }
                }
            }
        }) { ms, c in
            let ps = ms.map { $0.measure(c.loosened) }
            return layout(c.maxW, cell) { _ in
                for (i, p) in ps.enumerated() { p.placeRelative(x: c.maxW * CGFloat(i + 1) / CGFloat(ps.count + 1) - cell / 2, y: 0) }
            }
        }
    }
}

/// `ControlGroup` in a menu: its buttons side by side, symbol over title.
private func MenuControlGroup(items: [MenuItem], sizes: MenuSizes, onHeight: @escaping (CGFloat) -> Void, file: StaticString, line: UInt, column: UInt,
                              onSelect: @escaping (MenuItem) -> Void) {
    let colors = LocalColorScheme.current
    Row(Modifier.fillMaxWidth().onSizeChanged { onHeight($0.height) }.padding(horizontal: 8)) {
        for (i, item) in items.enumerated() {
            key(i) {
                let color = item.isDisabled ? colors.label.copy(alpha: 0.55) : item.role == .destructive ? colors.red : colors.label
                let cb = rememberCallback(file: file, line: line, column: column) { onSelect(item) }
                Column(Modifier.weight(1)
                        .drawBehind { s in if cb.isPressed { s.drawRoundRect(MenuLook.highlight(colors.isDark), size: s.size, cornerRadius: 22) } }
                        .clickable(cb, enabled: !item.isDisabled, role: .button)
                        .semantics(mergeDescendants: true) { if item.isChecked { $0.selected = true } }
                        .padding(top: sizes.pad ? 5 : 6.5, bottom: sizes.pad ? 9 : 8), verticalArrangement: .exactly(sizes.pad ? 3 : 3.5), horizontalAlignment: .center) {
                    Box(Modifier.height(sizes.pad ? 22 : 24), contentAlignment: .center) {
                        if let image = item.systemImage { Icon(systemName: image, contentDescription: nil, pointSize: sizes.size, tint: color) }
                    }
                    Text(item.title, style: sizes.pad ? LocalTypography.current.caption2 : LocalTypography.current.caption1, color: color, maxLines: 1)
                }
            }
        }
    }
}

/// Centers its content `x` from the leading edge, taking no room.
private func centeredAt(_ x: CGFloat) -> Modifier {
    Modifier.layout { m, c in
        let p = m.measure(Constraints(minW: 0, maxW: .infinity, minH: 0, maxH: c.maxH))
        // `placeRelative` mirrors nothing in a parent without width: mirrored by hand, about the leading edge.
        return layout(0, p.height) { scope in p.place(x: (scope.layoutDirection == .rtl ? -x : x) - p.width / 2, y: 0) }
    }
}

private func GlassMenuRow(item: MenuItem, sizes: MenuSizes, hasChecks: Bool, hasIcons: Bool, isHovered: Bool, onHeight: @escaping (CGFloat) -> Void,
                          file: StaticString, line: UInt, column: UInt, onSelect: @escaping () -> Void) {
    let colors = LocalColorScheme.current, type = LocalTypography.current
    let color = item.isDisabled ? colors.label.copy(alpha: 0.55) : item.role == .destructive ? colors.red : colors.label
    let cb = rememberCallback(file: file, line: line, column: column, onSelect)
    let k = sizes.size / (sizes.pad ? 15 : 17), lead = hasChecks ? (hasIcons ? sizes.textBoth : sizes.textChecks) : hasIcons ? sizes.textIcons : sizes.text
    let text = sizes.pad ? type.subheadline : type.body
    // A row with a subtitle keeps half a line above and below it.
    let inner = (sizes.row - UIFont.systemFont(ofSize: sizes.size).lineHeight) / 2
    let top = item.subtitle == nil ? min(10, inner) : inner, bottom = item.subtitle == nil ? top : inner - (sizes.pad ? 3 : 0)
    Row(Modifier.fillMaxWidth().heightIn(min: sizes.row).onSizeChanged { onHeight($0.height) }
            // A capsule 10 pt inside the menu's edges.
            .drawBehind { s in
                if cb.isPressed || isHovered {
                    s.drawRoundRect(MenuLook.highlight(colors.isDark), topLeft: CGPoint(x: 10, y: 0), size: CGSize(width: s.size.width - 20, height: s.size.height),
                                    cornerRadius: min(22, s.size.height / 2))
                }
            }
            .clickable(cb, enabled: !item.isDisabled, role: .button)
            .semantics(mergeDescendants: true) { if item.isChecked { $0.selected = true } }
            .padding(top: top, end: sizes.trailing, bottom: bottom),
        verticalAlignment: .center) {
        // The check mark and symbol are centered on their columns.
        Box(Modifier.width(lead), contentAlignment: .centerStart) {
            if hasChecks, item.isChecked {
                Box(centeredAt(sizes.check)) {
                    Icon(systemName: "checkmark", contentDescription: nil, pointSize: 13 * sizes.size / 17, weight: .semibold, tint: color)
                }
            }
            if hasIcons, let image = item.systemImage {
                Box(centeredAt(hasChecks ? sizes.iconBoth : sizes.icon)) {
                    Icon(systemName: image, contentDescription: nil, pointSize: sizes.size, tint: color)
                }
            }
        }
        Column(Modifier.weight(1), verticalArrangement: .exactly(sizes.pad ? 2 : 2.5)) {
            Text(item.title, style: text, fontWeight: item.kind == .back ? .semiBold : nil, color: color)
            if let subtitle = item.subtitle { Text(subtitle, style: type.footnote, color: colors.secondaryLabel) }
        }
        if item.kind == .submenu || item.kind == .back {
            Icon(systemName: item.kind == .back ? "chevron.down" : "chevron.right", contentDescription: nil, pointSize: 14 * k, weight: .semibold, tint: color)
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

private extension PointerInputScope {
    /// A long press on a context menu, also over something clickable inside, which then gets no click. It watches in the Initial pass,
    /// before what is inside; a tap and a drag go on as if it were not there. A long press inside keeps the press.
    func detectContextMenuPress(_ onLongPress: @escaping () -> Void) async throws {
        try await awaitEachGesture { g in
            let down = try await g.awaitFirstDown(requireUnconsumed: false, pass: .initial)
            if down.isConsumed { return }
            _ = try await g.awaitPointerEvent(.main)        // what is inside has had the down
            if down.longPressWaits { return }
            down.longPressWaits = true
            down.consume()                                  // not for what is around
            do {
                try await g.withTimeout(g.viewConfiguration.longPressTimeoutMillis) { s in
                    while true {
                        let e = try await s.awaitPointerEvent(.initial)
                        guard let c = e.changes.first(where: { $0.id == down.id }), c.pressed, !c.isConsumed,
                              !c.isOutOfBounds(s.size, extendedTouchPadding: s.extendedTouchPadding),
                              hypot(c.position.x - down.position.x, c.position.y - down.position.y) <= s.viewConfiguration.touchSlop else { return }
                        // Taken by a scroll container, or by a drag inside.
                        if try await s.awaitPointerEvent(.final).changes.contains(where: { $0.isConsumed }) { return }
                    }
                }
            } catch is PointerEventTimeoutCancellationException {
                onLongPress()
                // What is inside sees these consumed, so its press is cancelled.
                while true {
                    let e = try await g.awaitPointerEvent(.initial)
                    for c in e.changes { c.consume() }
                    if !e.changes.contains(where: { $0.pressed }) { return }
                }
            }
        }
    }
}

/// On the Mac a right click opens the menu at the pointer and nothing is lifted.
/// SwiftUI's `.contextMenu { … }`: long-press lifts the content (scale 1.03, haptic) and opens the menu
/// below it. With `preview:`, the lifted content is replaced by a custom preview composable rendered in a
/// rounded card (`continuous(20)`, shadow 24, scale 0.94 → 1.0 spring) above the action platter, as
/// `UIContextMenuConfiguration`'s `previewProvider`.
public func ContextMenu(items: [MenuItem], modifier: Modifier = .empty, preview: (() -> Void)? = nil,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    if TV.isOn { return TVContextMenu(items: MenuItem.rows(items, whole: false), modifier: modifier, file: file, line: line, column: column, content: content) }
    if Mac.isOn { return MacContextMenu(items: MenuItem.rows(items, whole: false), modifier: modifier, file: file, line: line, column: column, content: content) }
    if let preview, CupertinoMetrics.isGlass {
        return GlassContextMenu(items: items, modifier: modifier, preview: preview, file: file, line: line, column: column, content: content)
    }
    let colors = LocalColorScheme.current
    let open = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let size = remember(file: file, line: line, column: column) { mutableStateOf(CGSize(width: 1, height: 0)) }
    let lift = animateValueAsState(Float(open.value ? 1 : 0), converter: .float, animationSpec: CupertinoMotion.alert,
                                   file: file, line: line, column: column)
    Box(modifier.onSizeChanged { size.value = $0 }
            .graphicsLayer { $0.scaleX = 1 + 0.04 * CGFloat(lift.value); $0.scaleY = 1 + 0.04 * CGFloat(lift.value) }
            .pointerInput("context-menu") { s in
                try await s.detectContextMenuPress {
                    CupertinoHaptics.impact(.medium)
                    open.value = true
                }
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
                Popup(alignment: .topStart, offset: .zero, onDismissRequest: { open.value = false }, properties: PopupProperties(focusable: true),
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
                  file: file, line: line, column: column &+ 1)
    }
}

/// A context menu with a preview (iOS 26.5): the page dims, the preview stands centered where the view was, kept on the screen,
/// and the menu 16 pt under it.
private func GlassContextMenu(items: [MenuItem], modifier: Modifier, preview: @escaping () -> Void,
                              file: StaticString, line: UInt, column: UInt, content: @escaping () -> Void) {
    let open = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let motion = remember(file: file, line: line, column: column) { MenuMotion() }
    let anchor = remember(file: file, line: line, column: column) { NodeAnchor() }
    let source = remember(file: file, line: line, column: column) { Ref(CGRect.zero) }
    let menu = remember(file: file, line: line, column: column) { Ref(CGPoint.zero) }
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let visible = open.value
    func show() {
        if let n = anchor.layoutNode { source.value = n.shownRect(n.frame) }
        open.value = true
    }
    runMenu(motion, visible, scope, file: file, line: line, column: column &+ 1)
    Box(modifier.then(NodeAnchor.Element(anchor: anchor))
            .graphicsLayer { $0.alpha = motion.composed.value ? 0 : 1 }
            .pointerInput("context-menu") { s in
                try await s.detectContextMenuPress {
                    CupertinoHaptics.impact(.medium)
                    assumeMainActor { show() }
                }
            }
            .semantics { $0.onLongClick(label: "Show menu") { show(); return true } }) {
        content()
        if motion.composed.value {
            let safe = WindowInsets.safeDrawing
            FullWindowOverlay(onDismissRequest: { open.value = false }, file: file, line: line, column: column &+ 2) {
                Box(Modifier.fillMaxSize().drawBehind { s in s.drawRect(MenuLook.dim.copy(alpha: MenuLook.dim.alpha * Float(motion.shown))) }
                        .onTap { _ in open.value = false }) {
                    Layout(Modifier.fillMaxSize(), content: {
                        Box(Modifier.graphicsLayer {
                            let p = CGFloat(motion.place.asState.value)
                            $0.alpha = motion.shown
                            $0.scaleX = CupertinoMotion.reduceMotion ? 1 : 0.85 + 0.15 * p; $0.scaleY = $0.scaleX
                        }) {
                            Box(Modifier.shadow(40, shape: .continuous(32), color: Color(0, 0, 0, 0.7)).clip(.continuous(32))
                                    .clickable(interactionSource: nil, indication: nil, role: .button) { open.value = false }) { preview() }
                        }
                        GlassMenuPlatter(items: MenuItem.rows(MenuItem.asSections(items), whole: true), isPresented: open.binding, motion: motion,
                                         button: { CGRect(x: $0.width / 2 - 18, y: 0, width: 36, height: 1) }, raised: true, file: file, line: line, column: column)
                    }) { measurables, c in
                        let loose = Constraints(minW: 0, maxW: max(0, c.maxW - 16), minH: 0, maxH: max(0, c.maxH - safe.top - safe.bottom))
                        let m = measurables[1].measure(loose)
                        let p = measurables[0].measure(Constraints(minW: 0, maxW: loose.maxW, minH: 0, maxH: max(0, loose.maxH - m.height - 16)))
                        let at = source.value
                        func inside(_ x: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { max(lo, min(x, hi)) }
                        let y = inside(at.midY - p.height / 2, safe.top, c.maxH - safe.bottom - m.height - 16 - p.height)
                        menu.value = CGPoint(x: inside(at.midX - m.width / 2, 8, c.maxW - 8 - m.width), y: y + p.height + 16)
                        return layout(c.maxW, c.maxH) { _ in
                            p.place(x: inside(at.midX - p.width / 2, 8, c.maxW - 8 - p.width), y: y)
                            m.place(x: menu.value.x, y: menu.value.y)
                        }
                    }
                }
            }
        }
    }
}
#endif
