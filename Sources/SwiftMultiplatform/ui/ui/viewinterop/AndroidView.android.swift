/*
 * Copyright 2020 The Android Open Source Project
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

// Modified for SwiftMultiplatform: the composable, and the LayoutNode half of AndroidViewHolder: measuring, touch, nested scrolling and
// saved state. A view is a JavaObject. The view half is in AndroidViewHolder.android.kt.
#if os(Android)
import Android
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Composes an Android view obtained from `factory`. The `factory` block will be called exactly once to obtain the view being
/// composed, and it is also guaranteed to be invoked on the UI thread. The `update` block runs after it, and again whenever
/// state it reads changes. `context` is `LocalContext`, the context of the view the content is in.
///
/// The view is drawn at its place among the Compose content: that can lie over it, and clips, corners, transparency and
/// rotation apply to it. A SurfaceView (video, camera, maps) is a window behind the app that shows through a hole; it can be
/// clipped to rectangles, but not faded or turned.
///
/// With `onReset`, a view that leaves with its row of a lazy list or its page of a pager, or whose `ReusableContent` changes its
/// key, is kept for the next one from the same place in the code; anywhere else it is released, as Compose does. `onReset` has to put it back to how `factory` made it. `onRelease` runs when it isn't needed any more.
public func AndroidView(factory: @escaping (_ context: JavaObject) -> JavaObject, modifier: Modifier = .empty,
                        onReset: ((JavaObject) -> Void)? = nil, onRelease: @escaping (JavaObject) -> Void = { _ in },
                        update: @escaping (JavaObject) -> Void = { _ in },
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameFunction(factory), modifier, SameFunction(onReset), SameFunction(onRelease), SameFunction(update)]) {
        guard let c = Composer.current else { return }
        let site = siteKey(file, line, column), context = LocalContext.current, registry = LocalSaveableStateRegistry.current
        let saveKey = c.currentCompositeKeyHash &* 31 &+ site &+ 2
        let direction = LocalLayoutDirection.current, lifecycle = LocalLifecycle.current, pinnable = LocalPinnableContainer.current
        let savedStateOwner = LocalSavedStateRegistryOwner.current
        // For a ComposeView inside the view: it composes with what is provided here (the parent composition of WindowRecomposer).
        let locals = c.localsUnchanged ? nil : currentCompositionLocalContext
        // ReusableContent with a new key, or a reused row: a view from before may be handed on.
        let reusing = c.reusing && onReset != nil
        let owner = reuseOwner(pinnable).map { ObjectIdentifier($0) }
        let holder = c.rememberImpl(site &+ 1, keys: []) {
            ViewFactoryHolder(KeptKey(site: site, owner: owner), saveKey, registry, factory, context, reusing: reusing, lifecycle: lifecycle, savedStateOwner: savedStateOwner, locals: currentCompositionLocalContext)
        }
        // The view finds the lifecycle of this place in the content, a navigation entry's for example (setViewTreeLifecycleOwner).
        DisposableEffect(holder.id, ObjectIdentifier(lifecycle)) {
            var token: LifecycleObservation?
            if lifecycle !== ComposeView.current?.lifecycle {
                let id = holder.id
                token = lifecycle.addObserver { _ in
                    _ = JavaObject.call("dev.swiftmultiplatform.Bridge", "viewLifecycle", .int(id), .int(Int32(lifecycle.currentStateUntracked.rawValue)))
                }
            }
            return { token?.cancel() }
        }
        SideEffect {
            holder.onReset = onReset; holder.onRelease = onRelease
            // Only lazy layouts reuse (they are what gives a PinnableContainer).
            holder.reusable = pinnable != nil
            holder.setLayoutDirection(direction)
            holder.update = update
            if let locals { holder.locals.value = locals }
        }
        Box(modifier.then(InteropGroupElement(id: holder.id)).focusTarget().then(InteropFocusElement(holder: holder, pinnable: pinnable)).nestedScroll(NoOpScrollConnection.shared, dispatcher: holder.dispatcher)
            .then(AndroidViewElement(id: holder.id, holder: holder)).then(AndroidViewLayoutElement(id: holder.id))
            .drawBehind(file: file, line: line, column: column &+ 3) { s in s.recorder.addNativeView(holder.id, CGRect(origin: s.origin, size: s.size)) }
            .onGloballyPositioned(file: file, line: line, column: column &+ 4) { c in holder.node?.place(c.layoutRect) }, file: file, line: line, column: column)
    }
}

/// A native view that Kotlin registered with `ComposeView.host(id, view)`, at this place in the content.
public func AndroidView(id: Int32, modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [id, modifier]) {
        Box(modifier
            .then(AndroidViewElement(id: id, holder: nil))
            .drawBehind { s in s.recorder.addNativeView(id, CGRect(origin: s.origin, size: s.size)) }
            .onGloballyPositioned { c in ComposeView.current?.viewRects[id] = c.layoutRect }, file: file, line: line, column: column)
    }
}

/// No-op Connection required by nested scroll modifier.
private final class NoOpScrollConnection: NestedScrollConnection { nonisolated(unsafe) static let shared = NoOpScrollConnection() }

struct KeptKey: Hashable { let site: Int; let owner: ObjectIdentifier? }

final class ViewFactoryHolder: RememberObserver {
    /// By `id`, for the calls that come from the views.
    nonisolated(unsafe) static var all: [Int32: Weak<ViewFactoryHolder>] = [:]
    /// Views with an `onReset` that wait for the next use, by their place in the code and the lazy layout that reuses them.
    nonisolated(unsafe) private static var kept: [KeptKey: [(view: JavaObject, release: (JavaObject) -> Void)]] = [:]
    private static let mostKept = 7
    nonisolated(unsafe) private static var last: Int32 = 1_000_000      // below are the ids that Kotlin gives

    let id: Int32, dispatcher = NestedScrollDispatcher()
    /// Made with the holder; while content is reused, once the holders before it have handed theirs back.
    private(set) var view: JavaObject!
    private var make: (() -> Void)?
    /// How many holders wait for a view from content that is being reused.
    nonisolated(unsafe) private static var awaited: [KeptKey: Int] = [:]
    private let key: KeptKey, saveKey: Int, registry: SaveableStateRegistry?
    private var saving: UUID?, direction: LayoutDirection?, gone = false
    var reusable = false
    var onReset: ((JavaObject) -> Void)?, onRelease: (JavaObject) -> Void = { _ in }
    var update: (JavaObject) -> Void = { _ in } { didSet { runUpdate() } }
    weak var node: AndroidViewNode?
    weak var focusNode: InteropFocusNode?
    let locals: MutableState<CompositionLocalContext>

    init(_ key: KeptKey, _ saveKey: Int, _ registry: SaveableStateRegistry?, _ factory: @escaping (JavaObject) -> JavaObject, _ context: JavaObject,
         reusing: Bool = false, lifecycle: Lifecycle? = nil, savedStateOwner: JavaObject? = nil,
         locals: CompositionLocalContext) {
        self.locals = mutableStateOf(locals)
        ViewFactoryHolder.last += 1
        id = ViewFactoryHolder.last
        self.key = key; self.saveKey = saveKey; self.registry = registry
        ViewFactoryHolder.all[id] = Weak(self)
        let make = { [unowned self] in
            // Not observed: Compose runs `factory` when the node is made, so state read there recomposes nothing.
            view = ViewFactoryHolder.kept[key]?.popLast()?.view ?? Snapshot.withoutReadObservation { factory(context) }
            if let s = registry?.consumeRestored(saveKey) as? String { AndroidViews.restore(view, s) }
            // What the view finds on its way into the window: the owners of this place in the content.
            let host = ComposeView.current
            if let lifecycle, lifecycle !== host?.lifecycle { JavaObject.call("dev.swiftmultiplatform.Bridge", "nextViewLifecycle", .int(Int32(lifecycle.currentStateUntracked.rawValue))) }
            if let savedStateOwner, savedStateOwner !== host?.javaSavedStateOwner { JavaObject.call("dev.swiftmultiplatform.Bridge", "nextViewSavedStateOwner", .object(savedStateOwner)) }
            AndroidViews.add(id, view)
            saving = registry?.register(saveKey) { [weak self] in self.flatMap { AndroidViews.save($0.id) } ?? "" }
        }
        if reusing {
            ViewFactoryHolder.awaited[key, default: 0] += 1
            self.make = make
        } else { make() }
    }
    /// `update` runs again when state it read changes, also when nothing recomposes.
    private func runUpdate() {
        guard !gone, view != nil else { return }
        ModifierNodeObserver.shared.observer.observeReads(self, onValueChangedForScope: { $0.runUpdate() }) { update(view) }
    }
    func setLayoutDirection(_ d: LayoutDirection) {
        guard d != direction, view != nil else { return }
        direction = d
        view.call("setLayoutDirection", .int(d == .rtl ? 1 : 0))
    }
    func onRemembered() {
        guard let make else { return }
        self.make = nil
        // Everything that leaves in this pass has been forgotten by now.
        ViewFactoryHolder.awaited[key] = nil
        make()
    }
    func onForgotten() {
        guard !gone else { return }
        gone = true
        let waiting = ViewFactoryHolder.awaited[key] ?? 0
        ModifierNodeObserver.shared.observer.clear(self)
        if let saving { registry?.unregister(saveKey, saving) }
        ViewFactoryHolder.all[id] = nil
        // Never made: abandoned before it was remembered.
        if view == nil { ViewFactoryHolder.awaited[key] = waiting > 1 ? waiting - 1 : nil; return }
        ComposeView.current?.forgetView(id)
        AndroidViews.remove(id)
        let handedOn = waiting > 0
        if handedOn { ViewFactoryHolder.awaited[key] = waiting > 1 ? waiting - 1 : nil }
        if handedOn || reusable && ViewFactoryHolder.kept[key, default: []].count < ViewFactoryHolder.mostKept, let onReset {
            onReset(view)
            ViewFactoryHolder.kept[key, default: []].append((view, onRelease))
        } else { onRelease(view) }
    }
    func onAbandoned() { onForgotten() }
    /// The lazy layout left: nothing of its is used again.
    static func releaseKept(of owner: ObjectIdentifier) {
        for key in Array(kept.keys) where key.owner == owner { kept.removeValue(forKey: key)?.forEach { $0.release($0.view) } }
    }
    /// The content ends: nothing is used again, and the views belong to an activity that goes.
    static func releaseKept() {
        let k = kept; kept = [:]
        for v in k.values.joined() { v.release(v.view) }
    }
}

/// Compose's FocusGroupPropertiesNode: entering the group around the view focuses the view, leaving takes its focus away.
struct InteropGroupElement: ModifierNodeElement {
    let id: Int32
    func create() -> InteropGroupNode { InteropGroupNode(id) }
    func update(_ node: InteropGroupNode) { node.id = id }
}
final class InteropGroupNode: ModifierNode, FocusPropertiesModifierNode {
    var id: Int32
    /// The view is being asked for the focus: what it answers with needs nothing more.
    var entering = false
    init(_ id: Int32) { self.id = id }
    func applyFocusProperties(_ properties: FocusProperties) {
        properties.canFocus = false
        properties.onEnter = { [unowned self] scope in
            let direction = FocusOwner.androidDirection(scope.requestedFocusDirection)
            // What had the focus, seen from the view, in pixels: the view picks what is nearest to it.
            var from: [JavaValue] = [.int(0), .int(0), .int(0), .int(0)], known = false
            if let focused = focusOwner?.getFocusRect(), let view = ComposeView.current?.viewRects[id] {
                let s = PixelGrid.scale
                from = [focused.minX - view.minX, focused.minY - view.minY, focused.maxX - view.minX, focused.maxY - view.minY].map { .int(Int32(($0 * s).rounded())) }
                known = true
            }
            entering = true
            if JavaObject.call("dev.swiftmultiplatform.Bridge", "viewRequestFocus", .int(id), .int(direction), .bool(known), from[0], from[1], from[2], from[3]).bool != true { scope.cancelFocusChange() }
            entering = false
        }
        properties.onExit = { [unowned self] _ in _ = JavaObject.call("dev.swiftmultiplatform.Bridge", "viewClearFocus", .int(id)) }
    }
    /// The wrapper's target: the first one after this modifier.
    var target: FocusTargetNode? {
        let nodes = owner?.allModifierNodes ?? []
        guard let i = nodes.firstIndex(where: { $0 === self }) else { return nil }
        return nodes[(i + 1)...].lazy.compactMap { $0 as? FocusTargetNode }.first
    }
}

/// Compose's FocusTargetInteropNode and FocusTargetPropertiesNode: the target that stands for the view, and pins its row.
struct InteropFocusElement: ModifierNodeElement {
    let holder: ViewFactoryHolder
    let pinnable: PinnableContainer?
    static func == (a: Self, b: Self) -> Bool { a.holder === b.holder && a.pinnable === b.pinnable }
    func hash(into h: inout Hasher) { h.combine(holder.id) }
    func create() -> InteropFocusNode { let n = InteropFocusNode(); update(n); return n }
    func update(_ node: InteropFocusNode) { node.holder = holder; holder.focusNode = node; node.pinnable = pinnable }
}
final class InteropFocusNode: FocusTargetNode {
    weak var holder: ViewFactoryHolder?
    var pinnable: PinnableContainer? {
        didSet { if pinned != nil, pinnable !== oldValue { pinned?.release(); pinned = pinnable?.pin() } }
    }
    private var pinned: PinnedHandle?
    override init() {
        super.init()
        onFocusChange = { [unowned self] was, now in
            guard isAttached, was.isFocused != now.isFocused else { return }
            if now.isFocused { pinned = pinnable?.pin() } else { pinned?.release(); pinned = nil }
        }
    }
    override var isReachable: Bool {
        guard let holder else { return false }
        return JavaObject.call("dev.swiftmultiplatform.Bridge", "viewHasFocusable", .int(holder.id)).bool == true
    }
    override func onDetach() { pinned?.release(); pinned = nil; super.onDetach() }
    /// onGlobalFocusChanged: the view, or something in it, took the focus or lost it.
    func viewFocusChanged(_ gained: Bool) {
        guard isAttached, let owner, let group = owner.allModifierNodes.compactMap({ $0 as? InteropGroupNode }).first,
              let wrapper = group.target else { return }
        if gained {
            if !group.entering, !wrapper.focusState.hasFocus { _ = wrapper.performRequestFocus() }
        } else if wrapper.focusState.isFocused {
            _ = focusOwner?.clearFocus(forced: false, refreshFocusEvents: true)
        }
    }
}

/// Says which native view stands at this place in the semantics tree, and gives it the touches.
struct AndroidViewElement: ModifierNodeElement {
    let id: Int32
    let holder: ViewFactoryHolder?
    static func == (a: Self, b: Self) -> Bool { a.id == b.id && a.holder === b.holder }
    func hash(into h: inout Hasher) { h.combine(id) }
    func create() -> AndroidViewNode { let n = AndroidViewNode(id); n.holder = holder; holder?.node = n; return n }
    func update(_ node: AndroidViewNode) {
        let new = node.id != id
        node.id = id; node.holder = holder; holder?.node = node; node.invalidateSemantics()
        // A lazy list used this node again for another view: it may be where the last one was, and then nothing moves.
        if new, let b = node.bounds { node.place(b) }
    }
}
final class AndroidViewNode: DelegatingNode, SemanticsModifierNode {
    var id: Int32
    weak var holder: ViewFactoryHolder?
    private(set) var touches: PointerInteropFilterNode!
    private(set) var bounds: CGRect?
    /// Tells Kotlin with the next frame.
    func place(_ b: CGRect) { bounds = b; ComposeView.current?.viewRects[id] = b }
    init(_ id: Int32) {
        self.id = id
        super.init()
        touches = delegate(PointerInteropFilterNode { [unowned self] e in AndroidViews.touch(self.id, e.actionMasked == PlatformTouchEvent.ACTION_CANCEL) })
    }
    var shouldMergeDescendantSemantics: Bool { true }      // as AndroidViewHolder: the view has its place in the reading order
    func applySemantics(_ receiver: SemanticsPropertyReceiver) {}
    /// The view asks to be seen, or a part of it: a cursor in a text field, for example.
    func bringIntoView(_ r: CGRect) {
        guard let owner else { return }
        let b = BringIntoViewRequesterNode(BringIntoViewRequester())
        b.owner = owner; b.around = self
        Task { @MainActor in await b.show(r) }
    }
}

/// AndroidViewHolder's MeasurePolicy: the view says how large it wants to be.
struct AndroidViewLayoutElement: ModifierNodeElement {
    let id: Int32
    func create() -> AndroidViewLayoutNode { AndroidViewLayoutNode(id) }
    func update(_ node: AndroidViewLayoutNode) { if node.id != id { node.id = id; node.invalidateMeasurement() } }
}
final class AndroidViewLayoutNode: ModifierNode, LayoutModifierNode {
    var id: Int32
    init(_ id: Int32) { self.id = id }
    private func size(_ c: Constraints) -> CGSize {
        func px(_ v: CGFloat) -> Int32 { v.isFinite ? Int32((v * PixelGrid.scale).rounded()) : .max }
        let (w, h) = AndroidViews.measure(id, px(c.minW), px(c.maxW), px(c.minH), px(c.maxH))
        return CGSize(width: CGFloat(w) / PixelGrid.scale, height: CGFloat(h) / PixelGrid.scale)
    }
    func measure(_ measurable: Measurable, _ constraints: Constraints) -> MeasureResult {
        let s = size(constraints), p = measurable.measure(.fixed(width: s.width, height: s.height))
        return layout(s.width, s.height) { _ in p.place(x: 0, y: 0) }
    }
    func minIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat { size(Constraints(maxH: height)).width }
    func maxIntrinsicWidth(_ m: Measurable, _ height: CGFloat) -> CGFloat { size(Constraints(maxH: height)).width }
    func minIntrinsicHeight(_ m: Measurable, _ width: CGFloat) -> CGFloat { size(Constraints(maxW: width)).height }
    func maxIntrinsicHeight(_ m: Measurable, _ width: CGFloat) -> CGFloat { size(Constraints(maxW: width)).height }
}

// The calls from the views.
extension ViewFactoryHolder {
    static func scroll(_ id: Int32, before: Bool, used: CGPoint, by d: CGPoint, touch: Bool) -> CGPoint {
        // Android's ScrollView asks before it knows that it is dragged. What a collapsing header took then would keep the drag
        // from ever starting, so the containers join in once the view has the gesture. (Compose has this only for androidx views.)
        // A fling's scrolling comes after the finger has left.
        guard let h = all[id]?.value, !touch || h.node?.touches.disallowIntercept == true else { return .zero }
        // Pixels, and the other way round, as Android counts: Compose counts where the finger goes.
        func out(_ p: CGPoint) -> CGPoint { CGPoint(x: -p.x / PixelGrid.scale, y: -p.y / PixelGrid.scale) }
        let source: NestedScrollSource = touch ? .userInput : .sideEffect
        let c = before ? h.dispatcher.dispatchPreScroll(out(d), source: source) : h.dispatcher.dispatchPostScroll(consumed: out(used), available: out(d), source: source)
        ComposeView.current?.requestFrame()
        return CGPoint(x: -c.x * PixelGrid.scale, y: -c.y * PixelGrid.scale)
    }
    static func fling(_ id: Int32, before: Bool, consumed: Bool, _ v: CGPoint) {
        guard let h = all[id]?.value else { return }
        let v = Velocity(-v.x / PixelGrid.scale, -v.y / PixelGrid.scale)
        h.dispatcher.coroutineScope.launch {
            if before { _ = await h.dispatcher.dispatchPreFling(v) }
            else { _ = await h.dispatcher.dispatchPostFling(consumed: consumed ? v : .Zero, available: consumed ? .Zero : v) }
        }
    }
}
#endif
