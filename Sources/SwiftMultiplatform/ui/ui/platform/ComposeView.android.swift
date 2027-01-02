/*
 * Copyright 2019 The Android Open Source Project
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

// Modified for SwiftMultiplatform: the owner of the tree, in Swift. Kotlin's half is ComposeView.android.kt.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// One frame's times in milliseconds, given to `ComposeView.onFrame`.
public struct FrameTimings {
    public var recomposeMs = 0.0
    /// Composable bodies that ran again.
    public var recomposedScopes = 0
    public var layoutMs = 0.0, recordMs = 0.0
    /// The whole frame, from its vsync until Android handed it over, and the GPU's part (0 before Android 12).
    public var totalMs = 0.0, gpuMs = 0.0
    /// Missed its deadline.
    public var isLate = false
    /// The frame's vsync, and the time between two, in seconds.
    public var timestamp = 0.0, targetInterval = 1.0 / 60
}

/// Android's counterpart of ComposeView: same frame order, but the result is a list for Kotlin.
public final class ComposeView: LayoutOwner, LifecycleOwner, ViewModelStoreOwner, FocusOwnerProvider, RecomposerHost {
    /// The view that is being composed, measured, drawn or touched; after that, the last one that was.
    public static var current: ComposeView?
    /// Every view with content, by its number on Kotlin's side.
    static var all: [Int32: ComposeView] = [:]
    public let number: Int32
    /// The view whose focus this is: for work that comes later, when another view may be the current one.
    static func owning(_ focus: FocusManager?) -> ComposeView? {
        guard let focus, all.count > 1 else { return current }
        return all.values.first { $0.focusOwner === focus } ?? current
    }
    static let gestureDebug = false
    /// The window's, shared by all its ComposeViews (WindowRecomposer.android.swift), or the parent context's.
    public private(set) var recomposer: Recomposer
    /// The window's recomposer, or this view's own where it has no window: where it composes without a parent context.
    private var home: Recomposer
    /// The views of `recomposer`, this one among them while it has content.
    private var sharing: RecomposerViews?
    /// Runs `body` with view `number` as the one Swift's calls are about. Android's side tells Kotlin too.
    nonisolated(unsafe) static var select: (Int32, () -> Void) -> Void = { number, body in
        let was = ComposeView.current
        ComposeView.current = ComposeView.all[number]
        defer { ComposeView.current = was }
        body()
    }
    /// The view whose frame or measure is running: it needs no further frame for what that composes.
    private static weak var framing: ComposeView?
    /// Set while a view starts: the recomposer of its window or parent, and the context the view tree names.
    nonisolated(unsafe) static var parentRecomposer: Recomposer?
    nonisolated(unsafe) static var parentViewContext: CompositionContext?

    func frameWanted() { requestFrame() }
    func compose(_ body: () -> Void) {
        if ComposeView.current === self { body() } else { ComposeView.select(number, body) }
        if ComposeView.framing !== self { requestFrame() }      // another view's frame or the window's composed it
    }
    public let lifecycle = Lifecycle()
    public let viewModelStore: ViewModelStore
    /// Compose's RootMeasurePolicy: what is at the top is measured with the window's constraints, the least size too.
    let rootNode = LayoutNode(kind: .box(.topStart, propagateMin: true))
    lazy var focusOwner = FocusOwner(root: rootNode)
    /// `overlayNodes` as last collected.
    var foundOverlays: (version: Int, nodes: [LayoutNode])?
    lazy var pointerDispatcher = PointerInputDispatcher(root: rootNode)
    private let observer = OwnerObserver(), atlas = GlyphAtlas(), postLayout = PostLayoutQueue()
    lazy var writer = FrameWriter(observer: observer, atlas: atlas)
    private var composition: Composition?
    /// ui-test drives the clock: this view's own frames lay out and draw, and send no animation frame.
    package var manualFrames = false
    /// The words of a test's own frames, for captureToImage: they go with the next frame Kotlin asks for.
    var untold: [Int32] = []
    /// Layouts and layers that moved.
    private var layoutChanges: Int32 = 0
    /// ui-test hears of every view before it composes (Compose's ViewRootForTest.onViewCreatedCallback).
    nonisolated(unsafe) static var onViewCreatedForTest: ((ComposeView) -> Void)?
#if os(Android)
    /// Asked for once: the same objects for as long as the view lives, so nothing recomposes for them.
    private(set) lazy var javaContext = javaObject("viewContext")
    /// The `android.view.View` that shows this content (Compose's `LocalView.current`), to call Android with.
    public private(set) lazy var androidView = javaObject("view")
    private(set) lazy var javaSavedStateOwner = javaObject("savedStateRegistryOwner")
    private(set) lazy var javaWindow = javaObject("viewWindow")
#endif
    let windowInsets = WindowInsetsHolder()
    /// What a dialog's window reports, for its content; the page keeps its own window's. The page's until there is one.
    package let dialogInsets = WindowInsetsHolder()
    private var dialogOpen: Bool { overlayNodes.contains { $0.overlay?.kind.hasDialogWindow == true } }
    /// The keyboard is over the window in front.
    var keyboardInsets: WindowInsetsHolder { windowsArea != nil && dialogOpen ? dialogInsets : windowInsets }
    /// The focused field, and how to reach Android's input method and clipboard.
    public var textField: AndroidTextField?
    /// What the keyboard works on: the session's request, the connection made of it, and which session that is (0: none).
    var inputRequest: (any PlatformTextInputMethodRequest)? { didSet { if inputRequest !== oldValue { inputConnection = nil; if inputRequest != nil { inputCount += 1 } } } }
    var inputConnection: (any InputConnection)?
    private var inputCount: Int32 = 0
    var inputSession: Int32 { inputRequest == nil ? 0 : inputCount }
    /// Where `establishTextInputSession` ends.
    private(set) lazy var textInputSessions = TextInputSessionOwner(self)
    /// The focused field also when it can only be read: it has a selection, but no keyboard.
    public var selectionField: AndroidTextField?
    /// Handles, menu and magnifier for Kotlin, sent when they change.
    public var showOverlays: ([Int32]) -> Void = { _ in }
    /// The field a finger selects in; it gets the focus when the finger is up.
    weak var selecting: AndroidTextField?
    /// The SelectionContainer that last had a selection.
    weak var textSelection: SelectionManager?
    private var containerSelection: SelectionManager? { textSelection?.selection != nil ? textSelection : nil }
    private var overlays = TextFieldOverlays.hidden
    private func updateOverlays(_ nanos: Int64) {
        let o = textSelection?.overlays(nanos: nanos) ?? (selecting ?? selectionField)?.ui.overlays(nanos: nanos) ?? .hidden
        if o != overlays { overlays = o; showOverlays(o.words) }
    }
    @MainActor public func handleTouch(_ which: Int32, _ action: Int32, xPx: Float, yPx: Float, slopPx: Float) {
        guard let k = TextHandleKind(rawValue: which) else { return }
        if let s = containerSelection, k != .cursor { s.handleTouch(k, action: action, at: CGPoint(x: CGFloat(xPx) / scale, y: CGFloat(yPx) / scale), slop: CGFloat(slopPx) / scale); requestFrame(); return }
        selectionField?.ui.touch(k, action: action, at: CGPoint(x: CGFloat(xPx) / scale, y: CGFloat(yPx) / scale), slop: CGFloat(slopPx) / scale)
    }
    public func menu(_ item: Int32) {
        // From 100 on: the app's own items.
        if item >= 100 { if let s = containerSelection { s.performExtra(Int(item) - 100) } else { selectionField?.ui.performExtra(Int(item) - 100) }; return }
        guard let i = TextMenuItem(rawValue: item) else { return }
        if let s = containerSelection { s.perform(i) } else { selectionField?.ui.perform(i) }
    }
    /// The names of the app's own items, a line each.
    var extraMenuItems: String { (containerSelection?.extraItems ?? selectionField?.ui.extraItems ?? []).map { $0.label.replacingOccurrences(of: "\n", with: " ") }.joined(separator: "\n") }
    /// What the floating toolbar reads when no field has the keyboard: the container's selected text.
    var selectedInContainer: String? { containerSelection?.selectedText() }
    public func magnifierWidth(_ px: Int32) { textSelection?.magnifierWidth = CGFloat(px) / scale; selectionField?.ui.magnifierWidth = CGFloat(px) / scale }
    public var callIme: (Int32, Int32, Int32, Int32, Int32) -> Void = { _, _, _, _, _ in }
    /// Android's TextClassifier; the answer comes later through `suggested`.
    public var askForSelection: (String, Int32, Int32) -> Void = { _, _, _ in }
    private var onSuggestion: ((TextRange) -> Void)?
    func suggestSelection(_ text: String, _ r: TextRange, _ then: @escaping (TextRange) -> Void) { onSuggestion = then; askForSelection(text, Int32(r.min), Int32(r.max)) }
    public func suggested(_ start: Int, _ end: Int) { let f = onSuggestion; onSuggestion = nil; f?(TextRange(start, end)) }
    /// Sets the clipboard, or reads it when given nil.
    public var clipboard: (String?) -> String? = { _ in nil }
    /// The whole clip (ClipData.encoded): sets it, "" empties the clipboard, nil reads it. Without a platform's own, only its text.
    lazy var clip: (String?) -> String? = { [unowned self] set in
        if let set { _ = clipboard(ClipData(encoded: set).flatMap { ClipEntry($0).readPlainText() } ?? ""); return nil }
        return clipboard(nil).map { ClipData.newPlainText("plain text", $0).encoded }
    }
    private(set) lazy var androidDragAndDropManager = AndroidDragAndDropManager(self)
    package var dragAndDropManager: DragAndDropManager? { androidDragAndDropManager }
    /// Android's magnifiers for `Modifier.magnifier`. Linux has none.
    var magnifier: MagnifierCall?
    var nestedScrollInterop: NestedScrollInterop = { _, _, _, _, _, _ in (0, 0) }
    /// Starts Android's drag with a picture and a clip (ClipData.encoded). False where the system has none.
    var startDrag: (_ shadow: Int32, _ clip: String, _ flags: Int32) -> Bool = { _, _, _ in false }
    var keepScreenOnCount = 0 { didSet { if (oldValue > 0) != (keepScreenOnCount > 0) { ime(.keepScreenOn, keepScreenOnCount > 0 ? 1 : 0) } } }
    #if os(Android)
    private(set) lazy var textToolbar: TextToolbar? = AndroidTextToolbar(view: self)
    #else
    let textToolbar: TextToolbar? = nil
    #endif
    /// Popups and dialogs that need a window of their own also over a view that fills its window: a secure policy of their own,
    /// or a window token.
    /// Popups and dialogs with SecureFlagPolicy.secureOn.
    var secureOverlayCount = 0 { didSet { if (oldValue > 0) != (secureOverlayCount > 0) { ime(.secureWindow, secureOverlayCount > 0 ? 1 : 0) } } }
    var sensitiveComponentCount = 0 { didSet { if (oldValue > 0) != (sensitiveComponentCount > 0) { ime(.contentSensitive, sensitiveComponentCount > 0 ? 1 : 0) } } }
    /// What the content asked for in its first composition, before there was anyone to tell.
    func resendWindowState() {
        if keepScreenOnCount > 0 { ime(.keepScreenOn, 1) }
        if secureOverlayCount > 0 { ime(.secureWindow, 1) }
        if sensitiveComponentCount > 0 { ime(.contentSensitive, 1) }
        if let dark = darkSystemBarIcons { ime(.systemBarIcons, dark ? 1 : 0) }
    }
    package func ime(_ c: ImeCall, _ a: Int = 0, _ b: Int = 0, _ d: Int = 0, _ e: Int = 0) { callIme(c.rawValue, Int32(a), Int32(b), Int32(d), Int32(e)) }
    /// Dark clock and icons in the system bars, for a light app (Android's isAppearanceLightStatusBars). They follow the phone's own theme until set.
    public func setDarkSystemBarIcons(_ dark: Bool) { darkSystemBarIcons = dark; ime(.systemBarIcons, dark ? 1 : 0) }
    /// What was last asked for; nil while they follow the phone's theme.
    package private(set) var darkSystemBarIcons: Bool?
    package var bounds: CGRect { CGRect(origin: .zero, size: size) }
    private var needsLayout = true, needsDraw = true
    /// AndroidComposeView.onMeasure: the constraints of MeasureSpecs that leave a side open (`wrap_content`, a ScrollView),
    /// and the size Android was last told; nil while both sides are given.
    private var wrapping: Constraints?, wrapped = CGSize.zero
    private var boundaries: [LayoutNode] = []
    private(set) var size = CGSize.zero, scale: CGFloat = 1
    private let platformState: MutableState<PlatformValues>
    /// Back actions of the content (`BackHandler`), asked after an open popup or dialog.
    public let backDispatcher = BackDispatcher()
    /// Whose handler the running back gesture went to.
    private var backGesture: BackDispatcher?
    private let saveableStateRegistry: SaveableStateRegistry
    /// One for each activity, shared by its views, and kept while Android makes the activity again.
    private static var viewModelStores: [Int32: ViewModelStore] = [:]
    private let storeNumber: Int32
    /// The activity is gone for good.
    static func clearViewModels(_ store: Int32) { viewModelStores.removeValue(forKey: store)?.clear(); retainedValues.removeValue(forKey: store)?.onCleared() }
    private static var retainedValues: [Int32: LifecycleRetainedValuesStoreOwner] = [:]
    private let retained: LifecycleRetainedValuesStoreOwner.RetainedValuesStoreEntry
    var viewRects: [Int32: CGRect] = [:]
    #if os(Linux)
    /// The LinuxExternalSurfaces of the content.
    let nativeSurfaces = NativeSurfaces()
    #endif
    func forgetView(_ id: Int32) { viewRects[id] = nil; sentRects[id] = nil }
    private var sentRects: [Int32: CGRect] = [:], sentRoots: [Int32] = []
    /// Asks Kotlin for a frame.
    public var requestFrame: () -> Void = {}
    /// Called after every frame Android has shown, with its times; nil costs nothing.
    public var onFrame: ((FrameTimings) -> Void)? { didSet { if (onFrame == nil) != (oldValue == nil) { watchFrames(onFrame != nil) } } }
    var watchFrames: (Bool) -> Void = { _ in }
    var preferFrameRate: (Float) -> Void = { _ in }
    private var frameRate = Float.nan
    private var swiftTimes: [(at: Int64, t: FrameTimings)] = []
    /// Android's numbers for one frame, some time after it (FrameMetrics), joined with ours.
    func frameShown(vsync: Int64, total: Int64, gpu: Int64, deadline: Int64, hz: Float) {
        guard let onFrame else { return }
        swiftTimes.removeAll { $0.at < vsync }
        var t = swiftTimes.first.flatMap { $0.at < vsync + total ? $0.t : nil } ?? FrameTimings()
        t.timestamp = Double(vsync) / 1e9; t.targetInterval = hz > 0 ? 1 / Double(hz) : 1 / 60
        t.totalMs = Double(total) / 1e6; t.gpuMs = Double(gpu) / 1e6
        t.isLate = t.totalMs > (deadline > 0 ? Double(deadline) / 1e6 : t.targetInterval * 1000)
        onFrame(t)
    }
    public var layoutMs = 0.0, recordMs = 0.0, recomposeMs = 0.0

    /// `store`: the activity's number, or 0 outside an activity, where the view models end with the view.
    /// `viewId`: the Android view's id, by which `retain` finds its values again; -1 is Android's NO_ID.
    public init(_ window: AndroidWindow, number: Int32 = 1, store: Int32 = 0, viewId: Int32 = -1, saved: [UInt8], content: @escaping () -> Void) {
        self.number = number; storeNumber = store
        parameterSnapshotType = Modifier.self
        let parent = ComposeView.parentRecomposer ?? Recomposer()
        ComposeView.parentRecomposer = nil
        home = parent; recomposer = parent
        viewModelStore = ComposeView.viewModelStores[store] ?? ViewModelStore()
        if store != 0 { ComposeView.viewModelStores[store] = viewModelStore }
        let retaining = ComposeView.retainedValues[store] ?? LifecycleRetainedValuesStoreOwner()
        if store != 0 { ComposeView.retainedValues[store] = retaining }
        retained = retaining.getOrCreateRetainedValuesStoreEntry(viewId: viewId)
        saveableStateRegistry = SaveableStateRegistry(propertyList: SavedState.decode(saved))
        platformState = mutableStateOf(window.values)
        apply(window)
        applyMotionScale(window)
        fontWeightAdjustment = window.fontWeightAdjustment
        ComposeView.all[number] = self
        ComposeView.current = self
        rootNode.owner = self; rootNode.isolate(); rootNode.windowRulers = RulerSource(rootNode, 0); rootNode.windowRulers?.update(WindowInsetsRulersProvider.result(windowInsets))
        pointerDispatcher.overlays = { [unowned self] in self.overlayNodes }
        focusOwner.overlays = { [unowned self] in self.overlayNodes }
        applyPadding(window.padding)
        // requestOwnerFocus: the Android view has the focus while something in it does, so another view lets go of its own.
        focusOwner.onFocusGained = { [unowned self] in ime(.focusView) }
        focusOwner.leaveView = { [unowned self] direction in
            #if os(Android)
            JavaObject.call("dev.swiftmultiplatform.Bridge", "leaveView", .int(number), .int(FocusOwner.androidDirection(direction))).bool == true
            #else
            false
            #endif
        }
        InputModeManager.shared.onChange = { mode in ComposeView.all.values.forEach { $0.focusOwner.inputModeChanged(mode) } }
        overlayClosed = { let view = ComposeView.current; Task { @MainActor in view?.focusOwner.restoreBeneath() } }
        self.content = content
        let around = ComposeView.parentLocals
        ComposeView.parentLocals = nil
        parentLocalsHere = around
        parentContext = ComposeView.parentViewContext.map(FollowedCompositionContext.init)
        ComposeView.parentViewContext = nil
        ComposeView.onViewCreatedForTest?(self)
        createComposition()
    }

    private var content: () -> Void = {}
    /// What is provided around the `AndroidView` this view is in.
    private var parentLocalsHere: MutableState<CompositionLocalContext>?
    private var parentContext: FollowedCompositionContext?

    /// Joins the views of `r`; their frames and the recomposer's requests go by them.
    private func share(_ r: Recomposer) {
        if sharing != nil, r === recomposer { return }
        sharing?.leave(self)
        recomposer = r
        sharing = RecomposerViews.of(r)
        sharing?.join(self)
    }

    private func createComposition() {
        share(parentContext?.context.recomposer ?? home)
        let comp = Composition(rootNode: rootNode, applier: LayoutNodeApplier(root: rootNode), recomposer: recomposer)
        composition = comp
        // Compose's compositeKeyHashCode: the saveable keys below go on from where the parent context was taken.
        if let parentContext { comp.parentKeyHash = parentContext.context.compositeKeyHash }
        let focus: FocusManager = focusOwner, insets = windowInsets, content = content
        let parent = parentLocalsHere, given = parentContext?.values
        comp.setContent { [unowned self] in
            if let given {
                CompositionLocalProvider(given.value) { self.hostContent(focus, insets, content) }
            } else if let parent {
                CompositionLocalProvider(parent.value) { self.hostContent(focus, insets, content) }
            } else {
                self.hostContent(focus, insets, content)
            }
        }
    }

    /// Compose's `setParentCompositionContext`: the content sees what is provided where `parent` was taken (with
    /// `rememberCompositionContext()`), also after that changes there, and recomposes with the parent's recomposer. Another
    /// context composes the content again; the same one again does nothing.
    public func setParentCompositionContext(_ parent: CompositionContext?) {
        if let parent, parentContext?.isFor(parent) == true { return }
        if parent == nil, parentContext == nil { return }
        parentContext = parent.map(FollowedCompositionContext.init)
        guard composition != nil else { return }
        ComposeView.select(number) { composeAgain() }
    }

    /// The view is in another window: its content starts anew with that window's recomposer, unless a parent context decides.
    func joinWindow(_ window: Recomposer) {
        guard window !== home else { return }
        home = window
        parentLocalsHere = nil
        guard composition != nil, parentContext?.context.recomposer == nil else { return }
        composeAgain()
    }

    /// The view left its window and keeps its content, or is back (RecomposerViews.setDetached).
    func setDetached(_ isDetached: Bool) { sharing?.setDetached(self, isDetached) }

    private func composeAgain() {
        composition?.dispose(); composition = nil
        recomposer.finishMovableContent()
        detachRemovedNodes()
        createComposition()
        needsLayout = true
        requestFrame()
    }

    /// Compose's `showLayoutBounds`: a red line around every layout node, for debugging.
    public var showLayoutBounds = false {
        didSet {
            guard showLayoutBounds != oldValue else { return }
            for root in [rootNode] + overlayNodes { root.forEachInSubtree { $0.invalidateAllDrawing() } }
            needsDraw = true
            requestFrame()
        }
    }

    /// Set while a view inside an `AndroidView` starts: what is provided around that AndroidView.
    nonisolated(unsafe) static var parentLocals: MutableState<CompositionLocalContext>?

    /// The content inside what every view provides itself.
    private func hostContent(_ focus: FocusManager, _ insets: WindowInsetsHolder, _ content: @escaping () -> Void) {
        let v = self.platformState.value
        CompositionLocalProvider(
            LocalDensity.provides(v.density), LocalViewConfiguration.provides(v.viewConfiguration), LocalConfiguration.provides(v.configuration), LocalWindowInfo.provides(v.windowInfo),
            LocalAccessibilityManager.provides(v.accessibility), LocalLayoutDirection.provides(v.layoutDirection),
            LocalFocusManager.provides(focus), LocalWindowInsetsHolder.provides(insets), LocalSaveableStateRegistry.provides(self.saveableStateRegistry),
            LocalLifecycle.provides(self.lifecycle), LocalLifecycleOwner.provides(self), LocalViewModelStoreOwner.provides(self),
            LocalRetainedValuesStore.provides(self.retained.retainedValuesStore),
            LocalProvidableScrollCaptureInProgress.provides(self.scrollCapture.inProgress.value),
            LocalHostDefaultProvider.provides(ViewTreeHostDefaultProvider(view: self.number))
        ) {
            CompositionLocalProvider(
                LocalBackDispatcher.provides(self.backDispatcher), LocalView.provides(self),
                LocalUriHandler.provides(AndroidUriHandler(view: self)), LocalClipboardManager.provides(AndroidClipboardManager(view: self)), LocalClipboard.provides(AndroidClipboard(manager: AndroidClipboardManager(view: self))),
                LocalHapticFeedback.provides(PlatformHapticFeedback(view: self)), LocalSoundEffect.provides(AndroidSoundEffect(view: self)),
                LocalTextToolbar.provides(self.textToolbar),
                LocalSoftwareKeyboardController.provides(PlatformKeyboard(view: self)),
                LocalColorScheme.provides(v.configuration.isNightMode ? .dark : .light),
                LocalContentColor.provides(v.configuration.isNightMode ? Color(1, 1, 1) : Color(0, 0, 0))
            ) {
                // A group that can be skipped: another value above (the window's size arrives after the first composition) runs only
                // what reads it, not the whole page, as with the content lambda in Compose.
                ProvideAndroidCompositionLocals(self) { Restartable { content() } }
            }
        }
    }

    /// The root measured with Android's MeasureSpecs, in pixels; -1 is no bound. Returns its size in pixels.
    public func measure(minW: Int32, maxW: Int32, minH: Int32, maxH: Int32) -> (Int32, Int32) {
        let c = Constraints(minW: points(minW), maxW: points(maxW), minH: points(minH), maxH: points(maxH))
        wrapping = c.minW == c.maxW && c.minH == c.maxH ? nil : c
        ComposeView.framing = self
        defer { ComposeView.framing = nil }
        recomposer.performRecompose(deferMovableContent: true)
        focusOwner.invalidateNodes(); modifierLocalManager.triggerUpdates()
        let ctx = MeasureContext(atlas: atlas, scale: scale, observer: observer, postLayout: postLayout)
        wrapped = rootNode.measure(c, ctx)
        needsLayout = true; needsDraw = true
        requestFrame()
        return (Int32((wrapped.width * scale).rounded()), Int32((wrapped.height * scale).rounded()))
    }
    private var padding: [CGFloat] = [0, 0, 0, 0]
    /// The content is inside the view's padding, as AbstractComposeView lays its child out. Says whether it changed.
    @discardableResult private func applyPadding(_ p: [CGFloat]) -> Bool {
        guard p != padding else { return false }
        padding = p
        let h = p[0] + p[2], v = p[1] + p[3]
        rootNode.setModifier(p == [0, 0, 0, 0] ? .empty : Modifier.empty.layout { m, c in
            let inner = m.measure(Constraints(minW: max(0, c.minW - h), maxW: max(0, c.maxW - h), minH: max(0, c.minH - v), maxH: max(0, c.maxH - v)))
            return MeasureResult(width: min(max(inner.width + h, c.minW), c.maxW), height: min(max(inner.height + v, c.minH), c.maxH),
                                 contentOffset: CGPoint(x: p[0], y: p[1]))
        })
        return true
    }
    private func points(_ px: Int32) -> CGFloat { px < 0 ? .infinity : CGFloat(px) / scale }
    /// The size, the screen's density and the settings: at the start and whenever Android changes them.
    public func update(_ window: AndroidWindow) {
        let resized = apply(window)
        applyMotionScale(window)
        // Another Bold text: every text is measured and drawn anew (Compose makes a new FontFamily.Resolver).
        if fontWeightAdjustment != window.fontWeightAdjustment {
            fontWeightAdjustment = window.fontWeightAdjustment
            remeasureText()
        }
        forgetComposeStrings()      // the language may be another
        var values = window.values
        // LocalWindowInfo's containerSize is the window's, also for a view that is only a part of it (LazyWindowInfo).
        if let size = rectWindow.size, size != .zero { values.windowInfo.containerSize = size }
        if platformState.value != values { platformState.value = values }
        if applyPadding(window.padding) || resized { needsLayout = true; needsDraw = true }
        requestFrame()
    }
    private var fontWeightAdjustment = 0
    /// The fonts changed: every text is measured and drawn anew.
    func remeasureText() {
        TextLayouter.shared.clear()
        for root in [rootNode] + overlayNodes { root.forEachInSubtree { $0.requestLayout(); $0.invalidateAllDrawing() } }
        needsLayout = true; needsDraw = true
    }
    /// WindowRecomposer's MotionDurationScale: the phone's animator duration scale, also while it changes; 0 ("Remove
    /// animations") sends every animation to its end at once.
    private func applyMotionScale(_ window: AndroidWindow) {
        let scale = window.animatorDurationScale ?? (window.reducesMotion ? 0 : 1)
        if MotionDurationScale.followsReduceMotion, MotionDurationScale.scaleFactor != scale { MotionDurationScale.scaleFactor = scale }
    }
    /// ComposeViewContext's onTrimMemory: what can be read or laid out again goes.
    public func trimMemory() {
        TextLayouter.shared.clear()
        ImageVectorCache.clear()
        forgetComposeStrings()
    }
    @discardableResult private func apply(_ w: AndroidWindow) -> Bool {
        if w.fontScale != TextLayouter.shared.fontScale { TextLayouter.shared.fontScale = w.fontScale; TextLayouter.shared.clear() }
        let before = (size, scale)
        scale = w.density; size = CGSize(width: w.width, height: w.height)
        if textScale != scale { textScale = scale; TextLayouter.shared.clear() }      // measured in the old pixels
        PixelGrid.scale = scale; PixelGrid.roundsDimensions = true; platformDialogWidth = w.dialogWidth; AndroidFlingBehavior.density = scale
        return before != (size, scale)
    }
    /// Every kind of inset in pixels, in WindowInsetsHolder's order.
    public func updateInsets(_ px: UnsafePointer<Int32>) {
        windowInsets.update(px, scale: scale)
        if !dialogOpen { dialogInsets.update(px, scale: scale) }
        requestFrame()
    }
    public func updateDialogInsets(_ px: UnsafePointer<Int32>) { dialogInsets.update(px, scale: scale); requestFrame() }
    /// 0 the view is gone, 1 made, 2 started, 3 resumed.
    public func moveLifecycle(_ to: Int32) {
        // Between stop and start, `retain` keeps what leaves: Android may make the activity again.
        if to < 2 { retained.startRetainingExitedValues() }
        else { retained.stopRetainingExitedValues { end in self.recomposer.frameClock.withFrameNanos { _ in self.recomposer.frameClock.withFrameNanos { _ in end() } } } }
        lifecycle.moveTo([.destroyed, .created, .started, .resumed][Int(min(max(to, 0), 3))]); requestFrame()
    }
    /// What `rememberSaveable` has, for Android to keep if it stops the app.
    public func save() -> [UInt8] { SavedState.encode(saveableStateRegistry.performSavePropertyList()) }
    /// The view's content ends. View models stay with the activity.
    deinit { LayoutNode.ownerGone() }

    public func dispose() {
        requestFrame = {}
        composition?.dispose(); composition = nil
        recomposer.finishMovableContent()      // what lazy items let go of has nowhere to arrive now
        detachRemovedNodes()
        sharing?.leave(self); sharing = nil
#if os(Android)   // Android only
        ViewFactoryHolder.releaseKept()
#endif
        lifecycle.moveTo(.destroyed)
        if storeNumber == 0 { viewModelStore.clear(); retained.onCleared() } else { retained.release() }
        ComposeView.all[number] = nil
        if ComposeView.current === self { ComposeView.current = nil }
    }

    // Back: a text selection first, then the top popup or dialog, then `BackHandler`. Otherwise it is Android's.
    public var canGoBack: Bool {
        if backGesture != nil { return true }
        if let f = selectionField, !f.state.selection.collapsed { return true }
        return focusedWindow != nil || backDispatcher.canGoBack
    }
    public func goBack() -> Bool { goBack(from: .systemBack) }
    func goBack(from source: BackSource) -> Bool {
        defer { requestFrame() }
        if let d = backGesture { backGesture = nil; if d.goBack(from: source) { return true } }
        if let f = selectionField, !f.state.selection.collapsed { f.ui.deselect(); return true }
        return backInWindow() || backDispatcher.goBack(from: source)
    }

    // Android 14's back gesture: it goes to the same handler as Back would, and `goBack` ends it.
    public func startBack(_ e: BackEventCompat) {
        cancelBack()
        defer { requestFrame() }
        if let f = selectionField, !f.state.selection.collapsed { return }
        let d: BackDispatcher? = focusedWindow.map(\.back) ?? backDispatcher
        if d?.startBack(e) == true { backGesture = d }
    }
    public func progressBack(_ e: BackEventCompat) { backGesture?.progressBack(e); requestFrame() }
    public func cancelBack() { backGesture?.cancelBack(); backGesture = nil; requestFrame() }

    // Things only Android can do. Set by the calls between Swift and Kotlin.
    /// Opens a link, or answers that nothing does.
    public var openUri: (String) -> Bool = { _ in true }

    /// Inside `frame` nothing is asked for: what it leaves dirty is asked for once, at its end.
    private var inFrame = false
    private func invalidated() { if !inFrame { requestFrame() } }
    package func onLayoutRequested() { needsLayout = true; invalidated() }
    package func onDrawRequested() { needsDraw = true; invalidated() }
    package private(set) lazy var modifierLocalManager: ModifierLocalManager = { let m = ModifierLocalManager(); m.request = { [weak self] in self?.onDrawRequested() }; return m }()
    package private(set) lazy var positionWatch = PositionWatch(observer) { [weak self] in self?.onDrawRequested() }
    package func onRelayoutBoundaryRequested(_ node: LayoutNode) { boundaries.append(node); needsLayout = true; invalidated() }
    package func onSemanticsChanged() {}
    /// Until the changes of this frame are in: movable content may still be put in somewhere else.
    private var removedNodes: [LayoutNode] = []
    package func onNodesRemoved(_ nodes: [LayoutNode]) { removedNodes += nodes }
    private func detachRemovedNodes() {
        while !removedNodes.isEmpty {
            let gone = removedNodes
            removedNodes.removeAll()
            windowMotions.removed(gone.filter { $0.rootOwner == nil })
            for n in gone where n.rootOwner == nil { n.detachModifiers(from: self) }
        }
    }
    private let windowMotions = WindowMotions()
    private lazy var semantics = SemanticsSnapshot()
    let scrollCapture = ScrollCapture()
    /// ScrollCapture.onScrollCaptureSearch. Behind a dialog nothing is captured.
    public func scrollCaptureTarget() -> [Int32] {
        let modal = overlayNodes.lastIndex { $0.overlay?.focusable == true }
        return scrollCapture.search(modal.map { Array(overlayNodes[$0...]) } ?? [rootNode] + overlayNodes, viewport: bounds, scale: scale)
    }
    public func scrollCaptureSession(_ active: Bool) { scrollCapture.inProgress.value = active; requestFrame() }
    public func scrollCaptureBy(_ delta: Float) { scrollCapture.scrollBy(delta, scale: scale); requestFrame() }
    public func scrollCaptureConsumed() -> Float { scrollCapture.takeConsumed() }
#if os(Android)   // Android only
    func credentialRequest(_ id: Int32) -> CredentialRequestData? { semantics.node(id)?.config.getOrNull(SemanticsProperties.CredentialRequest) }
#endif
    /// SemanticsSnapshot.outline of the node `id`.
    public func semanticsOutline(_ id: Int32) -> [Float] { semantics.outline(id, scale: scale) }
    /// The semantics tree as words, laid out as in SemanticsSnapshot.write.
    public func semanticsWords() -> [Int32] { semantics.build(rootNode, overlays: overlayNodes, scale: scale); return semantics.words }
    public func performSemantics(_ id: Int32, _ action: Int32, _ x: Float, _ y: Float, _ text: String?) -> Bool {
        defer { requestFrame() }
        return semantics.perform(id, action, x, y, text)
    }
    public func clearFocus() { focusOwner.clearFocus() }
    /// The view got the focus by a direction key from another Android view: the content's first target on that side takes it.
    /// `direction` is Android's, the rectangle what had the focus before, in pixels of this view.
    public func enterFocus(_ direction: Int32, from rect: CGRect?) {
        guard focusOwner.focused == nil, let d = FocusOwner.direction(android: direction) else { return }
        _ = focusOwner.takeFocus(d, rect.map { CGRect(x: $0.minX / scale, y: $0.minY / scale, width: $0.width / scale, height: $0.height / scale) })
        requestFrame()
    }
    /// Focus search from an embedded view (AndroidComposeView.focusSearch): the next target in the content.
    /// `other`: an embedded view found by Android, and `focused` the view that has the focus, both in pixels of this view. Up,
    /// down, left and right take the content's target only if it is the better of the two. They start from `focused`, not from the whole
    /// embedded view around it.
    /// AndroidComposeView.focusSearch: only the answer. Android's text fields ask while they open the keyboard, whether there is a next field.
    public func searchFocusFromView(_ direction: Int32, focused: CGRect? = nil, other: CGRect? = nil) -> FoundFromView {
        guard let d = FocusOwner.direction(android: direction) else { return .nothing }
        func points(_ r: CGRect) -> CGRect { CGRect(x: r.minX / scale, y: r.minY / scale, width: r.width / scale, height: r.height / scale) }
        var target: FocusTargetNode?
        guard focusOwner.focusSearch(d, d.is1dFocusSearch ? nil : focused.map(points), { target = $0; return true }) != nil else { return .cancelled }
        guard let target else { return .nothing }
        if let focused, let other, !d.is1dFocusSearch, isBetterCandidate(points(other), target.focusRect, points(focused), d) { return .nothing }
        return .content
    }
    /// What the search from an embedded view found: nothing better than Android itself did, a target in the content, or that the focus stays.
    public enum FoundFromView: Int32 { case nothing = 0, content, cancelled }
    public func moveFocusFromView(_ direction: Int32, focused: CGRect? = nil, other: CGRect? = nil) -> Bool {
        guard let d = FocusOwner.direction(android: direction) else { return false }
        defer { requestFrame() }
        func points(_ r: CGRect) -> CGRect { CGRect(x: r.minX / scale, y: r.minY / scale, width: r.width / scale, height: r.height / scale) }
        guard let focused, let other, !d.is1dFocusSearch else {
            return focusOwner.moveFocus(d, wrapAroundForOneDimensionalFocus: false, from: d.is1dFocusSearch ? nil : focused.map(points))
        }
        var taken = false
        _ = focusOwner.focusSearch(d, points(focused)) { target in
            // The other view wins: the search ends here and nothing moves.
            if isBetterCandidate(points(other), target.focusRect, points(focused), d) { return true }
            taken = target.requestFocus(d)
            return taken
        }
        return taken
    }

    /// A key, in AndroidComposeView's order: previews, the text field, the modifiers from the focus up, then the focus moves.
    /// `code`, `meta` and `unicode` are Android's. Bits 24 and 25 of `meta`, free there, hold how often the key has repeated, 3 for more.
    public func key(_ code: Int32, meta: Int32, unicode: UInt32, down: Bool) -> Bool {
        let key = Key.android(code)
        focusOwner.keepInFrontWindow()
        let e = KeyEvent(key: key, type: down ? .keyDown : .keyUp, characters: UnicodeScalar(unicode).map { unicode == 0 ? "" : String(Character($0)) } ?? "",
                         shift: meta & 1 != 0, ctrl: meta & 0x1000 != 0, alt: meta & 2 != 0, meta: meta & 0x10000 != 0, repeatCount: Int(meta >> 24 & 3))
        defer { requestFrame() }
        PointerKeyboardModifiers.hold(PointerKeyboardModifiers(packedValue: Int(meta) & 0x3cff_ffff))
        // Kotlin's dispatchKeyEventPreIme asks before the keyboard gets it.
        if meta & 0x4000_0000 != 0 { return focusOwner.interceptBeforeSoftKeyboard(e) }
        if focusOwner.runShortcut(for: e) { return true }
        if focusOwner.dispatchKeyEvent(e, onFocusedItem: { selectionField?.key(code, meta: meta, unicode: unicode, down: down) == true }) { return true }
        if focusOwner.navigate(e) {
            // AndroidComposeViewNavigationSoundEffect: a key that moved the focus sounds as it does between Android's views.
            if let to = FocusOwner.navigationDirection(e.key, shift: e.isShiftPressed), case let a = FocusOwner.androidDirection(to), a != 0 {
                ime(.navigationSound, Int(a))
            }
            return true
        }
        // DialogWrapper.onKeyUp and PopupLayout.dispatchKeyEvent: Escape closes the window in front, as long as Back would.
        guard e.key == .Escape, let w = focusedWindow, w.dismissOnBackPress, w.onDismissRequest != nil else { return false }
        if !down { w.onDismissRequest?() }
        return true
    }
    package var rootOffsetInWindow: CGPoint { rectWindow.inWindow }
    package var rootTransformInWindow: CGAffineTransform { rectWindow.transform }
    /// Where Android has the view, for RelativeLayoutBounds (RectManager.updateOffsets).
    private var rectWindow = RectWindow()
    /// Android: where the windows of popups and dialogs go, in this view's coordinates. Nil, on Linux and where no Android view
    /// hosts the content: they are drawn inside.
    var windowsArea: CGRect?
    /// Android: the size a popup's position provider is told (PopupLayout's visible display frame), and where the window
    /// manager lets a popup's window be.
    var popupWindowSize = CGSize.zero, popupBounds = CGRect.zero
    /// What the windows were last told.
    var sentWindows: [Int32] = []
    /// The window of a dialog that is still on its way out.
    var leavingWindows: [Int32: [Int32]] = [:]
    public func setOverlayArea(x: Int32, y: Int32, width: Int32, height: Int32, visibleWidth: Int32, visibleHeight: Int32,
                               left: Int32, top: Int32, right: Int32, bottom: Int32) {
        func dp(_ v: Int32) -> CGFloat { CGFloat(v) / scale }
        let area = width > 0 && height > 0 ? CGRect(x: dp(x), y: dp(y), width: dp(width), height: dp(height)) : nil
        let size = CGSize(width: dp(visibleWidth), height: dp(visibleHeight))
        let bounds = CGRect(x: dp(left), y: dp(top), width: dp(right - left), height: dp(bottom - top))
        guard area != windowsArea || size != popupWindowSize || bounds != popupBounds else { return }
        windowsArea = area; popupWindowSize = size; popupBounds = bounds
        if !overlayNodes.isEmpty { needsLayout = true; needsDraw = true; requestFrame() }
    }
    /// The view moved in its window or on the screen, or the window changed size (pixels): no layout of ours, but
    /// onLayoutRectChanged and onVisibilityChanged hear of it.
    public func positionChanged(windowX: Int32, windowY: Int32, screenX: Int32, screenY: Int32, windowWidth: Int32, windowHeight: Int32,
                                transform: CGAffineTransform = .identity) {
        let new = RectWindow(inWindow: CGPoint(x: CGFloat(windowX) / scale, y: CGFloat(windowY) / scale),
                             onScreen: CGPoint(x: CGFloat(screenX) / scale, y: CGFloat(screenY) / scale),
                             size: CGSize(width: CGFloat(windowWidth) / scale, height: CGFloat(windowHeight) / scale), transform: transform)
        guard new != rectWindow else { return }
        let viewMoved = new.inWindow != rectWindow.inWindow || new.onScreen != rectWindow.onScreen || new.transform != rectWindow.transform
        rectWindow = new
        if let size = new.size, size != .zero, platformState.untrackedValue.windowInfo.containerSize != size {
            platformState.value.windowInfo.containerSize = size
            requestFrame()
        }
        // Before the first layout there is nothing to tell of.
        // A parent View scrolled or moved: global positions are told again (Compose's forced dispatch).
        if viewMoved, !needsLayout, positionWatch.hasListeners {
            positionWatch.reportViewMoved(self, postLayout)
            postLayout.flush(rootOffsetInWindow: rootOffsetInWindow)
            requestFrame()
        }
        if !needsLayout, !positionWatch.rects.isEmpty { positionWatch.dispatchRects(rootNode, window: new); requestFrame() }
    }
    /// Where the window is on the screen.
    package var windowOffsetOnScreen: CGPoint {
        let p = locationOnScreen(), inWindow = rectWindow.inWindow
        return CGPoint(x: CGFloat(p.0) / scale - inWindow.x, y: CGFloat(p.1) / scale - inWindow.y)
    }
    var locationOnScreen: () -> (Int32, Int32) = { (0, 0) }
    package var frameClock: FrameClock? { recomposer.frameClock }
    #if os(Android) || os(Linux)
    /// Another number after anything that can change a content capture service's picture, or a screen reader's: a layout, a
    /// moved layer, changed semantics (Compose's onLayoutChange and onSemanticsChange).
    var contentVersion: Int32 { layoutChanges &+ LayoutNode.semanticsChanges }
    #endif

    /// The pending layout and what hears of it: callbacks, positions and rects.
    private func runLayout() {
        isLayingOut = true
        defer { isLayingOut = false }
        // Movable content that layout moved, or that waited for it, is put in and laid out in the same frame.
        var laidOut = false, passes = 0
        repeat {
            if needsLayout {
                needsLayout = false
                let ctx = MeasureContext(atlas: atlas, scale: scale, observer: observer, postLayout: postLayout)
                LayoutNode.remeasureBoundaries(under: rootNode, ctx, pending: {
                    needsLayout = false
                    defer { boundaries.removeAll() }
                    return boundaries
                }) {
                    rootNode.measure(wrapping ?? Constraints(minW: size.width, maxW: size.width, minH: size.height, maxH: size.height), ctx)
                    rootNode.place(at: .zero, ctx)
                }
                layoutOverlayNodes(ctx)
                hideKeyboardBehindWindow()
                needsDraw = true
                laidOut = true
            }
            passes += 1
        } while recomposer.finishMovableContent() && needsLayout && passes < 3
        if !removedNodes.isEmpty { detachRemovedNodes() }
        // The content that Android wraps grew or shrank: it measures again.
        if laidOut, wrapping != nil, rootNode.measuredSize != wrapped { wrapped = rootNode.measuredSize; ime(.requestLayout) }
        if laidOut { positionWatch.reportResized(self, postLayout) }
        if laidOut, !postLayout.isEmpty { postLayout.flush(rootOffsetInWindow: rootOffsetInWindow) }
        // What layout wrote, a scroll position for one, reaches the layers that read it in this frame, not the next.
        Snapshot.sendApplyNotifications()
        let moved = positionWatch.changed
        if laidOut || moved { layoutChanges &+= 1 }
        if moved {
            // graphicsLayers moved: global position callbacks and popups hear of it, with or without a layout pass.
            positionWatch.report(self, postLayout)
            postLayout.flush(rootOffsetInWindow: rootOffsetInWindow)
        }
        if laidOut || moved { positionWatch.dispatchRects(rootNode, window: rectWindow) }
        if laidOut { pointerDispatcher.resendHover(uptime: Int64(CACurrentMediaTime() * 1000)) }
    }

    /// Compose's `measureAndLayout()`: what is waiting is laid out now, not at the next frame.
    package func measureAndLayout() {
        if needsLayout, !isLayingOut { runLayout() }
    }
    private var isLayingOut = false

    /// Same steps as ComposeView.step. Returns the frame's words, or nil when nothing changed.
    public func frame(nanos: Int64) -> [Int32]? {
        let t0 = CACurrentMediaTime(), bodies = Composer.recomposedBodies
        defer {
            if onFrame != nil {
                swiftTimes.append((nanos, FrameTimings(recomposeMs: recomposeMs, recomposedScopes: Composer.recomposedBodies &- bodies, layoutMs: layoutMs, recordMs: recordMs)))
                if swiftTimes.count > 32 { swiftTimes.removeFirst() }
            }
        }
        trace("compose:lazy:prefetch") { AndroidPrefetchScheduler.shared.doFrame(nanos) }
        frameMillis = Double(nanos) / 1e6
        ComposeView.framing = self
        inFrame = true
        defer {
            ComposeView.framing = nil
            inFrame = false
            if needsLayout || needsDraw && rootNode.isolationLayer != nil { requestFrame() }
        }
        MainActor.assumeIsolated { stepWheel() }
        if !manualFrames { sharing?.viewFrame(nanos) }       // nothing where the window's clock sends the frames
        trace("Recomposer:recompose") { recomposer.performRecompose(deferMovableContent: true) }
        focusOwner.invalidateNodes(); modifierLocalManager.triggerUpdates()
        // Movable content on its way is still in the composition: its nodes hear of nothing until it arrives or is gone.
        if !removedNodes.isEmpty, !recomposer.hasMovableContentInFlight { detachRemovedNodes() }
        let t1 = CACurrentMediaTime()
        trace("AndroidOwner:measureAndLayout") { runLayout() }
        updateOverlays(nanos)
        let t2 = CACurrentMediaTime()
        recomposeMs = (t1 - t0) * 1000; layoutMs = (t2 - t1) * 1000; recordMs = 0
        // With the window's clock, it asks for the next frame itself: one view's animation doesn't draw the others.
        if recomposer.frameClock.hasAwaiters || recomposer.hasPendingWork, sharing?.usesClock != true { requestFrame() }
        writer.changed.removeAll(keepingCapacity: true)
        let new = trace("AndroidOwner:draw") { record() }
        // -4: the high category, which also beats a rate that was asked for, as Compose's two votes do.
        let rate = LayoutNode.movedSinceFrame ? -4 : FrameRateVotes.vote(writer.changed) ?? .nan
        LayoutNode.movedSinceFrame = false
        if rate.bitPattern != frameRate.bitPattern { frameRate = rate; preferFrameRate(rate) }
        if !untold.isEmpty { defer { untold = [] }; recordMs = (CACurrentMediaTime() - t2) * 1000; return untold + (new ?? []) }
        guard let words = new else { return nil }
        recordMs = (CACurrentMediaTime() - t2) * 1000
        return words
    }
    /// The draw lambdas that are out of date run, and what they drew goes into words for Kotlin; nil when nothing changed.
    private func record() -> [Int32]? {
        let overlays = overlayNodes, windows = windowMotions.step(overlays, frameMillis)
        if windows.moving { needsDraw = true; requestFrame() }
        guard needsDraw, let root = rootNode.isolationLayer else { return nil }
        needsDraw = false
        let roots = [root] + overlays.compactMap(\.isolationLayer) + windows.leaving
        LayoutNode.showsBounds = showLayoutBounds
        writer.build(roots: roots, scale: scale)
        if roots.map(\.id) != sentRoots {
            sentRoots = roots.map(\.id)
            writer.out.append(Op.roots); writer.out.append(Int32(roots.count)); writer.out += sentRoots
        }
        writeWindows(overlays, leaving: windows.leaving)
        for (id, r) in viewRects where sentRects[id] != r {
            writer.out.append(Op.viewFrame); writer.out.append(id)
            for v in [r.minX, r.minY, r.width, r.height] { writer.out.append(Int32(bitPattern: Float((v * scale).rounded()).bitPattern)) }
        }
        sentRects = viewRects
        return writer.out
    }
    /// A dialog, sheet or menu is a window of its own on Android: the keyboard of a field behind it goes when it opens.
    private func hideKeyboardBehindWindow() {
        let front = overlayNodes.last { $0.overlay?.focusable == true }
        guard front !== frontWindow else { return }
        frontWindow = front
        if let front, focusOwner.focused?.owner?.isAttached(to: front) != true, focusOwner.focused != nil { ime(.hideKeyboard) }
    }
    public var rootLayerID: Int32 { rootNode.isolationLayer?.id ?? 0 }
    public var recordedLayers: Int { writer.recorded }
    public var changedProperties: Int { writer.propsWritten }
    #if os(Linux)
    /// For tests, see `FrameWriter.passedBy`. Only what is drawn: a view that waits to draw may hold anything.
    var layersPassedBy: [Int32] { writer.passedBy(([rootNode] + overlayNodes).compactMap(\.isolationLayer).filter { sentRoots.contains($0.id) }) }
    #endif

    // Touch. Compose's pointer input sees every finger; a drag past the slop scrolls.
    @WeakNode private var frontWindow: LayoutNode?
    /// The wheel's scroll that is under way (MouseWheelScrollingLogic.swift).
    var wheel: DesktopWheelScroll?
    /// The same on a `scrollable2D` (Scrollable2D.swift).
    var wheel2D: DesktopWheelScroll2D?
    private(set) var frameMillis = 0.0
    private var down = CGPoint.zero, last = CGPoint.zero, chain: ScrollChain?
    private var vertical = true
    private let velocity = VelocityTracker()
    private var trackedAt: Int64 = 0
    private func track(_ p: CGPoint, _ t: Int64, first: Bool = false) {
        if first { velocity.resetTracking() }
        velocity.addPosition(timeMillis: Double(t), position: p); trackedAt = t
    }
    /// The topmost dialog, unless a popup above it has the point: that one is a window in front.
    private func dialog(under p: CGPoint) -> LayoutNode? {
        for o in overlayNodes.reversed() {
            if case .dialog? = o.overlay?.kind { return o }
            if o.frame.contains(p), o.overlay?.touches?.contains(p) != false { return nil }
        }
        return nil
    }
    /// The finger that scrolls, and whether this touch only closed a popup.
    private var dragging: Int64?, swallowed = false, dialogTouches = DialogTouches()
    /// A mouse's buttons (PointerButtons) and the meta keys at the last touch event.
    public var mouseButtons = 0
    public var touchMeta: Int32 = 0 { didSet { PointerKeyboardModifiers.hold(PointerKeyboardModifiers(packedValue: Int(touchMeta))) } }
    public var handwritingSlopPx: CGFloat = 0
    var handwritingSlop: CGFloat { handwritingSlopPx / scale }
#if os(Android)
    /// Carries the wheel's scroll on by a frame.
    @MainActor func stepWheel() {
        if let w = wheel2D { if !w.step(frameMillis) { wheel2D = nil }; requestFrame() }
        guard let w = wheel else { return }
        if !w.step(frameMillis) { wheel = nil }
        requestFrame()
    }
    @MainActor func stopWheel() { wheel?.stop(); wheel = nil; wheel2D?.stop(); wheel2D = nil }
#endif
    func front(_ p: CGPoint) -> LayoutNode { overlayNodes.last { $0.frame.contains(p) } ?? rootNode }
    /// 0 the wheel: handlers first, then what scrolls under the pointer. 1 hovering, 2 gone.
    @MainActor public func mouse(_ kind: Int32, xPx: Float, yPx: Float, h: Float, v: Float, hf: Float, vf: Float) -> Bool {
        let p = CGPoint(x: CGFloat(xPx) / scale, y: CGFloat(yPx) / scale), now = Int64(CACurrentMediaTime() * 1000)
        defer { requestFrame() }
        // A crown or knob: `xPx` is the device's number, `v` how far it turned.
        if kind == 3 {
            return focusOwner.dispatchRotary(RotaryScrollEvent(verticalScrollPixels: -v * vf, horizontalScrollPixels: -v * hf, uptimeMillis: now, inputDeviceId: Int(xPx)))
        }
        // A hover carries the tool (MotionEvent.TOOL_TYPE_*) where a wheel has its turn, and where `v` is over 0 the id its
        // pointer also presses with, plus one.
        if kind != 0 { pointerDispatcher.hover(at: kind == 1 ? p : nil, uptime: now, type: h == 2 ? .stylus : h == 4 ? .eraser : .mouse, id: v > 0 ? Int(v) - 1 : -1); return true }
        // MotionEventAdapter's scrollDelta: notches, down is positive.
        let takenOver = wheel.map { NonTouchScrollingLogic.takesOver($0.chain, at: p, on: front(p)) } ?? false
        DesktopWheelScroll2D.heard = nil
        if pointerDispatcher.scroll(at: p, delta: CGPoint(x: CGFloat(h), y: CGFloat(-v)), uptime: now, consumed: takenOver), !takenOver { return true }
        let delta = CGPoint(x: CGFloat(h * hf) / scale, y: CGFloat(-v * vf) / scale)
        if !takenOver, let heard = DesktopWheelScroll2D.heard?.logic, DesktopWheelScroll2D.takes(heard, delta, at: p, on: front(p)) {
            if wheel2D?.logic !== heard { stopWheel(); wheel2D = DesktopWheelScroll2D(heard) }
            wheel2D?.add(delta, precise: h != h.rounded() || v != v.rounded(), now: CACurrentMediaTime() * 1000)
            return true
        }
        let vertical = takenOver ? wheel!.vertical : abs(delta.y) >= abs(delta.x)
        let d = NonTouchScrollingLogic.component(delta, vertical: vertical)
        guard d != 0 else { return takenOver }
        // Parts of a notch come from a touchpad or a free wheel: straight there.
        let notches = vertical ? v : h, precise = notches != notches.rounded(), at = CACurrentMediaTime() * 1000
        if takenOver { wheel!.add(d, precise: precise, now: at); return true }
        guard let c = NonTouchScrollingLogic.chain(at: p, on: front(p), vertical: vertical, delta: d, clock: recomposer.frameClock) else { return false }
        stopWheel()
        wheel = DesktopWheelScroll(c, vertical: vertical)
        wheel?.add(d, precise: precise, now: at)
        return true
    }
    @MainActor public func pointerIconCode(xPx: Float, yPx: Float, stylus: Bool = false) -> Int32 {
        let p = CGPoint(x: CGFloat(xPx) / scale, y: CGFloat(yPx) / scale)
        switch stylus ? front(p).stylusHoverIcon(at: p) : front(p).pointerIcon(at: p)?.0 { case .text?: return 1; case .hand?: return 2; case .crosshair?: return 3; case .type(let t)?: return Int32(t); default: return 0 }
    }
    /// The two finger swipe that is scrolling (TrackpadScrollingLogic.swift).
    private let trackpadScroll = TrackpadScrollingLogic()
    /// MotionEventAdapter's Pan and Scale events; what no handler takes scrolls (TrackpadScrollingLogic). Pixels.
    @MainActor public func trackpad(_ phase: Int32, xPx: Float, yPx: Float, panX: Float, panY: Float, scale factor: Float, uptimeMs: Int64) -> Bool {
        let types: [PointerEventType] = [.panStart, .panMove, .panEnd, .scaleStart, .scaleChange, .scaleEnd]
        guard types.indices.contains(Int(phase)) else { return false }
        let type = types[Int(phase)], p = CGPoint(x: CGFloat(xPx) / scale, y: CGFloat(yPx) / scale)
        let pan = CGPoint(x: CGFloat(panX) / scale, y: CGFloat(panY) / scale)
        defer { requestFrame() }
        if type == .panStart { trackpadScroll.onScrollStopped(fling: false); stopWheel() }
        let action = type == .panStart || type == .scaleStart ? PlatformTouchEvent.ACTION_DOWN
            : type == .panEnd || type == .scaleEnd ? PlatformTouchEvent.ACTION_UP : PlatformTouchEvent.ACTION_MOVE
        let isPan = type == .panStart || type == .panMove || type == .panEnd
        // While it scrolls, what is under the pointer finds its pans consumed.
        let takenOver = isPan && trackpadScroll.takesOver(at: p, on: front(p))
        let used = pointerDispatcher.trackpad(type, at: p, pan: pan, scale: CGFloat(factor), uptime: uptimeMs,
                                              platform: .mouse(action, at: p, uptime: uptimeMs), consumed: takenOver)
        guard isPan else { return used }
        var scrolled = false
        if !used || takenOver { scrolled = trackpadScroll.onScrollingEvent(pan, at: p, on: front(p), uptime: uptimeMs, clock: recomposer.frameClock) }
        if type == .panEnd { trackpadScroll.onScrollStopped(fling: true) }
        return used || scrolled
    }
    private var indirectPointers = IndirectPointerConverter()
    /// A touch pad that isn't the screen (AndroidComposeView.handleIndirectPointerEvent). True if something took it.
    public func indirect(_ action: Int32, changed: Int, _ fingers: [(id: Int, position: CGPoint, pressure: CGFloat)], uptimeMs: Int64, axis: Int32,
                         history: [(uptime: Int64, positions: [CGPoint])] = []) -> Bool {
        defer { requestFrame() }
        guard let e = indirectPointers.convert(Int(action), changed: changed, fingers: fingers, uptime: uptimeMs,
                                               axis: axis == 1 ? .x : axis == 2 ? .y : .none, history: history) else {
            focusOwner.dispatchIndirectPointerCancel()
            return true
        }
        return focusOwner.dispatchIndirectPointerEvent(e)
    }
    /// A swipe on such a pad that nothing took goes on to the next or the last element.
    public func moveFocus(forward: Bool) { focusOwner.moveFocus(forward ? .next : .previous); requestFrame() }
    /// Something here moves with the finger: a scrolling Android view around this one must leave it alone (AndroidComposeView.dispatchTouchEvent).
    private(set) var keepsTouches = false
    /// The finger came down on something that listens: else the gesture is for whatever is behind the ComposeView.
    private(set) var takesTouches = false
    private var downTime: Int64 = 0
    /// Whether anything at `p` takes pointer input: a modifier, a scroll container, or a window over the content.
    private func listens(at p: CGPoint) -> Bool {
        if overlayNodes.contains(where: { $0.overlay?.kind != nil && $0.frame.contains(p) && $0.overlay?.touches?.contains(p) != false }) { return true }
        if !pointerDispatcher.targets(at: p, finger: true).isEmpty { return true }
        let hit = front(p).scrollHit(at: p)
        return hit.vertical != nil || hit.horizontal != nil
    }
    /// Android's MotionEvent in numbers.
    private func platformEvent(_ action: AndroidTouch, changed: Int64, _ fingers: [AndroidFinger], uptimeMs: Int64) -> PlatformTouchEvent {
        typealias E = PlatformTouchEvent
        let several = fingers.count > 1, index = fingers.firstIndex { $0.id == changed } ?? 0
        let masked: Int = switch action {
        case .down: several ? E.ACTION_POINTER_DOWN : E.ACTION_DOWN
        case .up: several ? E.ACTION_POINTER_UP : E.ACTION_UP
        case .move: E.ACTION_MOVE
        case .cancel: E.ACTION_CANCEL
        }
        return E(actionMasked: masked, actionIndex: action == .down || action == .up ? index : 0, pointers: fingers.map {
            .init(id: Int($0.pointerId ?? Int32(truncatingIfNeeded: $0.id)), x: CGFloat($0.x), y: CGFloat($0.y), pressure: CGFloat($0.pressure),
                  toolType: $0.type == .touch ? E.TOOL_TYPE_FINGER : $0.type == .stylus ? E.TOOL_TYPE_STYLUS : $0.type == .mouse ? E.TOOL_TYPE_MOUSE : $0.type == .eraser ? E.TOOL_TYPE_ERASER : E.TOOL_TYPE_UNKNOWN)
        }, eventTime: uptimeMs, downTime: downTime, metaState: Int(touchMeta), buttonState: mouseButtons)
    }
    /// Whether pressing outside the focused element takes its focus away.
    public var autoClearFocusBehavior = AutoClearFocusBehavior.Default
    private func clearFocusOutside(_ p: CGPoint) {
        guard autoClearFocusBehavior == .CursorBased, let n = focusOwner.focused, n.isAttached, !n.requireLayoutCoordinates().boundsInRoot.contains(p) else { return }
        focusOwner.clearFocus(force: false)
    }
    /// One of Android's touch events with all its fingers. `changed` went down or up in it.
    @MainActor public func touch(_ action: AndroidTouch, changed: Int64, _ fingers: [AndroidFinger], uptimeMs: Int64) {
        func at(_ f: AndroidFinger) -> CGPoint { CGPoint(x: CGFloat(f.x) / scale, y: CGFloat(f.y) / scale) }
        func before(_ f: AndroidFinger) -> [HistoricalChange] {
            f.history.map { HistoricalChange(uptimeMillis: $0.time, position: CGPoint(x: CGFloat($0.x) / scale, y: CGFloat($0.y) / scale)) }
        }
        func send() {
            pointerDispatcher.process(fingers.map {
                let up = action == .up && $0.id == changed
                return .init(id: PointerId(value: Int($0.id)), position: at($0), pressed: !up, pressure: up ? 0 : CGFloat($0.pressure), type: $0.type, altitude: nil, azimuth: nil,
                             historical: before($0))
            }, uptime: uptimeMs, platform: platformEvent(action, changed: changed, fingers, uptimeMs: uptimeMs), buttons: PointerButtons(packedValue: mouseButtons))
        }
        defer { if action == .down, let f = fingers.first(where: { $0.id == changed }), f.type == .mouse { clearFocusOutside(at(f)) } }
        let first = action == .down && fingers.count == 1, end = action == .cancel || action == .up && fingers.count == 1
        keepsTouches = false
        pointerDispatcher.anyMovementConsumed = false
        if first { downTime = uptimeMs; swallowed = popupsTouched(outside: at(fingers[0])); takesTouches = swallowed || listens(at: at(fingers[0])) }
        // Whatever the scrolling here or a handler's consumption moved: a parent view must not take the gesture any more.
        defer { keepsTouches = action == .move && chain != nil || pointerDispatcher.anyMovementConsumed }
        if swallowed { if end { swallowed = false }; return }
        if let f = fingers.first { dialogTouches.touch(action, at(f), last: fingers.count == 1, dialog: dialog(under: at(f))); requestFrame() }
        if action == .cancel { chain?.release(velocity: 0); chain = nil; dragging = nil; pointerDispatcher.cancelAll(); return }
        if first {
            stopWheel()
            chain = nil; dragging = changed; down = at(fingers[0]); last = down; track(down, uptimeMs, first: true)
            // A list that still moves stops under the finger and is dragged from there (startDragImmediately).
            let root = overlayNodes.last { $0.frame.contains(down) } ?? rootNode
            // A mouse drag selects; it doesn't scroll (Scrollable's canDrag).
            let hit = fingers[0].type == .mouse ? ScrollHit() : root.scrollHit(at: down)
            for v in [true, false] where chain == nil && fingers[0].type != .mouse {
                if let held = ScrollChain.hold(LayoutNode.scrollChain(from: hit[v], vertical: v), clock: recomposer.frameClock) {
                    chain = held; vertical = v
                    pointerDispatcher.takeDrag(by: LayoutNode.owner(of: held.target, from: hit[v]?.owner, vertical: v), pointer: PointerId(value: Int(changed)), caught: true)
                }
            }
        }
        guard let f = fingers.first(where: { $0.id == dragging }) else { send(); return }
        let p = at(f)
        ScrollChain.pointer = p
        if action == .move {
            for h in before(f) { track(h.position, h.uptimeMillis) }
            track(p, uptimeMs)
        }
        if action == .up, changed == f.id {
            if let next = fingers.first(where: { $0.id != changed }) {      // another finger carries on from here
                send()
                dragging = next.id; last = at(next); track(last, uptimeMs, first: true)
                if let chain {
                    let root = overlayNodes.last { $0.frame.contains(down) } ?? rootNode
                    pointerDispatcher.takeDrag(by: root.owningNode(of: chain.target, at: down, vertical: vertical), pointer: PointerId(value: Int(next.id)))
                } else { down = last }
                return
            }
            send()
            if let c = chain {
                // A finger that rested before it was lifted doesn't fling (VelocityTracker's AssumePointerMoveStoppedMilliseconds).
                let top = platformState.untrackedValue.viewConfiguration.maximumFlingVelocity
                let v = uptimeMs - trackedAt > 40 ? Velocity(0, 0) : velocity.calculateVelocity(maximumVelocity: Velocity(top, top))
                c.release(velocity: vertical ? -v.y : -v.x)
            }
            chain = nil; dragging = nil
            return
        }
        if let chain { send(); if action == .move { chain.dispatchDrag(vertical ? last.y - p.y : last.x - p.x) } }
        else {
            // A native view sees the drag first, as in Compose's initial pass. If it wants to keep it, nothing here scrolls;
            // if a container then takes it, the view gets a cancel and the handlers the consumed changes.
            var sent = false
            if action == .move, let v = PointerInteropFilterNode.active {
                send(); sent = true
                if v.disallowIntercept { last = p; return }
            }
            let d = CGPoint(x: p.x - down.x, y: p.y - down.y), slop = platformState.untrackedValue.viewConfiguration.touchSlop + (sent ? 1 / scale : 0)      // Android's views count whole pixels, and more than the slop
            // Once something under the finger takes the drag, it keeps it to the end, whichever way the finger goes.
            // So does a field that a finger selects in since a long press: it hasn't consumed anything yet when the first move is a long one.
            if action == .move, f.type != .mouse, selecting == nil, sent || !pointerDispatcher.consumedMovement {
                let root = overlayNodes.last { $0.frame.contains(down) } ?? rootNode
                var under: ScrollHit?
                // Each direction counts its own way against the slop, as in Draggable: a slanted drag scrolls a list too.
                for v in abs(d.y) >= abs(d.x) ? [true, false] : [false, true] where abs(v ? d.y : d.x) >= slop {
                    // A `draggable` leaves a drag steeper than 30 degrees to a vertical scroller there (as its slop detector does).
                    if !v, abs(d.y) > abs(d.x) * steepTangent, fingers.count == 1, pointerDispatcher.gestureClaims(at: down).contains(.connection),
                       root.scrollHit(at: down).vertical != nil { continue }
                    if pointerDispatcher.claimsPan(at: down, translation: d, horizontal: !v, touches: fingers.count, root: root) { break }
                    let hit = under ?? root.scrollHit(at: down)
                    under = hit
                    guard let c = ScrollChain(entries: LayoutNode.scrollChain(from: hit[v], vertical: v), vertical: v, clock: recomposer.frameClock) else { continue }
                    // The handlers hear of it as of any move, consumed; an Android view inside a filter is cancelled.
                    pointerDispatcher.takeDrag(by: LayoutNode.owner(of: c.target, from: hit[v]?.owner, vertical: v), pointer: PointerId(value: Int(f.id)))
                    PointerInteropFilterNode.active?.taken()
                    if !sent { send(); sent = true }
                    c.begin(); chain = c; vertical = v
                    let over = v ? -d.y : -d.x           // what went past the slop scrolls right away
                    c.dispatchDrag(over - (over < 0 ? -slop : slop))
                    break
                }
            }
            if chain == nil, !sent { send() }
        }
        last = p
    }
}

// MARK: Test frames (ui-test)

extension ComposeView {
    /// One frame at virtual time `nanos`: frame clock (unless `sendClock` is false), recompose, layout and draw, as a frame of
    /// Compose's test does. The words for Kotlin wait in `untold`.
    func runTestFrame(nanos: Int64, sendClock: Bool = true, resume: () -> Void = {}) {
        ComposeView.select(number) {
            frameMillis = Double(nanos) / 1e6
            ComposeView.framing = self
            defer { ComposeView.framing = nil }
            if sendClock {
                AndroidPrefetchScheduler.shared.doFrame(nanos)
                MainActor.assumeIsolated { stepWheel() }
                recomposer.frameClock.sendFrame(nanos)
                resume()
            }
            recomposer.performRecompose(deferMovableContent: true)
            focusOwner.invalidateNodes(); modifierLocalManager.triggerUpdates()
            if !removedNodes.isEmpty, !recomposer.hasMovableContentInFlight { detachRemovedNodes() }
            runLayout()
            // A view that no activity shows has no one to tell (headlessHost's numbers are below 0).
            if let words = record(), number > 0 { untold += words }
        }
    }
    var testHasFrameAwaiters: Bool { recomposer.frameClock.hasAwaiters }
    var testHasPendingWork: Bool { recomposer.hasPendingWork || needsLayout || positionWatch.changed || modifierLocalManager.isPending || focusOwner.isInvalidationScheduled }
    var testNeedsDraw: Bool { needsDraw }
    var isShownForTest: Bool { ComposeView.all[number] === self }
}
#endif
