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
// Modified for SwiftMultiplatform: translated to Swift. A recognised gesture claims .drag so the host's scrolling leaves it the finger; shift comes with the touch (touchMeta).
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Without shift a new selection starts; with shift the existing one grows or shrinks.
protocol MouseSelectionObserver: AnyObject {
    func onExtend(_ downPosition: CGPoint) -> Bool
    func onExtendDrag(_ dragPosition: CGPoint) -> Bool
    func onStart(_ downPosition: CGPoint, adjustment: SelectionAdjustment, clickCount: Int) -> Bool
    func onDrag(_ dragPosition: CGPoint, adjustment: SelectionAdjustment) -> Bool
    func onDragDone()
}

/// Compose's TextDragObserver (LongPressTextDragObserver.kt).
protocol TextDragObserver: AnyObject {
    func onDown(_ point: CGPoint)
    func onUp()
    func onStart(_ startPoint: CGPoint, _ selectionAdjustment: SelectionAdjustment)
    func onDrag(_ delta: CGPoint)
    func onStop()
    func onCancel()
}

/// The meta state of Android's latest touch (ComposeView.touch sets it): bit 0 is shift.

extension Modifier {
    __consuming func updateSelectionTouchMode(_ key: ObjectIdentifier, _ updateTouchMode: @escaping (Bool) -> Void) -> Modifier {
        pointerInput(key, "selectionTouchMode") { scope in
            try await scope.awaitPointerEventScope { s in
                while true {
                    let event = try await s.awaitPointerEvent(.initial)
                    updateTouchMode(!event.isMouseOrTouchPad)
                }
            }
        }
    }
}

extension PointerEvent {
    var isMouseOrTouchPad: Bool { changes.allSatisfy { $0.type == .mouse } }
}

extension PointerInputScope {
    /// Mouse or touch by the first down. `textDragObserver` is nil for the empty space between texts.
    func awaitSelectionGestures(_ mouse: MouseSelectionObserver, _ textDragObserver: TextDragObserver?) async throws {
        let clicks = ClicksCounter(viewConfiguration)
        try await awaitEachGesture { s in
            var down: PointerEvent
            repeat { down = try await s.awaitPointerEvent(.main) } while !down.changes.allSatisfy({ $0.changedToDown })
            clicks.update(down)
            let precise = down.isMouseOrTouchPad
            defer { self.node.clearClaims() }
            // A mouse whose buttons aren't reported counts as the primary one.
            if precise && (down.buttons.isPrimaryPressed || !down.buttons.areAnyPressed) && down.changes.allSatisfy({ !$0.isConsumed }) {
                try await s.mouseSelection(self, mouse, clicks, down)
            } else if !precise, let observer = textDragObserver {
                if clicks.clicks == 1 { try await s.touchSelectionFirstPress(self, observer, down) }
                else { try await s.touchSelectionSubsequentPress(self, observer, down, clicks.clicks) }
            }
        }
    }
}

extension AwaitPointerEventScope {
    /// The first press waits for a long press instead of looking for drags.
    func touchSelectionFirstPress(_ scope: PointerInputScope, _ observer: TextDragObserver, _ downEvent: PointerEvent) async throws {
        do {
            let firstDown = downEvent.changes[0]
            guard let longPress = try await awaitLongPressOrCancellation(firstDown.id),
                  distanceIsTolerable(viewConfiguration, firstDown, longPress) else { return }
            scope.claimGestures(.drag)
            assumeMainActor { observer.onStart(longPress.position, FirstLongPressSelectionAdjustment) }
            try await selectionDrag(longPress.id, observer)
        } catch let e as CancellationError {
            assumeMainActor { observer.onCancel() }
            throw e
        }
    }

    /// Later presses start a word (third: paragraph) selection at once and look for drags.
    func touchSelectionSubsequentPress(_ scope: PointerInputScope, _ observer: TextDragObserver, _ downEvent: PointerEvent, _ clicks: Int) async throws {
        do {
            let firstDown = downEvent.changes[0], pointerId = firstDown.id
            scope.claimGestures(.drag)
            assumeMainActor { observer.onStart(firstDown.position, clicks > 2 ? .Paragraph : .Word) }
            var overSlop: CGPoint?
            enum DownResolution { case up, drag, timeout, cancel }
            let resolution: DownResolution = try await withTimeoutOrNull(viewConfiguration.longPressTimeoutMillis) { s -> DownResolution in
                let pastSlop = try await s.awaitTouchSlopOrCancellation(pointerId) { change, slop in
                    change.consume()
                    overSlop = slop
                }
                if pastSlop != nil && overSlop != nil { return .drag }
                let current = s.currentEvent.changes[0]
                if current.changedToUpIgnoreConsumed { current.consume(); return .up }
                return .cancel
            } ?? .timeout
            switch resolution {
            case .cancel: assumeMainActor { observer.onCancel() }; return
            case .up: assumeMainActor { observer.onStop() }; return        // a tap: the new selection stays
            case .drag: let d = overSlop!; assumeMainActor { observer.onDrag(d) }
            case .timeout: break                                             // a long press: wait for drags
            }
            try await selectionDrag(pointerId, observer)
        } catch let e as CancellationError {
            assumeMainActor { observer.onCancel() }
            throw e
        }
    }

    private func selectionDrag(_ pointerId: PointerId, _ observer: TextDragObserver) async throws {
        let completed = try await drag(pointerId) { change in
            let d = change.positionChange()
            assumeMainActor { observer.onDrag(d) }
            change.consume()
        }
        if completed {
            for c in currentEvent.changes where c.changedToUp { c.consume() }
            assumeMainActor { observer.onStop() }
        } else {
            assumeMainActor { observer.onCancel() }
        }
    }

    func mouseSelection(_ scope: PointerInputScope, _ observer: MouseSelectionObserver, _ clicks: ClicksCounter, _ down: PointerEvent) async throws {
        let downChange = down.changes[0]
        if (ComposeView.current?.touchMeta ?? 0) & 1 != 0 {
            guard assumeMainActor({ observer.onExtend(downChange.position) }) else { return }
            scope.claimGestures(.drag)
            defer { assumeMainActor { observer.onDragDone() } }
            downChange.consume()
            let consumeUp = try await drag(downChange.id) { change in
                if assumeMainActor({ observer.onExtendDrag(change.position) }) { change.consume() }
            }
            if consumeUp { for c in currentEvent.changes where c.changedToUp { c.consume() } }
        } else {
            let adjustment: SelectionAdjustment = clicks.clicks == 1 ? .None : clicks.clicks == 2 ? .Word : .Paragraph
            guard assumeMainActor({ observer.onStart(downChange.position, adjustment: adjustment, clickCount: clicks.clicks) }) else { return }
            scope.claimGestures(.drag)
            defer { assumeMainActor { observer.onDragDone() } }
            var dragConsumed = clicks.clicks != 1
            let consumeUp = try await drag(downChange.id) { change in
                if assumeMainActor({ observer.onDrag(change.position, adjustment: adjustment) }) { change.consume(); dragConsumed = true }
            }
            if consumeUp && dragConsumed { for c in currentEvent.changes where c.changedToUp { c.consume() } }
        }
    }
}

final class ClicksCounter {
    private let viewConfiguration: ViewConfiguration
    private(set) var clicks = 0
    private var prevClick: PointerInputChange?
    init(_ v: ViewConfiguration) { viewConfiguration = v }
    func update(_ event: PointerEvent) {
        let new = event.changes[0]
        if let p = prevClick, new.uptimeMillis - p.uptimeMillis < viewConfiguration.doubleTapTimeoutMillis,
           distanceIsTolerable(viewConfiguration, p, new) { clicks += 1 } else { clicks = 1 }
        prevClick = new
    }
}

/// Within the touch slop; a mouse's is smaller (ViewConfiguration.pointerSlop: 0.125 dp of 18).
private func distanceIsTolerable(_ v: ViewConfiguration, _ a: PointerInputChange, _ b: PointerInputChange) -> Bool {
    let slop = a.type == .mouse ? v.touchSlop * 0.125 / 18 : v.touchSlop
    return hypot(a.position.x - b.position.x, a.position.y - b.position.y) < slop
}

/// Android: the first long press selects by word.
let FirstLongPressSelectionAdjustment = SelectionAdjustment.Word
#endif
