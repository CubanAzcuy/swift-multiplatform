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
// Modified for SwiftMultiplatform: translated to Swift. The fields have gestures of their own, so this is what they call on a right click.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

extension LayoutNode {
    /// Opens the app's own menu at a right click, `rootPoint` in root coordinates. False when it has none.
    func showTextContextMenuOnSecondaryClick(_ rootPoint: CGPoint, systemItems: @escaping () -> [TextContextMenuComponent]) -> Bool {
        guard let provider = LocalTextContextMenuDropdownProvider.value(in: compositionLocals) else { return false }
        let dataProvider = ClickTextContextMenuDataProvider(self, rootPoint, systemItems)
        Task { @MainActor in await provider.showTextContextMenu(dataProvider) }
        return true
    }
}

final class ClickTextContextMenuDataProvider: TextContextMenuDataProvider {
    @WeakNode private var node: LayoutNode?
    private let rootClickOffset: CGPoint
    private let systemItems: () -> [TextContextMenuComponent]
    init(_ node: LayoutNode, _ rootClickOffset: CGPoint, _ systemItems: @escaping () -> [TextContextMenuComponent]) {
        self.node = node; self.rootClickOffset = rootClickOffset; self.systemItems = systemItems
    }
    func position(_ destinationCoordinates: LayoutCoordinates) -> CGPoint {
        guard let node else { return .zero }
        return translateRootToDestination(CGRect(origin: rootClickOffset, size: .zero), node, destinationCoordinates).origin
    }
    func contentBounds(_ destinationCoordinates: LayoutCoordinates) -> CGRect { CGRect(origin: position(destinationCoordinates), size: .zero) }
    func data() -> TextContextMenuData { node?.textContextMenuData(systemItems()) ?? .Empty }
}
#endif
