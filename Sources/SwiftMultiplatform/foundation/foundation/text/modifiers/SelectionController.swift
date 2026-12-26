/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Drawn by the text's own drawBehind in a layer of its own; the selectable is subscribed from a DisposableEffect.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Coordinates and layout node of a modifier chain (Compose's LayoutCoordinates, which here is a copy from the last placement).
final class SelectionNodeRef {
    @WeakNode var node: LayoutNode?
    var coordinates: LayoutCoordinates?
    var onMoved: (() -> Void)?
}

struct SelectionNodeElement: ModifierNodeElement {
    let ref: SelectionNodeRef
    static func == (a: Self, b: Self) -> Bool { a.ref === b.ref }
    func create() -> SelectionNodeRefNode { SelectionNodeRefNode(ref) }
    func update(_ node: SelectionNodeRefNode) {
        if node.ref !== ref { ref.coordinates = node.ref.coordinates }
        node.ref = ref
        ref.node = node.owner
    }
}

final class SelectionNodeRefNode: ModifierNode, LayoutAwareModifierNode {
    var ref: SelectionNodeRef
    init(_ ref: SelectionNodeRef) { self.ref = ref }
    override func onAttach() { ref.node = owner }
    // A recycled or removed text has no position.
    override func onDetach() { ref.coordinates = nil; ref.node = nil }
    // Every placement, not only changed ones: a reused row's node keeps its place but gets a new ref.
    func onPlaced(_ coordinates: LayoutCoordinates) {
        ref.node = owner
        if ref.coordinates == coordinates { return }
        ref.coordinates = coordinates
        ref.onMoved?()
    }
}

/// BasicText's part inside a SelectionContainer: registers the text, keeps its layout, takes its gestures and draws its highlight.
/// `userOnTextLayout` still hears of every layout.
func selectableTextModifier(_ manager: SelectionManager, _ modifier: Modifier, _ userOnTextLayout: ((TextLayoutResult) -> Void)?,
                            file: StaticString, line: UInt, column: UInt) -> (Modifier, (TextLayoutResult) -> Void) {
    let registrar = manager.selectionRegistrar
    // Compose's selectionIdSaver: the id is kept only for a text that has a selection.
    let ids = SwiftMultiplatformRuntime.Saver<Int64, Any>(save: { [weak registrar] id in registrar?.hasSelection(id) == true ? Int(id) as Any : nil },
                                                          restore: { ($0 as? Int).map { Int64($0) } })
    let savedId = rememberSaveable(ObjectIdentifier(registrar), saver: ids, file: file, line: line, column: column &+ 5) { registrar.nextSelectableId() }
    let selectable = remember(ObjectIdentifier(registrar), savedId, file: file, line: line, column: column &+ 2) {
        MultiWidgetSelectionDelegate(savedId)
    }
    let id = selectable.selectableId
    selectable.pinnableContainer = LocalPinnableContainer.current
    selectable.ref.onMoved = { [weak registrar] in registrar?.notifyPositionChange(id) }
    let background = LocalTextSelectionColors.current.backgroundColor
    if selectable.color.untrackedValue != background { selectable.color.value = background }
    DisposableEffect(ObjectIdentifier(selectable), file: file, line: line, column: column &+ 3) {
        registrar.subscribe(selectable)
        return { registrar.unsubscribe(selectable) }
    }
    #if os(Android) || os(Linux)
    let gestures = remember(ObjectIdentifier(selectable), file: file, line: line, column: column &+ 4) {
        (mouse: DefaultMouseSelectionObserver(registrar, id) { [weak selectable] in selectable?.getLayoutCoordinates() },
         touch: DefaultLongPressDragObserver(registrar, id) { [weak selectable] in selectable?.getLayoutCoordinates() })
    }
    let mod = modifier
        .then(SelectionNodeElement(ref: selectable.ref))
        .bringIntoViewRequester(selectable.bringIntoViewRequester)
        .pointerHoverIcon(.Text)
        .pointerInput(ObjectIdentifier(selectable)) { scope in try await scope.awaitSelectionGestures(gestures.mouse, gestures.touch) }
        .graphicsLayer(file: file, line: line, column: column) { (_: inout GraphicsLayerScope) in }   // a new highlight redraws this text only
        .drawBehind(file: file, line: line, column: column) { s in
            guard let range = selectable.selected.value, range.start != range.end, let l = selectable.layout else { return }
            let last = selectable.getLastVisibleOffset()
            let path = l.getPathForRange(min(range.min, last), min(range.max, last)), color = selectable.color.value
            if l.layoutInput.overflow != .visible && l.hasVisualOverflow { s.clipRect { s.drawPath(path, color: color) } }
            else { s.drawPath(path, color: color) }
        }
    #else
    // The container's touches and its highlight are its own (SelectionContainer.swift): a text says where it is and what it shows.
    let mod = modifier
        .then(SelectionNodeElement(ref: selectable.ref))
        .bringIntoViewRequester(selectable.bringIntoViewRequester)
        .pointerHoverIcon(.Text)
    #endif
    let onLayout: (TextLayoutResult) -> Void = { [weak registrar] l in
        // A text that changes under a selection gives it up.
        let changed = selectable.reported.map { $0.layoutInput.text != l.layoutInput.text } ?? false
        selectable.reported = l
        if changed { registrar?.notifySelectableChange(id) }
        userOnTextLayout?(l)
    }
    return (mod, onLayout)
}
#endif
