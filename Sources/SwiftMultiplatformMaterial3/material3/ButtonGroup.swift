/*
 * Copyright 2024 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. `weight`, `animateWidth` and `align` of the scope are modifiers named after the group, as Swift has no scoped extensions.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Buttons in a row that share their width: the one being pressed grows, its neighbours give way. What doesn't fit goes to a menu.
public func ButtonGroup(overflowIndicator: @escaping (ButtonGroupMenuState) -> Void, modifier: Modifier = .empty, expandedRatio: Float = ButtonGroupDefaults.ExpandedRatio,
                        horizontalArrangement: Arrangement = ButtonGroupDefaults.HorizontalArrangement, verticalAlignment: VAlign = .top,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping (ButtonGroupScope) -> Void) {
    restartable(siteKey(file, line, column), [SameFunction(overflowIndicator), modifier, expandedRatio, horizontalArrangement, verticalAlignment, SameFunction(content)]) {
        let scope = ButtonGroupScope()
        content(scope)
        let items = scope.items
        let menu = remember(file: file, line: line, column: column) { ButtonGroupMenuState() }, visible = remember(file: file, line: line, column: column) { mutableStateOf(0) }
        Layout(modifier, contents: [
            { for (i, item) in items.enumerated() { key(i) { item.content() } } },
            {
                Box {
                    overflowIndicator(menu)
                    DropdownMenu(expanded: menu.isShowing, onDismissRequest: { menu.dismiss() }) {
                        for i in min(visible.value, items.count)..<items.count { key(i) { items[i].menu(menu) } }
                    }
                }
            },
        ], file: file, line: line, column: column, measurePolicy: { s, m, c in measureButtonGroup(s, m[0], m[1], c, visible, horizontalArrangement, verticalAlignment, expandedRatio) })
    }
}

public enum ButtonGroupDefaults {
    /// How much wider the pressed button gets.
    public static let ExpandedRatio: Float = 0.15
    public static let HorizontalArrangement = Arrangement.spacedBy(12), ConnectedSpaceBetween: CGFloat = 2
    private typealias T = ConnectedButtonGroupSmallTokens
    /// More than any button is high: such corners shrink to half of it.
    private static let full: CGFloat = 10000
    private static func leading(_ inner: CGFloat) -> Shape { .rounded(topStart: full, topEnd: inner, bottomEnd: inner, bottomStart: full) }
    private static func trailing(_ inner: CGFloat) -> Shape { .rounded(topStart: inner, topEnd: full, bottomEnd: full, bottomStart: inner) }
    public static var connectedLeadingButtonShape: Shape { leading(T.innerCornerCornerSize) }
    public static var connectedLeadingButtonPressShape: Shape { leading(T.pressedInnerCornerCornerSize) }
    public static var connectedTrailingButtonShape: Shape { trailing(T.innerCornerCornerSize) }
    public static var connectedTrailingButtonPressShape: Shape { trailing(T.pressedInnerCornerCornerSize) }
    public static var connectedMiddleButtonPressShape: Shape { .rounded(T.pressedInnerCornerCornerSize) }
    public static let connectedButtonCheckedShape: Shape = .circle

    // For toggle buttons that sit together as one: the first, those in between and the last.
    public static func connectedLeadingButtonShapes(shape: Shape = ButtonGroupDefaults.connectedLeadingButtonShape, pressedShape: Shape = ButtonGroupDefaults.connectedLeadingButtonPressShape,
                                                      checkedShape: Shape = ButtonGroupDefaults.connectedButtonCheckedShape) -> ToggleButtonShapes { ToggleButtonShapes(shape: shape, pressedShape: pressedShape, checkedShape: checkedShape) }
    public static func connectedMiddleButtonShapes(shape: Shape = ShapeDefaults.Small, pressedShape: Shape = ButtonGroupDefaults.connectedMiddleButtonPressShape,
                                                      checkedShape: Shape = ButtonGroupDefaults.connectedButtonCheckedShape) -> ToggleButtonShapes { ToggleButtonShapes(shape: shape, pressedShape: pressedShape, checkedShape: checkedShape) }
    public static func connectedTrailingButtonShapes(shape: Shape = ButtonGroupDefaults.connectedTrailingButtonShape, pressedShape: Shape = ButtonGroupDefaults.connectedTrailingButtonPressShape,
                                                      checkedShape: Shape = ButtonGroupDefaults.connectedButtonCheckedShape) -> ToggleButtonShapes { ToggleButtonShapes(shape: shape, pressedShape: pressedShape, checkedShape: checkedShape) }

    /// The button that opens the menu with what didn't fit.
    public static func OverflowIndicator(_ menu: ButtonGroupMenuState, modifier: Modifier = .empty, enabled: Bool = true, shape: Shape? = nil, colors: IconButtonColors? = nil,
                                         interactionSource: MutableInteractionSource? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [menu, modifier, enabled, shape as Any, colors as Any, interactionSource as Any]) {
            TooltipBox(positionProvider: TooltipDefaults.rememberTooltipPositionProvider(.above, file: file, line: line, column: column), tooltip: { t in t.PlainTooltipInternal(composeString("m3c_button_group_more_options", "More options")) },
                       state: rememberTooltipState(file: file, line: line, column: column), file: file, line: line, column: column) {
                FilledIconButton(onClick: { if menu.isShowing { menu.dismiss() } else { menu.show() } }, modifier: modifier, enabled: enabled, shape: shape, colors: colors, interactionSource: interactionSource,
                                 file: file, line: line, column: column) {
                    Icon(imageVector: MaterialIcons.moreVert, contentDescription: composeString("m3c_button_group_more_options", "More options"))
                }
            }
        }
    }
}

public final class ButtonGroupMenuState {
    private let showing: MutableState<Bool>
    public init(initialIsShowing: Bool = false) { showing = mutableStateOf(initialIsShowing) }
    public var isShowing: Bool { showing.value }
    public func dismiss() { showing.value = false }
    public func show() { showing.value = true }
}

/// Collects what is in the group.
public final class ButtonGroupScope {
    struct Item { let content: () -> Void, menu: (ButtonGroupMenuState) -> Void }
    var items: [Item] = []

    public func clickableItem(onClick: @escaping () -> Void, label: String, icon: (() -> Void)? = nil, weight: Float = .nan, enabled: Bool = true) {
        add(label, icon, weight, enabled, onClick) { m, source, padding, content in
            Button(onClick: onClick, modifier: m, enabled: enabled, contentPadding: padding, interactionSource: source, content: content)
        }
    }
    public func toggleableItem(checked: Bool, label: String, onCheckedChange: @escaping (Bool) -> Void, icon: (() -> Void)? = nil, weight: Float = .nan, enabled: Bool = true) {
        add(label, icon, weight, enabled, { onCheckedChange(!checked) }) { m, source, padding, content in
            ToggleButton(checked: checked, onCheckedChange: onCheckedChange, modifier: m, enabled: enabled, contentPadding: padding, interactionSource: source, content: content)
        }
    }
    /// Anything else, and what stands for it in the menu.
    public func customItem(buttonGroupContent: @escaping () -> Void, menuContent: @escaping (ButtonGroupMenuState) -> Void) { items.append(Item(content: buttonGroupContent, menu: menuContent)) }

    private func add(_ label: String, _ icon: (() -> Void)?, _ weight: Float, _ enabled: Bool, _ click: @escaping () -> Void,
                     _ button: @escaping (Modifier, MutableInteractionSource, EdgeInsets, @escaping () -> Void) -> Void) {
        precondition(weight.isNaN || weight > 0, "invalid weight \(weight); must be greater than zero or NaN")
        customItem(buttonGroupContent: {
            let source = remember { MutableInteractionSource() }, padding = icon != nil ? ButtonDefaults.ButtonWithIconContentPadding : ButtonDefaults.ContentPadding
            var m = Modifier.empty.animateButtonGroupWidth(source, compressionLimit: padding.right)
            if !weight.isNaN { m = m.buttonGroupWeight(weight) }
            button(m, source, padding) {
                if let icon { icon(); Spacer(Modifier.empty.size(ButtonDefaults.IconSpacing, ButtonDefaults.IconSpacing)) }
                Text(label, overflow: .visible, softWrap: false, maxLines: 1)
            }
        }, menuContent: { state in
            DropdownMenuItem(text: { Text(label) }, onClick: { click(); state.dismiss() }, leadingIcon: icon, enabled: enabled)
        })
    }
}

public extension Modifier {
    /// ButtonGroupScope.weight: a share of the room that is left, for an item of a ButtonGroup.
    __consuming func buttonGroupWeight(_ weight: Float) -> Modifier {
        precondition(weight > 0, "invalid weight \(weight); must be greater than zero")
        return then(ButtonGroupElement(weight: min(weight, .greatestFiniteMagnitude)))
    }
    /// ButtonGroupScope.animateWidth: grows while `source` is pressed. `compressionLimit` is how much its neighbours may take from it.
    __consuming func animateButtonGroupWidth(_ source: InteractionSource, compressionLimit: CGFloat = ButtonDefaults.ContentPadding.right) -> Modifier {
        then(EnlargeOnPressElement(source: source, spec: MotionSchemeKeyTokens.fastSpatial, limit: compressionLimit))
    }
    /// ButtonGroupScope.align
    __consuming func buttonGroupAlign(_ alignment: VAlign) -> Modifier { then(ButtonGroupAlignElement(alignment: alignment)) }
}

struct ButtonGroupParentData {
    var weight: Float = 0, pressed: Animatable<Float>?, alignment: VAlign?, compressionLimit: CGFloat = 0
}
private struct ButtonGroupElement: ModifierNodeElement {
    let weight: Float
    func create() -> ButtonGroupNode { ButtonGroupNode(weight) }
    func update(_ n: ButtonGroupNode) { if n.weight != weight { n.weight = weight; n.invalidateParentData() } }
}
private final class ButtonGroupNode: ModifierNode, ParentDataModifierNode {
    var weight: Float
    init(_ w: Float) { weight = w }
    func modifyParentData(_ d: Any?) -> Any? { var p = d as? ButtonGroupParentData ?? ButtonGroupParentData(); p.weight = weight; return p }
}
private struct ButtonGroupAlignElement: ModifierNodeElement {
    let alignment: VAlign
    func create() -> ButtonGroupAlignNode { ButtonGroupAlignNode(alignment) }
    func update(_ n: ButtonGroupAlignNode) { if n.alignment != alignment { n.alignment = alignment; n.invalidateParentData() } }
}
private final class ButtonGroupAlignNode: ModifierNode, ParentDataModifierNode {
    var alignment: VAlign
    init(_ a: VAlign) { alignment = a }
    func modifyParentData(_ d: Any?) -> Any? { var p = d as? ButtonGroupParentData ?? ButtonGroupParentData(); p.alignment = alignment; return p }
}
private struct EnlargeOnPressElement: ModifierNodeElement {
    let source: InteractionSource, spec: AnimationSpec, limit: CGFloat
    static func == (a: Self, b: Self) -> Bool { a.source === b.source && areEqual(a.spec, b.spec) && a.limit == b.limit }
    func create() -> EnlargeOnPressNode { EnlargeOnPressNode(source, spec, limit) }
    func update(_ n: EnlargeOnPressNode) {
        n.spec = spec
        if n.source !== source { n.stop(); n.source = source; n.listen() }
        if n.limit != limit { n.limit = limit; n.invalidateParentData() }
    }
}
private final class EnlargeOnPressNode: ModifierNode, ParentDataModifierNode {
    var source: InteractionSource, spec: AnimationSpec, limit: CGFloat
    private let pressed = Animatable<Float>(0, converter: .float)
    private var token: Int?, presses: [ObjectIdentifier] = [], release: Task<Void, Never>?
    init(_ s: InteractionSource, _ a: AnimationSpec, _ l: CGFloat) { source = s; spec = a; limit = l }
    override func onAttach() { listen() }
    override func onDetach() { stop() }
    func stop() { if let token { source.removeObserver(token) }; token = nil }
    func listen() {
        token = source.addObserver { [weak self] i in
            guard let self else { return }
            let was = !self.presses.isEmpty
            switch i {
            case let p as PressInteraction.Press: self.presses.append(ObjectIdentifier(p))
            case let r as PressInteraction.Release: self.presses.removeAll { $0 == ObjectIdentifier(r.press) }
            case let c as PressInteraction.Cancel: self.presses.removeAll { $0 == ObjectIdentifier(c.press) }
            default: return
            }
            if was != !self.presses.isEmpty { self.animate(!was) }
        }
    }
    /// A short tap still shows: the button first grows most of the way.
    private func animate(_ down: Bool) {
        release?.cancel(); release = nil
        let pressed = pressed, spec = spec
        if down { coroutineScope.launch { await pressed.animateTo(1, animationSpec: spec) }; return }
        release = coroutineScope.launch {
            let start = await withFrameMillis()
            while pressed.asState.untrackedValue <= 0.75, !Task.isCancelled { if await withFrameMillis() - start > 1000 { break } }
            if !Task.isCancelled { await pressed.animateTo(0, animationSpec: spec) }
        }
    }
    func modifyParentData(_ d: Any?) -> Any? {
        var p = d as? ButtonGroupParentData ?? ButtonGroupParentData()
        p.pressed = pressed; p.compressionLimit = limit
        return p
    }
}

/// ButtonGroupMeasurePolicy, in whole pixels like the original.
private func measureButtonGroup(_ scope: MeasureScope, _ content: [Measurable], _ overflow: [Measurable], _ c: Constraints, _ visible: MutableState<Int>,
                                _ arrangement: Arrangement, _ alignment: VAlign, _ ratio: Float) -> MeasureResult {
    let s = scope.density, none = Int.max / 4
    func px(_ v: CGFloat) -> Int { v.isFinite ? Int((v * s).rounded()) : none }
    func pt(_ v: Int) -> CGFloat { CGFloat(v) / s }
    let spacing = px(arrangement.spacing), maxW = px(c.maxW), minW = px(c.minW), data = content.map { $0.parentData as? ButtonGroupParentData ?? ButtonGroupParentData() }
    var widths = [Int](repeating: 0, count: content.count), fixed = 0, total: Float = 0, weighted = 0
    for (i, m) in content.enumerated() {
        if data[i].weight > 0 { total += data[i].weight; weighted += 1; continue }
        let w = px(m.maxIntrinsicWidth(c.maxH))
        widths[i] = w; fixed += w + min(spacing, max(0, maxW - fixed - w))
    }
    if weighted > 0 {
        let left = max(0, (maxW != none ? maxW : minW) - fixed - spacing * (weighted - 1)), unit = Float(left) / total
        let shares = data.map { Int((unit * $0.weight + 0.5).rounded(.down)) }
        var rest = left - zip(shares, data).reduce(0) { $0 + ($1.1.weight > 0 ? $1.0 : 0) }
        for i in content.indices where data[i].weight > 0 { let one = rest.signum(); rest -= one; widths[i] = max(0, shares[i] + one) }
    }
    let wanted = widths.reduce(0, +) + spacing * (content.count - 1)
    var shown = content.count, main = wanted, shownSpace = 0, extra: [Placeable] = []
    if wanted > maxW {
        let more = overflow.map { px($0.maxIntrinsicWidth(c.maxH)) }.max() ?? 0
        var room = maxW - more
        main = more; shown = 0
        while shown < widths.count, widths[shown] <= room { main += widths[shown]; shownSpace += widths[shown]; room -= widths[shown] + spacing; shown += 1 }
        main += spacing * shown; shownSpace += spacing * shown
        extra = overflow.map { $0.measure(Constraints(minW: 0, maxW: max(0, pt(room + more)), minH: 0, maxH: c.maxH)) }
    }
    if visible.untrackedValue != shown { visible.value = shown }
    if content.count > 1 {
        for i in 0..<shown {
            guard let p = data[i].pressed?.asState.value, p != 0 else { continue }
            func limit(_ j: Int) -> Float { Float(data[j].compressionLimit * s) }
            func grow(_ most: Float) -> Int { Int((p * most + 0.5).rounded(.down)) }
            var by = 0
            if i > 0, i < shown - 1 {
                let g = grow(min(ratio * Float(widths[i]) / 2, limit(i - 1), limit(i + 1))), l = min(g, widths[i - 1]), r = min(g, widths[i + 1])
                widths[i - 1] -= l; widths[i + 1] -= r; by = l + r
            } else {
                let j = i == 0 ? 1 : i - 1
                by = min(grow(min(ratio * Float(widths[i]), limit(j))), widths[j]); widths[j] -= by
            }
            widths[i] += by
        }
    }
    let placed = (0..<shown).map { content[$0].measure(Constraints(minW: pt(max(0, widths[$0])), maxW: pt(max(0, widths[$0])), minH: c.minH, maxH: c.maxH)) }
    let width = max(max(0, main), minW), xs = arrangement.arrange(pt(width), widths[..<shown].map(pt)), height = placed.map(\.height).max() ?? c.minH
    return scope.layout(pt(width), height) { _ in
        for (i, item) in placed.enumerated() { item.placeRelative(x: PixelGrid.round(xs[i]), y: (data[i].alignment ?? alignment).offset(height - item.height)) }
        for item in extra { item.placeRelative(x: pt(shownSpace), y: alignment.offset(height - item.height)) }
    }
}
#endif
