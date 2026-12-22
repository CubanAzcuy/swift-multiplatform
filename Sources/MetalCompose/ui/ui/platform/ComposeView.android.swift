#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

/// Android's counterpart of ComposeView: same frame order, but the result is a list for Kotlin.
public final class ComposeView: LayoutOwner, LifecycleOwner, ViewModelStoreOwner, FocusOwnerProvider {
    public static var current: ComposeView?
    static let gestureDebug = false
    public let recomposer = Recomposer()
    public let lifecycle = Lifecycle()
    public let viewModelStore = ViewModelStore()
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
    private let size: CGSize, scale: CGFloat
    var viewRects: [Int32: CGRect] = [:]
    private var sentRects: [Int32: CGRect] = [:]
    /// Asks Kotlin for a frame.
    public var requestFrame: () -> Void = {}
    public var layoutMs = 0.0, recordMs = 0.0, recomposeMs = 0.0

    public init(widthPx: Int, heightPx: Int, density: Float, content: @escaping () -> Void) {
        scale = CGFloat(density); size = CGSize(width: CGFloat(widthPx) / scale, height: CGFloat(heightPx) / scale); textScale = scale; PixelGrid.scale = scale; PixelGrid.roundsDimensions = true; AndroidFlingBehavior.density = scale
        ComposeView.current = self
        rootNode.owner = self; rootNode.isolate()
        recomposer.onFrameRequested = { [weak self] in self?.requestFrame() }
        lifecycle.moveTo(.resumed)
        let comp = Composition(rootNode: rootNode, applier: LayoutNodeApplier(root: rootNode), recomposer: recomposer)
        composition = comp
        var config = Configuration.fallback
        config.screenWidthDp = size.width; config.screenHeightDp = size.height
        let registry = SaveableStateRegistry(propertyList: [:]), focus: FocusManager = focusOwner, insets = windowInsets
        comp.setContent { [unowned self] in
            CompositionLocalProvider(
                LocalDensity.provides(Density(density: self.scale)), LocalConfiguration.provides(config),
                LocalWindowInfo.provides(WindowInfo(isWindowFocused: true, containerSize: self.size)),
                LocalFocusManager.provides(focus), LocalWindowInsetsHolder.provides(insets), LocalSaveableStateRegistry.provides(registry),
                LocalLifecycle.provides(self.lifecycle), LocalLifecycleOwner.provides(self), LocalViewModelStoreOwner.provides(self)
            ) { content() }
        }
    }

    func onLayoutRequested() { needsLayout = true; requestFrame() }
    func onDrawRequested() { needsDraw = true; requestFrame() }
    func onRelayoutBoundaryRequested(_ node: LayoutNode) { boundaries.append(Weak(node)); needsLayout = true; requestFrame() }
    func onSemanticsChanged() {}
    private lazy var semantics = SemanticsSnapshot(scale: scale)
    /// The semantics tree as words, laid out as in SemanticsSnapshot.write.
    public func semanticsWords() -> [Int32] { semantics.build(rootNode, viewRects); return semantics.words }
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
            needsDraw = true
            if !postLayout.isEmpty { postLayout.flush(rootOffsetInWindow: .zero) }
        }
        updateOverlays(nanos)
        let t2 = CACurrentMediaTime()
        recomposeMs = (t1 - t0) * 1000; layoutMs = (t2 - t1) * 1000; recordMs = 0
        if recomposer.frameClock.hasAwaiters || recomposer.hasPendingWork { requestFrame() }
        guard needsDraw, let root = rootNode.isolationLayer else { return nil }
        needsDraw = false
        writer.build(roots: [root], scale: scale)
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

    // Touch. Compose's pointer input sees everything; a vertical drag past the slop scrolls.
    private var down = CGPoint.zero, last = CGPoint.zero, chain: ScrollChain?
    private var samples: [(t: Int64, p: CGPoint)] = [], vertical = true
    @MainActor public func touch(action: Int, xPx: Float, yPx: Float, uptimeMs: Int64) {
        let p = CGPoint(x: CGFloat(xPx) / scale, y: CGFloat(yPx) / scale)
        func send(_ pressed: Bool) {
            pointerDispatcher.process([.init(id: PointerId(value: 1), position: p, pressed: pressed, pressure: pressed ? 1 : 0, type: .touch, altitude: nil, azimuth: nil)], uptime: uptimeMs, platform: nil)
        }
        switch action {
        case 0:
            down = p; last = p; samples = [(uptimeMs, p)]; chain = nil
            send(true)
        case 2:
            samples.append((uptimeMs, p)); if samples.count > 6 { samples.removeFirst() }
            if let chain { chain.dispatchDrag(vertical ? last.y - p.y : last.x - p.x) }
            else {
                send(true)
                let dx = abs(p.x - down.x), dy = abs(p.y - down.y)
                vertical = dy >= dx
                if max(dx, dy) > 10, let c = ScrollChain(entries: rootNode.scrollChain(at: down, vertical: vertical), vertical: vertical, clock: recomposer.frameClock) {
                    pointerDispatcher.cancelAll(); c.begin(); chain = c
                }
            }
            last = p
        case 1:
            if let c = chain, let a = samples.first, uptimeMs > a.t { c.release(velocity: (vertical ? a.p.y - p.y : a.p.x - p.x) / CGFloat(uptimeMs - a.t) * 1000) }
            else if chain == nil { send(false) }
            chain = nil
        default: chain?.release(velocity: 0); chain = nil; pointerDispatcher.cancelAll()
        }
    }
}
#endif
