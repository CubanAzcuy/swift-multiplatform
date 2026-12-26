/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The fields have gestures of their own, so this is what they call, not a modifier.
// It also speaks to an app's TextToolbar (ui/platform).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The system's items as an app's own menu gets them, each with what it does.
func textContextMenuSystemItem(_ key: TextContextMenuKeys, _ action: @escaping () -> Void) -> TextContextMenuItem {
    let label: String
    switch key {
    case .cut: label = composeString("android:cut", "Cut")
    case .copy: label = composeString("android:copy", "Copy")
    case .paste: label = composeString("android:paste", "Paste")
    case .selectAll: label = composeString("android:selectAll", "Select all")
    case .autofill: label = composeString("android:autofill", "Autofill")
    }
    let item = TextContextMenuItem(key: key, label: label) { session in
        action()
        // All of it selected leaves the menu up, as in the original.
        if key != .selectAll { session.close() }
    }
    // ContextMenuIcons: Android's action mode drawables, from the theme.
    switch key {
    case .cut: item.iconName = "attr:actionModeCutDrawable"
    case .copy: item.iconName = "attr:actionModeCopyDrawable"
    case .paste: item.iconName = "attr:actionModePasteDrawable"
    case .selectAll: item.iconName = "attr:actionModeSelectAllDrawable"
    case .autofill: break
    }
    return item
}

/// Shows and hides the app's toolbar for one field or selection container.
final class ToolbarRequester: TextContextMenuDataProvider {
    @WeakNode var node: LayoutNode?
    /// The selection or cursor, in root coordinates.
    var rootContentBounds: () -> CGRect = { .zero }
    var systemItems: () -> [TextContextMenuItem] = { [] }
    /// The app closed its menu.
    var onClose: () -> Void = {}
    private var textToolbarJob: Task<Void, Never>?
    private var toolbar: TextToolbar?
    private var shown: (rect: CGRect, keys: [AnyHashable])?

    /// True when the app has a menu of its own: it shows, and the system's stays away.
    func show(_ node: LayoutNode?) -> Bool {
        guard let node else { return false }
        self.node = node
        if let provider = LocalTextContextMenuToolbarProvider.value(in: node.compositionLocals) {
            if textToolbarJob == nil {
                textToolbarJob = Task { @MainActor [weak self] in
                    guard let self, !Task.isCancelled else { return }
                    await provider.showTextContextMenu(self)
                    if !Task.isCancelled { self.textToolbarJob = nil; self.onClose() }
                }
            }
            return true
        }
        guard let t = LocalTextToolbar.value(in: node.compositionLocals) else { return false }
        #if os(Android)
        // The view's own is for apps that call it: fields show their menu themselves (Compose's new context menu).
        if t is AndroidTextToolbar { return false }
        #endif
        let items = data().components.compactMap { $0 as? TextContextMenuItem }
        let rect = rootContentBounds(), keys = items.map(\.key)
        // Asked again only when something moved or changed, as the toolbar follows the selection.
        if let shown, shown.rect == rect, shown.keys == keys { return true }
        toolbar = t; shown = (rect, keys)
        func action(_ key: TextContextMenuKeys) -> (() -> Void)? {
            items.first { $0.key == AnyHashable(key) }.map { item in { [weak self] in item.onClick(Session { [weak self] in self?.close() }) } }
        }
        t.showMenu(rect: rect, onCopyRequested: action(.copy), onPasteRequested: action(.paste), onCutRequested: action(.cut),
                   onSelectAllRequested: action(.selectAll), onAutofillRequested: action(.autofill))
        return true
    }
    func hide() {
        textToolbarJob?.cancel(); textToolbarJob = nil
        toolbar?.hide(); toolbar = nil; shown = nil
    }
    private func close() { hide(); onClose() }
    private struct Session: TextContextMenuSession { let end: () -> Void; func close() { end() } }

    func position(_ destinationCoordinates: LayoutCoordinates) -> CGPoint { contentBounds(destinationCoordinates).origin }
    func contentBounds(_ destinationCoordinates: LayoutCoordinates) -> CGRect {
        guard let node else { return .zero }
        return translateRootToDestination(rootContentBounds(), node, destinationCoordinates)
    }
    func data() -> TextContextMenuData { node?.textContextMenuData(systemItems()) ?? .Empty }
}

/// A rectangle of `node`'s root in the coordinates of another element, also one in a popup's window.
func translateRootToDestination(_ rootContentBounds: CGRect, _ node: LayoutNode, _ destinationCoordinates: LayoutCoordinates) -> CGRect {
    guard node.rootOwner != nil, destinationCoordinates.isAttached else { return .zero }
    let root = node.coordinates(upTo: 0).rootOffsetInWindow
    let p = destinationCoordinates.windowToLocal(CGPoint(x: rootContentBounds.minX + root.x, y: rootContentBounds.minY + root.y))
    return CGRect(origin: p, size: rootContentBounds.size)
}
#endif
