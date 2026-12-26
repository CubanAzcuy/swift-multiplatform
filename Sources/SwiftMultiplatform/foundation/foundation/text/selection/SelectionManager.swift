/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Handles, menu and magnifier are asked for every frame (overlays) instead of being composables and modifiers, so their positions come from the last layout. Escape and Ctrl+A are added. ProcessText beyond the floating toolbar's are left out.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The selection of one SelectionContainer.
public final class SelectionManager: SelectionStateHost {
    let selectionRegistrar: SelectionRegistrarImpl
    let selectionState = mutableStateOf(Selection?.none)
    var selection: Selection? {
        get { selectionState.untrackedValue }
        set {
            if selectionState.untrackedValue == newValue { return }
            selectionState.value = newValue
            keptState?.selection = newValue
            #if os(Android) || os(Linux)
            if newValue != nil { host?.textSelection = self }
            #endif
            updatePinnedSelectables()
            changed()
        }
    }
    /// The SelectionState of this container, which saves the selection.
    private weak var keptState: SelectionState?
    /// A restored selection whose texts have not all been placed yet.
    var restoring: Selection?
    func keep(in state: SelectionState) {
        if keptState === state { return }
        keptState = state
        if selection == nil { restoring = state.selection } else { state.selection = selection }
    }
    /// Gives each text its part of a restored selection, once both ends are there.
    func restoreSelection() {
        guard let s = restoring, let coordinates = containerLayoutCoordinates,
              selectionRegistrar.selectableMap[s.start.selectableId] != nil, selectionRegistrar.selectableMap[s.end.selectableId] != nil else { return }
        restoring = nil
        if selection != nil { return }
        let all = selectionRegistrar.sort(coordinates)
        let (first, last) = s.handlesCrossed ? (s.end, s.start) : (s.start, s.end)
        guard let from = all.firstIndex(where: { $0.selectableId == first.selectableId }),
              let to = all.firstIndex(where: { $0.selectableId == last.selectableId }), from <= to else { return }
        var sub: [Int64: Selection] = [:]
        for i in from...to {
            let id = all[i].selectableId, length = all[i].getText().length
            let low = i == from ? min(first.offset, length) : 0, high = i == to ? min(last.offset, length) : length
            let a = Selection.AnchorInfo(direction: first.direction, offset: s.handlesCrossed ? high : low, selectableId: id)
            let b = Selection.AnchorInfo(direction: last.direction, offset: s.handlesCrossed ? low : high, selectableId: id)
            sub[id] = Selection(start: a, end: b, handlesCrossed: s.handlesCrossed)
        }
        selectionRegistrar.subselections = sub
        selection = s
        requestFocus()      // handles and the toolbar show only with the focus
    }
    var isInTouchMode = true { didSet { if oldValue != isInTouchMode { changed() } } }
    var hasFocus = false { didSet { if oldValue != hasFocus { changed() } } }
    var showToolbar = false { didSet { changed() } }
    var hapticFeedBack: HapticFeedback?
    var clipboard: ClipboardManager?
    var handleColor: Int32 = 0
    #if canImport(UIKit)
    weak var view: UIView?
    var menu: SelectionMenu?
    let loupe = TextLoupe()
    /// A finger is down on a selection handle: it owns the touch, the container's long press stays out of it.
    var handleTouched = false
    /// Changes when a selected text moves, so that the highlight and the handles are drawn where it is now.
    let moved = mutableStateOf(0)
    #endif
    /// The app's own menu, where it provides one.
    let appMenu = ToolbarRequester()
    weak var host: ComposeView?
    let focusRequester = FocusRequester()
    let containerRef = SelectionNodeRef()
    var containerLayoutCoordinates: LayoutCoordinates? { containerRef.coordinates }
    var draggingHandle: TextHandleKind?
    var currentDragPosition: CGPoint?
    var previousSelectionLayout: SelectionLayout?
    private var isLongPressOrClickSelection = false
    private var pinned: [Int64: () -> Void] = [:]
    #if os(Android) || os(Linux)
    private var spring = SelectionMagnifierSpring()
    var magnifierWidth: CGFloat = 0
    private lazy var mouseSelectionObserver = DefaultMouseSelectionObserver(selectionRegistrar, nil) { [weak self] in self?.containerLayoutCoordinates }
    #endif
    private var escapeDown = false

    init(_ registrar: SelectionRegistrarImpl) {
        selectionRegistrar = registrar
        registrar.onPositionChangeCallback = { [weak self] id in
            if self?.restoring != nil { self?.restoreSelection() }
            if let self, self.selectionRegistrar.subselections[id] != nil {
                self.changed()
                #if canImport(UIKit)
                self.moved.value = self.moved.untrackedValue &+ 1
                #endif
            }
        }
        registrar.onSelectionUpdateStartCallback = { [weak self] isInTouchMode, layoutCoordinates, rawPosition, adjustment in
            guard let self else { return }
            let size = layoutCoordinates.size
            let position = CGPoint(x: min(max(rawPosition.x, 0), size.width), y: min(max(rawPosition.y, 0), size.height))
            guard let inContainer = self.convertToContainerCoordinates(layoutCoordinates, position) else { return }
            self.isInTouchMode = isInTouchMode
            self.startSelection(inContainer, isStartHandle: false, adjustment: adjustment)
            self.requestFocus()
            self.showToolbar = false
            self.isLongPressOrClickSelection = true
        }
        registrar.onSelectionUpdateSelectAll = { [weak self] isInTouchMode, id in
            guard let self, self.containerLayoutCoordinates != nil else { return }
            let (new, sub) = self.selectAllInSelectable(id, previousSelection: self.selection)
            if new != self.selection {
                self.selectionRegistrar.subselections = sub
                self.selection = new
            }
            self.isInTouchMode = isInTouchMode
            self.requestFocus()
            self.showToolbar = false
        }
        registrar.onSelectionUpdateCallback = { [weak self] isInTouchMode, layoutCoordinates, newPosition, previousPosition, isStartHandle, adjustment in
            guard let self, let new = self.convertToContainerCoordinates(layoutCoordinates, newPosition) else { return false }
            let previous = self.convertToContainerCoordinates(layoutCoordinates, previousPosition)
            self.isInTouchMode = isInTouchMode
            return self.updateSelection(new, previousHandlePosition: previous, isStartHandle: isStartHandle, adjustment: adjustment)
        }
        registrar.onSelectionUpdateEndCallback = { [weak self] in
            guard let self else { return }
            self.showToolbar = true
            self.draggingHandle = nil
            self.currentDragPosition = nil
            self.previousSelectionLayout = nil
            #if os(Android) || os(Linux)
            if self.isLongPressOrClickSelection && self.isNonEmptySelection() { self.suggestSelectionForLongPressOrDoubleClick() }
            #endif
            self.isLongPressOrClickSelection = false
        }
        registrar.onSelectableChangeCallback = { [weak self] id in
            self?.menuText = nil
            if let self, self.selectionRegistrar.subselections[id] != nil {
                self.onRelease()
                self.selection = nil
            }
        }
        registrar.afterSelectableUnsubscribe = { [weak self] id in
            guard let self else { return }
            self.menuText = nil
            if self.selectionRegistrar.subselections[id] != nil { self.changed() }
            self.pinned.removeValue(forKey: id)?()
        }
    }

    private func changed() {
        #if os(Android) || os(Linux)
        host?.requestFrame()
        #endif
    }
    func requestFocus() { MainActor.assumeIsolated { _ = focusRequester.requestFocus() } }

    /// Texts with something selected stay composed when they leave a lazy list.
    private func updatePinnedSelectables() {
        for (id, release) in pinned where selectionRegistrar.subselections[id] == nil { release(); pinned[id] = nil }
        for (id, sub) in selectionRegistrar.subselections where sub.start.offset != sub.end.offset && pinned[id] == nil {
            if let release = selectionRegistrar.selectableMap[id]?.pin() { pinned[id] = release }
        }
    }

    #if os(Android) || os(Linux)
    private func suggestSelectionForLongPressOrDoubleClick() {
        var last: (id: Int64, text: AnnotatedString, range: TextRange)?
        forEachSelectableWithSelection { id, text, range, isLast in if isLast { last = (id, text, range) }; return !isLast }
        guard let target = last, target.text.length > 0 else { return }
        host?.suggestSelection(target.text.text, target.range) { [weak self] new in
            guard let self, new != target.range, self.selectionRegistrar.subselections[target.id]?.toTextRange() == target.range,
                  let selectable = self.selectionRegistrar.selectableMap[target.id], selectable.getText() == target.text,
                  let l = selectable.textLayoutResult() else { return }
            let selection = Selection(start: .init(direction: l.getTextDirectionForOffset(new.start), offset: new.start, selectableId: target.id),
                                      end: .init(direction: l.getTextDirectionForOffset(new.end), offset: new.end, selectableId: target.id))
            self.selectionRegistrar.subselections = [target.id: selection]
            self.selection = selection
            self.previousSelectionLayout = nil
        }
    }

    #endif

    func getAnchorSelectable(_ anchor: Selection.AnchorInfo) -> Selectable? { selectionRegistrar.selectableMap[anchor.selectableId] }

    func selectables() -> [Selectable] { containerLayoutCoordinates.map { selectionRegistrar.sort($0) } ?? [] }

    private func selectAllInSelectable(_ id: Int64, previousSelection: Selection?) -> (Selection?, [Int64: Selection]) {
        var sub: [Int64: Selection] = [:]
        let new = selectables().reduce(Selection?.none) { merged, selectable in
            let selection = selectable.selectableId == id ? selectable.getSelectAllSelection() : nil
            if let selection { sub[selectable.selectableId] = selection }
            return merged?.merge(selection) ?? selection
        }
        if isInTouchMode && new != previousSelection { hapticFeedBack?.performHapticFeedback(.textHandleMove) }
        return (new, sub)
    }

    #if os(Android) || os(Linux)
    /// The items of the menu that a right click opens.
    func contextMenuBuilder(_ state: ContextMenuState) -> (ContextMenuScope) -> Void {
        contextMenuRows(state) { [unowned self] in
            containerLayoutCoordinates?.node?.textContextMenuData(dropdownItems()) ?? TextContextMenuData(components: dropdownItems())
        }
    }
    #endif

    private func isEntireContainerSelected() -> Bool {
        selectables().allSatisfy {
            let text = $0.getText()
            if text.length == 0 { return true }
            guard let sub = selectionRegistrar.subselections[$0.selectableId] else { return false }
            return abs(sub.start.offset - sub.end.offset) == text.length
        }
    }

    private func updateSubSelections(_ selection: Selection) {
        let all = selectables()
        if all.isEmpty { return }
        selectionRegistrar.subselections = createSubSelections(
            selection: selection, sortedItems: all, getId: { $0.selectableId },
            getSelectAll: { selectable, crossed in
                selectable.getSelectAllSelection().map { crossed ? Selection(start: $0.end, end: $0.start, handlesCrossed: true) : $0 }
            },
            createBoundarySelection: { selectable, isStart, _, crossed in
                selectable.getSelectAllSelection().map { all in
                    if isStart { return Selection(start: selection.start, end: crossed ? all.start : all.end, handlesCrossed: crossed) }
                    return Selection(start: crossed ? all.end : all.start, end: selection.end, handlesCrossed: crossed)
                }
            })
    }

    public func selectAll() {
        var first: Selection?, last: Selection?, sub: [Int64: Selection] = [:]
        for selectable in selectables() {
            guard let s = selectable.getSelectAllSelection() else { continue }
            if first == nil { first = s }
            last = s
            sub[selectable.selectableId] = s
        }
        guard let first, let last else { return }
        selectionRegistrar.subselections = sub
        selection = sub.count == 1 ? first : Selection(start: first.start, end: last.end, handlesCrossed: false)
        previousSelectionLayout = nil
        requestFocus()
        showToolbar = true
    }

    private func isTriviallyCollapsedSelection() -> Bool { selection.map { $0.start == $0.end } ?? true }

    func isNonEmptySelection() -> Bool {
        guard let s = selection, s.start != s.end else { return false }
        if s.start.selectableId == s.end.selectableId { return true }
        return selectables().contains { selectionRegistrar.subselections[$0.selectableId].map { $0.start.offset != $0.end.offset } ?? false }
    }

    private func getSelectedText() -> AnnotatedString? {
        if selection == nil || selectionRegistrar.subselections.isEmpty { return nil }
        return buildAnnotatedString { b in
            forEachSelectableWithSelection { _, text, range, isLast in
                b.append(text.subSequence(range.min, range.max))
                if !isLast { b.append("\n") }
                return true
            }
        }
    }

    /// Each selected text in order with its part that is selected, and whether it is the last with something selected.
    private func forEachSelectableWithSelection(_ block: (Int64, AnnotatedString, TextRange, Bool) -> Bool) {
        let all = selectables()
        guard let lastIndex = all.lastIndex(where: { selectionRegistrar.subselections[$0.selectableId].map { $0.start.offset != $0.end.offset } ?? false }) else { return }
        for (i, selectable) in all.enumerated() {
            guard let sub = selectionRegistrar.subselections[selectable.selectableId] else { continue }
            if !block(selectable.selectableId, selectable.getText(), TextRange(sub.start.offset, sub.end.offset), i >= lastIndex) { return }
        }
    }

    public func selectedText() -> String { getSelectedText()?.text ?? "" }

    /// Compose's getContextTextAndSelection: the selection with the rest of its first and last text around it, and where it is in that.
    private var menuText: (selection: Selection, value: (String, TextRange))?
    /// Asked at every frame the toolbar is up: built again only for another selection or text.
    private func cachedContextTextAndSelection() -> (String, TextRange) {
        if let m = menuText, m.selection == selection { return m.value }
        let value = contextTextAndSelection() ?? ("", TextRange(0))
        if let selection { menuText = (selection, value) }
        return value
    }
    private func contextTextAndSelection() -> (String, TextRange)? {
        if selection == nil || selectionRegistrar.selectables.isEmpty { return nil }
        var start = -1, end = -1
        let text = buildAnnotatedString { b in
            forEachSelectableWithSelection { _, text, range, isLast in
                if start == -1 {
                    start = range.min
                    b.append(text.subSequence(0, range.min))
                }
                b.append(text.subSequence(range.min, range.max))
                if isLast { end = b.toAnnotatedString().length; b.append(text.subSequence(range.max, text.length)) } else { b.append("\n") }
                return true
            }
        }
        return start == -1 || end == -1 ? nil : (text.text, TextRange(start, end))
    }

    public var selectedTexts: [AnnotatedString] {
        _ = selectionState.value
        if selection == nil || selectionRegistrar.subselections.isEmpty { return [] }
        var texts: [AnnotatedString] = []
        forEachSelectableWithSelection { _, text, range, _ in texts.append(text.subSequence(range.min, range.max)); return true }
        return texts
    }

    public func getSelectableTexts() -> [AnnotatedString] { selectables().map { $0.getText() } }

    public func setSelection(_ range: TextRange) {
        let all = selectables()
        let lengths = all.map { $0.getText().length }
        func anchor(_ offset: Int) -> Selection.AnchorInfo? {
            guard let at = SelectionState.anchor(forGlobalOffset: offset, lengths: lengths),
                  let layout = all[at.index].textLayoutResult() else { return nil }
            return .init(direction: layout.getTextDirectionForOffset(at.offset), offset: at.offset, selectableId: all[at.index].selectableId)
        }
        guard let start = anchor(range.start), let end = anchor(range.end) else { return }
        let new = Selection(start: start, end: end, handlesCrossed: range.start > range.end)
        updateSubSelections(new)
        programmatic(new)
    }

    public func extendSelectionByWord() {
        let all = selectables()
        guard let current = selection else {
            guard let first = all.first(where: { $0.getText().length > 0 }), let layout = first.textLayoutResult() else { return }
            let end = layout.getWordBoundary(0).end
            let new = Selection(start: .init(direction: layout.getTextDirectionForOffset(0), offset: 0, selectableId: first.selectableId),
                                end: .init(direction: layout.getTextDirectionForOffset(max(0, end - 1)), offset: end, selectableId: first.selectableId),
                                handlesCrossed: false)
            selectionRegistrar.subselections = [first.selectableId: new]
            programmatic(new)
            return
        }
        guard var index = all.firstIndex(where: { $0.selectableId == current.end.selectableId }),
              var layout = all[index].textLayoutResult() else { return }
        var length = all[index].getText().length, offset = current.end.offset
        if current.handlesCrossed {
            while offset <= 0 {
                if index <= 0 { return }
                index -= 1
                guard let l = all[index].textLayoutResult() else { return }
                layout = l; length = all[index].getText().length; offset = length
            }
            let start = layout.getWordBoundary(max(0, offset - 1)).start
            if start < offset { offset = start } else {
                let next = layout.getWordBoundary(max(0, offset - 1)).start
                offset = next < offset ? next : max(0, offset - 1)
            }
        } else {
            while offset >= length {
                if index >= all.count - 1 { return }
                index += 1
                guard let l = all[index].textLayoutResult() else { return }
                layout = l; length = all[index].getText().length; offset = 0
            }
            let end = layout.getWordBoundary(offset).end
            if end > offset { offset = end } else {
                let next = layout.getWordBoundary(min(length - 1, offset + 1)).end
                offset = next > offset ? next : min(length, offset + 1)
            }
        }
        // The direction of the last character taken, as Compose.
        let directionOffset = current.handlesCrossed ? min(offset, max(0, length - 1)) : max(0, offset - 1)
        let new = Selection(start: current.start,
                            end: .init(direction: layout.getTextDirectionForOffset(directionOffset), offset: offset, selectableId: all[index].selectableId),
                            handlesCrossed: current.handlesCrossed)
        updateSubSelections(new)
        programmatic(new)
    }

    /// The end of a selection made from code.
    private func programmatic(_ new: Selection) {
        selection = new
        previousSelectionLayout = nil
        requestFocus()
        showToolbar = true
    }
    public func clearSelection() { onRelease() }
    public func copy() {
        if let text = getSelectedText(), text.length > 0 { clipboard?.setText(text) }
    }
    #if os(Android) || os(Linux)
    /// The part of the root the selection shows in, nil for none.
    public func selectionBounds() -> CGRect? { getContentRect() }
    public func selectionMenuPoint() -> CGPoint? { getContentRect().map { CGPoint(x: $0.midX, y: $0.minY) } }

    /// The container's visible part, in root coordinates.
    private func visibleBounds(_ container: LayoutCoordinates) -> CGRect {
        // Clips are in the laid-out space; the result is where it shows.
        var r = container.layoutRect, n = containerRef.node
        while let p = n, !r.isNull { for c in SemanticsSnapshot.clips(p) { r = r.intersection(c) }; n = p.parent }
        return r.isNull ? r : container.shown(r)
    }

    private func getContentRect() -> CGRect? {
        guard selection != nil, let container = containerLayoutCoordinates else { return nil }
        var subs: [(Selectable, Selection)] = selectables().compactMap { s in selectionRegistrar.subselections[s.selectableId].map { (s, $0) } }
        if subs.count > 1 { subs = [subs[0], subs[subs.count - 1]] }
        guard let region = getSelectedRegionRect(subs, container) else { return nil }
        let v = visibleBounds(container)
        if v.isNull { return nil }
        let shown = container.boxInRoot(local: region)
        let left = max(v.minX, shown.minX), top = max(v.minY, shown.minY)
        let right = min(v.maxX, shown.maxX), bottom = min(v.maxY, shown.maxY)
        if right - left < 0 || bottom - top < 0 { return nil }
        // HandleHeight * 4 pixels below, as in the original, so the menu keeps off the handles.
        return CGRect(x: left, y: top, width: right - left, height: bottom - top + HandleHeight * 4 / textScale)
    }

    #endif

    func onRelease() {
        selectionRegistrar.subselections = [:]
        showToolbar = false
        previousSelectionLayout = nil
        if selection != nil {
            selection = nil
            #if os(Android) || os(Linux)
            if isInTouchMode { hapticFeedBack?.performHapticFeedback(.textHandleMove) }
            #endif
        }
        restoring = nil
        #if canImport(UIKit)
        hideMenu()
        #endif
    }

    private func convertToContainerCoordinates(_ layoutCoordinates: LayoutCoordinates, _ offset: CGPoint) -> CGPoint? {
        containerLayoutCoordinates?.localPositionOf(layoutCoordinates, offset)
    }

    func startSelection(_ position: CGPoint, isStartHandle: Bool, adjustment: SelectionAdjustment) {
        previousSelectionLayout = nil
        updateSelection(position, previousHandlePosition: nil, isStartHandle: isStartHandle, adjustment: adjustment)
    }

    @discardableResult
    func updateSelection(_ position: CGPoint, previousHandlePosition: CGPoint?, isStartHandle: Bool, adjustment: SelectionAdjustment) -> Bool {
        draggingHandle = isStartHandle ? .start : .end
        currentDragPosition = position
        changed()
        guard let layout = getSelectionLayout(position, previousHandlePosition, isStartHandle) else { return false }
        let recompute = layout.shouldRecomputeSelection(previousSelectionLayout)
        if recompute {
            let new = adjustment.adjust(layout)
            if new != selection {
                if isInTouchMode && selectionRegistrar.selectables.contains(where: { $0.getText().length > 0 }) {
                    hapticFeedBack?.performHapticFeedback(.textHandleMove)
                }
                selectionRegistrar.subselections = layout.createSubSelections(new)
                selection = new
                isLongPressOrClickSelection = false
            }
            previousSelectionLayout = layout
        }
        bringDraggedPositionIntoView()
        return recompute
    }

    private func bringDraggedPositionIntoView() {
        guard let layout = previousSelectionLayout else { return }
        let info = layout.currentInfo
        guard let selectable = selectionRegistrar.selectableMap[info.selectableId], let coordinates = selectable.getLayoutCoordinates(),
              let drag = currentDragPosition, let container = containerLayoutCoordinates else { return }
        let position = coordinates.localPositionOf(container, drag)
        var points = [position, CGPoint(x: min(max(position.x, 0), coordinates.size.width), y: min(max(position.y, 0), coordinates.size.height))]
        if isInTouchMode {
            let edge = info.textLayoutResult.getCursorRect(layout.isStartHandle ? info.rawStartHandleOffset : info.rawEndHandleOffset)
            points += [CGPoint(x: edge.minX, y: edge.minY), CGPoint(x: edge.maxX, y: edge.maxY)]
        }
        let xs = points.map(\.x), ys = points.map(\.y)
        let rect = CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
        let requester = selectable.bringIntoViewRequester
        MainActor.assumeIsolated {
            if requester.needsScroll(rect) { Task { @MainActor in await requester.bringIntoView(rect) } }
        }
    }

    private func getSelectionLayout(_ position: CGPoint, _ previousHandlePosition: CGPoint?, _ isStartHandle: Bool) -> SelectionLayout? {
        guard let container = containerLayoutCoordinates else { return nil }
        let sorted = selectionRegistrar.sort(container)
        var index: [Int64: Int] = [:]
        for (i, s) in sorted.enumerated() { index[s.selectableId] = i }
        let builder = SelectionLayoutBuilder(
            currentPosition: position, previousHandlePosition: previousHandlePosition, containerCoordinates: container, isStartHandle: isStartHandle,
            previousSelection: previousHandlePosition == nil ? nil : selection, previousLayout: previousHandlePosition == nil ? nil : previousSelectionLayout,
            order: { index[$0] ?? -1 }, allowSelectionBetweenSelectables: !isInTouchMode)
        for (i, s) in sorted.enumerated() { s.appendSelectableInfoToBuilder(builder, isLast: i == sorted.count - 1) }
        return builder.build()
    }

    #if os(Android) || os(Linux)
    // MARK: The container's modifier

    func modifier(_ modifier: Modifier, file: StaticString, line: UInt, column: UInt) -> Modifier {
        let key = ObjectIdentifier(self)
        return modifier
            // A tap that neither moves nor drags a selection clears it.
            .pointerInput(key, "clearSelection") { [unowned self] scope in
                try await scope.awaitEachGesture { s in
                    let down = try await s.awaitFirstDown(requireUnconsumed: false)
                    let slop = down.type == .mouse ? s.viewConfiguration.touchSlop * 0.125 / 18 : s.viewConfiguration.touchSlop
                    var passed = false, event: PointerEvent
                    repeat {
                        event = try await s.awaitPointerEvent(.initial)
                        for c in event.changes where hypot(c.position.x - down.position.x, c.position.y - down.position.y) > slop { passed = true }
                        // Scrolling took the finger: the touch ends consumed, which is no tap.
                        if event.changes.contains(where: \.isConsumed) { passed = true }
                    } while event.changes.contains { $0.pressed }
                    if !passed { assumeMainActor { if self.draggingHandle == nil { self.onRelease() } } }
                }
            }
            .then(SelectionNodeElement(ref: containerRef))
            .focusRequester(focusRequester)
            .onFocusChanged(file: file, line: line, column: column) { [unowned self] state in
                if !state.hasFocus && self.hasFocus { self.onRelease() }
                self.hasFocus = state.hasFocus
            }
            .focusTarget()
            .updateSelectionTouchMode(key) { [unowned self] touch in assumeMainActor { self.isInTouchMode = touch } }
            .onKeyEvent(file: file, line: line, column: column) { [unowned self] e in self.onKey(e) }
            // A mouse also selects from the space between the texts.
            .pointerInput(key, "mouseSelection") { [unowned self] scope in
                let observer = assumeMainActor { self.mouseSelectionObserver }
                try await scope.awaitSelectionGestures(observer, nil)
            }
    }

    #endif

    func onKey(_ e: KeyEvent) -> Bool {
        if e.key == .Escape {
            if e.type == .keyDown { escapeDown = selection != nil; if escapeDown { onRelease() }; return escapeDown }
            let used = escapeDown; escapeDown = false
            return used
        }
        guard e.type == .keyDown else { return false }
        if e.key == .Copy { copy(); return true }
        guard e.isCtrlPressed else { return false }
        if e.key == .C || e.key == .Insert { copy(); return true }
        if e.key == .A { selectAll(); return true }
        return false
    }

    #if os(Android) || os(Linux)
    // MARK: Handles, menu and magnifier

    /// What Kotlin has to show; nil when there is no selection.
    func overlays(nanos: Int64) -> TextFieldOverlays? {
        var appMenuShows = false
        defer { if !appMenuShows { appMenu.hide() } }
        guard let selection, let container = containerLayoutCoordinates else { return nil }
        let px = textScale
        var out = TextFieldOverlays()
        out.color = handleColor
        let visible = visibleBounds(container)
        if isInTouchMode && hasFocus && !isTriviallyCollapsedSelection() && !visible.isNull {
            for isStart in [true, false] {
                let anchor = isStart ? selection.start : selection.end, kind: TextHandleKind = isStart ? .start : .end
                guard let selectable = getAnchorSelectable(anchor), let coordinates = selectable.getLayoutCoordinates(),
                      let local = selectable.getHandlePosition(selection, isStartHandle: isStart) else { continue }
                let p = coordinates.localToRoot(local)
                guard draggingHandle == kind || p.x >= visible.minX && p.x <= visible.maxX && p.y >= visible.minY && p.y <= visible.maxY else { continue }
                let o = coordinates.positionInRoot
                // Kotlin's round: halves go up, also a half that lost a little on its way through points.
                func round(_ v: CGFloat) -> CGFloat { (v + 0.5 + 1.0 / 1024).rounded(.down) }
                out.handles[Int(kind.rawValue)] = .init(x: Int32((o.x * px).rounded() + round((p.x - o.x) * px)), y: Int32((o.y * px).rounded() + round((p.y - o.y) * px)),
                                                       left: isLeftSelectionHandle(isStart, anchor.direction, selection.handlesCrossed))
            }
        }
        if showToolbar && isInTouchMode && hasFocus, let r = getContentRect() {
            appMenu.rootContentBounds = { r }
            appMenu.systemItems = { [weak self] in self?.systemItems() ?? [] }
            appMenu.onClose = { [weak self] in self?.showToolbar = false }
            if appMenu.show(container.node) { appMenuShows = true } else {
                out.menu = CGRect(x: r.minX * px, y: r.minY * px, width: r.width * px, height: r.height * px)
                out.items = availableItems()
                (out.text, out.selection) = cachedContextTextAndSelection()
                if let m = container.node?.textMenu(out.items) { out.items = m.items; extraItems = m.extra; out.extra = m.extra.map(\.label) }
            }
        }
        let shows = draggingHandle != nil && isInTouchMode && !isTriviallyCollapsedSelection()
        let center = shows ? calculateSelectionMagnifierCenterAndroid(self, magnifierWidth: magnifierWidth).map { container.localToRoot($0) } : nil
        out.magnifier = spring.follow(center, nanos).map { CGPoint(x: $0.x * px, y: $0.y * px) }
        if spring.running { host?.requestFrame() }
        return out
    }

    private func availableItems() -> Int32 {
        (isNonEmptySelection() ? 1 << TextMenuItem.copy.rawValue : 0) | (isEntireContainerSelected() ? 0 : 1 << TextMenuItem.selectAll.rawValue)
    }
    private func systemItems() -> [TextContextMenuItem] {
        let items = availableItems()
        return [TextMenuItem.copy, .selectAll].filter { items & 1 << $0.rawValue != 0 }
            .map { i in textContextMenuSystemItem(i.key) { [weak self] in self?.perform(i) } }
    }
    /// The system's items, with what Android recognises in the selection and other apps' items.
    private func dropdownItems() -> [TextContextMenuComponent] {
        // The selection with the rest of its first and last text, for the classifier (Compose's getContextTextAndSelection).
        guard let (text, range) = contextTextAndSelection(), range.start != range.end else { return systemItems() }
        return platformTextContextMenuItems(systemItems(), text: text, selection: range, editable: false)
    }
    /// A right click with the app's own dropdown menu, `local` in the container; false without one.
    func showDropdownMenu(_ local: CGPoint) -> Bool {
        guard let c = containerLayoutCoordinates, let node = c.node else { return false }
        return node.showTextContextMenuOnSecondaryClick(c.localToRoot(local)) { [weak self] in self?.dropdownItems() ?? [] }
    }
    private(set) var extraItems: [TextContextMenuItem] = []
    func performExtra(_ i: Int) {
        guard extraItems.indices.contains(i) else { return }
        extraItems[i].onClick(AndroidTextFieldSelection.MenuSession { [weak self] in self?.showToolbar = false })
    }
    func perform(_ item: TextMenuItem) {
        switch item {
        case .copy: copy(); if isInTouchMode { onRelease() }
        case .selectAll: selectAll(); if !isInTouchMode { showToolbar = false }
        default: break
        }
    }

    private var handleDrag: (observer: TextDragObserver, down: CGPoint, last: CGPoint, moved: Bool)?
    /// A finger on a handle's window. `p` is on the screen, so that the window may move along.
    func handleTouch(_ kind: TextHandleKind, action: Int32, at p: CGPoint, slop: CGFloat) {
        switch action {
        case 0:
            let observer = HandleDragObserver(self, isStartHandle: kind == .start)
            handleDrag = (observer, p, p, false)
            observer.onDown(.zero)
        case 2:
            guard var d = handleDrag else { return }
            var by = CGPoint(x: p.x - d.last.x, y: p.y - d.last.y)
            d.last = p
            if !d.moved {
                let total = CGPoint(x: p.x - d.down.x, y: p.y - d.down.y), n = hypot(total.x, total.y)
                if n >= slop && n > 0 {
                    d.moved = true
                    by = CGPoint(x: total.x - total.x / n * slop, y: total.y - total.y / n * slop)
                    d.observer.onStart(.zero, .None)
                }
            }
            handleDrag = d
            if d.moved { d.observer.onDrag(by) }
        default:
            guard let d = handleDrag else { return }
            handleDrag = nil
            if action != 1 { d.observer.onCancel() } else { if d.moved { d.observer.onStop() }; d.observer.onUp() }
        }
    }

    private final class HandleDragObserver: TextDragObserver {
        private unowned let manager: SelectionManager
        private let isStartHandle: Bool
        private var begin = CGPoint.zero, total = CGPoint.zero
        init(_ manager: SelectionManager, isStartHandle: Bool) { self.manager = manager; self.isStartHandle = isStartHandle }

        /// The point of the handle, a pixel up, in the container's coordinates.
        private func handlePosition() -> CGPoint? {
            guard let selection = manager.selection, let selectable = manager.getAnchorSelectable(isStartHandle ? selection.start : selection.end),
                  let coordinates = selectable.getLayoutCoordinates(), let container = manager.containerLayoutCoordinates,
                  let p = selectable.getHandlePosition(selection, isStartHandle: isStartHandle) else { return nil }
            return container.localPositionOf(coordinates, getAdjustedCoordinates(p))
        }
        func onDown(_ point: CGPoint) {
            guard let p = handlePosition() else { return }
            manager.currentDragPosition = p
            manager.draggingHandle = isStartHandle ? .start : .end
            manager.showToolbar = false
        }
        func onStart(_ startPoint: CGPoint, _ selectionAdjustment: SelectionAdjustment) {
            guard manager.draggingHandle != nil, let p = handlePosition() else { return }
            begin = p
            total = .zero
        }
        func onDrag(_ delta: CGPoint) {
            guard manager.draggingHandle != nil else { return }
            total.x += delta.x; total.y += delta.y
            let end = CGPoint(x: begin.x + total.x, y: begin.y + total.y)
            if manager.updateSelection(end, previousHandlePosition: begin, isStartHandle: isStartHandle, adjustment: .CharacterWithWordAccelerate) {
                begin = end
                total = .zero
            }
        }
        private func done() {
            manager.showToolbar = true
            manager.draggingHandle = nil
            manager.currentDragPosition = nil
        }
        func onUp() { done() }
        func onStop() { done() }
        func onCancel() { done() }
    }
    #endif
}

/// The box around the selected text of the first and last selectable, in the container's coordinates; nil when nothing is selected.
func getSelectedRegionRect(_ pairs: [(Selectable, Selection)], _ container: LayoutCoordinates) -> CGRect? {
    var left = CGFloat.infinity, top = CGFloat.infinity, right = -CGFloat.infinity, bottom = -CGFloat.infinity
    for (selectable, sub) in pairs {
        let a = min(sub.start.offset, sub.end.offset), b = max(sub.start.offset, sub.end.offset)
        if a == b { continue }
        guard let coordinates = selectable.getLayoutCoordinates() else { continue }
        var box = selectable.getBoundingBox(a)
        if a != b - 1 { box = box.union(selectable.getBoundingBox(b - 1)) }
        let tl = container.localPositionOf(coordinates, CGPoint(x: box.minX, y: box.minY))
        let br = container.localPositionOf(coordinates, CGPoint(x: box.maxX, y: box.maxY))
        left = min(left, tl.x); top = min(top, tl.y); right = max(right, br.x); bottom = max(bottom, br.y)
    }
    return left.isFinite ? CGRect(x: left, y: top, width: right - left, height: bottom - top) : nil
}
#endif
