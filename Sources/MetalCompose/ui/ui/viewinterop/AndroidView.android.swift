/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

/// A native view Kotlin registered under `id`, drawn at this place in the order.
public func AndroidView(id: Int32, modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    Box(modifier
        .drawBehind { s in s.recorder.addNativeView(id, CGRect(origin: s.origin, size: s.size)) }
        .onGloballyPositioned { c in ComposeView.current?.viewRects[id] = c.boundsInRoot }
        .then(NativeViewElement(id: id)), file: file, line: line, column: column)
}

/// Says which native view stands at this place in the semantics tree.
struct NativeViewElement: ModifierNodeElement {
    let id: Int32
    func create() -> NativeViewNode { NativeViewNode(id) }
    func update(_ node: NativeViewNode) { node.id = id; node.invalidateSemantics() }
}
final class NativeViewNode: ModifierNode, SemanticsModifierNode {
    var id: Int32
    init(_ id: Int32) { self.id = id }
    var shouldMergeDescendantSemantics: Bool { true }      // as AndroidViewHolder: the view has its place in the reading order
    func applySemantics(_ receiver: SemanticsPropertyReceiver) {}
}
#endif
