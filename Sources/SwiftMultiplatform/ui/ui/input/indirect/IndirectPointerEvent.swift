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

/// An event of a touch pad that isn't the screen: glasses, a remote. It goes to what has the focus. Positions are the pad's pixels.
public protocol IndirectPointerEvent {
    var changes: [IndirectPointerInputChange] { get }
    var type: IndirectPointerEventType { get }
    var primaryDirectionalMotionAxis: IndirectPointerEventPrimaryDirectionalMotionAxis { get }
}

public enum IndirectPointerEventType: Equatable {
    case unknown, press, release, move
    public static let Unknown = IndirectPointerEventType.unknown, Press = IndirectPointerEventType.press
    public static let Release = IndirectPointerEventType.release, Move = IndirectPointerEventType.move
}

/// The way the pad is long, on which swipes are read.
public enum IndirectPointerEventPrimaryDirectionalMotionAxis: Equatable {
    case none, x, y
    public static let None = IndirectPointerEventPrimaryDirectionalMotionAxis.none
    public static let X = IndirectPointerEventPrimaryDirectionalMotionAxis.x, Y = IndirectPointerEventPrimaryDirectionalMotionAxis.y
}

public final class IndirectPointerInputChange {
    public let id: PointerId
    public let uptimeMillis: Int64
    public let position: CGPoint
    public let pressed: Bool
    public let pressure: CGFloat
    public let previousUptimeMillis: Int64
    public let previousPosition: CGPoint
    public let previousPressed: Bool
    public private(set) var isConsumed = false
    /// The samples before this one that came with the same event, oldest first.
    public internal(set) var historical: [HistoricalChange] = []
    public init(id: PointerId, uptimeMillis: Int64, position: CGPoint, pressed: Bool, pressure: CGFloat,
                previousUptimeMillis: Int64, previousPosition: CGPoint, previousPressed: Bool) {
        self.id = id; self.uptimeMillis = uptimeMillis; self.position = position; self.pressed = pressed; self.pressure = pressure
        self.previousUptimeMillis = previousUptimeMillis; self.previousPosition = previousPosition; self.previousPressed = previousPressed
    }
    public func consume() { isConsumed = true }
    /// Compose's `copy`: what is consumed stays so.
    public func copy(id: PointerId? = nil, uptimeMillis: Int64? = nil, position: CGPoint? = nil, pressed: Bool? = nil, pressure: CGFloat? = nil,
                     previousUptimeMillis: Int64? = nil, previousPosition: CGPoint? = nil, previousPressed: Bool? = nil,
                     historical: [HistoricalChange]? = nil) -> IndirectPointerInputChange {
        let c = IndirectPointerInputChange(id: id ?? self.id, uptimeMillis: uptimeMillis ?? self.uptimeMillis, position: position ?? self.position,
                                           pressed: pressed ?? self.pressed, pressure: pressure ?? self.pressure,
                                           previousUptimeMillis: previousUptimeMillis ?? self.previousUptimeMillis,
                                           previousPosition: previousPosition ?? self.previousPosition, previousPressed: previousPressed ?? self.previousPressed)
        c.historical = historical ?? self.historical
        if isConsumed { c.consume() }
        return c
    }
    var changedToDownIgnoreConsumed: Bool { !previousPressed && pressed }
    var changedToUpIgnoreConsumed: Bool { previousPressed && !pressed }
    var changedToUp: Bool { !isConsumed && changedToUpIgnoreConsumed }
}
#endif
