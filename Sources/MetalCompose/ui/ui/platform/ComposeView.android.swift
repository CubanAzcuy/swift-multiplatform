#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

/// Android's counterpart of ComposeView: same frame order, but the result is a list for Kotlin.
public final class ComposeView: LayoutOwner, LifecycleOwner, ViewModelStoreOwner, FocusOwnerProvider {
    public static var current: ComposeView?
    static let gestureDebug = false
    public let recomposer = Recomposer()
    public let lifecycle = Lifecycle()
    public let viewModelStore: ViewModelStore
    let rootNode = LayoutNode(kind: .box(.topStart))
    lazy var focusOwner = FocusOwner(root: rootNode)
    lazy var pointerDispatcher = PointerInputDispatcher(root: rootNode)
    private let observer = OwnerObserver(), atlas = GlyphAtlas(), postLayout = PostLayoutQueue()
    lazy var writer = FrameWriter(observer: observer, atlas: atlas)
    private var composition: Composition?
    let windowInsets = WindowInsetsHolder()
    /// The focused field, and how to reach Android's input method and clipboard.
    public var textField: AndroidTextField?
    /// The focused field also when it can only be read: it has a selection, but no keyboard.
    public var selectionField: AndroidTextField?
    /// Handles, menu and magnifier for Kotlin, sent when they change.
    public var showOverlays: ([Int32]) -> Void = { _ in }
    /// The field a finger selects in; it gets the focus when the finger is up.
    weak var selecting: AndroidTextField?
    private var overlays = TextFieldOverlays.hidden
    private func updateOverlays(_ nanos: Int64) {
        let o = (selecting ?? selectionField)?.ui.overlays(nanos: nanos) ?? .hidden
        if o != overlays { overlays = o; showOverlays(o.words) }
    }
    @MainActor public func handleTouch(_ which: Int32, _ action: Int32, xPx: Float, yPx: Float, slopPx: Float) {
        guard let k = TextHandleKind(rawValue: which) else { return }
        selectionField?.ui.touch(k, action: action, at: CGPoint(x: CGFloat(xPx) / scale, y: CGFloat(yPx) / scale), slop: CGFloat(slopPx) / scale)
    }
    public func menu(_ item: Int32) { if let i = TextMenuItem(rawValue: item) { selectionField?.ui.perform(i) } }
    public func magnifierWidth(_ px: Int32) { selectionField?.ui.magnifierWidth = CGFloat(px) / scale }
    public var callIme: (Int32, Int32, Int32, Int32, Int32) -> Void = { _, _, _, _, _ in }
    /// Android's TextClassifier; the answer comes later through `suggested`.
    public var askForSelection: (String, Int32, Int32) -> Void = { _, _, _ in }
    private var onSuggestion: ((TextRange) -> Void)?
    func suggestSelection(_ text: String, _ r: TextRange, _ then: @escaping (TextRange) -> Void) { onSuggestion = then; askForSelection(text, Int32(r.min), Int32(r.max)) }
    public func suggested(_ start: Int, _ end: Int) { let f = onSuggestion; onSuggestion = nil; f?(TextRange(start, end)) }
    /// Sets the clipboard, or reads it when given nil.
    public var clipboard: (String?) -> String? = { _ in nil }
    func ime(_ c: ImeCall, _ a: Int = 0, _ b: Int = 0, _ d: Int = 0, _ e: Int = 0) { callIme(c.rawValue, Int32(a), Int32(b), Int32(d), Int32(e)) }
    var bounds: CGRect { CGRect(origin: .zero, size: size) }
    private var needsLayout = true, needsDraw = true
    private var boundaries: [Weak<LayoutNode>] = []
    private(set) var size = CGSize.zero, scale: CGFloat = 1
    private let platformState: MutableState<PlatformValues>
    /// Back actions of the content (`BackHandler`), asked after an open popup or dialog.
    public let backDispatcher = BackDispatcher()
    private let saveableStateRegistry: SaveableStateRegistry
    /// Kept while Android makes the activity again, for example when the phone turns.
    private static var keptViewModels: ViewModelStore?
    var viewRects: [Int32: CGRect] = [:]
    private var sentRects: [Int32: CGRect] = [:], sentRoots: [Int32] = []
    /// Asks Kotlin for a frame.
    public var requestFrame: () -> Void = {}
    public var layoutMs = 0.0, recordMs = 0.0, recomposeMs = 0.0

    public init(_ window: AndroidWindow, saved: [UInt8], content: @escaping () -> Void) {
        viewModelStore = ComposeView.keptViewModels ?? ViewModelStore(); ComposeView.keptViewModels = nil
        saveableStateRegistry = SaveableStateRegistry(propertyList: SavedState.decode(saved))
        platformState = mutableStateOf(window.values)
        apply(window)
        ComposeView.current = self
        rootNode.owner = self; rootNode.isolate()
        pointerDispatcher.overlays = { [unowned self] in self.overlayNodes }
        focusOwner.overlays = { [unowned self] in self.overlayNodes }
        recomposer.onFrameRequested = { [weak self] in self?.requestFrame() }
        let comp = Composition(rootNode: rootNode, applier: LayoutNodeApplier(root: rootNode), recomposer: recomposer)
        composition = comp
        let focus: FocusManager = focusOwner, insets = windowInsets
        comp.setContent { [unowned self] in
            let v = self.platformState.value
            CompositionLocalProvider(
                LocalDensity.provides(v.density), LocalConfiguration.provides(v.configuration), LocalWindowInfo.provides(v.windowInfo),
                LocalAccessibilityManager.provides(v.accessibility), LocalLayoutDirection.provides(v.layoutDirection),
                LocalFocusManager.provides(focus), LocalWindowInsetsHolder.provides(insets), LocalSaveableStateRegistry.provides(self.saveableStateRegistry),
                LocalLifecycle.provides(self.lifecycle), LocalLifecycleOwner.provides(self), LocalViewModelStoreOwner.provides(self)
            ) {
                CompositionLocalProvider(
                    LocalBackDispatcher.provides(self.backDispatcher), LocalView.provides(self),
                    LocalUriHandler.provides(PlatformUriHandler(view: self)), LocalClipboardManager.provides(PlatformClipboard(view: self)),
                    LocalHapticFeedback.provides(PlatformHapticFeedback(view: self)),
                    LocalSoftwareKeyboardController.provides(PlatformKeyboard(view: self)),
                    LocalColorScheme.provides(v.configuration.isNightMode ? .dark : .light),
                    LocalContentColor.provides(v.configuration.isNightMode ? Color(1, 1, 1) : Color(0, 0, 0))
                ) { content() }
            }
        }
    }

    /// The size, the screen's density and the settings: at the start and whenever Android changes them.
    public func update(_ window: AndroidWindow) {
        let resized = apply(window)
        if platformState.value != window.values { platformState.value = window.values }
        if resized { needsLayout = true; needsDraw = true }
        requestFrame()
    }
    @discardableResult private func apply(_ w: AndroidWindow) -> Bool {
        let before = (size, scale)
        scale = w.density; size = CGSize(width: w.width, height: w.height)
        textScale = scale; PixelGrid.scale = scale; PixelGrid.roundsDimensions = true; AndroidFlingBehavior.density = scale
        return before != (size, scale)
    }
    public func updateInsets(_ i: AndroidInsets) {
        let h = windowInsets
        if h.safeArea.value != i.systemBars { h.safeArea.value = i.systemBars }
        let status = WindowInsets(top: i.statusBar)
        if h.statusBar.value != status { h.statusBar.value = status }
        if h.imeTarget.value != i.imeTarget { h.imeTarget.value = i.imeTarget }
        if CGFloat(h.imeAnimation.value) != i.ime { MainActor.assumeIsolated { h.imeAnimation.snapTo(Float(i.ime)) } }     // Android sends every step of its own animation
        let shown = i.ime > 0 && i.ime == i.imeTarget
        if h.imeVisible.value != shown { h.imeVisible.value = shown }
        requestFrame()
    }
    /// 0 the view is gone, 1 made, 2 started, 3 resumed.
    public func moveLifecycle(_ to: Int32) { lifecycle.moveTo([.destroyed, .created, .started, .resumed][Int(min(max(to, 0), 3))]); requestFrame() }
    /// What `rememberSaveable` has, for Android to keep if it stops the app.
    public func save() -> [UInt8] { SavedState.encode(saveableStateRegistry.performSavePropertyList()) }
    /// The view left its window. View models stay when Android is about to make the activity again.
    public func dispose(keepViewModels: Bool) {
        requestFrame = {}
        composition?.dispose(); composition = nil
        lifecycle.moveTo(.destroyed)
        if keepViewModels { ComposeView.keptViewModels = viewModelStore } else { viewModelStore.clear() }
        if ComposeView.current === self { ComposeView.current = nil }
    }

    // Back: a text selection first, then the top popup or dialog, then `BackHandler`. Otherwise it is Android's.
    public var canGoBack: Bool {
        if let f = selectionField, !f.state.selection.collapsed { return true }
        if let top = overlayNodes.last, let o = top.overlay, o.onDismissRequest != nil, o.dismissOnBackPress { return true }
        return backDispatcher.canGoBack
    }
    public func goBack() -> Bool {
        defer { requestFrame() }
        if let f = selectionField, !f.state.selection.collapsed { f.ui.deselect(); return true }
        return dismissTopOverlay() || backDispatcher.goBack()
    }

    // Things only Android can do. Set by the calls between Swift and Kotlin.
    public var openUri: (String) -> Void = { _ in }

    func onLayoutRequested() { needsLayout = true; requestFrame() }
    func onDrawRequested() { needsDraw = true; requestFrame() }
    func onRelayoutBoundaryRequested(_ node: LayoutNode) { boundaries.append(Weak(node)); needsLayout = true; requestFrame() }
    func onSemanticsChanged() {}
    private lazy var semantics = SemanticsSnapshot()
    /// The semantics tree as words, laid out as in SemanticsSnapshot.write.
    public func semanticsWords() -> [Int32] { semantics.build(rootNode, overlays: overlayNodes, scale: scale); return semantics.words }
    public func performSemantics(_ id: Int32, _ action: Int32, _ x: Float, _ y: Float, _ text: String?) -> Bool {
        defer { requestFrame() }
        return semantics.perform(id, action, x, y, text)
    }
    public func clearFocus() { focusOwner.clearFocus() }
    var rootOffsetInWindow: CGPoint { .zero }
    var frameClock: FrameClock? { recomposer.frameClock }

    /// Same steps as ComposeView.step. Returns the frame's words, or nil when nothing changed.
    public func frame(nanos: Int64) -> [Int32]? {
        let t0 = CACurrentMediaTime()
        recomposer.frameClock.sendFrame(nanos)
        recomposer.performRecompose()
        let t1 = CACurrentMediaTime()
        if needsLayout {
            needsLayout = false
            let pending = boundaries; boundaries.removeAll()
            let ctx = MeasureContext(atlas: atlas, scale: scale, observer: observer, postLayout: postLayout)
            rootNode.measure(Constraints(minW: size.width, maxW: size.width, minH: size.height, maxH: size.height), ctx)
            rootNode.place(at: .zero, ctx)
            for b in pending.compactMap(\.value).sorted(by: { $0.depth < $1.depth }) where b.isAttached(to: rootNode) { b.remeasureAsBoundary(ctx) }
            layoutOverlayNodes(ctx)
            needsDraw = true
            if !postLayout.isEmpty { postLayout.flush(rootOffsetInWindow: .zero) }
        }
        updateOverlays(nanos)
        let t2 = CACurrentMediaTime()
        recomposeMs = (t1 - t0) * 1000; layoutMs = (t2 - t1) * 1000; recordMs = 0
        if recomposer.frameClock.hasAwaiters || recomposer.hasPendingWork { requestFrame() }
        guard needsDraw, let root = rootNode.isolationLayer else { return nil }
        needsDraw = false
        let roots = [root] + overlayNodes.compactMap(\.isolationLayer)
        writer.build(roots: roots, scale: scale)
        if roots.map(\.id) != sentRoots {
            sentRoots = roots.map(\.id)
            writer.out.append(Op.roots); writer.out.append(Int32(roots.count)); writer.out += sentRoots
        }
        for (id, r) in viewRects where sentRects[id] != r {
            writer.out.append(Op.viewFrame); writer.out.append(id)
            for v in [r.minX, r.minY, r.width, r.height] { writer.out.append(Int32(bitPattern: Float((v * scale).rounded()).bitPattern)) }
        }
        sentRects = viewRects
        recordMs = (CACurrentMediaTime() - t2) * 1000
        return writer.out
    }
    public var rootLayerID: Int32 { rootNode.isolationLayer?.id ?? 0 }
    public var recordedLayers: Int { writer.recorded }
    public var changedProperties: Int { writer.propsWritten }

    // Touch. Compose's pointer input sees every finger; a drag past the slop scrolls.
    private var down = CGPoint.zero, last = CGPoint.zero, chain: ScrollChain?
    private var samples: [(t: Int64, p: CGPoint)] = [], vertical = true
    /// The finger that scrolls, and whether this touch only closed a popup.
    private var dragging: Int64?, swallowed = false
    /// One of Android's touch events with all its fingers. `changed` went down or up in it.
    @MainActor public func touch(_ action: AndroidTouch, changed: Int64, _ fingers: [AndroidFinger], uptimeMs: Int64) {
        func at(_ f: AndroidFinger) -> CGPoint { CGPoint(x: CGFloat(f.x) / scale, y: CGFloat(f.y) / scale) }
        func send() {
            pointerDispatcher.process(fingers.map {
                let up = action == .up && $0.id == changed
                return .init(id: PointerId(value: Int($0.id)), position: at($0), pressed: !up, pressure: up ? 0 : CGFloat($0.pressure), type: $0.type, altitude: nil, azimuth: nil)
            }, uptime: uptimeMs, platform: nil)
        }
        let first = action == .down && fingers.count == 1, end = action == .cancel || action == .up && fingers.count == 1
        if first { swallowed = closePopup(under: at(fingers[0])) }
        if swallowed { if end { swallowed = false }; return }
        if action == .cancel { chain?.release(velocity: 0); chain = nil; dragging = nil; pointerDispatcher.cancelAll(); return }
        if first { chain = nil; dragging = changed; down = at(fingers[0]); last = down; samples = [(uptimeMs, down)] }
        guard let f = fingers.first(where: { $0.id == dragging }) else { if chain == nil { send() }; return }
        let p = at(f)
        if action == .move { samples.append((uptimeMs, p)); if samples.count > 6 { samples.removeFirst() } }
        if action == .up, changed == f.id {
            if let next = fingers.first(where: { $0.id != changed }) {      // another finger carries on from here
                dragging = next.id; last = at(next); samples = [(uptimeMs, last)]
                if chain == nil { down = last; send() }
                return
            }
            if let c = chain { if let a = samples.first, uptimeMs > a.t { c.release(velocity: (vertical ? a.p.y - p.y : a.p.x - p.x) / CGFloat(uptimeMs - a.t) * 1000) } else { c.release(velocity: 0) } }
            else { send() }
            chain = nil; dragging = nil
            return
        }
        if let chain { if action == .move { chain.dispatchDrag(vertical ? last.y - p.y : last.x - p.x) } }
        else {
            send()
            let d = CGPoint(x: p.x - down.x, y: p.y - down.y)
            vertical = abs(d.y) >= abs(d.x)
            if action == .move, max(abs(d.x), abs(d.y)) > 10 {
                let root = overlayNodes.last { $0.frame.contains(down) } ?? rootNode
                if !pointerDispatcher.claimsPan(at: down, translation: d, horizontal: !vertical, touches: fingers.count, root: root),
                   let c = ScrollChain(entries: root.scrollChain(at: down, vertical: vertical), vertical: vertical, clock: recomposer.frameClock) {
                    pointerDispatcher.cancelAll(); c.begin(); chain = c
                }
            }
        }
        last = p
    }
    /// As Compose's PopupLayout: a touch outside closes the top popup. Only a focusable popup keeps that touch from what is under it.
    private func closePopup(under p: CGPoint) -> Bool {
        guard let top = overlayNodes.last, let spec = top.overlay, case .popup = spec.kind, !top.frame.contains(p) else { return false }
        if spec.dismissOnClickOutside { spec.onDismissRequest?(); requestFrame() }
        return spec.focusable
    }
}
#endif
