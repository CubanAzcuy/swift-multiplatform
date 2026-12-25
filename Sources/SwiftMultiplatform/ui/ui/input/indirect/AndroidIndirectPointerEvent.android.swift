/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// An indirect pointer event as Android's touch navigation devices send it (SOURCE_TOUCH_NAVIGATION).
public final class AndroidIndirectPointerEvent: IndirectPointerEvent {
    public let changes: [IndirectPointerInputChange]
    public let type: IndirectPointerEventType
    public let primaryDirectionalMotionAxis: IndirectPointerEventPrimaryDirectionalMotionAxis
    public init(changes: [IndirectPointerInputChange], type: IndirectPointerEventType,
                primaryDirectionalMotionAxis: IndirectPointerEventPrimaryDirectionalMotionAxis) {
        precondition(!changes.isEmpty, "changes cannot be empty")
        self.changes = changes; self.type = type; self.primaryDirectionalMotionAxis = primaryDirectionalMotionAxis
    }
}

#if os(Android)   // Android only
public extension IndirectPointerEvent {
    /// The MotionEvent this is made of, while the event is being handled.
    var nativeEvent: JavaObject? { JavaObject.call("dev.swiftmultiplatform.ui.input.indirect.IndirectPointers", "current").object }
}
#endif

/// createIndirectPointerInputChangesFromMotionEvents, kept with what was last seen of each finger.
struct IndirectPointerConverter {
    private var previous: [Int: (uptime: Int64, position: CGPoint)] = [:]

    /// `action` is MotionEvent's masked action, `changed` the finger that went down or up.
    mutating func convert(_ action: Int, changed: Int, fingers: [(id: Int, position: CGPoint, pressure: CGFloat)], uptime: Int64,
                          axis: IndirectPointerEventPrimaryDirectionalMotionAxis,
                          history: [(uptime: Int64, positions: [CGPoint])] = []) -> AndroidIndirectPointerEvent? {
        // MotionEvent's actions.
        let down = 0, upAction = 1, move = 2, cancel = 3, pointerDown = 5, pointerUp = 6
        if action == cancel || fingers.isEmpty { previous = [:]; return nil }
        let up = action == upAction || action == pointerUp
        let changes = fingers.enumerated().map { index, f -> IndirectPointerInputChange in
            let old = previous[f.id], isUp = up && f.id == changed
            if isUp { previous[f.id] = nil } else { previous[f.id] = (uptime, f.position) }
            let change = IndirectPointerInputChange(id: PointerId(value: f.id), uptimeMillis: uptime, position: f.position, pressed: !isUp, pressure: f.pressure,
                                              previousUptimeMillis: old?.uptime ?? uptime, previousPosition: old?.position ?? f.position, previousPressed: old != nil)
            change.historical = history.compactMap { s in s.positions.indices.contains(index) ? HistoricalChange(uptimeMillis: s.uptime, position: s.positions[index]) : nil }
            return change
        }
        let type: IndirectPointerEventType = up ? .release : action == down || action == pointerDown ? .press
            : action == move ? .move : .unknown
        return AndroidIndirectPointerEvent(changes: changes, type: type, primaryDirectionalMotionAxis: axis)
    }
}
#endif
