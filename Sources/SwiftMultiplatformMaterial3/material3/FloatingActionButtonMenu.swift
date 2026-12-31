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
// Modified for SwiftMultiplatform: translated to Swift. The items learn from their column, not from a ruler, when it is their turn.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A floating button that opens into a column of actions, one after the other from the button up.
public func FloatingActionButtonMenu(expanded: Bool, button: @escaping () -> Void, modifier: Modifier = .empty, horizontalAlignment: HAlign = .end,
                                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping (FloatingActionButtonMenuScope) -> Void) {
    restartable(siteKey(file, line, column), [expanded, SameClosure(f: button), modifier, horizontalAlignment, SameFunction(content)]) {
        let buttonHeight = remember(file: file, line: line, column: column) { mutableStateOf(CGFloat(0)) }
        let requester = remember(file: file, line: line, column: column &+ 1) { FocusRequester() }
        Layout(modifier.padding(horizontal: 16), file: file, line: line, column: column, content: {
            itemColumn(Modifier.empty.focusRequester(requester), expanded, horizontalAlignment, buttonHeight, content)
            // With a keyboard the focus goes from the menu button on to the first item at the top.
            Box(Modifier.empty.onKeyEvent { e in
                guard expanded, e.type == .keyDown, (e.key == .Tab && !e.isShiftPressed) || e.key == .DirectionDown || e.key == .NumPadDirectionDown else { return false }
                _ = requester.requestFocus()
                return true
            }, content: button)
        }) { (scope: MeasureScope, m: [Measurable], c: Constraints) in
            // The button first here: the column leaves room for it.
            let b = m[1].measure(c), below = PixelGrid.dimension(FabMenuButtonPaddingBottom)
            if buttonHeight.untrackedValue != b.height { buttonHeight.value = b.height }
            let items = m[0].measure(c), rtl = scope.layoutDirection == .rtl
            let width = min(max(b.width, items.width), c.maxW), height = min(max(b.height + below, items.height), c.maxH)
            func x(_ p: Placeable) -> CGFloat { let v = horizontalAlignment.offset(width - p.width); return rtl ? width - p.width - v : v }
            return scope.layout(width, height) { _ in
                items.place(x: x(items), y: 0)
                b.place(x: x(b), y: height - b.height - below)
            }
        }
    }
}

private func itemColumn(_ modifier: Modifier, _ expanded: Bool, _ alignment: HAlign, _ buttonHeight: MutableState<CGFloat>, _ content: @escaping (FloatingActionButtonMenuScope) -> Void) {
    let scrolls = remember { mutableStateOf(false) }, limit = remember { Box_(CGFloat.infinity) }
    let shown = remember { ShownItems() }, tasks = rememberCoroutineScope(), scope = remember(EqualKey(alignment)) { FloatingActionButtonMenuScope(horizontalAlignment: alignment) }
    var stagger = MotionSchemeKeyTokens.slowEffects
    // A small threshold, so that the last item doesn't come late.
    if case let .spring(damping, stiffness, _) = stagger { stagger = .spring(dampingRatio: damping, stiffness: stiffness, visibilityThreshold: 1) }
    var m = modifier.clipToBounds().semantics { $0.isTraversalGroup = true; $0.traversalIndex = -0.9 }.layout { measurable, c in
        limit.value = c.maxH
        let p = measurable.measure(c)
        return SwiftMultiplatform.layout(p.width, p.height) { _ in p.place(x: 0, y: 0) }
    }
    let scroll = rememberScrollState()
    if scrolls.value { m = m.verticalScroll(scroll, enabled: expanded) }
    Layout(m, content: { content(scope) }) { (measure: MeasureScope, items: [Measurable], c: Constraints) in
        let target: Float = expanded ? Float(items.count) : 0, now = shown.count(target, stagger, tasks)
        let placed = items.map { $0.measure(c) }, gap = PixelGrid.dimension(FabMenuBaselineTokens.listItemBetweenSpace), width = placed.map(\.width).max() ?? 0
        let nodes = items.map { $0.parentData as? MenuItemNode }
        let button = buttonHeight.value, bottom = button > 0 ? button + PixelGrid.dimension(FabMenuButtonPaddingBottom) + PixelGrid.dimension(FabMenuBaselineTokens.closeButtonBetweenSpace) : 0
        for (i, n) in nodes.enumerated() { n?.show(i >= items.count - now) }
        let any = nodes.contains { $0?.isVisible != false }
        let height = any ? placed.reduce(0) { $0 + $1.height } + gap * CGFloat(max(0, items.count - 1)) + bottom : 0
        if scrolls.untrackedValue != (height > limit.value) { scrolls.value = height > limit.value }
        let rtl = measure.layoutDirection == .rtl
        return measure.layout(width, height) { _ in
            var y: CGFloat = 0
            for p in placed { let v = alignment.offset(width - p.width); p.place(x: rtl ? width - p.width - v : v, y: y); y += p.height + gap }
        }
    }
}
private final class Box_<T> { var value: T; init(_ v: T) { value = v } }
/// How many items have had their turn.
private final class ShownItems {
    private var anim: Animatable<Float>?
    func count(_ target: Float, _ spec: AnimationSpec, _ tasks: TaskScope) -> Int {
        guard let anim else { let a = Animatable<Float>(target, converter: .float); self.anim = a; return Int(a.value) }
        if anim.targetValue != target {
            tasks.launch { await anim.animateTo(target, animationSpec: spec) }
        }
        return Int(anim.value)
    }
}

public final class FloatingActionButtonMenuScope {
    public let horizontalAlignment: HAlign
    init(horizontalAlignment: HAlign) { self.horizontalAlignment = horizontalAlignment }

    /// One action. It fades and grows in when its turn comes.
    public func FloatingActionButtonMenuItem(onClick: @escaping () -> Void, text: @escaping () -> Void, icon: @escaping () -> Void, modifier: Modifier = .empty, containerColor: Color? = nil, contentColor: Color? = nil,
                                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [self, SameClosure(f: onClick), SameClosure(f: text), SameClosure(f: icon), modifier, containerColor as Any, contentColor as Any]) {
            let container = containerColor ?? MaterialThemeValues.colorScheme.primaryContainer, state = remember(file: file, line: line, column: column) { MenuItemState() }, alignment = self.horizontalAlignment
            typealias T = FabMenuBaselineTokens
            CompositionLocalProvider(LocalMinimumInteractiveComponentSize.provides(0), file: file, line: line, column: column) {
                Surface(onClick: onClick, modifier: modifier.then(MenuItemElement(state: state, effects: MotionSchemeKeyTokens.fastEffects, spatial: MotionSchemeKeyTokens.fastSpatial)).layout { measurable, c in
                    let p = measurable.measure(c)
                    return SwiftMultiplatform.layout(p.width, p.height) { _ in if state.alpha.value != 0 { p.place(x: 0, y: 0) } }
                }.graphicsLayer { $0.alpha = CGFloat(state.alpha.value) }, shape: T.listItemContainerShape(MaterialThemeValues.shapes), color: container, contentColor: contentColor ?? contentColorFor(container)) {
                    Row(Modifier.empty.layout { measurable, c in
                        let p = measurable.measure(c), width = PixelGrid.round(p.width * CGFloat(max(state.width.value, 0)))
                        return SwiftMultiplatform.layout(width, p.height) { s in
                            let v = alignment.offset(width - p.width)
                            p.place(x: s.layoutDirection == .rtl ? width - p.width - v : v, y: 0)
                        }
                    }.sizeIn(minWidth: T.listItemContainerHeight, minHeight: T.listItemContainerHeight).paddingRelative(EdgeInsets(left: T.listItemLeadingSpace, right: T.listItemTrailingSpace)),
                        horizontalArrangement: .spacedBy(T.listItemIconLabelSpace, alignment: HAlign.center), verticalAlignment: .center) {
                        icon()
                        ProvideTextStyle(MaterialThemeValues.typography.titleMedium, content: text)
                    }
                }
            }
        }
    }
}
private final class MenuItemState {
    let alpha = Animatable<Float>(0, converter: .float), width = Animatable<Float>(0, converter: .float)
    var known = false
}
private struct MenuItemElement: ModifierNodeElement {
    let state: MenuItemState, effects: AnimationSpec, spatial: AnimationSpec
    static func == (a: Self, b: Self) -> Bool { a.state === b.state && areEqual(a.effects, b.effects) && areEqual(a.spatial, b.spatial) }
    func create() -> MenuItemNode { MenuItemNode(state, effects, spatial) }
    func update(_ n: MenuItemNode) { n.state = state; n.effects = effects; n.spatial = spatial }
}
private final class MenuItemNode: ModifierNode, ParentDataModifierNode, SemanticsModifierNode {
    var state: MenuItemState, effects: AnimationSpec, spatial: AnimationSpec
    init(_ s: MenuItemState, _ e: AnimationSpec, _ m: AnimationSpec) { state = s; effects = e; spatial = m }
    func modifyParentData(_ d: Any?) -> Any? { self }
    var isVisible: Bool { state.alpha.value != 0 }
    // A hidden item can't be reached.
    var shouldClearDescendantSemantics: Bool { !isVisible }
    func applySemantics(_ receiver: SemanticsPropertyReceiver) {}
    func show(_ on: Bool) {
        let target: Float = on ? 1 : 0, s = state, effects = effects, spatial = spatial
        if !s.known { s.known = true; if on { MainActor.assumeIsolated { s.alpha.snapTo(1); s.width.snapTo(1) } }; return }
        if s.alpha.targetValue != target { coroutineScope.launch { await s.alpha.animateTo(target, animationSpec: effects) } }
        if s.width.targetValue != target { coroutineScope.launch { await s.width.animateTo(target, animationSpec: spatial) } }
    }
}

/// A floating button that turns into a round close button while `checked`.
public func ToggleFloatingActionButton(checked: Bool, onCheckedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, containerColor: ((Float) -> Color)? = nil, contentAlignment: Alignment = .topEnd,
                                       containerSize: @escaping (Float) -> CGFloat = ToggleFloatingActionButtonDefaults.containerSize(), containerCornerRadius: @escaping (Float) -> CGFloat = ToggleFloatingActionButtonDefaults.containerCornerRadius(),
                                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping (ToggleFloatingActionButtonScope) -> Void) {
    restartable(siteKey(file, line, column), [checked, SameFunction(onCheckedChange), modifier, SameFunction(containerColor), contentAlignment, SameFunction(containerSize), SameFunction(containerCornerRadius), SameFunction(content)]) {
        let progress = animateFloatState(checked ? 1 : 0, animationSpec: MotionSchemeKeyTokens.fastSpatial, file: file, line: line, column: column)
        let color = containerColor ?? ToggleFloatingActionButtonDefaults.containerColor(), initial = containerSize(0)
        let scope = remember(ObjectIdentifier(progress), file: file, line: line, column: column) { ToggleFloatingActionButtonScope { progress.value } }
        Box(Modifier.empty.size(initial, initial), contentAlignment: contentAlignment, file: file, line: line, column: column) {
            // The focus ring's outline follows the corners as they change.
            let corner = rememberUpdatedState(containerCornerRadius), ringShape = remember(ObjectIdentifier(progress), file: file, line: line, column: column) {
                GenericShape { path, size, _ in
                    let r = corner.value(progress.value)
                    path.addRoundRect(CGRect(origin: .zero, size: size), cornerRadius: r)
                }
            }
            Box(modifier.graphicsLayer {
                $0.shadowElevation = FabPrimaryContainerTokens.containerElevation; $0.shape = .rounded(containerCornerRadius(progress.value)); $0.clip = true
            }.drawBehind { d in d.drawRoundRect(color(progress.value), cornerRadius: containerCornerRadius(progress.value)) }
                .toggleable(value: checked, interactionSource: nil, indication: ripple(radius: (initial * initial / 2).squareRoot(), focusRingShape: ringShape), file: file, line: line, column: column, onValueChange: onCheckedChange)
                .layout { measurable, c in
                    let p = measurable.measure(c), side = PixelGrid.round(containerSize(progress.value))
                    return SwiftMultiplatform.layout(side, side) { _ in p.place(x: PixelGrid.halved(side - p.width), y: PixelGrid.halved(side - p.height)) }
                }) { content(scope) }
        }
    }
}
public final class ToggleFloatingActionButtonScope {
    private let progress: () -> Float
    init(_ p: @escaping () -> Float) { progress = p }
    /// 0 closed, 1 open, moving between them and a little past.
    public var checkedProgress: Float { progress() }
}

public enum ToggleFloatingActionButtonDefaults {
    private static func between(_ a: CGFloat, _ b: CGFloat) -> (Float) -> CGFloat { { a + (b - a) * CGFloat($0) } }
    private static func between(_ a: Color, _ b: Color) -> (Float) -> Color { { lerp(a, b, $0) } }
    public static func containerColor(initialColor: Color? = nil, finalColor: Color? = nil) -> (Float) -> Color {
        let c = MaterialThemeValues.colorScheme
        return between(initialColor ?? c.primaryContainer, finalColor ?? c.primary)
    }
    public static func containerSize(initialSize: CGFloat = 56, finalSize: CGFloat = 56) -> (Float) -> CGFloat { between(initialSize, finalSize) }
    public static func containerSizeMedium() -> (Float) -> CGFloat { containerSize(initialSize: FabMediumTokens.containerHeight) }
    public static func containerSizeLarge() -> (Float) -> CGFloat { containerSize(initialSize: FabLargeTokens.containerHeight) }
    public static func containerCornerRadius(initialSize: CGFloat = 16, finalSize: CGFloat = 28) -> (Float) -> CGFloat { between(initialSize, finalSize) }
    public static func containerCornerRadiusMedium() -> (Float) -> CGFloat { containerCornerRadius(initialSize: 20) }
    public static func containerCornerRadiusLarge() -> (Float) -> CGFloat { containerCornerRadius(initialSize: 28) }
    public static func iconColor(initialColor: Color? = nil, finalColor: Color? = nil) -> (Float) -> Color {
        let c = MaterialThemeValues.colorScheme
        return between(initialColor ?? c.onPrimaryContainer, finalColor ?? c.onPrimary)
    }
    public static func iconSize(initialSize: CGFloat = 24, finalSize: CGFloat = 20) -> (Float) -> CGFloat { between(initialSize, finalSize) }
    public static func iconSizeMedium() -> (Float) -> CGFloat { iconSize(initialSize: FabMediumTokens.iconSize) }
    public static func iconSizeLarge() -> (Float) -> CGFloat { iconSize(initialSize: 36) }
}
public extension Modifier {
    /// Changes an icon's size and colour along with a ToggleFloatingActionButton.
    __consuming func animateIcon(_ checkedProgress: @escaping () -> Float, color: ((Float) -> Color)? = nil, size: ((Float) -> CGFloat)? = nil) -> Modifier {
        let color = color ?? ToggleFloatingActionButtonDefaults.iconColor(), size = size ?? ToggleFloatingActionButtonDefaults.iconSize()
        return layout { measurable, _ in
            let side = PixelGrid.round(size(checkedProgress())), p = measurable.measure(Constraints(minW: side, maxW: side, minH: side, maxH: side))
            return SwiftMultiplatform.layout(side, side) { _ in p.place(x: 0, y: 0) }
        }.drawWithContent { d in
            let before = d.recorder.colorFilter
            d.recorder.colorFilter = .tint(color(checkedProgress()))
            d.drawContent()
            d.recorder.colorFilter = before
        }
    }
}
private let FabMenuButtonPaddingBottom: CGFloat = 16
#endif
