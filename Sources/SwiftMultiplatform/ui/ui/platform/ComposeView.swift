#if canImport(UIKit)
import UIKit
import Metal
import QuartzCore

/// CADisplayLink retains its target. Pointing it at the view would make view -> link -> view;
/// this proxy holds the view weakly so the view can deinit.
private final class DisplayLinkTarget {
    weak var owner: ComposeView?
    @objc func tick(_ link: CADisplayLink) {
        guard let owner else { link.invalidate(); return }
        owner.step(link)
    }
}

/// When the composition is torn down (Compose's ViewCompositionStrategy).
public enum ViewCompositionStrategy {
    /// Keep the composition (and all remembered state) until the view deallocates.
    case disposeOnDeinit
    /// Dispose when removed from the window; recompose from scratch when re-added.
    case disposeOnDetachedFromWindow
}

/// Per-frame timings (milliseconds) reported through `ComposeView.onFrame`.
public struct FrameTimings {
    public var frame: Int
    public var frameClockMs: Double      // animations and fling callbacks
    public var recomposeMs: Double       // apply snapshot writes + recompose invalid scopes
    /// Composable bodies that actually re-ran this frame (0 when the recompose phase only applied writes).
    public var recomposedScopes = 0
    public var layoutMs: Double          // measure + place (0 when nothing requested layout)
    public var recordMs: Double          // build the frame: re-record dirty layers, walk the layer tree
    public var encodeMs: Double          // encode and commit the command buffer
    public var gpuMs: Double             // GPU time of the most recently completed frame
    public var recordedLayers: Int
    public var renderedOffscreenLayers: Int
    // Per-tick diagnostics (the author's build): onFrame fires on every display tick.
    /// `CADisplayLink.timestamp` of this tick.
    public var timestamp: CFTimeInterval = 0
    /// Expected interval to the next tick (`targetTimestamp - timestamp`).
    public var targetInterval: CFTimeInterval = 0
    /// A frame was drawn and submitted on this tick.
    public var presented = false
    /// It wanted to draw but had no drawable or in-flight slot.
    public var gpuBlocked = false
    /// First tick after the display link was paused; the gap before it is idle time, not a drop.
    public var resumedFromIdle = false
    /// Why the view stays awake after this tick ("animation/fling", "recompose pending", ...).
    public var busyReasons: [String] = []
    /// Glyphs rasterized into the atlas on this tick and the time it took (inside recordMs).
    public var rasterizedGlyphs = 0
    public var glyphRasterMs: Double = 0
    /// Offscreen layer textures allocated on this tick (inside recordMs).
    public var offscreenTexturesAllocated = 0
    /// Core Animation's commit of the frame, native views in it included.
    public var commitMs: Double = 0
    /// From the display link's timestamp to our start: the main thread was busy with something else.
    public var startDelayMs: Double = 0
    /// Waits inside encodeMs: for a drawable, and for the GPU to take the command buffer.
    public var drawableWaitMs: Double = 0, scheduleWaitMs: Double = 0
    /// Instanced draw calls encoded for the frame (after merging adjacent draws).
    public var drawCalls = 0
    /// Builds with the render thread: what the last frame it finished took there, the wait for a drawable included. 0 otherwise.
    public var renderThreadMs: Double = 0

    public var cpuMs: Double { frameClockMs + recomposeMs + layoutMs + recordMs + encodeMs }
}

nonisolated(unsafe) private var largeContentKey: UInt8 = 0

/// One UIView + one CAMetalLayer hosting a composition.
///
/// Frame phases, as in Compose: (1) frame clock: animations, fling; (2) apply snapshot writes and
/// recompose; (3) measure and place dirty nodes (lazy lists subcompose here); (4) draw: re-record only
/// dirty layers, reuse cached offscreen textures, and encode one command buffer.
/// The display link runs only while a phase has work: 0 Hz at idle.
public final class ComposeView: UIView, LayoutOwner, LifecycleOwner, ViewModelStoreOwner, FocusOwnerProvider {
    public override class var layerClass: AnyClass { CAMetalLayer.self }
    var metalLayer: CAMetalLayer { layer as! CAMetalLayer }
    var metalLayerDrawableSize: CGSize { metalLayer.drawableSize }
    /// Popups / Dialogs above UIKit interop views (see OverlayHostView).
    var overlayHost: OverlayHostView?
    /// Compose content above behind-placed native views (`UIKitInteropProperties(placedAsOverlay: false)`).
    var contentHost: OverlayHostView?
    /// Split mode: what the view's own layer, only the background there, was last cleared with. It keeps showing that,
    /// so it is not rendered again (a window-sized clear and present every frame) until this changes.
    private var clearedBackground: ClearedBackground?
    private struct ClearedBackground: Equatable {
        var size: CGSize, red: Double, green: Double, blue: Double, readable: Bool
    }
    /// Tests: how often the view's own layer was rendered to.
    private(set) var ownLayerRenders = 0
    /// Interop subviews need restacking (added, removed, placement or draw order changed).
    var interopOrderDirty = false

    public override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let v = super.hitTest(point, with: event)
        // Native views inside a Popup/Dialog sit above its Compose content: they keep their touches.
        if usesOverlayHost, self.point(inside: point, with: event), overlayOwnsPoint(point) {
            if let v, v !== self, let c = interopContainer(of: v), overlayRoot(of: c.anchor) { return v }
            return self
        }
        // A behind-placed native view under a Compose handler drawn above it: Compose's touch.
        if let v, v !== self, let c = interopContainers.first(where: { !$0.placedAsOverlay && v.isDescendant(of: $0) }),
           composeAbove(c, at: point) { return self }
        return v
    }

    public let recomposer = Recomposer()
    /// Created -> resumed while in a window and the app is active; stopped in the background.
    public private(set) var lifecycle = Lifecycle()
    /// Root ViewModelStore (Compose's ComponentActivity store): cleared when the view is deallocated.
    public let viewModelStore = ViewModelStore()
    public var compositionStrategy: ViewCompositionStrategy = .disposeOnDeinit

    /// Frames actually submitted to the GPU (stays constant while idle).
    public private(set) var renderedFrameCount = 0
    /// Counts the layouts and moves, drawn or not.
    private(set) var layoutGeneration = 0
    /// True while the display link is paused (nothing to recompose, lay out, animate or draw).
    public var isIdle: Bool { link?.isPaused ?? true }
    /// Layers re-recorded in the last frame (0 while only transforms/alpha animate).
    public internal(set) var lastFrameRecordedLayers = 0
    /// Called on every display tick with its timings (main thread). Filter on `presented` for drawn
    /// frames. A gap above one `targetInterval` that isn't `resumedFromIdle` is a missed vsync.
    public var onFrame: ((FrameTimings) -> Void)?

    /// Compose's `showLayoutBounds`: a red line around every layout node, for debugging.
    public var showLayoutBounds = false {
        didSet {
            guard showLayoutBounds != oldValue else { return }
            markAllDirty(rootNode); overlayNodes.forEach(markAllDirty)
            needsDraw = true
            wake()
        }
    }
    private var parentContext: FollowedCompositionContext?
    /// Compose's `setParentCompositionContext`: the content sees what is provided where `parent` was taken (with
    /// `rememberCompositionContext()`), also after that changes there. Another context composes the content again; the
    /// same one again does nothing. The view keeps its own recomposer.
    public func setParentCompositionContext(_ parent: CompositionContext?) {
        if let parent, parentContext?.isFor(parent) == true { return }
        if parent == nil, parentContext == nil { return }
        parentContext = parent.map(FollowedCompositionContext.init)
        guard composition != nil else { return }
        composition?.dispose(); composition = nil
        recomposer.finishMovableContent()
        detachRemovedNodes()
        createComposition()
        rootNode.requestLayout()
        wake()
    }

    private var content: () -> Void
    private let contentVersion = mutableStateOf(0)
    /// Compose's `setContent`: shows this instead, and composes again after `disposeComposition()`.
    public func setContent(_ content: @escaping () -> Void) {
        self.content = content
        contentVersion.value += 1
        if composition == nil { createComposition(); updateLifecycle(); rootNode.requestLayout(); wake() }
    }
    /// Whether there is a composition (Compose's `hasComposition`).
    public var hasComposition: Bool { composition != nil }
    let renderer: MetalRenderer
    /// True when the drawable is extended-range (`bgr10_xr`): Display P3 colours render unclipped.
    public var isExtendedRange: Bool { renderer.pixelFormat != .bgra8Unorm }
    let atlas: GlyphAtlas
    private let observer = OwnerObserver()
    let frameBuilder: FrameBuilder
    /// Compose's RootMeasurePolicy: what is at the top is measured with the view's constraints, the least size too.
    let rootNode = LayoutNode(kind: .box(.topStart, propagateMin: true))
    var scrollsToTopProxy: ScrollsToTopProxy?
    #if !os(tvOS)
    var keyboardDrag: KeyboardDragProxy?
    #endif
    var scrubbing: ScrollIndicatorNode?
    var lastTouchDown: CFTimeInterval = 0
    /// Where the current touch sequence's first finger went down (pan routing uses it, as UIScrollView).
    var touchDownLocation: CGPoint?
    /// The native view the scroll pan's first touch went down on, and when.
    private var nativeTouch: (view: UIView, at: TimeInterval)?
    private weak var scrollPan: UIPanGestureRecognizer?
    /// The moving page a touch just stopped, until that touch lifts or drags it; and the touches that did.
    var heldScroll: ScrollChain?
    /// Mac: the scroller the mouse is down on.
    var heldScroller: ScrollIndicatorNode?
    #if targetEnvironment(macCatalyst)
    /// The touchpad and the wheel (DesktopScrollable.apple.swift).
    lazy var macScroll = MacScroll(self)
    private var toolTips: ToolTipBridge?
    /// The window's title bar, while a page draws its own (`MacTitlebar`).
    var titlebarClaims = 0, ownsTitlebar = false, keptTitle: UITitlebarTitleVisibility?
    let windowButtons = mutableStateOf(CGFloat(0))
    var sceneGeometry: NSKeyValueObservation?
    /// The window behind is a see-through sheet (`NavigationSplitViewStyle.window`): how many ask for it, and what it takes to undo it.
    var sheetClaims = 0, windowSheet: WindowSheet?, sheetRetry = false
    let seesThroughState = mutableStateOf(false)
    #endif
    private var heldTouches = Set<ObjectIdentifier>()
    private var seenSemantics: Int32 = -1

    /// A system drag (drag and drop) took the touch: stop the scroll in place (no fling) and cancel the
    /// pointer handlers, so nothing else moves under the lifted item (UIScrollView does the same).
    func cancelGesturesForSystemDrag() {
        scrolling?.release(velocity: 0)
        scrolling = nil
        if let pan = scrollPan, pan.state == .began || pan.state == .changed {
            pan.isEnabled = false
            pan.isEnabled = true
        }
        pointerDispatcher.cancelAll()
    }

    /// A pan that starts on a showing scroll indicator, after the finger was held, scrubs (UIKit behaviour).
    func beginIndicatorScrub(_ g: UIPanGestureRecognizer) -> Bool {
        guard g.numberOfTouches > 0 || forceScrub else { return false }
        guard forceScrub || CACurrentMediaTime() - lastTouchDown >= ScrollIndicatorDefaults.scrubHoldDuration else { return false }
        let t = g.translation(in: self)
        let p = g.location(in: self)
        let start = CGPoint(x: p.x - t.x, y: p.y - t.y)
        var nodes: [ScrollIndicatorNode] = []
        rootNode.allNodes(ScrollIndicatorNode.self, into: &nodes)
        guard let hit = nodes.last(where: { $0.scrubTarget()?.contains(start) == true }) else { return false }
        hit.beginScrub(finger: hit.element.vertical ? start.y : start.x)
        hit.moveScrub(finger: hit.element.vertical ? p.y : p.x)
        scrubbing = hit
        return true
    }
    /// Test hook: scrub the indicator under `start` to `end` (view points).
    public func performIndicatorScrub(from start: CGPoint, to end: CGPoint) -> Bool {
        var nodes: [ScrollIndicatorNode] = []
        rootNode.allNodes(ScrollIndicatorNode.self, into: &nodes)
        guard let hit = nodes.last(where: { $0.scrubTarget()?.contains(start) == true }) else { return false }
        hit.beginScrub(finger: hit.element.vertical ? start.y : start.x)
        hit.moveScrub(finger: hit.element.vertical ? end.y : end.x)
        hit.endScrub()
        return true
    }
    var forceScrub: Bool { false }
    /// Test hook: drag the first showing indicator's thumb by `delta` points; returns the thumb's start point.
    public func performIndicatorScrub(by delta: CGFloat) -> CGPoint? {
        var nodes: [ScrollIndicatorNode] = []
        rootNode.allNodes(ScrollIndicatorNode.self, into: &nodes)
        guard let n = nodes.first(where: { $0.scrubTarget() != nil }), let r = n.scrubTarget() else { return nil }
        let c = CGPoint(x: r.midX, y: r.midY)
        let end = n.element.vertical ? CGPoint(x: c.x, y: c.y + delta) : CGPoint(x: c.x + delta, y: c.y)
        _ = performIndicatorScrub(from: c, to: end)
        return c
    }
    #if !os(tvOS)
    var contextMenuBridge: ContextMenuBridge?
    var uiKitDragAndDropManager: UIKitDragAndDropManager?
    #endif
    private var scrollsToTopEnabled = true
    private(set) var composition: Composition?
    private var link: CADisplayLink?
    private var needsLayout = true
    var needsDraw = true
    #if MC_RENDER_THREAD
    let renderInbox = RenderInbox()
    /// Frames given to the render thread (tests), and the last one's drawable wait, time there and draw calls.
    var framesHandedOver = 0
    var lastRenderJob = (drawableWaitMs: 0.0, encodeMs: 0.0, drawCalls: 0)
    #endif
    private var idleFrames = 0
    private var purgeWork: DispatchWorkItem?
    /// For as long as the view lives.
    private var observers: [NSObjectProtocol] = []
    /// While it is in a window.
    private var windowObservers: [NSObjectProtocol] = []
    /// Where the hosting scene is: foreground active → resumed, foreground inactive (another window has
    /// focus, app switcher, Control Center) → started, background → created. Per scene, so each window
    /// of a multi-window app has its own lifecycle.
    private var sceneState: Lifecycle.State = UIApplication.shared.applicationState == .background ? .created : .resumed
    private let colorSchemeState: MutableState<ColorScheme>
    private let typographyState: MutableState<Typography>
    private let platformState: MutableState<PlatformValues>
    private var scrolling: ScrollChain?
    private var scrollVertical = true
    private var lastPan: CGFloat = 0
    /// The pan's velocity at its last two `.changed` events (along the scroll axis).
    private var panVelocities: (CGFloat, CGFloat) = (0, 0)
    private let postLayout = PostLayoutQueue()
    /// Back actions of the content (`BackHandler`, `NavigationStack`): ask `canGoBack` before the host's own back gesture,
    /// and call `goBack()` for a hardware or menu command.
    public let backDispatcher = BackDispatcher()
    lazy var pointerDispatcher = PointerInputDispatcher(root: rootNode)
    lazy var focusOwner = FocusOwner(root: rootNode)
    /// `overlayNodes` as last collected.
    var foundOverlays: (version: Int, nodes: [LayoutNode])?
    var accessibilityBridge: AccessibilityBridge?
    private var touchIds: [ObjectIdentifier: Int] = [:]
    private var nextTouchId = 0
    private var hover: HoverTarget?
    private var lastWheel: CGPoint = .zero
    let windowInsets = WindowInsetsHolder()
    var keyboardInsets: WindowInsetsHolder { windowInsets }
    var imeTask: Task<Void, Never>?
    /// Native views embedded with UIKitView, positioned after each layout.
    var interopViews: [ObjectIdentifier: UIView] = [:]

    /// Root SaveableStateRegistry: everything `rememberSaveable`d in this view (lazy list items, scroll
    /// positions included) for process-death restoration. See `saveState()` / `restoredState`.
    public let saveableStateRegistry: SaveableStateRegistry

    /// Key under which the state goes into an NSUserActivity's userInfo.
    public static let stateRestorationKey = "SwiftMultiplatform.saveableState"

    /// ui-test hears of every view before it composes (Compose's ViewRootForTest.onViewCreatedCallback).
    nonisolated(unsafe) static var onViewCreatedForTest: ((ComposeView) -> Void)?

    /// `restoredState`: what `saveState()` returned before the app was killed (e.g. from
    /// `ComposeView.restoredState(from: scene.session.stateRestorationActivity)`).
    public init?(frame: CGRect = .zero, restoredState: [String: Any]? = nil, content: @escaping () -> Void) {
        saveableStateRegistry = SaveableStateRegistry(propertyList: restoredState ?? [:])
        guard let r = MetalRenderer() else { return nil }
        renderer = r
        atlas = r.context.atlas   // shared by every ComposeView (6.7.17)
        frameBuilder = FrameBuilder(device: r.device, atlas: atlas, observer: observer, buffers: r.context.buffers, textures: r.context.textures)
        frameBuilder.wideOffscreens = r.pixelFormat != .bgra8Unorm
        self.content = content
        colorSchemeState = mutableStateOf(ColorScheme.light)
        typographyState = mutableStateOf(Typography.default)
        platformState = mutableStateOf(PlatformValues(
            density: Density(density: 2), configuration: .fallback,
            windowInfo: WindowInfo(isWindowFocused: true, containerSize: frame.size),
            accessibility: .current(), layoutDirection: .ltr))
        super.init(frame: frame)
        inputSnapshotType = Modifier.self
        r.gpuTiming.onFailure = { [weak self] in
            DispatchQueue.main.async { self?.redrawAfterGPUFailure() }
        }

        metalLayer.device = r.device
        metalLayer.pixelFormat = r.pixelFormat
        if r.pixelFormat == .bgr10_xr {
            // Gamma-encoded extended sRGB: sRGB colours render as before; P3 colours map outside 0…1.
            metalLayer.colorspace = CGColorSpace(name: CGColorSpace.extendedSRGB)
        }
        metalLayer.framebufferOnly = true
        metalLayer.isOpaque = true
        // Always three. Going down to two at rest saved one buffer, but the frames after the next touch sometimes waited 25 to
        // 50 ms in nextDrawable for the third to come back (measured on an A14 iPad): a hitch now and then as a scroll began.
        metalLayer.maximumDrawableCount = 3
        // Never stretch a stale frame while the size changes (the next frame is drawn synchronously).
        metalLayer.contentsGravity = .topLeft
        metalLayer.needsDisplayOnBoundsChange = false
        isOpaque = true
        #if !os(tvOS)
        isMultipleTouchEnabled = true
        #endif

        rootNode.owner = self; rootNode.windowRulers = RulerSource(rootNode, 0); rootNode.windowRulers?.update(WindowInsetsRulersProvider.result(windowInsets))
        rootNode.isolate()
        recomposer.onFrameRequested = { [weak self] in self?.wake() }   // weak: the recomposer must not own the view
        updateTheme()
        lifecycle.moveTo(.created)
        Self.onViewCreatedForTest?(self)
        createComposition()

        let pan = UIPanGestureRecognizer(target: self, action: #selector(onPan(_:)))
        scrollPan = pan
        #if !os(tvOS)
        pan.allowedScrollTypesMask = .all          // trackpad and mouse wheel (iPad, Mac Catalyst, "Designed for iPad")
        #endif
        pan.delegate = self
        addGestureRecognizer(pan)
        let tracker = TouchIndicatorRecognizer(target: nil, action: nil)
        tracker.delegate = self
        addGestureRecognizer(tracker)
        touchTracker = tracker
        if ProcessInfo.processInfo.environment["MC_SHOW_TOUCHES"] == "1" { showsTouches = true }
        #if !os(tvOS)
        let hover = UIHoverGestureRecognizer(target: self, action: #selector(onHover(_:)))
        addGestureRecognizer(hover)
        addInteraction(UIPointerInteraction(delegate: self))
        #if targetEnvironment(macCatalyst)
        toolTips = ToolTipBridge(self)
        #endif
        pencilBridge.install(on: self)
        scribbleBridge.install(on: self)
        let lcv = LargeContentViewerBridge(self)
        largeContentViewerBridge = lcv
        addInteraction(UILargeContentViewerInteraction(delegate: lcv))
        #endif
        focusOwner.onFocusGained = { [weak self] in
            guard let self else { return }
            // Not from a text field that is being typed in: it would take that for the keyboard being dismissed and clear the focus that
            // just moved. The field gives the keyboard back itself when it hears it lost the focus.
            if !self.isFirstResponder, !self.textInputService.isTyping { _ = self.becomeFirstResponder() }
            self.focusSystemBridge.composeFocusChanged()
        }
        accessibilityBridge = AccessibilityBridge(view: self)
        MotionDurationScale.update()
        #if !os(tvOS)
        observers.append(NotificationCenter.default.addObserver(forName: UIResponder.keyboardWillChangeFrameNotification,
                                                                object: nil, queue: .main) { [weak self] n in
            self?.keyboardWillChange(n)
        })
        #endif
        pointerDispatcher.overlays = { [unowned self] in self.overlayNodes }
        focusOwner.overlays = { [unowned self] in self.overlayNodes }
        #if os(tvOS)
        tilt = TVTilt.add(to: self)
        let buttonShapes: [NSNotification.Name] = []
        #else
        let buttonShapes = [UIAccessibility.buttonShapesEnabledStatusDidChangeNotification]
        #endif
        for name in [UIAccessibility.reduceMotionStatusDidChangeNotification, UIAccessibility.boldTextStatusDidChangeNotification,
                     UIAccessibility.voiceOverStatusDidChangeNotification, UIAccessibility.invertColorsStatusDidChangeNotification,
                     UIAccessibility.reduceTransparencyStatusDidChangeNotification,
                     UIAccessibility.darkerSystemColorsStatusDidChangeNotification,
                     UIAccessibility.onOffSwitchLabelsDidChangeNotification] + buttonShapes {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                guard let self else { return }
                MotionDurationScale.update()
                self.updateTheme()
                self.accessibilityBridge?.invalidate()
            })
        }

        var followed: [UITrait] = [UITraitUserInterfaceStyle.self, UITraitPreferredContentSizeCategory.self,
                                   UITraitAccessibilityContrast.self, UITraitLayoutDirection.self,
                                   UITraitLegibilityWeight.self, UITraitActiveAppearance.self,
                                   UITraitHorizontalSizeClass.self, UITraitVerticalSizeClass.self]
        #if !os(tvOS)
        followed.append(UITraitUserInterfaceLevel.self)      // on a device that is dark anyway, a sheet changes nothing else
        #endif
        registerForTraitChanges(followed) { (view: ComposeView, _: UITraitCollection) in
            view.updateTheme()
        }
    }

    public required init?(coder: NSCoder) { fatalError("not supported") }

    deinit {
        LayoutNode.ownerGone()
        link?.invalidate()
        purgeWork?.cancel()
        (observers + windowObservers).forEach(NotificationCenter.default.removeObserver)
        lifecycle.moveTo(.destroyed)
        composition?.dispose()    // forgets remembered values, disposes lazy item compositions
        KeptNativeViews.release(of: nil)
        viewModelStore.clear()
        // Its nodes can't reach this view any more to give back what they held.
        let held = keepScreenOnCount
        if held > 0 { MainActor.assumeIsolated { KeepScreenOn.add(-held) } }
        // Flings and animations waiting for a frame: none will come, so let them see that they were cancelled and end.
        let clock = recomposer.frameClock
        MainActor.assumeIsolated { for chain in ScrollChain.running.values where chain.clock === clock { chain.cancel() } }
        recomposer.cancel()      // no frame comes for effects that would still run (Compose's window recomposer is cancelled too)
        clock.sendFrame(clock.lastFrameNanos)
    }

    private var touchTracker: TouchIndicatorRecognizer?
    private var touchOverlay: TouchIndicatorView?
    /// Draws a dot under every finger (for demos and screen recordings).
    public var showsTouches = false {
        didSet {
            guard showsTouches != oldValue else { return }
            if showsTouches {
                let v = TouchIndicatorView(frame: bounds)
                v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                addSubview(v)
                touchOverlay = v
                touchTracker?.overlay = v
            } else {
                touchOverlay?.removeFromSuperview(); touchOverlay = nil; touchTracker?.overlay = nil
            }
        }
    }

    /// Disposes the composition now (Compose's `ComposeView.disposeComposition()`): remembered values are
    /// forgotten and effects disposed. The view shows nothing until content is set again.
    public func disposeComposition() {
        lifecycle.moveTo(.destroyed)
        composition?.dispose()
        KeptNativeViews.release(of: nil)
        composition = nil
        recomposer.finishMovableContent()      // what lazy items let go of has nowhere to arrive now
        detachRemovedNodes()                   // no frame follows in which they would hear it
    }

    private func createComposition() {
        guard composition == nil else { return }
        if lifecycle.currentStateUntracked == .destroyed { lifecycle = Lifecycle(); lifecycle.moveTo(.created) }
        let comp = Composition(rootNode: rootNode, applier: LayoutNodeApplier(root: rootNode), recomposer: recomposer)
        composition = comp
        let lifecycle = self.lifecycle, version = contentVersion
        let colors = colorSchemeState, typography = typographyState
        let registry = saveableStateRegistry
        let platform = platformState
        let focusManager: FocusManager = focusOwner
        let keyboard = PlatformKeyboardController(self)
        let textInput = textInputService
        let insets = windowInsets, back = backDispatcher
        // Weakly: the view owns the composition, so holding it here would keep both forever. Made once: new ones each time would
        // count as changed locals, and nothing below could skip.
        let viewLocal = LocalView.providesComputed { [weak self] _ in self }
        let lifecycleOwnerLocal = LocalLifecycleOwner.providesComputed { [weak self] _ in self }
        let viewModelStoreOwnerLocal = LocalViewModelStoreOwner.providesComputed { [weak self] _ in self }
        let parent = parentContext?.values
        let body = { [weak self] in
            let scheme = colors.value
            let pv = platform.value
            CompositionLocalProvider(
                LocalDensity.provides(pv.density),
                LocalConfiguration.provides(pv.configuration),
                LocalWindowInfo.provides(pv.windowInfo),
                LocalAccessibilityManager.provides(pv.accessibility),
                LocalLayoutDirection.provides(pv.layoutDirection),
                LocalFocusManager.provides(focusManager),
                LocalWindowInsetsHolder.provides(insets),
                LocalSoftwareKeyboardController.provides(keyboard),
                LocalTextInputService.provides(textInput),
                viewLocal,
                LocalSaveableStateRegistry.provides(registry),
                LocalBackDispatcher.provides(back),
                LocalLifecycle.provides(lifecycle),
                lifecycleOwnerLocal,
                viewModelStoreOwnerLocal,
                LocalColorScheme.provides(scheme),
                LocalTypography.provides(typography.value),
                LocalContentColor.provides(scheme.label)
            ) {
                // A group that can be skipped: another value above runs only what reads it, not the whole page, as with the content
                // lambda in Compose.
                Restartable { _ = version.value; self?.content() }
            }
        }
        comp.setContent {
            if let parent { CompositionLocalProvider(parent.value) { body() } } else { body() }
        }
    }

    // MARK: State restoration (process death)

    /// Property-list snapshot of every saveable value, safe for NSUserActivity / NSCoder.
    /// Call from `sceneDidEnterBackground` / `stateRestorationActivity(for:)`.
    public func saveState() -> [String: Any] { saveableStateRegistry.performSavePropertyList() }

    /// Writes `saveState()` into the activity's userInfo (e.g. `scene.userActivity`).
    public func saveState(to activity: NSUserActivity) {
        activity.addUserInfoEntries(from: [ComposeView.stateRestorationKey: saveState()])
    }

    /// Reads what `saveState(to:)` stored, for `ComposeView(restoredState:)`.
    public static func restoredState(from activity: NSUserActivity?) -> [String: Any]? {
        activity?.userInfo?[stateRestorationKey] as? [String: Any]
    }

    private var boldText: Bool?

    private func updateTheme() {
        let bold = traitCollection.legibilityWeight == .bold
        if let was = boldText, was != bold {
            BoldText.use(traitCollection)
            atlas.reset()
            func remeasure(_ x: LayoutNode) { x.requestLayout(); x.children.forEach(remeasure) }
            remeasure(rootNode); overlayNodes.forEach(remeasure)
        }
        boldText = bold
        var tint: UIColor = tintColor ?? .systemBlue
        #if targetEnvironment(macCatalyst)
        // The Mac's blue accent (controlAccentColor) is a little deeper than systemBlue.
        if tint.resolvedColor(with: traitCollection) == UIColor.systemBlue.resolvedColor(with: traitCollection) { tint = UIColor(red: 0, green: 122 / 255, blue: 1, alpha: 1) }
        #endif
        let scheme = ColorScheme.resolve(traitCollection, tint: tint)
        colorSchemeState.value = scheme
        typographyState.value = Typography.resolve(traitCollection)
        platformState.value = PlatformValues.resolve(self)
        let bg = scheme.background
        renderer.clearColor = MTLClearColor(red: Double(bg.r), green: Double(bg.g), blue: Double(bg.b), alpha: 1)
        if seesThrough { renderer.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0) }
        needsDraw = true
        wake()
    }

    public override func tintColorDidChange() {
        super.tintColorDidChange()
        updateTheme()
    }

    /// Where nothing is drawn, what lies behind the view shows.
    var seesThrough = false {
        didSet {
            guard seesThrough != oldValue else { return }
            isOpaque = !seesThrough
            metalLayer.isOpaque = !seesThrough
            metalLayer.pixelFormat = seesThrough ? renderer.transparentPixelFormat : renderer.pixelFormat
            clearedBackground = nil
            updateTheme()
        }
    }

    private func updateLifecycle() {
        guard lifecycle.currentStateUntracked != .destroyed else { return }
        lifecycle.moveTo(window != nil ? sceneState : .created)
    }

    // MARK: Lifecycle

    #if !os(tvOS)
    private var scrollShadow: ScrollShadow?
    #endif

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        clearedBackground = nil
        moveWatchers = []
        if window != nil { attach(); Haptics.prepare() } else { detach() }
        #if !os(tvOS)
        if ScrollShadow.isOn, window != nil, scrollShadow == nil { scrollShadow = ScrollShadow(host: self) }
        if window != nil, contextMenuBridge == nil {
            let bridge = ContextMenuBridge(view: self)
            addInteraction(UIContextMenuInteraction(delegate: bridge))
            contextMenuBridge = bridge
            let dnd = UIKitDragAndDropManager(view: self)
            let drag = UIDragInteraction(delegate: dnd)
            drag.isEnabled = true                      // off by default on iPhone
            addInteraction(drag)
            addInteraction(UIDropInteraction(delegate: dnd))
            uiKitDragAndDropManager = dnd
        }
        #endif
        if window != nil, scrollsToTop, scrollsToTopProxy == nil {
            let proxy = ScrollsToTopProxy(host: self)
            insertSubview(proxy, at: 0)
            proxy.fit(to: bounds)
            scrollsToTopProxy = proxy
        }
    }

    /// Test hook: the context menu a long-press at `p` (view points) would present.
    public func describeContextMenu(at p: CGPoint) -> String {
        #if os(tvOS)
        return "unavailable"
        #else
        return contextMenuBridge?.describe(at: p) ?? "no bridge"
        #endif
    }

    /// UIScrollView's `scrollsToTop` for the main Compose scroll container (status bar tap).
    public var scrollsToTop: Bool {
        get { scrollsToTopEnabled }
        set {
            scrollsToTopEnabled = newValue
            #if !os(tvOS)
            scrollsToTopProxy?.scrollsToTop = newValue
            #endif
        }
    }

    /// Test mode (ui-test's ComposeUiTest): no display link; frames are driven by `runTestFrame`.
    var manualFrames = false
    private var skipDraw = false

    private func attach() {
        if compositionStrategy == .disposeOnDetachedFromWindow { createComposition() }
        defer { updateLifecycle() }
        guard !manualFrames else { return }
        // Moved straight from one window to another: the old scene is let go of.
        windowObservers.forEach(NotificationCenter.default.removeObserver)
        windowObservers.removeAll()
        if link == nil {
            let target = DisplayLinkTarget()
            target.owner = self
            let l = CADisplayLink(target: target, selector: #selector(DisplayLinkTarget.tick(_:)))
            l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
            l.add(to: .main, forMode: .common)
            link = l
        }

        let nc = NotificationCenter.default
        windowObservers.append(nc.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { [weak self] _ in
            self?.trimMemory()
        })
        // Scene notifications for this window's scene only (UIApplication ones fire for every window).
        let scene = window?.windowScene
        if let scene {
            sceneState = Self.lifecycleState(scene.activationState)
        }
        if sceneState > .created { wake() } else { link?.isPaused = true }
        #if targetEnvironment(macCatalyst)
        windowObservers += watchFullScreen(scene)
        #endif
        func on(_ name: Notification.Name, _ state: Lifecycle.State) {
            windowObservers.append(nc.addObserver(forName: name, object: scene, queue: .main) { [weak self] _ in
                self?.setSceneState(state)
            })
        }
        if scene != nil {
            on(UIScene.didActivateNotification, .resumed)
            on(UIScene.willDeactivateNotification, .started)
            on(UIScene.willEnterForegroundNotification, .started)
            on(UIScene.didEnterBackgroundNotification, .created)
        } else {
            on(UIApplication.didBecomeActiveNotification, .resumed)
            on(UIApplication.willResignActiveNotification, .started)
            on(UIApplication.willEnterForegroundNotification, .started)
            on(UIApplication.didEnterBackgroundNotification, .created)
        }
    }

    static func lifecycleState(_ s: UIScene.ActivationState) -> Lifecycle.State {
        switch s {
        case .foregroundActive: return .resumed
        case .foregroundInactive: return .started
        case .background, .unattached: return .created
        @unknown default: return .created
        }
    }

    private func setSceneState(_ state: Lifecycle.State) {
        drainRenderThread()      // no GPU work is committed from the background, and caches become purgeable
        if state == .created { clearedBackground = nil }      // the system may drop the layer's picture in the background
        let wasBackground = sceneState <= .created
        sceneState = state
        updateLifecycle()
        if state <= .created {
            link?.isPaused = true
            atlas.setIdlePurgeable(true)
            TextureCache.shared.setPurgeable(true)
        } else if wasBackground {
            needsDraw = true
            wake()
        }
    }

    private func detach() {
        drainRenderThread()
        link?.invalidate()
        link = nil
        lastTick = 0      // the time away is no stall
        currentFrameRate = 0      // the next link is given the vote again
        purgeWork?.cancel()
        windowObservers.forEach(NotificationCenter.default.removeObserver)
        windowObservers.removeAll()
        #if targetEnvironment(macCatalyst)
        sceneGeometry = nil
        #endif
        updateLifecycle()
        if compositionStrategy == .disposeOnDetachedFromWindow {
            composition?.dispose()
            composition = nil
            recomposer.finishMovableContent()
            detachRemovedNodes()
        }
    }

    // MARK: LayoutOwner
    var dragAndDropManager: DragAndDropManager? {
        #if os(tvOS)
        nil
        #else
        uiKitDragAndDropManager
        #endif
    }

    /// Until the next frame: movable content may still be put in somewhere else.
    private var removedNodes: [LayoutNode] = []
    func onNodesRemoved(_ nodes: [LayoutNode]) { removedNodes += nodes }
    private func detachRemovedNodes() {
        while !removedNodes.isEmpty {
            let gone = removedNodes
            removedNodes.removeAll()
            for n in gone where n.rootOwner == nil { n.detachModifiers(from: self) }
        }
    }

    func onLayoutRequested() { needsLayout = true; wake(); contentSizeMayHaveChanged() }
    private func contentSizeMayHaveChanged() {
        if intrinsicAskedWidth != nil, !ownLayoutRequest, !isLayingOut, !LayoutNode.onlyScrolls { invalidateIntrinsicContentSize() }
    }
    func onRelayoutBoundaryRequested(_ node: LayoutNode) {
        relayoutBoundaries.append(node)
        needsLayout = true
        wake()
        contentSizeMayHaveChanged()
    }
    func onSemanticsChanged() { semanticsDirty = true }
    var windowOffsetOnScreen: CGPoint { window.map { $0.convert(CGPoint.zero, to: $0.screen.coordinateSpace) } ?? .zero }
    var rootOffsetInWindow: CGPoint { window.map { convert(CGPoint.zero, to: $0) } ?? .zero }
    var rootTransformInWindow: CGAffineTransform {
        guard let window else { return .identity }
        let o = convert(CGPoint.zero, to: window), x = convert(CGPoint(x: 1000, y: 0), to: window), y = convert(CGPoint(x: 0, y: 1000), to: window)
        let t = CGAffineTransform(a: (x.x - o.x) / 1000, b: (x.y - o.y) / 1000, c: (y.x - o.x) / 1000, d: (y.y - o.y) / 1000, tx: 0, ty: 0)
        // A view that is only moved gets exactly the identity, not one with rounding errors.
        let plain = abs(t.a - 1) < 1e-6 && abs(t.d - 1) < 1e-6 && abs(t.b) < 1e-6 && abs(t.c) < 1e-6
        return plain ? .identity : t
    }
    var frameClock: FrameClock? { recomposer.frameClock }
    /// Delegate of the UILargeContentViewerInteraction (the interaction holds it weakly).
    #if !os(tvOS)
    var largeContentViewerBridge: LargeContentViewerBridge? {
        get { objc_getAssociatedObject(self, &largeContentKey) as? LargeContentViewerBridge }
        set { objc_setAssociatedObject(self, &largeContentKey, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC) }
    }
    #endif
    var relayoutBoundaries: [LayoutNode] = []
    /// The width the last `intrinsicContentSize` was made with; nil until Auto Layout asks, and nothing is measured for it till then.
    var intrinsicAskedWidth: CGFloat?
    /// Set when the content was last measured only to say how big it would be: what is where on the screen is then not known.
    var measuredForSize = false
    /// `intrinsicContentSize` had no answer to give because the view fills its screen.
    var fillsScreen = false
    /// Set while this view asks for layouts of its own accord, which says nothing about the content's size.
    var ownLayoutRequest = false
    /// The content of a `ComposeViewRepresentable` takes what SwiftUI proposes.
    var takesWhatIsProposed = false
    var semanticsDirty = true
    func onDrawRequested() { needsDraw = true; wake() }
    private(set) lazy var modifierLocalManager: ModifierLocalManager = { let m = ModifierLocalManager(); m.request = { [weak self] in self?.onDrawRequested() }; return m }()
    private(set) lazy var positionWatch = PositionWatch(observer) { [weak self] in self?.onDrawRequested() }

    private var wokeFromIdle = false

    func wake() {
        idleFrames = 0
        purgeWork?.cancel()
        guard sceneState > .created else { return }      // in the background the frame clock stands; setSceneState wakes it
        if link?.isPaused == true {
            wokeFromIdle = true
        }
        link?.isPaused = false
    }

    private var currentFrameRate: Float = 0
    /// ProMotion: `Modifier.preferredFrameRate` votes apply to animation-driven frames; touches, scrolling
    /// and flings always get the full rate.
    private func updateFrameRate(_ link: CADisplayLink) {
        let interacting = pointerDispatcher.hasActivePointers || scrolling != nil
        let fps: Float = interacting ? 120 : (FrameRateVotes.vote(under: rootNode, overlayNodes) ?? 120)
        guard fps != currentFrameRate else { return }
        currentFrameRate = fps
        link.preferredFrameRateRange = fps >= 120 ? CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
            : CAFrameRateRange(minimum: min(fps, 30), maximum: fps, preferred: fps)
    }

    /// Taps the clickable element at `p` (view coordinates). For tests and fuzzing.
    /// A click whose release comes `holdFor` seconds after the press (like a real finger), so
    /// suspending gesture detectors see both events.
    public func performClick(at p: CGPoint, holdFor: TimeInterval) {
        let id = PointerId(value: -11)
        let t0 = CACurrentMediaTime()
        _ = pointerDispatcher.process([.init(id: id, position: p, pressed: true, pressure: 1, type: .touch, altitude: nil, azimuth: nil)],
                                      uptime: Self.uptime(t0), platform: nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + holdFor) { [weak self] in
            guard let self else { return }
            _ = self.pointerDispatcher.process([.init(id: id, position: p, pressed: false, pressure: 0, type: .touch, altitude: nil, azimuth: nil)],
                                               uptime: Self.uptime(CACurrentMediaTime()), platform: nil)
        }
    }

    /// Times the last frame stopped to let glass read what is behind it (diagnostics).
    public var lastGlassPasses: Int { renderer.lastGlassPasses }

    /// Test hook: drags the scroll chain at `p` by `delta` points (positive = finger moving down/right)
    /// over `steps` events, then releases with `releaseVelocity` (finger direction, points/s) unless nil.
    public func performScrollDrag(at p: CGPoint, delta: CGFloat, vertical: Bool = true, steps: Int = 10,
                                  releaseVelocity: CGFloat? = nil) {
        guard let chain = ScrollChain(entries: rootNode.scrollChain(at: p, vertical: vertical), vertical: vertical,
                                      clock: recomposer.frameClock) else { return }
        chain.begin()
        for _ in 0..<max(1, steps) { chain.dispatchDrag(-delta / CGFloat(max(1, steps))) }
        if let v = releaseVelocity { chain.release(velocity: -v) }
    }

    /// Test hook: a touch that presses at `from`, moves to `to` over `duration` seconds in ~60 Hz steps
    /// and lifts (goes through the pointer pipeline, so pointerInput drags see it).
    public func performDrag(from: CGPoint, to: CGPoint, duration: TimeInterval = 0.25) {
        let id = PointerId(value: -12)
        let steps = max(2, Int(duration * 60))
        func send(_ p: CGPoint, _ pressed: Bool) {
            _ = pointerDispatcher.process([.init(id: id, position: p, pressed: pressed, pressure: pressed ? 1 : 0, type: .touch,
                                                 altitude: nil, azimuth: nil)], uptime: Self.uptime(CACurrentMediaTime()), platform: nil)
        }
        send(from, true)
        for i in 1...steps {
            let f = CGFloat(i) / CGFloat(steps)
            let p = CGPoint(x: from.x + (to.x - from.x) * f, y: from.y + (to.y - from.y) * f)
            DispatchQueue.main.asyncAfter(deadline: .now() + duration * Double(f)) { [weak self] in
                guard let self else { return }
                _ = self.pointerDispatcher.process([.init(id: id, position: p, pressed: true, pressure: 1, type: .touch,
                                                          altitude: nil, azimuth: nil)], uptime: Self.uptime(CACurrentMediaTime()), platform: nil)
                if i == steps {
                    _ = self.pointerDispatcher.process([.init(id: id, position: p, pressed: false, pressure: 0, type: .touch,
                                                              altitude: nil, azimuth: nil)], uptime: Self.uptime(CACurrentMediaTime()), platform: nil)
                }
            }
        }
    }

    public func performClick(at p: CGPoint) {
        let id = PointerId(value: -10)
        let down = pointerDispatcher.process([.init(id: id, position: p, pressed: true, pressure: 1, type: .touch, altitude: nil, azimuth: nil)],
                                             uptime: Self.uptime(CACurrentMediaTime()), platform: nil)
        _ = down
        pointerDispatcher.process([.init(id: id, position: p, pressed: false, pressure: 0, type: .touch, altitude: nil, azimuth: nil)],
                                  uptime: Self.uptime(CACurrentMediaTime()) + 50, platform: nil)
    }

    /// A Liquid Glass lens drew its fallback this frame (drawable not yet readable): draw again.
    private var needsGlassRedraw = false

    public override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        updateSafeArea()
    }

    // MARK: EDR (HDR images)

    /// The drawable is rgba16Float + extended dynamic range (HDR content on screen).
    public private(set) var isPresentingEDR = false
    /// Whether the last drawn frame showed HDR content.
    private var lastFrameHadHDR = false
    /// Frame-clock time the EDR wind-down started (nil while HDR is visible).
    private var edrWindDownStart: Int64?
    /// Tests: treat the display as EDR-capable.
    static var assumeEDRDisplay = false

    private var displaySupportsEDR: Bool {
        if Self.assumeEDRDisplay { return true }
        if #available(iOS 16.0, macCatalyst 16.0, *) { return (window?.screen ?? UIScreen.main).potentialEDRHeadroom > 1 }
        return false
    }

    /// Switches the drawable to EDR while HDR content is visible (on demand: SDR frames keep the cheaper
    /// 10-bit format).
    private func enterEDRIfPossible() {
        edrWindDownStart = nil
        #if !os(tvOS)               // a TV switches its output to HDR as a whole, not per layer
        guard !isPresentingEDR, renderer.pixelFormat != .bgra8Unorm, renderer.context.offscreenWide != nil,
              displaySupportsEDR else { return }
        drainRenderThread()
        isPresentingEDR = true
        metalLayer.pixelFormat = .rgba16Float
        clearedBackground = nil
        if #available(iOS 16.0, macCatalyst 16.0, *) { metalLayer.wantsExtendedDynamicRangeContent = true }
        #endif
    }

    /// Back to the SDR drawable 1 s (frame clock) after HDR content left the screen; the display link stays
    /// awake until then ("EDR wind-down"), and the switch redraws once.
    private func windDownEDRIfIdle() {
        guard isPresentingEDR, !lastFrameHadHDR else { return }
        let now = recomposer.frameClock.lastFrameNanos
        guard let start = edrWindDownStart else { edrWindDownStart = now; return }
        guard now - start >= 1_000_000_000 else { return }
        edrWindDownStart = nil
        drainRenderThread()
        isPresentingEDR = false
        metalLayer.pixelFormat = renderer.pixelFormat
        clearedBackground = nil
        #if !os(tvOS)
        if #available(iOS 16.0, macCatalyst 16.0, *) { metalLayer.wantsExtendedDynamicRangeContent = false }
        #endif
        needsDraw = true
    }

    /// Commands drawn by the overlay host in the last frame (tests / diagnostics).
    var lastOverlayHostCommands = 0
    /// Commands drawn by the content host in the last frame (split mode; tests / diagnostics).
    var lastContentHostCommands = 0

    public override func layoutSubviews() {
        super.layoutSubviews()
        if let o = touchOverlay, subviews.last !== o { bringSubviewToFront(o) }
        scrollsToTopProxy?.fit(to: bounds)
        // Turning an iPad or resizing its window changes no trait.
        if let size = window?.bounds.size, size != platformState.untrackedValue.windowInfo.containerSize { platformState.value = PlatformValues.resolve(self) }
        var scale = window?.screen.scale ?? traitCollection.displayScale
        // A drawable can't exceed the GPU's texture limit (8192/16384 px): a very large view renders at a
        // lower scale instead of crashing in nextDrawable.
        let maxSide = CGFloat(renderer.device.supportsFamily(.apple3) ? 16_384 : 8_192)
        let longest = max(bounds.width, bounds.height)
        if longest * scale > maxSide { scale = max(0.1, floor(maxSide / longest * 100) / 100) }
        contentScaleFactor = scale
        let size = CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
        let resized = metalLayer.drawableSize != size
        if resized {
            drainRenderThread()
            metalLayer.drawableSize = size
        }
        ownLayoutRequest = true
        rootNode.requestLayout()
        ownLayoutRequest = false
        if let asked = intrinsicAskedWidth, asked != bounds.width { invalidateIntrinsicContentSize() }
        if fillsScreen, !isPinnedToScreen { fillsScreen = false; invalidateIntrinsicContentSize() }
        if resized { presentResizedFrame() }
    }

    /// The last frame is incomplete, and so may be the offscreen layers it rendered: record and draw everything again.
    func redrawAfterGPUFailure() {
        clearedBackground = nil
        markAllDirty(rootNode)
        overlayNodes.forEach(markAllDirty)
        forgetOffscreen(rootNode)
        overlayNodes.forEach(forgetOffscreen)
        needsDraw = true
        wake()
    }

    // MARK: Resize (window resizing, rotation, split view)

    /// Number of frames presented synchronously inside a resize transaction (diagnostics).
    public private(set) var resizeFramesPresented = 0
    private var resizeGeneration = 0
    var resizing = false
    /// Diagnostics: see `PresentTracker.takeReport`, and the last wait for a drawable (ms).
    public func takePresentReport() -> (shown: Int, gaps: Int, latency: Double, worst: Double) {
        renderer.presents.isOn = true
        return renderer.presents.takeReport()
    }
    public var lastDrawableWaitMs: Double { renderer.lastDrawableWait * 1000 }

    /// Draws the new size right now and presents it in the same Core Animation transaction as the
    /// bounds change, so the window edge and the content move together: no stretched or stale frame,
    /// no one-frame lag (presentsWithTransaction + waitUntilScheduled).
    private func presentResizedFrame() {
        guard window != nil, bounds.width >= 1, bounds.height >= 1, composition != nil else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        resizing = true
        recomposer.performRecompose(deferMovableContent: true)
        focusOwner.invalidateNodes(); modifierLocalManager.triggerUpdates()
        needsLayout = true
        let r = layoutAndDraw(transactional: true)
        if r.submitted { resizeFramesPresented += 1 }
        CATransaction.commit()
        // Until the resize settles, frames may wait briefly for a slot instead of being left out.
        resizeGeneration &+= 1
        let generation = resizeGeneration
        DispatchQueue.main.async { [weak self] in
            guard let self, self.resizeGeneration == generation else { return }
            self.resizing = false
        }
        wake()
    }

    // MARK: Frame

    private var lastTick: CFTimeInterval = 0

    func step(_ link: CADisplayLink) {
        let t0 = CACurrentMediaTime()
        if !wokeFromIdle, lastTick > 0, link.timestamp - lastTick > 0.25, !resizing {
            let ms = Int((link.timestamp - lastTick) * 1000)
            ComposeDiagnostics.warn("main-stall-\(ms / 250)",
                "The main thread was blocked for \(ms) ms between frames. Move heavy work out of composition " +
                "and LaunchedEffect bodies with `await withContext(Dispatchers.Default) { … }`.")
        }
        lastTick = link.timestamp
        #if MC_RENDER_THREAD
        takeRenderResults()
        #endif
        recomposer.frameClock.sendFrame(Int64(link.targetTimestamp * 1_000_000_000))
        let t1 = CACurrentMediaTime()
        let bodiesBefore = Composer.recomposedBodies
        recomposer.performRecompose(deferMovableContent: true)
        focusOwner.invalidateNodes(); modifierLocalManager.triggerUpdates()
        let t2 = CACurrentMediaTime()
        let recomposedScopes = Composer.recomposedBodies &- bodiesBefore
        // Every frame goes to the screen with Core Animation's own commit. Native views then move in the frame that moves our
        // content, and the queue of drawables never fills up: presented on its own, one late frame filled it, and every frame after
        // it blocked the main thread for 14 ms in nextDrawable (measured on an A14 iPad after hard throws).
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if wokeFromIdle { renderer.waitingFrame.startsMoving() }
        let r = layoutAndDraw(transactional: true, mayHandOver: true, tick: link)
        let c0 = CACurrentMediaTime()
        CATransaction.commit()
        let c1 = CACurrentMediaTime()
        let (t3, t4, t5) = (r.layoutEnd, r.recordEnd, r.encodeEnd)
        let (submitted, blocked, recorded, offscreen) = (r.submitted, r.blocked, r.recorded, r.offscreen)

        var reasons: [String] = []
        if recomposer.frameClock.hasAwaiters { reasons.append("animation/fling") }
        if recomposer.hasPendingWork { reasons.append("recompose pending") }
        if needsLayout { reasons.append("layout pending") }
        if needsDraw { reasons.append("draw pending") }
        if isPresentingEDR, !lastFrameHadHDR { reasons.append("EDR wind-down") }
        #if MC_RENDER_THREAD
        if renderInbox.outstanding > 0 { reasons.append("render thread") }
        #endif
        if let onFrame {
            var t = FrameTimings(frame: renderedFrameCount, frameClockMs: (t1 - t0) * 1000,
                                 recomposeMs: (t2 - t1) * 1000, layoutMs: (t3 - t2) * 1000,
                                 recordMs: (t4 - t3) * 1000, encodeMs: (t5 - t4) * 1000,
                                 gpuMs: renderer.gpuTiming.lastMs, recordedLayers: recorded,
                                 renderedOffscreenLayers: offscreen)
            t.timestamp = link.timestamp
            t.commitMs = (c1 - c0) * 1000
            t.startDelayMs = (t0 - link.timestamp) * 1000
            if submitted { t.drawableWaitMs = renderer.lastDrawableWait * 1000; t.scheduleWaitMs = renderer.lastScheduleWait * 1000 }
            t.recomposedScopes = recomposedScopes
            t.targetInterval = link.targetTimestamp - link.timestamp
            t.presented = submitted
            t.gpuBlocked = blocked
            t.resumedFromIdle = wokeFromIdle
            t.busyReasons = reasons
            t.rasterizedGlyphs = atlas.rasterizedGlyphsThisFrame
            t.glyphRasterMs = atlas.rasterizeMsThisFrame
            t.offscreenTexturesAllocated = offscreenTexturesAllocated
            t.drawCalls = submitted ? renderer.lastDrawCalls : 0
            #if MC_RENDER_THREAD
            if r.onThread { (t.drawableWaitMs, t.renderThreadMs, t.drawCalls) = lastRenderJob; t.scheduleWaitMs = 0 }
            #endif
            onFrame(t)
        }
        wokeFromIdle = false

        let busy = !reasons.isEmpty
        if busy { idleFrames = 0; updateFrameRate(link) } else { idle() }
    }

    struct DrawResult {
        var submitted = false, blocked = false, onThread = false, recorded = 0, offscreen = 0
        var layoutEnd: CFTimeInterval = 0, recordEnd: CFTimeInterval = 0, encodeEnd: CFTimeInterval = 0
    }

    /// A finger is judged by the content as it lies on the screen (AndroidComposeView.handleMotionEvent lays out first too).
    func layoutBeforeInput() {
        if measuredForSize, bounds.width > 0, bounds.height > 0 { measureAndLayout() }
    }

    /// The pending layout and what hears of it: callbacks, positions and rects.
    private func runLayout(_ ctx: MeasureContext) -> Bool {
        isLayingOut = true
        measuredForSize = false
        defer { isLayingOut = false }
        // Movable content that layout moved, or that waited for it, is put in and laid out in the same frame.
        var laidOut = false, passes = 0
        repeat {
            if needsLayout {
                needsLayout = false   // cleared first: requests made during this pass keep it set
                // The root, then the relayout boundaries that pass didn't reach (their ancestors were clean).
                LayoutNode.remeasureBoundaries(under: rootNode, ctx, pending: {
                    needsLayout = false
                    defer { relayoutBoundaries.removeAll() }
                    return relayoutBoundaries
                }) {
                    rootNode.measure(Constraints(minW: bounds.width, maxW: bounds.width,
                                                 minH: bounds.height, maxH: bounds.height), ctx)
                    rootNode.place(at: .zero, ctx)
                }
                layoutOverlays(ctx)
                needsDraw = true
                laidOut = true
            }
            passes += 1
        } while recomposer.finishMovableContent() && needsLayout && passes < 3
        if !removedNodes.isEmpty { detachRemovedNodes() }
        if laidOut { positionWatch.reportResized(self, postLayout) }
        if laidOut, !postLayout.isEmpty {
            // onSizeChanged / onGloballyPositioned: after layout, before drawing. State they
            // write schedules recomposition for the next frame, as in Compose.
            postLayout.flush(rootOffsetInWindow: window.map { convert(CGPoint.zero, to: $0) } ?? .zero)
        }
        // What layout wrote reaches the layers that read it in this frame, not the next.
        Snapshot.sendApplyNotifications()
        let moved = positionWatch.changed
        if moved {
            // graphicsLayers moved: global position callbacks and popups hear of it, with or without a layout pass.
            positionWatch.report(self, postLayout)
            postLayout.flush(rootOffsetInWindow: rootOffsetInWindow)
        }
        let viewMoved = hostViewMoved
        hostViewMoved = false
        if laidOut || moved || viewMoved, positionWatch.hasListeners {
            let origin = rootOffsetInWindow
            if let old = reportedOrigin, old != origin {
                positionWatch.reportViewMoved(self, postLayout)
                postLayout.flush(rootOffsetInWindow: origin)
            }
            reportedOrigin = origin
            watchViewMoves()
        }
        if laidOut || moved || viewMoved, positionWatch.hasRects {
            let inWindow = rootOffsetInWindow, screen = windowOffsetOnScreen
            positionWatch.dispatchRects(rootNode, window: RectWindow(inWindow: inWindow, onScreen: CGPoint(x: screen.x + inWindow.x, y: screen.y + inWindow.y), transform: rootTransformInWindow))
        }
        if laidOut || moved { layoutGeneration &+= 1 }
        // What has come under a pointer that lies still is told.
        if laidOut { pointerDispatcher.resendHover(uptime: Self.uptime(CACurrentMediaTime())) }
        return laidOut
    }

    /// KVO on this view's layer and those above it, while someone asks for positions: UIKit tells nobody that a view moved in its
    /// window, as when a UIScrollView around it scrolls (Android watches its view tree).
    private var moveWatchers: [NSKeyValueObservation] = []
    private var hostViewMoved = false
    private var reportedOrigin: CGPoint?
    private func watchViewMoves() {
        guard moveWatchers.isEmpty, window != nil else { return }
        var next: CALayer? = layer
        while let l = next, !(l.delegate is UIWindow) {
            let moved: () -> Void = { [weak self] in MainActor.assumeIsolated { self?.hostViewDidMove() } }
            moveWatchers.append(l.observe(\.position) { _, _ in moved() })
            moveWatchers.append(l.observe(\.bounds) { _, _ in moved() })
            moveWatchers.append(l.observe(\.transform) { _, _ in moved() })
            next = l.superlayer
        }
    }
    private func hostViewDidMove() {
        guard !hostViewMoved else { return }
        hostViewMoved = true
        wake()
    }
    public override func didMoveToSuperview() {
        super.didMoveToSuperview()
        moveWatchers = []
    }

    /// Compose's `measureAndLayout()`: what is waiting is laid out now, not at the next frame.
    func measureAndLayout() {
        guard needsLayout, !isLayingOut else { return }
        PixelGrid.scale = max(1, contentScaleFactor)
        _ = runLayout(MeasureContext(atlas: atlas, scale: contentScaleFactor, observer: observer, postLayout: postLayout))
    }
    private var isLayingOut = false

    private func leavesOut(_ tick: CADisplayLink?) -> Bool {
        guard let tick else { return false }
        return renderer.waitingFrame.leavesOutFrame(now: tick.timestamp, interval: tick.targetTimestamp - tick.timestamp)
    }

    /// Layout (if requested) and draw (if needed). `transactional`: present inside the current
    /// CATransaction (resize) instead of on the next vsync.
    /// `mayHandOver`: the render thread may have it (builds with `MC_RENDER_THREAD`).
    /// `tick`: may be left out, and what changed drawn at the next one (`WaitingFrame`).
    private func layoutAndDraw(transactional: Bool, mayHandOver: Bool = false, tick: CADisplayLink? = nil) -> DrawResult {
        var r = DrawResult()
        offscreenTexturesAllocated = 0
        // Movable content on its way is still in the composition: its nodes hear of nothing until it arrives or is gone.
        if !removedNodes.isEmpty, !recomposer.hasMovableContentInFlight { detachRemovedNodes() }
        autoreleasepool {
            let atlasGeneration = atlas.generation
            atlas.beginFrame()   // retire/recycle atlas pages before any glyph lookups (and make them resident)
            // Purgeable caches back to resident before anything is encoded; if iOS took memory while we were
            // idle or backgrounded, cached layers point at discarded textures: re-record everything.
            if TextureCache.shared.makeResident() || atlas.generation != atlasGeneration {
                markAllDirty(rootNode); overlayNodes.forEach(markAllDirty)
            }
            let scale = contentScaleFactor
            PixelGrid.scale = max(1, scale)
            BoldText.use(traitCollection)
            let ctx = MeasureContext(atlas: atlas, scale: scale, observer: observer, postLayout: postLayout)
            let laidOut = runLayout(ctx)
            r.layoutEnd = CACurrentMediaTime()
            r.recordEnd = r.layoutEnd; r.encodeEnd = r.layoutEnd
            windDownEDRIfIdle()
            // The count too: another view's frame may have cleared the flag.
            if semanticsDirty || LayoutNode.semanticsInvalidated || seenSemantics != LayoutNode.semanticsChanges, accessibilityBridge != nil {
                semanticsDirty = false
                seenSemantics = LayoutNode.semanticsChanges
                LayoutNode.semanticsInvalidated = false
                accessibilityBridge?.semanticsChanged()
            } else if laidOut || needsDraw, UIAccessibility.isVoiceOverRunning {
                accessibilityBridge?.queueCoverCheck()
            }
            // Nothing is drawn into an empty drawable, which would be tried again at every vsync.
            if needsDraw, !skipDraw, metalLayer.drawableSize.width < 1 || metalLayer.drawableSize.height < 1 { needsDraw = false }
            var draws = needsDraw && !skipDraw
            #if MC_RENDER_THREAD
            var handOver = mayHandOver && mayRenderOnThread
            // The last frame is still on its way: draw at a later vsync, with what is newest then.
            if draws, handOver, !renderThreadIsFree { draws = false; r.blocked = true }
            #endif
            if draws, leavesOut(tick) { draws = false }
            #if MC_RENDER_THREAD
            // Everything below may change layers, textures or host views.
            if draws, !handOver { drainRenderThread() }
            #endif
            if draws {
                needsDraw = false
                testDrewUnshown = false
                let overlays = overlayNodes
                let host = updateOverlayHost(!overlays.isEmpty && usesOverlayHost)
                let content = updateContentHost(usesContentHost)
                #if MC_RENDER_THREAD
                if handOver, host != nil || content != nil { handOver = false; drainRenderThread() }
                #endif
                let containers = interopContainers
                if !containers.isEmpty {
                    interopOrderDirty = true                                    // draw order may have changed
                    for c in containers where c.anchor != nil { followLayers(c) }
                }
                restackInterop()
                LayoutNode.showsBounds = showLayoutBounds
                let frame = frameBuilder.build(root: rootNode, overlays: host == nil ? overlays : [], scale: scale,
                                               viewportPx: metalLayer.drawableSize, takesPaper: content == nil)
                var allSubmitted = true
                if let content {
                    // Split mode: Compose draws into the transparent content host above behind-placed native
                    // views; the view's own layer only clears to the background.
                    allSubmitted = renderer.render(layer: content.metalLayer, frame: frame, transactional: transactional, transparent: true)
                    lastContentHostCommands = frame.commands.count
                    if renderer.glassFellBack { needsGlassRedraw = true }
                }
                lastFrameHadHDR = frame.hasHDR
                if frame.hasHDR { enterEDRIfPossible() }
                if let host {
                    let top = frameBuilder.build(root: nil, overlays: overlays, scale: scale, viewportPx: host.metalLayer.drawableSize)
                    if !renderer.render(layer: host.metalLayer, frame: top, transactional: transactional, transparent: true) { allSubmitted = false }
                    lastOverlayHostCommands = top.commands.count
                }
                r.recorded = frame.recordedLayers
                r.offscreen = frame.renderedOffscreen
                lastFrameRecordedLayers = r.recorded
                r.recordEnd = CACurrentMediaTime()
                let color = renderer.clearColor
                // `readable`: glass in the content layer samples this one, which needs a new drawable once that is asked for.
                let background = content == nil ? nil : ClearedBackground(size: metalLayer.drawableSize, red: color.red, green: color.green,
                                                                          blue: color.blue, readable: !metalLayer.framebufferOnly)
                let kept = background != nil && background == clearedBackground
                #if MC_RENDER_THREAD
                if handOver, !frame.hasGlass { handToRenderThread(frame); r.onThread = true }
                else if !kept { drainRenderThread() }
                #endif
                if r.onThread {
                    ownLayerRenders += 1; clearedBackground = nil
                    renderedFrameCount += 1
                    r.submitted = true
                    needsGlassRedraw = false
                } else if kept && !allSubmitted {
                    needsDraw = true
                    r.blocked = true
                } else if kept || renderer.render(layer: metalLayer, frame: content == nil ? frame : Frame(), transactional: transactional, waits: resizing) {
                    if !kept { ownLayerRenders += 1; clearedBackground = background }
                    renderedFrameCount += 1
                    r.submitted = true
                    if renderer.glassFellBack || needsGlassRedraw { needsDraw = true }
                    needsGlassRedraw = false
                    if !allSubmitted { needsDraw = true }   // the content or popup layer still shows its old frame
                } else {
                    needsDraw = true   // no slot/drawable: retry next vsync
                    r.blocked = true
                }
                r.encodeEnd = CACurrentMediaTime()
            } else if needsDraw, skipDraw {
                // A test's frame: the drawing code runs, as on screen, and nothing goes to the GPU.
                needsDraw = false
                testDrewUnshown = true
                let frame = frameBuilder.build(root: rootNode, overlays: overlayNodes, scale: scale, viewportPx: metalLayer.drawableSize)
                r.recorded = frame.recordedLayers
                lastFrameRecordedLayers = r.recorded
                frame.notSubmitted()
            }
        }
        return r
    }

    // MARK: Test frames (ui-test)

    /// One frame at virtual time `nanos`: frame clock (unless `sendClock` is false), recompose, layout,
    /// draw. The drawing is only recorded unless `draw` (tests read pixels through `captureImage`).
    func runTestFrame(nanos: Int64, sendClock: Bool = true, draw: Bool = false) {
        if sendClock { recomposer.frameClock.sendFrame(nanos) }
        recomposer.performRecompose(deferMovableContent: true)
        focusOwner.invalidateNodes(); modifierLocalManager.triggerUpdates()
        skipDraw = !draw
        if draw, testDrewUnshown { needsDraw = true }
        _ = layoutAndDraw(transactional: false)
        skipDraw = false
    }
    /// Work that keeps a test from being idle (Compose's idling resources): animations and effects
    /// awaiting frames, pending recomposition, requested layout.
    var testNeedsDraw: Bool { needsDraw }
    /// A test's frame ran the drawing code without showing it: the next one that is shown has it to do.
    private var testDrewUnshown = false
    var testHasFrameAwaiters: Bool { recomposer.frameClock.hasAwaiters }
    var testHasPendingWork: Bool { recomposer.hasPendingWork || needsLayout || positionWatch.changed || modifierLocalManager.isPending || focusOwner.isInvalidationScheduled }

    /// Renders the current frame offscreen and returns `rect` (view points; nil = whole view) as an image.
    /// Renders the current content through Metal into a CGImage (optionally a rect in points).
    public func captureImage(rect: CGRect? = nil) -> CGImage? { captureImage(rect: rect, redrawAll: true) }

    /// `redrawAll: false` reuses recordings and layers as the next frame on screen would, so stale ones show.
    func captureImage(rect: CGRect? = nil, redrawAll: Bool) -> CGImage? {
        let scale = contentScaleFactor
        let size = metalLayer.drawableSize
        guard size.width >= 1, size.height >= 1 else { return nil }
        drainRenderThread()
        atlas.beginFrame(); _ = TextureCache.shared.makeResident()
        if redrawAll { markAllDirty(rootNode) } else { Snapshot.sendApplyNotifications() }     // as a frame does before drawing
        let native = interopContainers.filter { !$0.isHidden }
        // With native views, popups are a picture of their own: on screen they lie above the views on top of Compose.
        let frame = frameBuilder.build(root: rootNode, overlays: native.isEmpty ? overlayNodes : [], scale: scale, viewportPx: size,
                                       takesPaper: native.isEmpty)
        guard let drawn = renderer.renderToImage(frame: frame, width: Int(size.width), height: Int(size.height),
                                                 transparent: !native.isEmpty) else { return nil }
        var popups: CGImage?
        if !native.isEmpty, !overlayNodes.isEmpty {
            popups = renderer.renderToImage(frame: frameBuilder.build(root: nil, overlays: overlayNodes, scale: scale, viewportPx: size),
                                            width: Int(size.width), height: Int(size.height), transparent: true)
        }
        let full = native.isEmpty ? drawn : withNativeViews(native, drawn, popups: popups, scale: scale) ?? drawn
        guard let r = rect else { return full }
        let px = CGRect(x: r.minX * scale, y: r.minY * scale, width: r.width * scale, height: r.height * scale).integral
            .intersection(CGRect(origin: .zero, size: size))
        return full.cropping(to: px)
    }
    /// The embedded native views in a capture: those behind Compose show through its holes, the others lie on top, each group
    /// in draw order, popups above those and their own native views last (as `restackInterop` stacks them). `content` and
    /// `popups` have nothing behind them.
    private func withNativeViews(_ views: [InteropContainerView], _ content: CGImage, popups: CGImage?, scale: CGFloat) -> CGImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1; format.preferredRange = .standard
        let size = CGSize(width: content.width, height: content.height)
        let ordered = interopDrawOrder().filter { c in views.contains { $0 === c } }
        let background = renderer.clearColor
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let c = context.cgContext
            UIColor(red: background.red, green: background.green, blue: background.blue, alpha: background.alpha).setFill()
            c.fill(CGRect(origin: .zero, size: size))
            func draw(_ view: InteropContainerView) {
                c.saveGState()
                c.scaleBy(x: scale, y: scale)
                let at = view.convert(view.bounds, to: self)
                c.translateBy(x: at.minX, y: at.minY)
                c.clip(to: CGRect(origin: .zero, size: at.size))
                c.translateBy(x: -view.bounds.minX, y: -view.bounds.minY)
                view.layer.render(in: c)
                c.restoreGState()
            }
            let inPopup = ordered.filter { overlayRoot(of: $0.anchor) }
            let main = ordered.filter { !overlayRoot(of: $0.anchor) }
            for view in main where !view.placedAsOverlay { draw(view) }
            UIImage(cgImage: content).draw(in: CGRect(origin: .zero, size: size))
            for view in main where view.placedAsOverlay { draw(view) }
            if let popups { UIImage(cgImage: popups).draw(in: CGRect(origin: .zero, size: size)) }
            for view in inPopup { draw(view) }
        }.cgImage
    }

    /// The pixels of one recorded layer, with nothing behind them.
    /// What `block` draws, as a picture (the one under the finger of a drag).
    func picture(_ size: CGSize, _ block: (DrawScope) -> Void) -> CGImage? {
        guard size.width > 0, size.height > 0, let source = rootNode.isolationLayer else { return nil }
        drainRenderThread()
        atlas.beginFrame()
        let l = RenderNode(recorded: ())
        l.record(in: source, at: .zero, size: size, node: rootNode)
        frameBuilder.record(l, scale: contentScaleFactor) { block(DrawScope(recorder: $0, origin: .zero, size: size)) }
        return captureLayer(l)
    }
    func captureLayer(_ l: RenderNode) -> CGImage? {
        let scale = contentScaleFactor, w = Int((l.bounds.width * scale).rounded(.up)), h = Int((l.bounds.height * scale).rounded(.up))
        drainRenderThread()
        atlas.beginFrame(); _ = TextureCache.shared.makeResident()
        let frame = frameBuilder.build(layer: l, scale: scale, sizePx: CGSize(width: w, height: h))
        return renderer.renderToImage(frame: frame, width: w, height: h, transparent: true)
    }
    /// What the content host draws (split mode): Compose content with holes (alpha 0) where behind-placed
    /// native views show through. Tests.
    func captureContentHostImage() -> CGImage? {
        let size = metalLayer.drawableSize
        drainRenderThread()
        atlas.beginFrame(); _ = TextureCache.shared.makeResident()
        markAllDirty(rootNode)
        let frame = frameBuilder.build(root: rootNode, overlays: overlayHost == nil ? overlayNodes : [], scale: contentScaleFactor, viewportPx: size)
        return renderer.renderToImage(frame: frame, width: Int(size.width), height: Int(size.height), transparent: true)
    }

    private func markAllDirty(_ n: LayoutNode) { n.invalidateDrawContent(); n.children.forEach(markAllDirty) }

    /// After two idle vsyncs, pause the display link. Atlas pages become purgeable only after a long idle
    /// (or in the background): the system purges volatile pages almost at once, and re-rasterizing every
    /// visible glyph on the next interaction cost a 40–60 ms hitch after each short pause.
    private func idle() {
        idleFrames += 1
        guard idleFrames >= 2 else { return }
        link?.isPaused = true
        purgeWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.drainRenderThread()
            self?.atlas.setIdlePurgeable(true)
        }
        purgeWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 30, execute: work)
    }

    func measureContextForSizing() -> MeasureContext {
        let scale = window?.screen.scale ?? traitCollection.displayScale
        PixelGrid.scale = max(1, scale)
        BoldText.use(traitCollection)
        var ctx = MeasureContext(atlas: atlas, scale: scale, observer: observer, postLayout: nil)
        ctx.sizing = true
        return ctx
    }

    // MARK: Overlays (Popup, Dialog)

    func layoutOverlays(_ ctx: MeasureContext) { layoutOverlayNodes(ctx) }

    // MARK: Memory

    public func trimMemory() {
        drainRenderThread()
        TextLayouter.shared.clear()
        atlas.trimMemory()
        renderer.trimMemory()
        TextureCache.shared.trimMemory()
        PathMasks.shared.trimMemory()
        dropOffscreen(rootNode)
        needsDraw = true
        wake()
    }

    /// Cached layers draw their textures again, even with unchanged content.
    private func forgetOffscreen(_ n: LayoutNode) {
        for l in n.layers { l.offscreenSignature = nil }
        for c in n.children { forgetOffscreen(c) }
    }

    private func dropOffscreen(_ n: LayoutNode) {
        for l in n.layers { l.dropOffscreen() }
        for c in n.children { dropOffscreen(c) }
    }

    // MARK: Input (Compose pointer pipeline)

    private static func uptime(_ t: TimeInterval) -> Int64 { Int64(t * 1000) }

    private func pointerType(_ t: UITouch) -> PointerType {
        switch t.type {
        case .pencil: return .stylus
        case .indirectPointer: return .mouse
        #if targetEnvironment(macCatalyst)
        default: return .mouse        // `direct` in an app without UIApplicationSupportsIndirectInputEvents; there is nothing to touch
        #else
        default: return .touch
        #endif
        }
    }

    private func dispatchTouches(_ touches: Set<UITouch>, _ event: UIEvent?, phase: UITouch.Phase) {
        layoutBeforeInput()
        var inputs: [PointerInputDispatcher.Input] = []
        for t in touches {
            let key = ObjectIdentifier(t)
            let id: Int
            if let existing = touchIds[key] { id = existing } else { nextTouchId += 1; id = nextTouchId; touchIds[key] = id }
            let ended = phase == .ended || phase == .cancelled
            // As Compose: one change for each pointer, with the places it was at since the last event as its history.
            let coalesced = phase == .moved ? event?.coalescedTouches(for: t) ?? [] : []
            let c = coalesced.last ?? t
            var roll: CGFloat?
            #if !os(tvOS)
            if c.type == .pencil, #available(iOS 17.5, macCatalyst 17.5, *) { roll = c.rollAngle }
            #endif
            inputs.append(.init(id: PointerId(value: id), position: c.location(in: self), pressed: !ended,
                                pressure: c.maximumPossibleForce > 0 ? c.force / c.maximumPossibleForce : (ended ? 0 : 1),
                                type: pointerType(c),
                                altitude: c.type == .pencil ? c.altitudeAngle : nil,
                                azimuth: c.type == .pencil ? c.azimuthAngle(in: self) : nil, roll: roll,
                                historical: coalesced.dropLast().map { HistoricalChange(uptimeMillis: Self.uptime($0.timestamp), position: $0.location(in: self)) }))
            if ended { touchIds[key] = nil }
        }
        let raw = PlatformTouchEvent(touches: Array(touches), event: event, phase: phase)
        if let event { Self.heldKeys = event.modifierFlags; PointerKeyboardModifiers.hold(PointerKeyboardModifiers(event.modifierFlags)) }
        #if os(tvOS)
        let buttons = PointerButtons()
        #else
        var buttons = PointerButtons(packedValue: touches.contains { $0.type == .indirectPointer } ? event?.buttonMask.rawValue ?? 0 : 0)
        // A click with Control held is a right click.
        if buttons.isPrimaryPressed, event?.modifierFlags.contains(.control) == true { buttons = PointerButtons(packedValue: 2) }
        #endif
        if !inputs.isEmpty { pointerDispatcher.process(inputs, uptime: Self.uptime(event?.timestamp ?? CACurrentMediaTime()), platform: raw, buttons: buttons) }
    }

    public override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let now = event?.timestamp ?? CACurrentMediaTime()
        lastTouchDown = now
        #if !os(tvOS)
        if touches.contains(where: { $0.type == .direct || $0.type == .pencil }) { focusOwner.touched() }
        ScrollShadow.current?.down = now
        #endif
        LatencyHarness.shared.touchBegan(timestamp: now)
        Haptics.prepare()               // the haptic a control may fire on this touch must not start the engine cold
        if !pointerDispatcher.hasActivePointers, let t = touches.first { touchDownLocation = t.location(in: self) }
        if !pointerDispatcher.hasActivePointers, let t = touches.first, dismissPopupIfOutside(t.location(in: self)) {
            heldTouches.formUnion(touches.map(ObjectIdentifier.init)); return      // its moves and lift press nothing either
        }
        // The touch that stops a moving page does nothing else: no press, no tap.
        if heldScroll != nil { heldTouches.formUnion(touches.map(ObjectIdentifier.init)); return }
        #if targetEnvironment(macCatalyst)
        if touches.count == 1, let p = touches.first?.location(in: self), pressScroller(at: p) { return }
        #endif
        dispatchTouches(touches, event, phase: .began)
    }
    public override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if Self.gestureDebug, let t = touches.first { NSLog("MCGESTURE moved %@", NSCoder.string(for: t.location(in: self))) }
        #if targetEnvironment(macCatalyst)
        if let s = heldScroller { if let p = touches.first?.location(in: self) { s.moveScrub(finger: s.element.vertical ? p.y : p.x) }; return }
        #endif
        let touches = heldTouches.isEmpty ? touches : touches.filter { !heldTouches.contains(ObjectIdentifier($0)) }
        if !touches.isEmpty { dispatchTouches(touches, event, phase: .moved) }
    }
    /// Forgets lifted touches that held a page; the last one lets go of it. Returns the others.
    private func endHeld(_ touches: Set<UITouch>) -> Set<UITouch> {
        guard !heldTouches.isEmpty else { return touches }
        let others = touches.filter { heldTouches.remove(ObjectIdentifier($0)) == nil }
        if heldTouches.isEmpty, let h = heldScroll, scrollPan?.state != .began, scrollPan?.state != .changed {
            heldScroll = nil
            h.letGo()
        }
        return others
    }
    public override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if endScroller() { return }
        let touches = endHeld(touches)
        if !touches.isEmpty { dispatchTouches(touches, event, phase: .ended) }
    }
    public override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if Self.gestureDebug { NSLog("MCGESTURE cancelled") }
        if endScroller() { return }
        let touches = endHeld(touches)
        guard !touches.isEmpty else { return }
        for t in touches { touchIds[ObjectIdentifier(t)] = nil }
        pointerDispatcher.cancelAll()
    }

    /// The keys held at the last event (⌘ and ⇧ add to a selection).
    static var heldKeys: UIKeyModifierFlags = []
    #if targetEnvironment(macCatalyst)
    private func scrollers() -> [ScrollIndicatorNode] { var n: [ScrollIndicatorNode] = []; rootNode.allNodes(ScrollIndicatorNode.self, into: &n); return n }
    private func pressScroller(at p: CGPoint) -> Bool {
        guard overlayNodes.isEmpty, let s = scrollers().last(where: { $0.press(at: p) }) else { return false }
        heldScroller = s
        return true
    }
    func hoverScrollers(_ p: CGPoint?) { for s in scrollers() where s.element.mac { s.hover(p) } }
    #endif
    /// The mouse let go of a scroller.
    private func endScroller() -> Bool {
        guard let s = heldScroller else { return false }
        if s.isScrubbing { s.endScrub() }
        heldScroller = nil
        return true
    }

    /// A touch at `p` stops the page that is still moving under it, if any.
    func holdMovingScroll(at p: CGPoint) {
        guard heldScroll == nil else { return }
        heldTouches.removeAll()
        heldScroll = ScrollChain.hold(rootNode.scrollChain(at: p, vertical: true)) ?? ScrollChain.hold(rootNode.scrollChain(at: p, vertical: false))
    }

    #if !os(tvOS)
    @objc private func onHover(_ g: UIHoverGestureRecognizer) {
        layoutBeforeInput()
        let now = Self.uptime(CACurrentMediaTime())
        #if targetEnvironment(macCatalyst)
        let at = g.state == .began || g.state == .changed ? g.location(in: self) : nil
        hoverScrollers(at)
        MacScrollEvents.shared.hover(self, at)
        #endif
        switch g.state {
        case .began, .changed: pointerDispatcher.hover(at: g.location(in: self), uptime: now)
        default: pointerDispatcher.hover(at: nil, uptime: now)
        }
    }
    #endif

    // MARK: Keyboard and focus

    var keepScreenOnCount = 0 { didSet { KeepScreenOn.add(keepScreenOnCount - oldValue) } }
    var secureOverlayCount = 0
    var sensitiveComponentCount = 0
    public override var canBecomeFirstResponder: Bool { true }
    /// The SelectionContainer with the latest selection, for Edit > Copy and a hardware keyboard's Command-C.
    weak var copySource: SelectionManager?
    public override func copy(_ sender: Any?) { copySource?.copy() }
    public override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        if action == #selector(UIResponderStandardEditActions.copy(_:)) { return copySource?.selection != nil }
        return super.canPerformAction(action, withSender: sender)
    }
    /// Hosts the UITextInput responder for focused text fields.
    lazy var textInputService = TextInputService(view: self)
    /// Where `establishTextInputSession` ends.
    private(set) lazy var textInputSessions = TextInputSessionOwner(self)
    #if !os(tvOS)
    /// Scribble into Compose text fields (UIIndirectScribbleInteraction).
    lazy var scribbleBridge = ScribbleBridge(view: self)
    /// Apple Pencil double-tap / squeeze → `Modifier.onPencilInteraction`.
    lazy var pencilBridge = PencilInteractionBridge(view: self)
    #endif
    /// Compose focus ↔ UIFocusSystem.
    lazy var focusSystemBridge = FocusSystemBridge(view: self)

    public override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var handled = false
        for p in presses {
            #if os(tvOS)
            if remoteBegan(p) { handled = true; continue }
            #endif
            guard let k = p.key else { continue }
            let e = KeyEvent(k, type: .keyDown)
            PointerKeyboardModifiers.hold(PointerKeyboardModifiers(k.modifierFlags))
            handled = focusOwner.dispatchKey(e) || handled
            if !handled, e.key == .Escape { handled = dismissTopOverlay() }
        }
        if !handled { super.pressesBegan(presses, with: event) }
    }

    public override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var handled = false
        #if os(tvOS)
        for p in presses { handled = remoteEnded(p, cancelled: false) || handled }
        #endif
        if let event { PointerKeyboardModifiers.hold(PointerKeyboardModifiers(event.modifierFlags)) }
        for p in presses { if let k = p.key { handled = focusOwner.dispatchKey(KeyEvent(k, type: .keyUp)) || handled } }
        if !handled { super.pressesEnded(presses, with: event) }
    }

    #if os(tvOS)
    private var tilt: TVTilt?
    var remoteUpdateQueued = false
    /// Where the focus was before a page or a card opened over it. A covered page may let go of its content, so also the place.
    var remoteReturn: [(node: Weak<FocusTargetNode>, frame: CGRect)] = []
    /// What the select button is down on.
    var remotePressed: Callback?
    var remoteHold: DispatchWorkItem?
    /// What had the focus is gone.
    var remoteLost = false
    /// Menu went back in the app, so the system must not see its release either.
    var menuTaken = false

    public override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        var handled = false
        for p in presses { handled = remoteEnded(p, cancelled: true) || handled }
        if !handled { super.pressesCancelled(presses, with: event) }
    }
    #endif

    #if !os(tvOS)
    /// A press the system takes away (Command-Tab) leaves no modifier held.
    public override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        PointerKeyboardModifiers.hold(PointerKeyboardModifiers(UIKeyModifierFlags()))
        super.pressesCancelled(presses, with: event)
    }
    #endif

    public override var keyCommands: [UIKeyCommand]? {
        focusOwner.shortcuts().enumerated().map { i, s in
            #if os(tvOS)
            let c = UIKeyCommand(input: s.input, modifierFlags: s.modifiers, action: #selector(runShortcut(_:)))
            #else
            let c = UIKeyCommand(title: s.title ?? "", action: #selector(runShortcut(_:)), input: s.input,
                                 modifierFlags: s.modifiers, propertyList: i)
            #endif
            c.wantsPriorityOverSystemBehavior = true
            return c
        }
    }

    @objc private func runShortcut(_ c: UIKeyCommand) {
        #if os(tvOS)               // no property list on a TV: found by its keys
        guard let i = focusOwner.shortcuts().firstIndex(where: { $0.input == c.input && $0.modifiers == c.modifierFlags }) else { return }
        #else
        guard let i = c.propertyList as? Int else { return }
        #endif
        let list = focusOwner.shortcuts()
        if i < list.count { list[i].action() }
    }

    /// A quick flick's pan often begins with speed 0 (one touch so far): UIScrollView leaves that sample out. Averaged in,
    /// the throw kept a quarter of its speed, as if someone hit the brakes.
    nonisolated static func throwVelocity(_ v: (before: CGFloat, last: CGFloat)) -> CGFloat {
        v.before == 0 ? v.last : 0.75 * v.before + 0.25 * v.last
    }

    @objc private func onPan(_ g: UIPanGestureRecognizer) {
        layoutBeforeInput()
        // Wheel / trackpad scrolling (no touches): offered to pointerInput handlers first, as Compose's
        // PointerEventType.Scroll; unconsumed deltas scroll the scrollable under the pointer.
        if g.numberOfTouches == 0, g.state == .changed || g.state == .began {
            let t = g.translation(in: self)
            let delta = CGPoint(x: -(t.x - lastWheel.x), y: -(t.y - lastWheel.y))
            lastWheel = t
            if pointerDispatcher.scroll(at: g.location(in: self), delta: delta, uptime: Self.uptime(CACurrentMediaTime())) {
                return
            }
        } else if g.state == .ended || g.state == .cancelled {
            lastWheel = .zero
        }
        if Self.gestureDebug {
            NSLog("MCPAN compose state=%d t=%.1f v=%.0f time=%.4f", g.state.rawValue, g.translation(in: self).y, g.velocity(in: self).y, CACurrentMediaTime())
        }
        switch g.state {
        case .began where beginIndicatorScrub(g):
            return
        case .changed where scrubbing != nil, .ended where scrubbing != nil, .cancelled where scrubbing != nil:
            let s = scrubbing!
            let p = g.location(in: self)
            if g.state == .changed { s.moveScrub(finger: s.element.vertical ? p.y : p.x) } else { s.endScrub(); scrubbing = nil }
            return
        case .began:
            // Route by dominant axis; fall back to the other axis if nothing scrolls that way. The
            // chain is the scrollable under the finger plus nested-scroll participants above it.
            let t = g.translation(in: self), v = g.velocity(in: self)
            let dx = abs(t.x) + abs(v.x) * 0.01, dy = abs(t.y) + abs(v.y) * 0.01
            let p = panStart(g)
            scrollVertical = dy >= dx
            var entries = rootNode.scrollChain(at: p, vertical: scrollVertical)
            if entries.isEmpty {
                scrollVertical.toggle()
                entries = rootNode.scrollChain(at: p, vertical: scrollVertical)
            }
            scrolling = ScrollChain(entries: entries, vertical: scrollVertical, clock: recomposer.frameClock)
            scrolling?.begin()
            if scrollVertical, g.numberOfTouches > 0 { scrollBegan(at: p) }
            heldScroll?.handOver(); heldScroll = nil
            lastPan = scrollVertical ? t.y : t.x
            let v0 = scrollVertical ? v.y : v.x
            panVelocities = (v0, v0)
        case .changed:
            let t = g.translation(in: self)
            let x = scrollVertical ? t.y : t.x
            scrolling?.dispatchDrag(-(x - lastPan))
            lastPan = x
            let v = g.velocity(in: self)
            panVelocities = (panVelocities.1, scrollVertical ? v.y : v.x)
        case .ended:
            // The touch-up event moves the translation one last time (UIScrollView applies it): dropping it
            // loses the final finger movement — a visible hitch at release, and a shorter throw.
            let t = g.translation(in: self)
            let x = scrollVertical ? t.y : t.x
            if x != lastPan { scrolling?.dispatchDrag(-(x - lastPan)); lastPan = x }
            // UIScrollView's throw: 0.75 × the pan's previous velocity sample + 0.25 × its last (fitted exactly
            // to scrollViewWillEndDragging's velocity on iOS 26 for slow/medium/fast throws, error < 0.1%;
            // the pan's own `.ended` velocity is the decelerating last sample, 20–30% short).
            let throwV = Self.throwVelocity(panVelocities)
            if Self.gestureDebug { NSLog("MCPAN compose release v=%.0f time=%.4f", -throwV, CACurrentMediaTime()) }
            #if !os(tvOS)
            ScrollShadow.current?.released(-throwV)
            #endif
            scrolling?.flick(velocity: -throwV, last: panVelocities.1, points: lastPan)
            scrolling = nil
        case .cancelled, .failed:
            scrolling?.release(velocity: 0)
            scrolling = nil
        default:
            break
        }
    }
}

#if !os(tvOS)
extension ComposeView: UIPointerInteractionDelegate {}
#endif

extension ComposeView: UIGestureRecognizerDelegate {
    /// Arbitration with pointerInput: a handler that already consumed the drag (a drag detector, a
    /// slider) keeps the gesture; otherwise scrolling wins and the handlers get a cancel.
    /// Where the pan's touch went down. UIPanGestureRecognizer's translation is measured from the point the
    /// pan was recognized, not from touch-down, so touches use the recorded touch-down location; indirect
    /// scrolling (trackpad, wheel: no touches) uses the pointer location.
    func panStart(_ pan: UIPanGestureRecognizer) -> CGPoint {
        if pan.numberOfTouches > 0, let d = touchDownLocation { return d }
        return pan.location(in: self)
    }

    public func gestureRecognizer(_ g: UIGestureRecognizer,
                                  shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        #if !os(tvOS)
        if let s = ScrollShadow.current, s.owns(g) || s.owns(other) { return true }
        #endif
        return g === touchTracker || other === touchTracker
    }

    public nonisolated static let gestureDebug = ProcessInfo.processInfo.environment["MC_GESTURE_DEBUG"] == "1"

    public func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        layoutBeforeInput()
        if g === scrollPan, g.numberOfTouches == 0 {
            // A native view keeps its touches: touchesBegan here doesn't see them.
            nativeTouch = touch.view.flatMap { $0 === self || interopContainer(of: $0) == nil ? nil : ($0, touch.timestamp) }
            if nativeTouch != nil { touchDownLocation = touch.location(in: self) }
            if Self.gestureDebug { NSLog("MCGESTURE touch on %@ native=%d", touch.view.map { String(describing: type(of: $0)) } ?? "nothing", nativeTouch != nil ? 1 : 0) }
            holdMovingScroll(at: touch.location(in: self))
            // A native view keeps this touch and we won't see it lift: only stop.
            if nativeTouch != nil, let h = heldScroll { heldScroll = nil; h.letGo() }
        }
        return true
    }

    public override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        layoutBeforeInput()
        guard let pan = g as? UIPanGestureRecognizer else { return true }
        if Self.gestureDebug {
            NSLog("MCGESTURE shouldBegin start=%@ t=%@ claims=%d active=%d consumed=%d",
                  NSCoder.string(for: panStart(pan)), NSCoder.string(for: pan.translation(in: self)),
                  pointerDispatcher.gestureClaims(at: panStart(pan)).rawValue,
                  pointerDispatcher.hasActivePointers ? 1 : 0, pointerDispatcher.consumedMovement ? 1 : 0)
        }
        if pointerDispatcher.hasActivePointers, pointerDispatcher.consumedMovement { return false }
        // A drag/transform handler under the finger claims this direction (or two-finger gestures): it wins,
        // as Compose's child-first consumption would. Decided synchronously, before the handler runs.
        if pan.numberOfTouches > 0 {   // touches only: trackpad and wheel scrolling still reach the scroll
            let t = pan.translation(in: self), v = pan.velocity(in: self)
            let horizontal = abs(t.x) + abs(v.x) * 0.01 > abs(t.y) + abs(v.y) * 0.01
            if let n = nativeTouch,
               nativeKeepsDrag(n.view, horizontal: horizontal, held: ProcessInfo.processInfo.systemUptime - n.at) { return false }
            if let h = heldScroll, h.vertical != horizontal { return true }      // it stopped the page, now it drags it
            let dir = CGPoint(x: t.x + v.x * 0.01, y: t.y + v.y * 0.01)
            if pointerDispatcher.claimsPan(at: panStart(pan), translation: dir, horizontal: horizontal,
                                           touches: pan.numberOfTouches, root: rootNode) { return false }
        }
        // Nothing scrolls here: leave the touches to the pointer handlers instead of cancelling them.
        // Decided where the touch began (as UIScrollView): a flick that starts at a list's top edge (its
        // pinned header) has already left the list by the time the pan recognizes.
        let p = panStart(pan)
        return rootNode.scrollable(at: p, vertical: true) != nil || rootNode.scrollable(at: p, vertical: false) != nil
    }

    #if !os(tvOS)
    public func pointerInteraction(_ interaction: UIPointerInteraction, regionFor request: UIPointerRegionRequest,
                                   defaultRegion: UIPointerRegion) -> UIPointerRegion? {
        hover = rootNode.hoverTarget(at: request.location)
        guard let t = hover else { return defaultRegion }
        return UIPointerRegion(rect: t.rect, identifier: "\(t.icon)-\(String(describing: t.effect))-\(t.rect)" as NSString)
    }

    public func pointerInteraction(_ interaction: UIPointerInteraction, styleFor region: UIPointerRegion) -> UIPointerStyle? {
        if let t = hover, let effect = t.effect, let shape = t.shape { return .hover(effect, rect: t.rect, shape: shape, in: self) }
        switch hover?.icon {
        case .text?: return UIPointerStyle(shape: .verticalBeam(length: 20), constrainedAxes: [])
        case .crosshair?: return UIPointerStyle(shape: .path(UIBezierPath(rect: CGRect(x: -8, y: -0.5, width: 16, height: 1))))
        case .hand?:
            #if targetEnvironment(macCatalyst)
            return UIPointerStyle(shape: .path(UIBezierPath(ovalIn: CGRect(x: -6, y: -6, width: 12, height: 12))))
            #else
            return UIPointerStyle(effect: .highlight(UITargetedPreview(view: self, parameters: {
                let p = UIPreviewParameters(); p.visiblePath = UIBezierPath(roundedRect: region.rect, cornerRadius: 8); return p
            }(), target: UIPreviewTarget(container: self, center: CGPoint(x: region.rect.midX, y: region.rect.midY)))))
            #endif
        default: return nil
        }
    }
    #endif
}
#endif
