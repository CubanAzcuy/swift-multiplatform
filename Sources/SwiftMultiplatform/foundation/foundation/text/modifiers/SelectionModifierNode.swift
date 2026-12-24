/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The two observers; the node itself is the pointerInput in SelectionController.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

final class DefaultLongPressDragObserver: TextDragObserver {
    private unowned let registrar: SelectionRegistrar
    private let selectableId: Int64
    private let coordinates: () -> LayoutCoordinates?
    private var lastPosition = CGPoint.zero
    /// Where the text was in the root when the unconsumed movement began, to add what was scrolled since.
    private var lastOffsetInRoot = CGPoint.zero
    private var total = CGPoint.zero
    private var mode = SelectionAdjustment.None

    init(_ registrar: SelectionRegistrar, _ selectableId: Int64, _ coordinates: @escaping () -> LayoutCoordinates?) {
        self.registrar = registrar; self.selectableId = selectableId; self.coordinates = coordinates
    }
    func onDown(_ point: CGPoint) {}
    func onUp() {}
    func onStart(_ startPoint: CGPoint, _ selectionAdjustment: SelectionAdjustment) {
        mode = selectionAdjustment
        if let c = coordinates() {
            registrar.notifySelectionUpdateStart(layoutCoordinates: c, startPosition: startPoint, adjustment: mode, isInTouchMode: true)
            lastPosition = startPoint
            lastOffsetInRoot = c.localToRoot(.zero)
        }
        if !registrar.hasSelection(selectableId) { return }
        total = .zero
    }
    func onDrag(_ delta: CGPoint) {
        guard let c = coordinates(), registrar.hasSelection(selectableId) else { return }
        total.x += delta.x; total.y += delta.y
        let origin = c.localToRoot(.zero)
        let new = CGPoint(x: lastPosition.x + total.x - (origin.x - lastOffsetInRoot.x), y: lastPosition.y + total.y - (origin.y - lastOffsetInRoot.y))
        // Only the end moves: a long press by word or paragraph keeps the start where it put it.
        if registrar.notifySelectionUpdate(layoutCoordinates: c, newPosition: new, previousPosition: lastPosition, isStartHandle: false,
                                           adjustment: mode, isInTouchMode: true) {
            lastPosition = new
            lastOffsetInRoot = coordinates()?.localToRoot(.zero) ?? origin
            total = .zero
        }
    }
    func onStop() { if registrar.hasSelection(selectableId) { registrar.notifySelectionUpdateEnd() } }
    func onCancel() { onStop() }
}

final class DefaultMouseSelectionObserver: MouseSelectionObserver {
    private unowned let registrar: SelectionRegistrar
    /// nil for a selection over empty space.
    private let selectableId: Int64?
    private let coordinates: () -> LayoutCoordinates?
    private var lastPosition = CGPoint.zero

    init(_ registrar: SelectionRegistrar, _ selectableId: Int64?, _ coordinates: @escaping () -> LayoutCoordinates?) {
        self.registrar = registrar; self.selectableId = selectableId; self.coordinates = coordinates
    }
    private var shouldProcess: Bool { selectableId.map { registrar.hasSelection($0) } ?? true }
    private func update(_ c: LayoutCoordinates, _ p: CGPoint, _ adjustment: SelectionAdjustment) {
        if registrar.notifySelectionUpdate(layoutCoordinates: c, newPosition: p, previousPosition: lastPosition, isStartHandle: false,
                                           adjustment: adjustment, isInTouchMode: false) { lastPosition = p }
    }
    func onExtend(_ downPosition: CGPoint) -> Bool {
        guard let c = coordinates() else { return false }
        update(c, downPosition, .None)
        return shouldProcess
    }
    func onExtendDrag(_ dragPosition: CGPoint) -> Bool {
        guard let c = coordinates(), shouldProcess else { return false }
        update(c, dragPosition, .None)
        return true
    }
    func onStart(_ downPosition: CGPoint, adjustment: SelectionAdjustment, clickCount: Int) -> Bool {
        guard let c = coordinates() else { return false }
        registrar.notifySelectionUpdateStart(layoutCoordinates: c, startPosition: downPosition, adjustment: adjustment, isInTouchMode: false)
        lastPosition = downPosition
        return shouldProcess
    }
    func onDrag(_ dragPosition: CGPoint, adjustment: SelectionAdjustment) -> Bool {
        guard let c = coordinates(), shouldProcess else { return false }
        update(c, dragPosition, adjustment)
        return true
    }
    func onDragDone() { registrar.notifySelectionUpdateEnd() }
}
#endif
