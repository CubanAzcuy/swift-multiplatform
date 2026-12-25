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
// Modified for SwiftMultiplatform: translated to Swift. The view's list is in Kotlin (ComposeView.android.kt).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// The view's lists of areas.
enum RectList: Int { case systemGestureExclusion, preferKeepClear }

struct RectListElement: ModifierNodeElement {
    let list: RectList, rect: LambdaBox<(LayoutCoordinates) -> CGRect>?
    static func == (a: Self, b: Self) -> Bool { a.list == b.list && a.rect === b.rect }
    func create() -> RectListNode { RectListNode(list, rect) }
    func update(_ n: RectListNode) { n.rect = rect }
    func inspectableProperties(_ info: inout InspectorInfo) {
        info.name = list == .systemGestureExclusion ? "systemGestureExclusion" : "preferKeepClearBounds"
        if let rect { info.properties.append((list == .systemGestureExclusion ? "exclusion" : "clearRect", rect)) }
    }
}

/// Keeps one area of a list where the node is.
final class RectListNode: ModifierNode, GlobalPositionAwareModifierNode {
    let list: RectList
    var rect: LambdaBox<(LayoutCoordinates) -> CGRect>?
    /// What is in the list now, in pixels.
    private(set) var androidRect: [Int]?
    private weak var view: ComposeView?
    init(_ list: RectList, _ rect: LambdaBox<(LayoutCoordinates) -> CGRect>?) { self.list = list; self.rect = rect }

    override func onAttach() { view = owner?.rootOwner as? ComposeView }
    override func onDetach() { replaceRect(nil) }
    func onGloballyPositioned(_ coordinates: LayoutCoordinates) {
        let r = rect.map { coordinates.boxInRoot(local: $0.fn(coordinates)) } ?? coordinates.boundsInRoot, s = PixelGrid.scale
        let px = [r.minX, r.minY, r.maxX, r.maxY].map { r.isNull ? 0 : Int(($0 * s + 0.5).rounded(.down)) }
        replaceRect(px[0] < px[2] && px[1] < px[3] ? px : nil)
    }
    private func replaceRect(_ new: [Int]?) {
        guard new != androidRect else { return }
#if os(Android) || os(Linux)
        let remove = list == .systemGestureExclusion ? ImeCall.removeGestureExclusion : .removeKeepClear, add = list == .systemGestureExclusion ? ImeCall.addGestureExclusion : .addKeepClear
        if let r = androidRect { view?.ime(remove, r[0], r[1], r[2], r[3]) }
        if let r = new { view?.ime(add, r[0], r[1], r[2], r[3]) }
#endif
        androidRect = new
    }
}
#endif
