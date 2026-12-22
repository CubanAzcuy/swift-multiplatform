#if canImport(UIKit)
import UIKit

// Sheets, alerts and confirmation dialogs, with UIKit's measured presentation motion:
// sheets slide up on ζ 0.94 / k 273 and change detents on a critical k 333 spring; alerts scale from 1.2
// with a critical k 522 spring and fade out on dismiss.

/// A true Liquid Glass platter drawn behind the content: backdrop blur, refraction at the convex rim, a
/// subtle white/dark tint and a specular highlight. `contrast` is the Increase Contrast border strength.
func glassPlatter(_ m: Modifier, radius: CGFloat, blur: CGFloat, refraction: CGFloat, bezel: CGFloat,
                  tint: Color, highlight: Float, dark: Bool, contrast: Float) -> Modifier {
    let shape = Shape.continuous(radius)
    return m.drawBehind { s in
        let g = GlassSpec(rect: .zero, radii: shape.radii(for: s.size), cornerStyle: shape.cornerStyle,
                          blur: blur, refraction: refraction, bezel: bezel, tint: tint, saturation: 1.5,
                          highlight: highlight, dispersion: 0.05, dark: dark, highContrast: contrast)
        s.drawGlass(g)
    }
}

/// A window-filling overlay (above everything, owns all touches while present).
func FullWindowOverlay(onDismissRequest: @escaping () -> Void, file: StaticString, line: UInt, column: UInt,
                       content: () -> Void) {
    let key = siteKey(file, line, column)
    guard let c = Composer.current else { return }
    _ = c.rememberImpl(key &+ 1, keys: []) { OverlayMarker() }
    let dismiss = c.rememberCallback(key &+ 2, onDismissRequest)
    let spec = OverlaySpec(kind: .fullscreen, onDismissRequest: dismiss, dismissOnClickOutside: false,
                           dismissOnBackPress: true, focusable: true)
    emitNode(key, .box(.topStart), update: { node in
        node.setOverlay(spec)
        node.setModifier(Modifier.empty.semantics { $0.dismiss { dismiss(); return true } })
    }, content: content)
}

// MARK: - Sheet

/// UISheetPresentationController.Detent.
public enum SheetDetent: Hashable {
    case medium, large
    case fraction(CGFloat)
    case height(CGFloat)

    /// Sheet height for a container of `h` (medium measured at 52.5 % of the window on iOS 26).
    func height(in h: CGFloat, topInset: CGFloat) -> CGFloat {
        switch self {
        case .medium: return (h * 0.525).rounded()
        case .large: return h - topInset
        case .fraction(let f): return min(h - topInset, h * f)
        case .height(let x): return min(h - topInset, x)
        }
    }
}

/// SwiftUI's `.sheet(isPresented:) { content }` with `.presentationDetents`. Drag the sheet (or scroll its
/// content past the top) to move between detents; dragging below the smallest detent dismisses it.
/// `LocalDismiss` inside the content closes the sheet.
public func Sheet(isPresented: some BindingConvertible<Bool>, detents: [SheetDetent] = [.large],
                  showsGrabber: Bool? = nil, interactiveDismissDisabled: Bool = false, onDismiss: (() -> Void)? = nil,
                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let b = isPresented.binding
    let visible = b.wrappedValue
    let state = remember(file: file, line: line, column: column) { SheetState() }
    let composed = remember(file: file, line: line, column: column) { mutableStateOf(visible) }
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let latestDismiss = rememberUpdatedState(onDismiss, file: file, line: line, column: column)
    state.scope = scope
    state.detents = detents.isEmpty ? [.large] : detents
    state.dismissDisabled = interactiveDismissDisabled
    state.requestDismiss = { b.wrappedValue = false }
    let sheetShape = state.sheetShape()
    LaunchedEffect(visible, file: file, line: line, column: column) { _ in
        if visible {
            composed.value = true
            await state.present()
        } else if composed.value {
            await state.animateOut()
            composed.value = false
            latestDismiss.value?()
        }
    }
    guard composed.value else { return }
    let colors = LocalColorScheme.current
    let glass = CupertinoMetrics.isGlass
    let surface = colors.isDark ? colors.secondaryBackground : colors.background
    let grabber = showsGrabber ?? (state.detents.count > 1)
    let topInset = WindowInsets.statusBars.top + 10
    FullWindowOverlay(onDismissRequest: { if !interactiveDismissDisabled { b.wrappedValue = false } },
                      file: file, line: line, column: column) {
        Box(Modifier.fillMaxSize().onSizeChanged { state.containerHeight = $0.height; state.topInset = topInset }) {
            // Dimming: fades with the sheet's presence.
            Box(Modifier.fillMaxSize()
                    .drawBehind { s in s.drawRect(Color(0, 0, 0, Float(0.25 * state.presence))) }
                    .onTap { _ in if !interactiveDismissDisabled { b.wrappedValue = false } }
                    .semantics { $0.contentDescription = "Dismiss"; $0.onClick { b.wrappedValue = false; return true } }) {}
            // The sheet.
            Box(Modifier.fillMaxWidth()
                    .layout { measurable, constraints in
                        let h = state.maxHeight
                        let inset = state.horizontalInset(width: constraints.maxW)
                        let w = max(0, constraints.maxW - 2 * inset)
                        let p = measurable.measure(Constraints(minW: w, maxW: w, minH: h, maxH: h))
                        return layout(constraints.maxW, constraints.maxH) { _ in
                            p.placeRelative(x: inset, y: state.containerHeight - CGFloat(state.visibleHeight.asState.value) - state.bottomInset(width: constraints.maxW))
                        }
                    }
                    .shadow(20, shape: sheetShape, color: Color(0, 0, 0, 0.18))
                    .background(glass ? surface.copy(alpha: 0.9) : surface, shape: sheetShape)
                    .clip(sheetShape)
                    .drawWithContent { s in
                        s.drawContent()
                        // Elevated-surface rim: a bright hairline along the floating top edge.
                        if glass {
                            s.drawRoundRect(Color(1, 1, 1, colors.isDark ? 0.12 : 0.5), topLeft: .zero,
                                            size: CGSize(width: s.size.width, height: 1.5), cornerRadius: 0.75)
                        }
                    }
                    .onTap { _ in }
                    .pointerInput("sheet-drag") { s in
                        try await s.detectDragGestures(onDragStart: { _ in state.beginDrag() },
                                                       onDragEnd: { state.endDrag(velocity: state.dragVelocity) },
                                                       onDragCancel: { state.endDrag(velocity: 0) }) { change, delta in
                            change.consume()
                            state.drag(by: delta.y)
                        }
                    }
                    .nestedScroll(state.connection)
                    .semantics { $0.paneTitle = "Sheet" }) {
                Column(Modifier.fillMaxSize()) {
                    if grabber {
                        Box(Modifier.fillMaxWidth().height(16), contentAlignment: .center) {
                            Box(Modifier.size(36, 5).background(colors.tertiaryLabel, cornerRadius: 2.5)) {}
                        }
                    }
                    Box(Modifier.fillMaxWidth().weight(1)) {
                        ElevatedSurface {
                            CompositionLocalProvider(LocalDismiss.provides(rememberDismissAction { b.wrappedValue = false }), LocalStatusBarCleared.provides(true)) {
                                content()
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Sheet position: `height` is the visible sheet height (0 = off screen). Animated in snapshot state, read in
/// layout, so motion relayouts only the sheet.
final class SheetState {
    let visibleHeight = Animatable(Float(0), converter: .float)
    var detents: [SheetDetent] = [.large]
    var containerHeight: CGFloat = 800
    var topInset: CGFloat = 10
    var dismissDisabled = false
    var requestDismiss: () -> Void = {}
    weak var scope: TaskScope?
    var dragVelocity: CGFloat = 0
    private var lastDragTime = CACurrentMediaTime()
    lazy var connection = SheetScrollConnection(self)

    /// iOS 26: the corners interpolate as the sheet drags between detents — radius 38 with the 8 pt
    /// floating inset at partial heights, opening to a 10 pt top radius edge-to-edge at full height.
    /// A generic shape, so the layout/draw phases read the animated height (0 recompositions per frame).
    /// [Estimate: radii]
    func sheetShape() -> Shape {
        guard CupertinoMetrics.isGlass else { return .continuous(38) }
        return GenericShape { [self] p, size, _ in
            let v = CGFloat(self.visibleHeight.asState.value)
            let full = max(1, self.containerHeight - self.topInset)
            let t = max(0, min(1, (v - self.minHeight) / max(1, full - self.minHeight)))   // 0 partial → 1 full
            let top = 38 - 28 * t
            let bottom = self.bottomInset(width: size.width)
            p.addRoundRect(CGRect(origin: .zero, size: size), topLeft: top, topRight: top, bottomRight: bottom, bottomLeft: bottom)
        }
    }

    var heights: [CGFloat] { detents.map { $0.height(in: containerHeight, topInset: topInset) }.sorted() }
    var maxHeight: CGFloat { heights.last ?? containerHeight }
    var minHeight: CGFloat { heights.first ?? containerHeight }
    var presence: CGFloat { min(1, CGFloat(visibleHeight.asState.value) / max(1, minHeight)) }

    /// iOS 26: partial-height sheets float 8 pt in from the edges; the full-height sheet is edge to edge.
    func horizontalInset(width: CGFloat) -> CGFloat {
        guard CupertinoMetrics.isGlass, maxHeight > 0 else { return 0 }
        let v = CGFloat(visibleHeight.asState.value)
        let full = containerHeight - topInset
        let t = max(0, min(1, (full - v) / max(1, full - minHeight)))
        return 8 * t
    }
    func bottomInset(width: CGFloat) -> CGFloat { horizontalInset(width: width) }

    @MainActor func present() async {
        if CupertinoMotion.reduceMotion { visibleHeight.snapTo(Float(minHeight)); return }
        await visibleHeight.animateTo(Float(minHeight), animationSpec: CupertinoMotion.sheetPresent)
    }
    @MainActor func animateOut() async {
        await visibleHeight.animateTo(0, animationSpec: CupertinoMotion.keyboard)
    }

    func beginDrag() { dragVelocity = 0; lastDragTime = CACurrentMediaTime() }

    /// Finger moved by `dy` (down positive). Rubber-bands above the largest detent.
    func drag(by dy: CGFloat) {
        let now = CACurrentMediaTime()
        let dt = max(0.001, now - lastDragTime)
        dragVelocity = 0.7 * (dy / CGFloat(dt)) + 0.3 * dragVelocity
        lastDragTime = now
        var h = CGFloat(visibleHeight.value) - dy
        if h > maxHeight { h = maxHeight + rubberBand(h - maxHeight, dimension: containerHeight) }
        let target = Float(max(0, h))
        MainActor.assumeIsolated { visibleHeight.snapTo(target) }
    }

    func rubberBand(_ x: CGFloat, dimension: CGFloat) -> CGFloat {
        (1 - 1 / (x * 0.55 / dimension + 1)) * dimension
    }

    /// Releases: projects with the velocity (UIKit-style decelerating projection) and picks the nearest detent,
    /// or dismisses below the smallest one.
    func endDrag(velocity: CGFloat) {
        let h = CGFloat(visibleHeight.value)
        let projected = h - velocity * 0.18
        var target = heights.min(by: { abs($0 - projected) < abs($1 - projected) }) ?? maxHeight
        let dismiss = !dismissDisabled && projected < minHeight * 0.5
        if dismiss { target = 0 }
        let v0 = Float(-velocity)
        _ = scope?.launch { [self] in
            await visibleHeight.animateTo(Float(target), animationSpec: CupertinoMotion.sheetDetent, initialVelocity: v0)
            if dismiss { requestDismiss() }
        }
    }
}

/// Content scrolling inside the sheet: scrolling up expands the sheet to the next detent first; pulling down
/// with the content at its top moves the sheet down.
final class SheetScrollConnection: NestedScrollConnection {
    unowned let sheet: SheetState
    init(_ s: SheetState) { sheet = s }
    func onPreScroll(_ available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard source == .userInput, available.y < 0 else { return .zero }
        let h = CGFloat(sheet.visibleHeight.value)
        guard h < sheet.maxHeight - 0.5 else { return .zero }
        let use = min(-available.y, sheet.maxHeight - h)
        sheet.drag(by: -use)
        return CGPoint(x: 0, y: -use)
    }
    func onPostScroll(consumed: CGPoint, available: CGPoint, source: NestedScrollSource) -> CGPoint {
        guard source == .userInput, available.y > 0 else { return .zero }
        sheet.drag(by: available.y)
        return CGPoint(x: 0, y: available.y)
    }
    @MainActor func onPreFling(_ available: Velocity) async -> Velocity {
        let h = CGFloat(sheet.visibleHeight.value)
        guard sheet.heights.contains(where: { abs($0 - h) < 0.5 }) == false else { return .Zero }
        sheet.endDrag(velocity: available.y)
        return available
    }
}

// MARK: - Alert

/// An alert action (UIAlertAction / SwiftUI `Button` in `.alert`).
public struct AlertAction {
    public var title: String
    public var role: ButtonRole?
    public var action: () -> Void
    public init(_ title: String, role: ButtonRole? = nil, action: @escaping () -> Void = {}) {
        self.title = title; self.role = role; self.action = action
    }
    public static func cancel(_ title: String = "Cancel", action: @escaping () -> Void = {}) -> AlertAction {
        AlertAction(title, role: .cancel, action: action)
    }
    public static func destructive(_ title: String, action: @escaping () -> Void) -> AlertAction {
        AlertAction(title, role: .destructive, action: action)
    }
}

/// SwiftUI's `.alert(_:isPresented:actions:message:)`. iOS 26 layout: 320 pt wide, radius 34, 48 pt capsule
/// buttons side by side (two) or stacked (more); cancel goes last/leading as UIKit orders it.
public func Alert(_ title: String, isPresented: some BindingConvertible<Bool>, message: String? = nil,
                  actions: [AlertAction] = [AlertAction("OK")],
                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = isPresented.binding
    let presence = rememberPresence(b.wrappedValue, enter: CupertinoMotion.alert, exit: CupertinoMotion.easeInOut(0.2),
                                    file: file, line: line, column: column)
    let entering = remember(file: file, line: line, column: column) { Ref(true) }
    entering.value = b.wrappedValue
    guard presence.isComposed else { return }
    let colors = LocalColorScheme.current
    let typography = LocalTypography.current
    let glass = CupertinoMetrics.isGlass
    let platter = colors.isDark ? Color(0.17, 0.17, 0.18) : Color(0.97, 0.97, 0.97)
    let width = CupertinoMetrics.alertWidth, radius = CupertinoMetrics.alertRadius
    // Liquid Glass platter (blur ~18, refraction at the rim, subtle tint); Increase Contrast and Reduce
    // Transparency fall back to the opaque platter.
    let useGlassPlatter = glass && !UIAccessibility.isReduceTransparencyEnabled
    let contrast: Float = UIAccessibility.isDarkerSystemColorsEnabled ? 1 : 0
    let alertShape = Shape.continuous(radius)
    let alertPlatter = useGlassPlatter
        ? glassPlatter(Modifier.empty, radius: radius, blur: 18, refraction: 24, bezel: 16,
                       tint: colors.isDark ? Color(0.1, 0.1, 0.11, 0.4) : Color(1, 1, 1, 0.45),
                       highlight: colors.isDark ? 0.55 : 0.42, dark: colors.isDark, contrast: contrast)
        : Modifier.background(platter, shape: alertShape)
    // UIKit order: with two actions the cancel action is on the leading side; with more it is last.
    var ordered = actions.filter { $0.role != .cancel }
    let cancel = actions.first { $0.role == .cancel }
    if let cancel { if ordered.count == 1 { ordered.insert(cancel, at: 0) } else { ordered.append(cancel) } }
    let horizontal = ordered.count == 2
    FullWindowOverlay(onDismissRequest: {}, file: file, line: line, column: column) {
        Box(Modifier.fillMaxSize().drawBehind { s in s.drawRect(Color(0, 0, 0, Float(0.2 * presence.value))) },
            contentAlignment: .center) {
            Column(Modifier.width(width)
                    .graphicsLayer {
                        let p = presence.value
                        $0.alpha = p
                        if !CupertinoMotion.reduceMotion {
                            // Enter: 1.2 → 1 on the alert spring; dismiss: 1 → 0.95 while fading out.
                            let from: CGFloat = entering.value ? CupertinoMotion.alertInitialScale : 0.95
                            let sc = from + (1 - from) * p
                            $0.scaleX = sc; $0.scaleY = sc
                        }
                    }
                    .shadow(30, shape: alertShape, color: Color(0, 0, 0, 0.2))
                    .then(alertPlatter)
                    .clip(alertShape)
                    .semantics { $0.paneTitle = title }) {
                Column(Modifier.fillMaxWidth().padding(start: glass ? 30 : 16, top: glass ? 22 : 19, end: glass ? 30 : 16,
                                                       bottom: glass ? 20 : 17),
                       spacing: glass ? 7.33 : 2, horizontalAlignment: .center) {
                    Text(title, modifier: Modifier.semantics { $0.heading() }, style: typography.headline,
                         fontWeight: .semiBold, color: colors.label, textAlign: .center)
                    if let message {
                        Text(message, style: glass ? typography.subheadline : typography.footnote,
                             color: glass ? colors.secondaryLabel : colors.label, textAlign: .center)
                    }
                }
                let dismissThen: (AlertAction) -> Void = { a in b.wrappedValue = false; a.action() }
                if glass {
                    let buttons = {
                        for a in ordered {
                            AlertCapsuleButton(a, colors: colors, typography: typography,
                                               modifier: horizontal ? Modifier.weight(1) : Modifier.fillMaxWidth()) { dismissThen(a) }
                        }
                    }
                    if horizontal {
                        Row(Modifier.fillMaxWidth().padding(start: 16, end: 16, bottom: 16), spacing: 8, content: buttons)
                    } else {
                        Column(Modifier.fillMaxWidth().padding(start: 16, end: 16, bottom: 16), spacing: 8, content: buttons)
                    }
                } else {
                    Divider()
                    if horizontal {
                        Row(Modifier.fillMaxWidth().height(44)) {
                            for (i, a) in ordered.enumerated() {
                                if i > 0 { Divider(vertical: true) }
                                AlertClassicButton(a, colors: colors, typography: typography, modifier: Modifier.weight(1)) { dismissThen(a) }
                            }
                        }
                    } else {
                        for (i, a) in ordered.enumerated() {
                            if i > 0 { Divider() }
                            AlertClassicButton(a, colors: colors, typography: typography, modifier: Modifier.fillMaxWidth()) { dismissThen(a) }
                        }
                    }
                }
            }
        }
    }
}

func AlertCapsuleButton(_ a: AlertAction, colors: ColorScheme, typography: Typography, modifier: Modifier,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, onClick: @escaping () -> Void) {
    let cb = rememberCallback(file: file, line: line, column: column, onClick)
    // The fill highlight fades in on the quick press spring and back out ~180 ms ease-out; on iOS 26 the
    // capsule is a glass pill that scales and lights with the touch (draw/layer phase only).
    let pressedFill = animateValueAsState(Float(cb.isPressed ? 1 : 0), converter: .float,
                                          animationSpec: cb.isPressed ? CupertinoMotion.press : tween(durationMillis: 180, easing: EaseOut),
                                          file: file, line: line, column: column)
    var m = modifier.height(48).clickable(cb, role: .button)
    if CupertinoMetrics.isGlass {
        m = m.glassEffect(.rounded(percent: 50),
                          tint: colors.isDark ? Color(1, 1, 1, 0.33) : Color(0.2, 0.2, 0.22, 0.2), interactive: true)
    }
    m = m.drawBehind { s in
        s.drawRoundRect(colors.tertiaryFill, topLeft: .zero, size: s.size, cornerRadius: s.size.height / 2)
        let f = pressedFill.value
        if f > 0.003 {
            s.drawRoundRect(colors.fill.copy(alpha: colors.fill.alpha * f), topLeft: .zero, size: s.size,
                            cornerRadius: s.size.height / 2)
        }
    }
    Box(m, contentAlignment: .center) {
        Text(a.title, style: typography.body, fontWeight: .medium,
             color: a.role == .destructive ? colors.red : colors.label, maxLines: 1)
    }
}

func AlertClassicButton(_ a: AlertAction, colors: ColorScheme, typography: Typography, modifier: Modifier,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, onClick: @escaping () -> Void) {
    let cb = rememberCallback(file: file, line: line, column: column, onClick)
    Box(modifier.height(44).drawBehind { s in if cb.isPressed { s.drawRect(colors.fill) } }.clickable(cb, role: .button),
        contentAlignment: .center) {
        Text(a.title, style: typography.body, fontWeight: a.role == .cancel ? .semiBold : .regular,
             color: a.role == .destructive ? colors.red : currentTint, maxLines: 1)
    }
}

// MARK: - Confirmation dialog (action sheet)

/// SwiftUI's `.confirmationDialog(_:isPresented:titleVisibility:actions:)`: grouped buttons rising from the
/// bottom, cancel in its own platter. Tapping outside cancels.
public func ConfirmationDialog(_ title: String? = nil, isPresented: some BindingConvertible<Bool>, message: String? = nil,
                               actions: [AlertAction],
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = isPresented.binding
    let presence = rememberPresence(b.wrappedValue, enter: CupertinoMotion.sheetPresent, exit: CupertinoMotion.keyboard,
                                    file: file, line: line, column: column)
    guard presence.isComposed else { return }
    let colors = LocalColorScheme.current
    let typography = LocalTypography.current
    let main = actions.filter { $0.role != .cancel }
    let cancel = actions.first { $0.role == .cancel } ?? .cancel()
    let platter = colors.isDark ? Color(0.17, 0.17, 0.18) : Color(0.97, 0.97, 0.97)
    let radius: CGFloat = CupertinoMetrics.isGlass ? 28 : 13
    let useGlassPlatter = CupertinoMetrics.isGlass && !UIAccessibility.isReduceTransparencyEnabled
    let contrast: Float = UIAccessibility.isDarkerSystemColorsEnabled ? 1 : 0
    let dialogPlatter = useGlassPlatter
        ? glassPlatter(Modifier.empty, radius: radius, blur: 14, refraction: 20, bezel: 14,
                       tint: colors.isDark ? Color(0.1, 0.1, 0.11, 0.4) : Color(1, 1, 1, 0.5),
                       highlight: colors.isDark ? 0.55 : 0.42, dark: colors.isDark, contrast: contrast)
        : Modifier.background(platter, shape: Shape.continuous(radius))
    let bottom = max(8, WindowInsets.navigationBars.bottom)
    FullWindowOverlay(onDismissRequest: { b.wrappedValue = false }, file: file, line: line, column: column) {
        Box(Modifier.fillMaxSize()
                .drawBehind { s in s.drawRect(Color(0, 0, 0, Float(0.2 * presence.value))) }
                .onTap { _ in b.wrappedValue = false; cancel.action() }, contentAlignment: .bottomCenter) {
            Column(Modifier.widthIn(max: 500).fillMaxWidth().padding(start: 8, end: 8, bottom: bottom)
                    .onTap { _ in }
                    .graphicsLayer {
                        let p = presence.value
                        if CupertinoMotion.reduceMotion { $0.alpha = p } else { $0.translationY = (1 - p) * 400 }
                    }, spacing: 8) {
                Column(Modifier.fillMaxWidth().then(dialogPlatter).clip(.continuous(radius))) {
                    if title != nil || message != nil {
                        Column(Modifier.fillMaxWidth().padding(horizontal: 16, vertical: 14), spacing: 4, horizontalAlignment: .center) {
                            if let title { Text(title, style: typography.footnote, fontWeight: .semiBold, color: colors.secondaryLabel, textAlign: .center) }
                            if let message { Text(message, style: typography.footnote, color: colors.secondaryLabel, textAlign: .center) }
                        }
                        Divider()
                    }
                    for (i, a) in main.enumerated() {
                        if i > 0 { Divider() }
                        ActionSheetRow(a, bold: false, colors: colors) { b.wrappedValue = false; a.action() }
                    }
                }
                Box(Modifier.fillMaxWidth().then(dialogPlatter).clip(.continuous(radius))) {
                    ActionSheetRow(cancel, bold: true, colors: colors) { b.wrappedValue = false; cancel.action() }
                }
            }
        }
    }
}

func ActionSheetRow(_ a: AlertAction, bold: Bool, colors: ColorScheme,
                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, onClick: @escaping () -> Void) {
    let cb = rememberCallback(file: file, line: line, column: column, onClick)
    // Row highlight fades in on the quick press spring, back out ~180 ms ease-out.
    let pressedFill = animateValueAsState(Float(cb.isPressed ? 1 : 0), converter: .float,
                                          animationSpec: cb.isPressed ? CupertinoMotion.press : tween(durationMillis: 180, easing: EaseOut),
                                          file: file, line: line, column: column)
    let tint = currentTint
    Box(Modifier.fillMaxWidth().height(57).drawBehind { s in
                let f = pressedFill.value
                if f > 0.003 { s.drawRect(colors.fill.copy(alpha: colors.fill.alpha * f)) }
            }
            .clickable(cb, role: .button), contentAlignment: .center) {
        Text(a.title, size: 20, fontWeight: bold ? .semiBold : .regular,
             color: a.role == .destructive ? colors.red : tint, maxLines: 1)
    }
}
#endif
