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
// Modified for SwiftMultiplatform: translated to Swift. Internal: LocalSelectionRegistrar hands out the SelectionManager, as on Apple.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What the texts of a container talk to.
protocol SelectionRegistrar: AnyObject {
    var subselections: [Int64: Selection] { get }
    @discardableResult func subscribe(_ selectable: Selectable) -> Selectable
    func unsubscribe(_ selectable: Selectable)
    func nextSelectableId() -> Int64
    /// The selectable moved.
    func notifyPositionChange(_ selectableId: Int64)
    func notifySelectionUpdateStart(layoutCoordinates: LayoutCoordinates, startPosition: CGPoint, adjustment: SelectionAdjustment, isInTouchMode: Bool)
    func notifySelectionUpdateSelectAll(selectableId: Int64, isInTouchMode: Bool)
    /// Returns true if the drag movement was consumed.
    func notifySelectionUpdate(layoutCoordinates: LayoutCoordinates, newPosition: CGPoint, previousPosition: CGPoint, isStartHandle: Bool,
                               adjustment: SelectionAdjustment, isInTouchMode: Bool) -> Bool
    func notifySelectionUpdateEnd()
    func notifySelectableChange(_ selectableId: Int64)
}

let InvalidSelectableId: Int64 = 0

extension SelectionRegistrar {
    func hasSelection(_ selectableId: Int64) -> Bool { subselections[selectableId] != nil }
}
#endif
