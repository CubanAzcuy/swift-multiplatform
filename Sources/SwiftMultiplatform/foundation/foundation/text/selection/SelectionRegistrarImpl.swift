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
// Modified for SwiftMultiplatform: translated to Swift. incrementId is saved, on Android and Linux. Setting subselections tells the texts whose highlight changes.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

final class SelectionRegistrarImpl: SelectionRegistrar {
    private var sorted = false
    private(set) var selectables: [Selectable] = []
    private(set) var selectableMap: [Int64: Selectable] = [:]
    private var incrementId: Int64 = 1
    var onPositionChangeCallback: ((Int64) -> Void)?
    var onSelectionUpdateStartCallback: ((Bool, LayoutCoordinates, CGPoint, SelectionAdjustment) -> Void)?
    var onSelectionUpdateSelectAll: ((Bool, Int64) -> Void)?
    var onSelectionUpdateCallback: ((Bool, LayoutCoordinates, CGPoint, CGPoint, Bool, SelectionAdjustment) -> Bool)?
    var onSelectionUpdateEndCallback: (() -> Void)?
    var onSelectableChangeCallback: ((Int64) -> Void)?
    var afterSelectableUnsubscribe: ((Int64) -> Void)?

    var subselections: [Int64: Selection] = [:] {
        didSet {
            for (id, _) in oldValue where subselections[id] == nil { selectableMap[id]?.highlight(nil) }
            for (id, s) in subselections where oldValue[id] != s { selectableMap[id]?.highlight(s.toTextRange()) }
        }
    }

    @discardableResult func subscribe(_ selectable: Selectable) -> Selectable {
        let id = selectable.selectableId
        precondition(id != InvalidSelectableId, "The selectable contains an invalid id")
        precondition(selectableMap[id] == nil, "Another selectable with this id has already subscribed")
        selectableMap[id] = selectable
        selectables.append(selectable)
        sorted = false
        selectable.highlight(subselections[id]?.toTextRange())
        return selectable
    }
    func unsubscribe(_ selectable: Selectable) {
        guard selectableMap[selectable.selectableId] != nil else { return }
        selectables.removeAll { $0 === selectable }
        selectableMap[selectable.selectableId] = nil
        afterSelectableUnsubscribe?(selectable.selectableId)
    }
    static var Saver: SwiftMultiplatformRuntime.Saver<SelectionRegistrarImpl, Any> {
        SwiftMultiplatformRuntime.Saver(save: { Int($0.incrementId) as Any? }, restore: { saved in
            let registrar = SelectionRegistrarImpl()
            registrar.incrementId = Int64(saved as? Int ?? 1)
            return registrar
        })
    }
    func nextSelectableId() -> Int64 {
        defer { incrementId += 1 }
        return incrementId
    }
    /// Sorts the selectables by their position: in a row left to right, else top to bottom.
    func sort(_ container: LayoutCoordinates) -> [Selectable] {
        if !sorted {
            let boxes: [(Selectable, CGPoint, CGPoint)] = selectables.map { s in
                guard let c = s.getLayoutCoordinates() else { return (s, .zero, .zero) }
                let o = container.localPositionOf(c, .zero)
                return (s, o, CGPoint(x: o.x + c.size.width, y: o.y + c.size.height))
            }
            selectables = boxes.sorted { a, b in
                inARow(boxATopLeft: a.1, boxABottomRight: a.2, boxBTopLeft: b.1, boxBBottomRight: b.2) ? a.1.x < b.1.x : a.1.y < b.1.y
            }.map(\.0)
            sorted = true
        }
        return selectables
    }
    func notifyPositionChange(_ selectableId: Int64) { sorted = false; onPositionChangeCallback?(selectableId) }
    func notifySelectionUpdateStart(layoutCoordinates: LayoutCoordinates, startPosition: CGPoint, adjustment: SelectionAdjustment, isInTouchMode: Bool) {
        onSelectionUpdateStartCallback?(isInTouchMode, layoutCoordinates, startPosition, adjustment)
    }
    func notifySelectionUpdateSelectAll(selectableId: Int64, isInTouchMode: Bool) { onSelectionUpdateSelectAll?(isInTouchMode, selectableId) }
    func notifySelectionUpdate(layoutCoordinates: LayoutCoordinates, newPosition: CGPoint, previousPosition: CGPoint, isStartHandle: Bool,
                               adjustment: SelectionAdjustment, isInTouchMode: Bool) -> Bool {
        onSelectionUpdateCallback?(isInTouchMode, layoutCoordinates, newPosition, previousPosition, isStartHandle, adjustment) ?? true
    }
    func notifySelectionUpdateEnd() { onSelectionUpdateEndCallback?() }
    func notifySelectableChange(_ selectableId: Int64) { onSelectableChangeCallback?(selectableId) }
}

/// Whether two layouts overlap vertically by half and hardly horizontally: then they read left to right.
func inARow(boxATopLeft: CGPoint, boxABottomRight: CGPoint, boxBTopLeft: CGPoint, boxBBottomRight: CGPoint) -> Bool {
    let heightA = boxABottomRight.y - boxATopLeft.y, widthA = boxABottomRight.x - boxATopLeft.x
    let heightB = boxBBottomRight.y - boxBTopLeft.y, widthB = boxBBottomRight.x - boxBTopLeft.x
    let vertIntersection = max(0, min(boxABottomRight.y, boxBBottomRight.y) - max(boxATopLeft.y, boxBTopLeft.y))
    let horzIntersection = max(0, min(boxABottomRight.x, boxBBottomRight.x) - max(boxATopLeft.x, boxBTopLeft.x))
    let isVerticallyAligned = vertIntersection >= heightA * 0.5 || vertIntersection >= heightB * 0.5
    let isHorizontallyDistinct = horzIntersection < widthA * 0.5 && horzIntersection < widthB * 0.5
    return isVerticallyAligned && isHorizontallyDistinct
}
#endif
