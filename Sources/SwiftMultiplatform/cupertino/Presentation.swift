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
/// `takes`: only these touches are its own, the others go to what is underneath.
func FullWindowOverlay(onDismissRequest: @escaping () -> Void, takes: OverlayTouches? = nil, file: StaticString, line: UInt, column: UInt,
                       content: () -> Void) {
    let key = siteKey(file, line, column)
    guard let c = Composer.current else { return }
    _ = c.rememberImpl(key &+ 1, keys: []) { OverlayMarker() }
    let dismiss = c.rememberCallback(key &+ 2, onDismissRequest)
    let spec = OverlaySpec(kind: .fullscreen, onDismissRequest: dismiss, dismissOnClickOutside: false,
                           dismissOnBackPress: true, focusable: takes == nil, touches: takes)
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

    /// How far the sheet reaches up from the bottom of a window `h` high. Medium measured at 52.4 % on iOS 26; a fixed height is that of
    /// the content above the home indicator, and the sheet is drawn at `scale`, floating `gap` above the bottom.
    func height(in h: CGFloat, topInset: CGFloat, safeBottom: CGFloat = 0, scale: CGFloat = 1, gap: CGFloat = 0) -> CGFloat {
        switch self {
        case .medium: return h * 0.5244
        case .large: return h - topInset
        case .fraction(let f): return min(h - topInset, h * f)
        case .height(let x): return min(h - topInset, (x + safeBottom) * scale + gap)
        }
    }
}

/// SwiftUI's `PresentationBackgroundInteraction`: whether the page behind a sheet can be used.
public enum PresentationBackgroundInteraction: Hashable {
    case automatic, enabled, disabled
    /// Up to this detent; over it the page is dimmed as usual.
    case enabledUpThrough(SheetDetent)
}

/// SwiftUI's `.sheet(isPresented:) { content }` with `.presentationDetents`. Drag the sheet (or scroll its
/// content past the top) to move between detents; dragging below the smallest detent dismisses it.
/// `LocalDismiss` inside the content closes the sheet. On the Mac it is a card in the middle of the window, as large as its content.
public func Sheet(isPresented: some BindingConvertible<Bool>, detents: [SheetDetent] = [.large],
                  showsGrabber: Bool? = nil, interactiveDismissDisabled: Bool = false, onDismiss: (() -> Void)? = nil,
                  presentationSizing: PresentationSizing = .automatic, presentationBackground: Color? = nil,
                  selectedDetent: Binding<SheetDetent>? = nil, presentationBackgroundInteraction: PresentationBackgroundInteraction = .automatic,
                  presentationCornerRadius: CGFloat? = nil,
                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    let b = isPresented.binding
    if TV.isOn { return TVSheet(isPresented: b, dismissDisabled: interactiveDismissDisabled, onDismiss: onDismiss, file: file, line: line, column: column, content: content) }
    if Mac.isOn {
        return MacSheet(isPresented: b, dismissDisabled: interactiveDismissDisabled, onDismiss: onDismiss, file: file, line: line, column: column, content: content)
    }
    let visible = b.wrappedValue
    let state = remember(file: file, line: line, column: column) { SheetState() }
    let composed = remember(file: file, line: line, column: column) { mutableStateOf(visible) }
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let latestDismiss = rememberUpdatedState(onDismiss, file: file, line: line, column: column)
    state.scope = scope
    // A card in a wide window of an iPad, the iPhone's sheet in a narrow one.
    let card = CupertinoMetrics.isGlass && (Pad.isWide || LocalSheet.current?.sizing != nil)   // a sheet on a card is a card too
    state.sizing = card ? (presentationSizing == .automatic ? .form : presentationSizing) : nil
    state.background = presentationBackground
    state.detents = detents.isEmpty ? [.large] : detents
    state.selection = selectedDetent; state.interaction = presentationBackgroundInteraction; state.corner = presentationCornerRadius
    state.dismissDisabled = interactiveDismissDisabled
    state.requestDismiss = { b.wrappedValue = false }
    // Presented once the window has been measured (and a fitted card's content): else the first sheet stops short of its detent.
    let ready = state.measured.value && (state.sizing != .fitted || state.fitted.value != .zero)
    LaunchedEffect(visible ? (ready ? 2 : 1) : 0, file: file, line: line, column: column) { _ in
        if visible {
            composed.value = true
            if ready { await state.present() }
        } else if composed.value {
            await state.animateOut()
            composed.value = false
            latestDismiss.value?()
        }
    }
    if let selectedDetent {
        LaunchedEffect(selectedDetent.wrappedValue, file: file, line: line, column: column) { _ in if visible, ready { await state.moveToSelection() } }
    }
    guard composed.value else { return }
    let colors = LocalColorScheme.current
    let glass = CupertinoMetrics.isGlass
    let contrast: Float = UIAccessibility.isDarkerSystemColorsEnabled ? 1 : 0
    let surface = colors.isDark ? colors.secondaryBackground : colors.background
    let grabber = showsGrabber ?? (state.detents.count > 1)
    let topInset = glass ? max(WindowInsets.safeDrawing.top - LocalTabsSafeArea.current, 10) : WindowInsets.statusBars.top + 10
    let safeBottom = glass ? WindowInsets.navigationBars.bottom : 0
    let dark = colors.isDark
    if glass, let v = LocalView.current { state.screenRadius = MainActor.assumeIsolated { ScreenCorner.radius(v.window) } }
    let usable = presentationBackgroundInteraction != .automatic && presentationBackgroundInteraction != .disabled
    FullWindowOverlay(onDismissRequest: { if !interactiveDismissDisabled { b.wrappedValue = false } }, takes: usable ? state.takes : nil,
                      file: file, line: line, column: column) {
        Box(Modifier.fillMaxSize().onSizeChanged {
            // A window that changes size (rotation, Split View) keeps the sheet at the detent it rested at.
            let at = state.measured.value ? state.heights.firstIndex { abs($0 - CGFloat(state.visibleHeight.value)) < 1 } : nil
            state.containerHeight = $0.height; state.width = $0.width; state.topInset = topInset; state.safeBottom = safeBottom
            if let at, at < state.heights.count { let h = Float(state.heights[at]); MainActor.assumeIsolated { state.visibleHeight.snapTo(h) } }
            if !state.measured.value { state.measured.value = true }
        }) {
            // Dimming: fades with the sheet's presence.
            Box(Modifier.fillMaxSize()
                    .drawBehind { s in s.drawRect(Color(0, 0, 0, Float((glass ? (dark ? 0.48 : 0.2) : 0.25) * state.dimming))) }
                    .onTap { _ in if !interactiveDismissDisabled { b.wrappedValue = false } }
                    .semantics {
                        guard !interactiveDismissDisabled else { return }       // nothing to offer: a touch doesn't close it either
                        $0.contentDescription = "Dismiss"; $0.onClick { b.wrappedValue = false; return true }
                    }) {}
            // The sheet.
            if card {
                PadSheetCard(state, grabber: grabber, dark: dark, contrast: contrast, safeBottom: safeBottom, dismiss: { b.wrappedValue = false }, content: content)
            } else {
            Box(Modifier.fillMaxWidth()
                    .layout { measurable, constraints in
                        let p = measurable.measure(.fixed(width: constraints.maxW, height: state.contentHeight(state.height)))
                        return layout(constraints.maxW, constraints.maxH) { _ in p.place(x: 0, y: state.containerHeight - state.height) }
                    }
                    // Partly open the whole sheet is a little smaller, so that it floats inside the screen's edges.
                    .graphicsLayer {
                        let s = state.scale(state.height)
                        $0.scaleX = s; $0.scaleY = s
                        $0.transformOrigin = TransformOrigin(0.5, 0)
                    }
                    .drawBehind { s in
                        let radii = state.radii, solid = Float(state.solidity)
                        if let color = state.background { return s.drawContinuousRect(color, topLeft: .zero, size: s.size, radii: radii) }
                        if solid < 1 {
                            var g = GlassSpec(rect: .zero, radii: radii, blur: 3.5, refraction: 14, bezel: 16, tint: SheetGlass.veil(dark), saturation: 1.35,
                                              highlight: dark ? 0.2 : 0.16, dispersion: 0.05, dark: dark, highContrast: contrast, rimWidth: 1)
                            g.barShadow(1.4 * (1 - solid))
                            s.drawGlass(g)
                        }
                        if solid > 0 { s.drawContinuousRect(surface.copy(alpha: solid), topLeft: .zero, size: s.size, radii: radii) }
                    }
                    .graphicsLayer { $0.clip = true; $0.shape = Shape(kind: .continuousCorners(state.radii)) }
                    // The content keeps the height of the largest detent; dragging only uncovers it.
                    .layout { measurable, constraints in
                        let p = measurable.measure(.fixed(width: constraints.maxW, height: state.contentHeight(state.maxHeight)))
                        return layout(constraints.maxW, constraints.maxH) { _ in p.place(x: 0, y: 0) }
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
                Box(Modifier.fillMaxSize()) {
                    // iOS 26: the grabber lies over the content.
                    Box(Modifier.fillMaxSize().padding(top: grabber && !glass ? 16 : 0)) {
                        ElevatedSurface {
                            CompositionLocalProvider(LocalDismiss.provides(rememberDismissAction { b.wrappedValue = false }), LocalStatusBarCleared.provides(true),
                                                     LocalSheet.provides(glass ? state : nil), LocalSheetBarInset.provides(glass ? 16 : 0)) {
                                content()
                            }
                        }
                    }
                    if grabber {
                        Box(Modifier.align(.topCenter).padding(top: glass ? 4.5 : 5.5).size(36, 5)
                                .background(glass ? colors.tertiaryLabel.copy(alpha: 0.345) : colors.tertiaryLabel, cornerRadius: 2.5)
                                .semantics {
                                    $0.contentDescription = "Sheet Grabber"      // VoiceOver can't drag it: a click takes the next detent
                                    $0.onClick { state.stepDetent(); return true }
                                }) {}
                    }
                }
            }
            }
        }
    }
}

/// The sheet around, for what lies on its glass.
let LocalSheet = staticCompositionLocalOf { Optional<SheetState>.none }
/// The space above a navigation bar at the top of a sheet.
let LocalSheetBarInset = staticCompositionLocalOf { CGFloat(0) }

/// The glass of a partly open sheet (SwiftUI, iOS 26.5): 236 of 255 over the dimmed light page, 33 over the dark one.
enum SheetGlass {
    static func veil(_ dark: Bool) -> Color { dark ? Color(0.149, 0.149, 0.153, 0.78) : Color(0.961, 0.961, 0.961, 0.78) }
    /// A bar button on it hardly shows: 226 of 255, 33 in dark mode, without rim or shadow.
    static func button(_ dark: Bool) -> Color { dark ? Color(0.129, 0.129, 0.131, 0.9) : Color(0.882, 0.882, 0.884, 0.9) }
    static func body(_ dark: Bool) -> Color { dark ? Color(0.129, 0.129, 0.133) : Color(0.925, 0.925, 0.925) }
    /// A list's cells: 222 of 255 on it, 46 in dark mode.
    static func cell(_ dark: Bool) -> Color { dark ? Color(0.463, 0.463, 0.502, 0.155) : Color(0.463, 0.463, 0.502, 0.12) }
}

/// The corner radius of the screen, from UIKit's concentric corners.
@MainActor enum ScreenCorner {
    private static var known: [ObjectIdentifier: (CGSize, CGFloat)] = [:]
    static func radius(_ window: UIWindow?) -> CGFloat {
        guard #available(iOS 26.0, tvOS 26.0, *), let window else { return 0 }
        let id = ObjectIdentifier(window), size = window.bounds.size
        if let k = known[id], k.0 == size { return k.1 }
        let probe = UIView(frame: window.bounds)
        probe.isUserInteractionEnabled = false
        probe.cornerConfiguration = .corners(radius: .containerConcentric())
        window.insertSubview(probe, at: 0)
        probe.layoutIfNeeded()
        let r = probe.effectiveRadius(corner: .bottomLeft)
        probe.removeFromSuperview()
        known = [id: (size, r)]
        return r
    }
}

extension Modifier {
    /// The card behind a list's rows: on a sheet it is see-through until the sheet is solid.
    __consuming func sheetCard(_ color: Color, shape: Shape, dark: Bool, _ sheet: SheetState?) -> Modifier {
        guard let sheet else { return background(color, shape: shape) }
        return drawBehind { s in
            s.drawContinuousRect(lerp(SheetGlass.cell(dark), color, Float(sheet.solidity)), topLeft: .zero, size: s.size, radii: shape.radii(for: s.size))
        }
    }

    /// The background of a page or list: on a sheet it fades in as the sheet's glass becomes solid.
    __consuming func sheetBackground(_ color: Color, _ sheet: SheetState?) -> Modifier {
        guard let sheet else { return background(color) }
        return drawBehind { s in
            let a = Float(sheet.solidity)
            if a > 0 { s.drawRect(color.copy(alpha: color.alpha * a)) }
        }
    }
}

/// Sheet position: `height` is the visible sheet height (0 = off screen). Animated in snapshot state, read in
/// layout, so motion relayouts only the sheet.
final class SheetState {
    let visibleHeight = Animatable(Float(0), converter: .float)
    var detents: [SheetDetent] = [.large]
    var containerHeight: CGFloat = 800
    /// The window has been measured: until then the detents' heights are guesses.
    let measured = mutableStateOf(false)
    var topInset: CGFloat = 10
    var safeBottom: CGFloat = 0, width: CGFloat = 400, screenRadius: CGFloat = 0
    var dismissDisabled = false
    /// The iPad's card (nil: the sheet at the bottom), `presentationBackground`, and a fitted card's content size.
    var sizing: PresentationSizing?, background: Color?
    /// `presentationDetents(_:selection:)`, `presentationBackgroundInteraction`, `presentationCornerRadius`.
    var selection: Binding<SheetDetent>?, interaction = PresentationBackgroundInteraction.automatic, corner: CGFloat?
    lazy var takes = OverlayTouches { [unowned self] p in dimming > 0.01 || p.y >= containerHeight - height && (sizing == nil || padCard.contains(p)) }
    /// How dark the page behind is, 0...1.
    var dimming: CGFloat {
        switch interaction {
        case .automatic, .disabled: return presence
        case .enabled: return 0
        case .enabledUpThrough(let d):
            let free = points(d), next = heights.first { $0 > free + 1 } ?? free + 1
            return max(0, min(1, (height - free) / (next - free)))
        }
    }
    func points(_ d: SheetDetent) -> CGFloat {
        if sizing != nil { return padHeight(d) }
        let glass = CupertinoMetrics.isGlass, gap = glass ? Self.gap : 0, s = width > 0 ? (width - 2 * gap) / width : 1
        return d.height(in: containerHeight, topInset: topInset, safeBottom: safeBottom, scale: s, gap: gap)
    }
    private var start: CGFloat { selection.map { s in detents.contains(s.value) ? points(s.value) : minHeight } ?? minHeight }
    @MainActor func moveToSelection() async {
        guard let selection, detents.contains(selection.value), visibleHeight.value > 0 else { return }
        let to = Float(points(selection.value))
        if abs(visibleHeight.targetValue - to) > 0.5 { await visibleHeight.animateTo(to, animationSpec: CupertinoMotion.sheetDetent) }
    }
    let fitted = mutableStateOf(CGSize.zero)
    var requestDismiss: () -> Void = {}
    weak var scope: TaskScope?
    var dragVelocity: CGFloat = 0
    private var lastDragTime = CACurrentMediaTime()
    lazy var connection = SheetScrollConnection(self)

    static let gap: CGFloat = 8
    /// How far it reaches up from the bottom of the window. Read in layout and draw.
    var height: CGFloat { CGFloat(visibleHeight.asState.value) }
    /// Partly open 8 pt from the edges, at full height edge to edge.
    func inset(_ v: CGFloat) -> CGFloat {
        guard CupertinoMetrics.isGlass, containerHeight > 0, sizing == nil else { return 0 }
        let full = containerHeight - topInset, least = minHeight
        return Self.gap * max(0, min(1, (full - v) / max(1, full - least)))
    }
    func scale(_ v: CGFloat) -> CGFloat { width > 0 ? (width - 2 * inset(v)) / width : 1 }
    /// Height of the sheet's own content, before scaling.
    func contentHeight(_ v: CGFloat) -> CGFloat { max(0, (v - inset(v)) / scale(v)) }
    /// 0: floating glass, 1: opaque at full height.
    var solidity: CGFloat { sizing != nil ? padSolidity : CupertinoMetrics.isGlass ? 1 - inset(height) / Self.gap : 1 }
    /// 38 pt at the top; the bottom corners share the screen's centre (measured on SwiftUI, iOS 26.5: 54 pt inside a screen's 62).
    var radii: SIMD4<Float> {
        let r = corner ?? 38
        guard CupertinoMetrics.isGlass else { return SIMD4(repeating: Float(r)) }
        let v = height, i = inset(v), bottom = corner.map { $0 * i / Self.gap } ?? max(38 * i / Self.gap, screenRadius - i) / scale(v)
        return SIMD4(Float(r), Float(r), Float(bottom), Float(bottom))
    }

    var heights: [CGFloat] {
        if sizing != nil { return padHeights }
        return detents.map(points).sorted()
    }
    // Without the array: asked a dozen times a frame.
    var maxHeight: CGFloat { (sizing != nil ? padHeights.last : detents.lazy.map(points).max()) ?? containerHeight }
    var minHeight: CGFloat { (sizing != nil ? padHeights.first : detents.lazy.map(points).min()) ?? containerHeight }
    var presence: CGFloat { min(1, CGFloat(visibleHeight.asState.value) / max(1, minHeight)) }

    @MainActor func present() async {
        if CupertinoMotion.reduceMotion { visibleHeight.snapTo(Float(start)); return }
        await visibleHeight.animateTo(Float(start), animationSpec: sizing != nil ? CupertinoMotion.sheetDetent : CupertinoMotion.sheetPresent)
    }
    @MainActor func animateOut() async {
        // Filmed, iPhone and iPad: a sheet leaves on a critical spring of response 0.34 s, the detents' (not UIKit's keyboard curve,
        // whose long tail still shows it moving a second later).
        await visibleHeight.animateTo(0, animationSpec: CupertinoMotion.sheetDetent)
    }

    /// The next larger detent, and from the largest the smallest.
    func stepDetent() {
        let h = CGFloat(visibleHeight.value), all = heights
        let to = all.first { $0 > h + 1 } ?? all.first ?? h
        if let selection, let d = detents.first(where: { abs(points($0) - to) < 0.5 }) { selection.wrappedValue = d }
        _ = scope?.launch { [self] in await visibleHeight.animateTo(Float(to), animationSpec: CupertinoMotion.sheetDetent) }
    }

    func beginDrag() { dragVelocity = 0; lastDragTime = CACurrentMediaTime() }

    /// Finger moved by `dy` (down positive). Rubber-bands above the largest detent.
    func drag(by dy: CGFloat) {
        let now = CACurrentMediaTime()
        let dt = max(0.001, now - lastDragTime)
        dragVelocity = 0.7 * (dy / CGFloat(dt)) + 0.3 * dragVelocity
        lastDragTime = now
        var h = CGFloat(visibleHeight.value)
        if h > maxHeight { h = maxHeight + inverseRubberBand(h - maxHeight, dimension: containerHeight) }      // how far the finger is
        h -= dy
        if h > maxHeight { h = maxHeight + rubberBand(h - maxHeight, dimension: containerHeight) }
        let target = Float(max(0, h))
        MainActor.assumeIsolated { visibleHeight.snapTo(target) }
    }

    func rubberBand(_ x: CGFloat, dimension: CGFloat) -> CGFloat {
        (1 - 1 / (x * 0.55 / dimension + 1)) * dimension
    }
    /// The pull that `rubberBand` shows as `y`.
    func inverseRubberBand(_ y: CGFloat, dimension: CGFloat) -> CGFloat {
        let y = min(y, dimension * 0.999)
        return y * dimension / (0.55 * (dimension - y))
    }

    /// Releases: projects with the velocity (UIKit-style decelerating projection) and picks the nearest detent,
    /// or dismisses below the smallest one.
    func endDrag(velocity: CGFloat) {
        let h = CGFloat(visibleHeight.value)
        let projected = h - velocity * 0.18
        var target = heights.min(by: { abs($0 - projected) < abs($1 - projected) }) ?? maxHeight
        let dismiss = !dismissDisabled && projected < minHeight * 0.5
        if dismiss { target = 0 }
        else if let selection, let d = detents.min(by: { abs(points($0) - target) < abs(points($1) - target) }), d != selection.value { selection.wrappedValue = d }
        let v0 = Float(-velocity)
        _ = scope?.launch { [self] in
            let result = await visibleHeight.animateTo(Float(target), animationSpec: CupertinoMotion.sheetDetent, initialVelocity: v0)
            if dismiss, result.endReason == .finished { requestDismiss() }      // not a sheet that was caught on its way out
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

/// A `TextField` or `SecureField` among an alert's actions.
public struct AlertTextField {
    public var placeholder: String
    public var text: Binding<String>
    public var isSecure: Bool
    public var keyboardOptions: KeyboardOptions
    public init(_ placeholder: String, text: some BindingConvertible<String>, isSecure: Bool = false, keyboardOptions: KeyboardOptions = .Default) {
        self.placeholder = placeholder; self.text = text.binding; self.isSecure = isSecure; self.keyboardOptions = keyboardOptions
    }
    /// The field's options: Return goes on to the next field.
    func options(isLast: Bool) -> KeyboardOptions {
        var o = keyboardOptions
        if isSecure { o.autoCorrectEnabled = false; o.keyboardType = .password; o.textContentType = o.textContentType ?? .password }
        if !isLast, o.imeAction == .unspecified || o.imeAction == .default { o.imeAction = .next }
        return o
    }
}

/// The fields of an alert: one gray shape with a line between them (SwiftUI, iOS 26.5: 48 pt each, 15 from the card's edges).
private func AlertFields(_ fields: [AlertTextField], glass: Bool, file: StaticString, line: UInt, column: UInt) {
    let colors = LocalColorScheme.current, first = remember(file: file, line: line, column: column) { FocusRequester() }
    LaunchedEffect(0, file: file, line: line, column: column) { _ in _ = await withFrameNanos(); first.requestFocus() }
    Column(Modifier.fillMaxWidth().padding(start: 15, end: 15, bottom: glass ? 20 : 16).then(glass ? .background(AlertLook.fill(colors), shape: .continuous(24)) : .empty), spacing: glass ? 0 : 8) {
        for (i, f) in fields.enumerated() {
            key(i) {
                Box(Modifier.fillMaxWidth().then(glass ? Modifier.height(48).padding(horizontal: 15) : .empty).then(i == 0 ? .focusRequester(first) : .empty), contentAlignment: .centerStart) {
                    FieldImpl(f.placeholder, text: f.text, secure: f.isSecure, style: glass ? .plain : .roundedBorder, modifier: .empty, enabled: true,
                              keyboardOptions: f.options(isLast: i == fields.count - 1), keyboardActions: .Default, singleLine: true, file: file, line: line, column: column)
                    if glass, i > 0 { Box(Modifier.align(.topStart).offset(y: -1.3).fillMaxWidth().height(1).background(colors.label.copy(alpha: 0.25))) {} }
                }
            }
        }
    }
}

enum AlertLook {
    /// An alert's buttons and fields on its glass.
    static func veil(_ c: ColorScheme) -> Color { c.isDark ? Color(0.085, 0.085, 0.088, 0.9) : Color(1, 1, 1, 0.67) }
    static func fill(_ c: ColorScheme) -> Color { c.isDark ? Color(1, 1, 1, 0.111) : Color(0, 0, 0, 0.12) }
}

/// SwiftUI's `.alert(_:isPresented:actions:message:)`; `textFields` are the fields SwiftUI takes among the actions. iOS 26 layout: 320 pt wide, radius 34, 48 pt capsule
/// buttons side by side (two) or stacked (more); cancel goes last/leading as UIKit orders it.
public func Alert(_ title: String, isPresented: some BindingConvertible<Bool>, message: String? = nil,
                  actions: [AlertAction] = [AlertAction("OK")], textFields: [AlertTextField] = [],
                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = isPresented.binding
    let actions = actions.isEmpty ? [AlertAction("OK")] : actions      // as SwiftUI: there is always a way out
    if TV.isOn { return TVAlert(title, isPresented: b, message: message, actions: actions, fields: textFields, file: file, line: line, column: column) }
    if Mac.isOn { return MacAlert(title, isPresented: b, message: message, actions: actions, fields: textFields, file: file, line: line, column: column) }
    let presence = rememberPresence(b.wrappedValue, enter: CupertinoMotion.alert, exit: CupertinoMotion.alertDismiss,
                                    file: file, line: line, column: column)
    let entering = remember(file: file, line: line, column: column) { Ref(true) }
    entering.value = b.wrappedValue
    guard presence.isComposed else { return }
    let colors = LocalColorScheme.current
    let typography = LocalTypography.current
    let glass = CupertinoMetrics.isGlass
    let platter = colors.isDark ? Color(0.17, 0.17, 0.18) : Color(0.97, 0.97, 0.97)
    let width = CupertinoMetrics.alertWidth, radius = CupertinoMetrics.alertRadius
    // Liquid Glass platter (blur ~18, refraction at the rim, subtle tint).
    let useGlassPlatter = glass
    let contrast: Float = UIAccessibility.isDarkerSystemColorsEnabled ? 1 : 0
    let alertShape = Shape.continuous(radius)
    let alertPlatter = useGlassPlatter
        ? glassPlatter(Modifier.empty, radius: radius, blur: 10, refraction: 14, bezel: 16,
                       tint: AlertLook.veil(colors), highlight: colors.isDark ? 0.2 : 0.16, dark: colors.isDark, contrast: contrast)
        : Modifier.background(platter, shape: alertShape)
    // UIKit order: with two actions the cancel action is on the leading side; with more it is last.
    var ordered = actions.filter { $0.role != .cancel }
    let cancel = actions.first { $0.role == .cancel }
    if let cancel { if ordered.count == 1 { ordered.insert(cancel, at: 0) } else { ordered.append(cancel) } }
    let horizontal = ordered.count == 2
    // UIAlertController's (iOS 27): a title without a message is in regular weight, and in the middle when it fits on one line.
    let message = message?.isEmpty == true ? nil : message, alone = glass && message == nil
    var titleStyle = typography.headline
    titleStyle.fontWeight = alone ? .regular : .semiBold
    let measurer = rememberTextMeasurer(file: file, line: line, column: column)
    let left = glass && !(alone && measurer.measure(title, style: titleStyle, constraints: Constraints(minW: 0, maxW: width - 60, minH: 0, maxH: .infinity)).lineCount == 1)
    let insets = LocalWindowInsetsHolder.current
    // Escape and VoiceOver's escape run Cancel, as UIAlertController's.
    FullWindowOverlay(onDismissRequest: { if let cancel, b.wrappedValue { b.wrappedValue = false; cancel.action() } }, file: file, line: line, column: column) {
        Box(Modifier.fillMaxSize().drawBehind { s in s.drawRect(Color(0, 0, 0, (glass && colors.isDark ? 0.48 : 0.2) * Float(presence.value))) }
                .layout { m, c in
                    // In the middle of what the keyboard leaves free; read here, so nothing recomposes on its way.
                    let top = insets.safeArea.value.top, below = max(insets.safeArea.value.bottom, insets.ime.bottom)
                    let p = m.measure(Constraints(minW: c.minW, maxW: c.maxW, minH: max(0, c.maxH - top - below), maxH: max(0, c.maxH - top - below)))
                    return SwiftMultiplatform.layout(c.maxW, c.maxH) { _ in p.place(x: 0, y: top) }
                },
            contentAlignment: .center) {
            Column(Modifier.width(width)
                    .graphicsLayer {
                        let p = presence.value
                        $0.alpha = p
                        if !CupertinoMotion.reduceMotion {
                            // Enter: 1.2 → 1 on the alert spring; dismiss: all but still, fading out.
                            let from: CGFloat = entering.value ? CupertinoMotion.alertInitialScale : 0.99
                            let sc = from + (1 - from) * p
                            $0.scaleX = sc; $0.scaleY = sc
                        }
                    }
                    .shadow(30, shape: alertShape, color: Color(0, 0, 0, 0.2))
                    .then(alertPlatter)
                    .clip(alertShape)
                    .semantics { $0.paneTitle = title }) {
                // A long message scrolls and leaves the buttons their room.
                Column(Modifier.fillMaxWidth().weight(1, fill: false).verticalScroll(rememberScrollState(file: file, line: line, column: column))
                           .padding(start: glass ? 30 : 16, top: glass ? 22 : 19, end: glass ? 30 : 16, bottom: glass ? (textFields.isEmpty ? 20 : 16.3) : 17),
                       verticalArrangement: .exactly(glass ? 7.33 : 2), horizontalAlignment: left ? .start : .center) {
                    Text(title, modifier: Modifier.semantics { $0.heading() }, style: titleStyle, color: colors.label, textAlign: left ? .start : .center)
                    if let message {
                        Text(message, style: glass ? typography.subheadline : typography.footnote,
                             color: glass ? colors.secondaryLabel : colors.label, textAlign: left ? .start : .center)
                    }
                }
                if !textFields.isEmpty { AlertFields(textFields, glass: glass, file: file, line: line, column: column) }
                // Once: the card takes touches while it fades out.
                let dismissThen: (AlertAction) -> Void = { a in guard b.wrappedValue else { return }; b.wrappedValue = false; a.action() }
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
    let glass = CupertinoMetrics.isGlass, rest = glass ? AlertLook.fill(colors) : colors.tertiaryFill
    if glass { m = m.graphicsLayer { let k = 1 + 0.03 * CGFloat(pressedFill.value); $0.scaleX = k; $0.scaleY = k } }
    m = m.drawBehind { s in
        s.drawRoundRect(rest, topLeft: .zero, size: s.size, cornerRadius: s.size.height / 2)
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
                               actions: [AlertAction], anchor: (() -> Void)? = nil,
                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = isPresented.binding
    if let anchor, !Mac.isOn, !TV.isOn, CupertinoMetrics.isGlass {
        return SourceDialog(title, isPresented: b, message: message, actions: actions, file: file, line: line, column: column, anchor: anchor)
    }
    anchor?()
    if Mac.isOn || TV.isOn {
        // The Mac and the TV ask with an alert, always with a way out.
        let all = actions.contains { $0.role == .cancel } ? actions : actions + [.cancel()]
        if TV.isOn { return TVAlert(title ?? "", isPresented: b, message: message, actions: all, file: file, line: line, column: column) }
        return MacAlert(title ?? "", isPresented: b, message: message, actions: all, file: file, line: line, column: column)
    }
    let presence = rememberPresence(b.wrappedValue, enter: CupertinoMotion.sheetPresent, exit: CupertinoMotion.keyboard,
                                    file: file, line: line, column: column)
    guard presence.isComposed else { return }
    let colors = LocalColorScheme.current
    let typography = LocalTypography.current
    let main = actions.filter { $0.role != .cancel }
    let cancel = actions.first { $0.role == .cancel } ?? .cancel()
    let platter = colors.isDark ? Color(0.17, 0.17, 0.18) : Color(0.97, 0.97, 0.97)
    let radius: CGFloat = CupertinoMetrics.isGlass ? 28 : 13
    let useGlassPlatter = CupertinoMetrics.isGlass
    let contrast: Float = UIAccessibility.isDarkerSystemColorsEnabled ? 1 : 0
    let dialogPlatter = useGlassPlatter
        ? glassPlatter(Modifier.empty, radius: radius, blur: 14, refraction: 20, bezel: 14,
                       tint: colors.isDark ? Color(0.1, 0.1, 0.11, 0.4) : Color(1, 1, 1, 0.5),
                       highlight: colors.isDark ? 0.55 : 0.42, dark: colors.isDark, contrast: contrast)
        : Modifier.background(platter, shape: Shape.continuous(radius))
    let bottom = max(8, WindowInsets.navigationBars.bottom)
    FullWindowOverlay(onDismissRequest: { guard b.wrappedValue else { return }; b.wrappedValue = false; cancel.action() }, file: file, line: line, column: column) {
        Box(Modifier.fillMaxSize()
                .drawBehind { s in s.drawRect(Color(0, 0, 0, Float(0.2 * presence.value))) }
                .onTap { _ in guard b.wrappedValue else { return }; b.wrappedValue = false; cancel.action() }, contentAlignment: .bottomCenter) {
            Column(Modifier.widthIn(max: 500).fillMaxWidth().padding(start: 8, end: 8, bottom: bottom)
                    .onTap { _ in }
                    .graphicsLayer {
                        let p = presence.value
                        if CupertinoMotion.reduceMotion { $0.alpha = p } else { $0.translationY = (1 - p) * max(400, $0.size.height + bottom) }     // a taller one by its own height, or it pops in
                    }
                    .semantics { $0.paneTitle = title ?? message ?? "Actions" }, spacing: 8) {
                // More actions than fit scroll; Cancel stays.
                Column(Modifier.fillMaxWidth().weight(1, fill: false).then(dialogPlatter).clip(.continuous(radius))
                           .verticalScroll(rememberScrollState(file: file, line: line, column: column &+ 1))) {
                    if title != nil || message != nil {
                        Column(Modifier.fillMaxWidth().padding(horizontal: 16, vertical: 14), spacing: 4, horizontalAlignment: .center) {
                            if let title { Text(title, style: typography.footnote, fontWeight: .semiBold, color: colors.secondaryLabel, textAlign: .center) }
                            if let message { Text(message, style: typography.footnote, color: colors.secondaryLabel, textAlign: .center) }
                        }
                        Divider()
                    }
                    for (i, a) in main.enumerated() {
                        if i > 0 { Divider() }
                        ActionSheetRow(a, bold: false, colors: colors) { guard b.wrappedValue else { return }; b.wrappedValue = false; a.action() }
                    }
                }
                Box(Modifier.fillMaxWidth().then(dialogPlatter).clip(.continuous(radius))) {
                    ActionSheetRow(cancel, bold: true, colors: colors) { guard b.wrappedValue else { return }; b.wrappedValue = false; cancel.action() }
                }
            }
        }
    }
}

/// iOS 26's dialog with a source, on an iPhone and an iPad alike: a popover pointing at what asked, 240 pt wide (an iPad: 288), capsule buttons, no
/// cancel button (a tap outside is it) and no dimming (measured on SwiftUI, iOS 26.5).
func SourceDialog(_ title: String?, isPresented b: Binding<Bool>, message: String?, actions: [AlertAction],
                  file: StaticString, line: UInt, column: UInt, anchor: @escaping () -> Void) {
    let cancel = actions.first { $0.role == .cancel }
    let outside = Binding(get: { b.wrappedValue }, set: { on in b.wrappedValue = on; if !on { cancel?.action() } })
    let colors = LocalColorScheme.current, typography = LocalTypography.current
    let width: CGFloat = Pad.isWide ? 288 : 240
    PadPopover(isPresented: outside, maxWidth: width, arrowEdge: nil, background: nil, modifier: .empty, file: file, line: line, column: column, anchor: anchor) {
        Column(Modifier.width(width).padding(start: 16, end: 16, bottom: 16), spacing: 8, horizontalAlignment: .center) {
            if title != nil || message != nil {
                Column(Modifier.fillMaxWidth().padding(top: 22, bottom: 10), spacing: 4, horizontalAlignment: .center) {
                    if let title { Text(title, style: typography.body, color: colors.label, textAlign: .center) }
                    if let message { Text(message, style: typography.subheadline, color: colors.secondaryLabel, textAlign: .center) }
                }
            } else {
                Spacer(Modifier.height(8))
            }
            for a in actions where a.role != .cancel {
                AlertCapsuleButton(a, colors: colors, typography: typography, modifier: Modifier.fillMaxWidth()) { guard b.wrappedValue else { return }; b.wrappedValue = false; a.action() }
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
