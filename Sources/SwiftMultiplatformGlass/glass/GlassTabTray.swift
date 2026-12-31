#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform
#if os(Android) || os(Linux)
import SwiftMultiplatformMaterial3
#else
import SwiftMultiplatformCupertino
#endif

/// A glass bar of choices, one of which is selected: tabs, or an either-or. In the TV version the pill goes with the focus, which chooses.
public func GlassTabTray(_ labels: [String], selected: Int, onSelect: @escaping (Int) -> Void, hazeState: HazeState, modifier: Modifier = .empty, style: GlassControlStyle = .platform, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    if style == .tv {
        GlassTVTabs(labels, selected, onSelect, hazeState, modifier, file: file, line: line, column: column)
        return
    }
    let colors = LocalGlassColors.current, dark = colors.isDark, bar = Shape.rounded(32), low = Color(0, 0, 0, 0.3)
#if os(Android) || os(Linux)
    Box(modifier.shadow(3, shape: bar, clip: false, ambientColor: low, spotColor: low).clip(bar).controlGlass(hazeState, bar, colors, tint: colors.tint(dark ? 0.26 : 0.46), blur: 4, border: 0.15)
        .horizontalScroll(rememberScrollState(file: file, line: line, column: column)).padding(horizontal: 6, vertical: 4), file: file, line: line, column: column) {
        GlassPillRow(labels, selected, onSelect)
    }
#else
    Row(modifier.shadow(3, shape: bar, clip: false, ambientColor: low, spotColor: low).clip(bar).controlGlass(hazeState, bar, colors, tint: colors.tint(dark ? 0.26 : 0.46), blur: 4, border: 0.15)
        .selectableGroup().focusGroup().horizontalScroll(rememberScrollState(file: file, line: line, column: column)).padding(horizontal: 6, vertical: 4), spacing: 4, verticalAlignment: .center, file: file, line: line, column: column) {
        for (i, label) in labels.enumerated() { key(i) { GlassTab(label: label, selected: i == selected, onClick: { onSelect(i) }) } }
    }
#endif
}

#if os(Android) || os(Linux)
/// Where each tab is, in the row, and the choice as the screen last had it. Kept outside the composition:
/// the pill reads it while drawing and the finger while moving.
private final class GlassPillPlaces {
    var tabs: [Int: CGRect] = [:]
    var selected = 0, count = 0
    var onSelect: (Int) -> Void = { _ in }

    /// The pill at `p`, counted in tabs: between two of them it has a size between theirs.
    func rect(at p: CGFloat) -> CGRect? {
        guard count > 0 else { return nil }
        let q = max(0, min(CGFloat(count - 1), p)), i = Int(q), t = q - CGFloat(i)
        guard let a = tabs[i], let b = tabs[min(i + 1, count - 1)] else { return nil }
        let past = (p - q) * a.width * direction          // a little further than the last tab, as the finger pulls
        return CGRect(x: a.minX + (b.minX - a.minX) * t + past, y: a.minY, width: a.width + (b.width - a.width) * t, height: a.height)
    }
    /// -1 where the tabs run from the right, as the Row lays them out in right-to-left.
    private var direction: CGFloat { count > 1 && (tabs[0]?.midX ?? 0) > (tabs[1]?.midX ?? 0) ? -1 : 1 }
    /// The finger's place, counted in tabs. Past an end it gives a little and no more.
    func position(of x: CGFloat) -> CGFloat {
        let s = direction, x = x * s
        let centres = (0..<count).compactMap { tabs[$0].map { $0.midX * s } }
        guard centres.count == count, let first = centres.first, let last = centres.last else { return CGFloat(selected) }
        if x <= first || x >= last {
            let end = x <= first ? first : last, d = (x - end) * 0.35, most: CGFloat = 7
            return CGFloat(x <= first ? 0 : count - 1) + most * d / (most + abs(d)) / max(1, tabs[x <= first ? 0 : count - 1]!.width)
        }
        let i = centres.lastIndex { $0 <= x } ?? 0
        return CGFloat(i) + (x - centres[i]) / max(1, centres[i + 1] - centres[i])
    }
}

/// The tabs, with one pill that the finger can take along, as iOS 26's tab bar and segmented control.
private func GlassPillRow(_ labels: [String], _ selected: Int, _ onSelect: @escaping (Int) -> Void) {
    let colors = LocalGlassColors.current, haptics = LocalHapticFeedback.current, scope = rememberCoroutineScope()
    let places = remember { GlassPillPlaces() }
    places.selected = selected; places.count = labels.count; places.onSelect = onSelect
    // The pill's place counted in tabs, how far it is lifted and how far stretched: read while drawing only.
    let at = remember { Animatable(Float(selected)) }
    // While dragged `at` is the finger itself; `slip` is how far away the pill was when taken, and is made up once.
    let slip = remember { Animatable(Float(0)) }
    let lift = remember { Animatable(Float(0)) }, stretch = remember { Animatable(Float(0)) }
    // The tab under a dragged pill; -1 while none is dragged.
    let under = remember { mutableStateOf(-1) }
    // The springs of the Cupertino components: travel, follow the finger, lift and settle.
    let travel = AnimationSpec.spring(dampingRatio: 0.85, stiffness: 247, visibilityThreshold: 0.002)
    let follow = AnimationSpec.spring(dampingRatio: 1, stiffness: 1300, visibilityThreshold: 0.002)
    let up = AnimationSpec.spring(dampingRatio: 0.72, stiffness: 480, visibilityThreshold: 0.001)
    let down = AnimationSpec.spring(dampingRatio: 0.88, stiffness: 420, visibilityThreshold: 0.001)
    // Also after every drag: a caller may refuse the tab the pill was let go on.
    let released = remember { mutableStateOf(0) }
    LaunchedEffect([selected, released.value]) { _ in _ = await at.animateTo(Float(selected), animationSpec: travel) }
    Row(Modifier.empty.selectableGroup().focusGroup().drawBehind { s in
        guard let rest = places.rect(at: CGFloat(at.value + slip.value)) else { return }
        let l = CGFloat(lift.value), long = 1 + CGFloat(stretch.value)
        let w = (rest.width + 12 * l) * long, h = (rest.height + 8 * l) / long
        let o = CGPoint(x: rest.midX - w / 2, y: rest.midY - h / 2)
        s.drawRoundRect(colors.tint(0.24 + 0.08 * Float(max(0, l))), topLeft: o, size: CGSize(width: w, height: h), cornerRadius: h / 2)
        s.drawInnerStroke(Color(1, 1, 1, 0.5), topLeft: CGPoint(x: o.x + 0.5, y: o.y + 0.5), size: CGSize(width: w - 1, height: h - 1), cornerRadius: h / 2, width: 1)
    }.pointerInput("glass-pill") { p in
        try await p.awaitEachGesture { g in
            let first = try await g.awaitFirstDown(requireUnconsumed: false)
            let onPill = assumeMainActor { places.rect(at: CGFloat(places.selected))?.contains(first.position) == true }
            // On the pill the drag is the pill's. Elsewhere a tray too long for its place scrolls first.
            p.node.clearClaims()
            p.claimGestures(onPill ? .horizontal : [.horizontal, .yieldsToScroll])
            defer { p.node.clearClaims() }
            if onPill { assumeMainActor { _ = scope.launch { _ = await lift.animateTo(1, animationSpec: up) } } }
            var moved = false, last = first
            while true {
                let e = try await g.awaitPointerEvent()
                guard let ch = e.changes.first(where: { $0.id == first.id }) else { break }
                if !ch.pressed {
                    if moved && !ch.isConsumed {
                        ch.consume()
                        assumeMainActor {
                            let i = under.value
                            at.snapTo(at.value + slip.value); slip.snapTo(0)
                            _ = scope.launch { _ = await at.animateTo(Float(i), animationSpec: travel) }
                            if i != places.selected { places.onSelect(i) }
                        }
                    }
                    break
                }
                if !moved {
                    if ch.isConsumed { break }                        // a scroller took it
                    let dx = abs(ch.position.x - first.position.x), dy = abs(ch.position.y - first.position.y)
                    if dy >= p.viewConfiguration.touchSlop, dy > dx { break }
                    guard dx >= p.viewConfiguration.touchSlop, dx >= dy else { continue }
                    moved = true
                    assumeMainActor {
                        under.value = places.selected
                        slip.snapTo(at.value - Float(places.position(of: ch.position.x)))
                        _ = scope.launch { _ = await slip.animateTo(0, animationSpec: follow) }
                        _ = scope.launch { _ = await lift.animateTo(1, animationSpec: up) }
                    }
                }
                ch.consume()
                let time = CGFloat(ch.uptimeMillis - last.uptimeMillis) / 1000
                let speed = time > 0 ? abs(ch.position.x - last.position.x) / time : 0
                last = ch
                assumeMainActor {
                    let q = places.position(of: ch.position.x)
                    at.snapTo(Float(q))
                    let long = Float(0.15 * tanh(0.0002 * speed / 0.15))
                    _ = scope.launch {                                // the next move takes over; a finger at rest lets it spring back
                        _ = await stretch.animateTo(long, animationSpec: follow)
                        _ = await stretch.animateTo(0, animationSpec: down)
                    }
                    let i = max(0, min(places.count - 1, Int(q.rounded())))
                    if i != under.value { under.value = i; haptics.performHapticFeedback(.segmentTick) }
                }
            }
            assumeMainActor {
                if moved && under.value >= 0 { under.value = -1 }
                if slip.value != 0 { at.snapTo(at.value + slip.value); slip.snapTo(0); _ = scope.launch { _ = await at.animateTo(Float(places.selected), animationSpec: travel) } }
                _ = scope.launch { _ = await lift.animateTo(0, animationSpec: down) }
            }
        }
    }, spacing: 4, verticalAlignment: .center) {
        for (i, label) in labels.enumerated() {
            key(i) {
                GlassTab(label: label, selected: i == selected, lit: under.value < 0 ? i == selected : i == under.value,
                         modifier: Modifier.empty.onGloballyPositioned { places.tabs[i] = $0.layoutBoundsInParent }, onClick: { onSelect(i) })
            }
        }
    }
}

private func GlassTab(label: String, selected: Bool, lit: Bool, modifier: Modifier, onClick: @escaping () -> Void) {
    let source = remember { MutableInteractionSource() }, focused = source.collectIsFocusedAsState().value, colors = LocalGlassColors.current, shape = Shape.rounded(28)
    let scale = animateFloatState(focused ? 1.03 : 1), ring = animateFloatState(focused && !selected ? 0.5 : 0, animationSpec: tween(durationMillis: 200))
    Box(modifier.graphicsLayer { $0.scaleX = CGFloat(scale.value); $0.scaleY = CGFloat(scale.value) }.clip(shape)
        .drawBehind { s in
            let a = ring.value; guard a > 0 else { return }
            s.drawRoundRect(colors.tint(0.24 * a), cornerRadius: s.size.height / 2)
        }
        .selectable(selected: selected, interactionSource: source, indication: glassIndication(), role: .tab, onClick: onClick).padding(horizontal: 22, vertical: 8), contentAlignment: .center) {
        Text(label, style: GlassText.style(14, lit ? .bold : .medium, lit || focused ? colors.onGlass : colors.onGlass.copy(alpha: 0.6)), maxLines: 1)
    }
}
#else

private func GlassTab(label: String, selected: Bool, onClick: @escaping () -> Void) {
    let source = remember { MutableInteractionSource() }, focused = source.collectIsFocusedAsState().value, colors = LocalGlassColors.current, shape = Shape.rounded(28)
    let lift = animateFloatState(focused ? 1.03 : 1), on = animateFloatState(selected ? 1 : focused ? 0.5 : 0, animationSpec: tween(durationMillis: 200))
    // The pill lies on glass that is blurred already, so it is only drawn, not blurred a second time.
    Box(Modifier.empty.graphicsLayer { $0.scaleX = CGFloat(lift.value); $0.scaleY = CGFloat(lift.value) }.clip(shape)
        .drawBehind { s in
            let a = on.value; guard a > 0 else { return }
            s.drawRoundRect(colors.tint(0.24 * a), cornerRadius: s.size.height / 2)
            s.drawInnerStroke(Color(1, 1, 1, 0.5 * a), topLeft: CGPoint(x: 0.5, y: 0.5), size: CGSize(width: s.size.width - 1, height: s.size.height - 1), cornerRadius: s.size.height / 2, width: 1)
        }
        .selectable(selected: selected, interactionSource: source, indication: glassIndication(), role: .tab, onClick: onClick).padding(horizontal: 22, vertical: 8), contentAlignment: .center) {
        Text(label, style: GlassText.style(14, selected ? .bold : .medium, selected || focused ? colors.onGlass : colors.onGlass.copy(alpha: 0.6)), maxLines: 1)
    }
}
#endif

/// Where each tab of a TV's tray is, in its row. Read while drawing.
private final class GlassTVPlaces { var tabs: [Int: CGRect] = [:] }

/// The TV's tabs. While the focus is elsewhere only the chosen tab takes it, so it comes in there.
private func GlassTVTabs(_ labels: [String], _ selected: Int, _ onSelect: @escaping (Int) -> Void, _ hazeState: HazeState, _ modifier: Modifier,
                         file: StaticString, line: UInt, column: UInt) {
    let colors = LocalGlassColors.current, dark = colors.isDark, bar = Shape.rounded(32), low = Color(0, 0, 0, 0.3)
    var sources: [MutableInteractionSource] = []
    for i in labels.indices { key(i) { sources.append(remember { MutableInteractionSource() }) } }
    let focused = sources.firstIndex { $0.collectIsFocusedAsState().value }
    let at = animateFloatState(Float(focused ?? selected), animationSpec: tween(durationMillis: GlassTVMetrics.gainMillis), file: file, line: line, column: column)
    let places = remember(file: file, line: line, column: column) { GlassTVPlaces() }
    LaunchedEffect(focused, file: file, line: line, column: column) { _ in
        if let focused, focused != selected { onSelect(focused) }
    }
    // Room around the tabs for the one that has the focus to grow into.
    Row(modifier.shadow(3, shape: bar, clip: false, ambientColor: low, spotColor: low).clip(bar).controlGlass(hazeState, bar, colors, tint: colors.tint(dark ? 0.26 : 0.46), blur: 4, border: 0.15)
        .horizontalScroll(rememberScrollState(file: file, line: line, column: column)).padding(horizontal: 12, vertical: 8), file: file, line: line, column: column) {
        Row(Modifier.empty.selectableGroup().focusGroup().drawBehind { s in
            guard let rest = glassTVPill(at: CGFloat(at.value), tabs: places.tabs, count: labels.count) else { return }
            guard focused != nil else { s.drawRoundRect(colors.tint(0.24), topLeft: rest.origin, size: rest.size, cornerRadius: rest.height / 2); return }
            let more = (GlassTVMetrics.scale(focus: 1, press: 0, width: rest.width) - 1) / 2
            var pill = rest.insetBy(dx: -rest.width * more, dy: -rest.height * more)
            #if canImport(UIKit)
            pill = pill.offsetBy(dx: TV.tilt.value.x * GlassTVMetrics.parallax, dy: TV.tilt.value.y * GlassTVMetrics.parallax)
            #endif
            #if canImport(UIKit)
            s.drawRoundShadow(Color(0, 0, 0, GlassTVMetrics.shadowAlpha), rect: pill.offsetBy(dx: 0, dy: 6), radius: pill.height / 2, soft: 16)
            #else
            // No soft-edged rectangle here: a wider, fainter capsule stands for the shadow.
            let under = pill.offsetBy(dx: 0, dy: 6).insetBy(dx: -8, dy: -8)
            s.drawRoundRect(Color(0, 0, 0, GlassTVMetrics.shadowAlpha / 2), topLeft: under.origin, size: under.size, cornerRadius: under.height / 2)
            #endif
            s.drawRoundRect(Color(1, 1, 1, 0.99), topLeft: pill.origin, size: pill.size, cornerRadius: pill.height / 2)
        }, spacing: 8, verticalAlignment: .center) {
            for (i, label) in labels.enumerated() {
                key(i) {
                    GlassTVTab(label: label, selected: i == selected, source: sources[i], reachable: focused != nil || i == selected,
                               modifier: Modifier.empty.onGloballyPositioned { places.tabs[i] = $0.layoutBoundsInParent }, onClick: { onSelect(i) })
                }
            }
        }
    }
}

private func GlassTVTab(label: String, selected: Bool, source: MutableInteractionSource, reachable: Bool, modifier: Modifier, onClick: @escaping () -> Void) {
    let focused = source.collectIsFocusedAsState().value, colors = LocalGlassColors.current
    let f = rememberGlassFocus(focused, source.collectIsPressedAsState().value)
    // The pill under a focused tab is white, so its text is black.
    let ink = focused ? Color(0, 0, 0) : selected ? colors.onGlass : colors.onGlass.copy(alpha: 0.6)
    Box(modifier.focusProperties { $0.canFocus = reachable }
        .selectable(selected: selected, interactionSource: source, indication: nil, role: .tab, onClick: onClick)
        .glassTVLift(f, shape: .rounded(28), shadow: false).padding(horizontal: 22, vertical: 8), contentAlignment: .center) {
        Text(label, style: GlassText.style(14, selected || focused ? .bold : .medium, ink), maxLines: 1)
    }
}
#endif
