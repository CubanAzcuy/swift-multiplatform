/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; MotionEvent is a value made from the event's numbers.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Android's MotionEvent behind a pointer event, as values: what `pointerInteropFilter`, `motionEventSpy` and `PointerEvent.platformEvent`
/// give. Positions are in pixels, as MotionEvent's are: from the element's corner in an interop filter, else from the ComposeView's.
/// Unlike Android's object it isn't recycled, so it may be kept.
public struct PlatformTouchEvent {
    public static let ACTION_DOWN = 0, ACTION_UP = 1, ACTION_MOVE = 2, ACTION_CANCEL = 3, ACTION_OUTSIDE = 4
    public static let ACTION_POINTER_DOWN = 5, ACTION_POINTER_UP = 6, ACTION_HOVER_MOVE = 7, ACTION_SCROLL = 8
    public static let ACTION_HOVER_ENTER = 9, ACTION_HOVER_EXIT = 10
    public static let TOOL_TYPE_UNKNOWN = 0, TOOL_TYPE_FINGER = 1, TOOL_TYPE_STYLUS = 2, TOOL_TYPE_MOUSE = 3, TOOL_TYPE_ERASER = 4

    public struct Pointer {
        public let id: Int
        public fileprivate(set) var x: CGFloat, y: CGFloat
        public let pressure: CGFloat
        public let toolType: Int
    }

    public fileprivate(set) var actionMasked: Int
    public let actionIndex: Int
    public fileprivate(set) var pointers: [Pointer]
    public let eventTime: Int64, downTime: Int64
    public let metaState: Int, buttonState: Int
    /// From the pointers' positions to the ComposeView's, in pixels.
    private var offset = CGPoint.zero

    init(actionMasked: Int, actionIndex: Int = 0, pointers: [Pointer], eventTime: Int64, downTime: Int64, metaState: Int = 0, buttonState: Int = 0) {
        self.actionMasked = actionMasked; self.actionIndex = actionIndex; self.pointers = pointers
        self.eventTime = eventTime; self.downTime = downTime; self.metaState = metaState; self.buttonState = buttonState
    }

    public var action: Int { actionMasked | actionIndex << 8 }
    public var pointerCount: Int { pointers.count }
    public var x: CGFloat { pointers.first?.x ?? 0 }
    public var y: CGFloat { pointers.first?.y ?? 0 }
    public var pressure: CGFloat { pointers.first?.pressure ?? 0 }
    public func getX(_ index: Int = 0) -> CGFloat { pointers[index].x }
    public func getY(_ index: Int = 0) -> CGFloat { pointers[index].y }
    public func getPressure(_ index: Int = 0) -> CGFloat { pointers[index].pressure }
    public func getPointerId(_ index: Int) -> Int { pointers[index].id }
    public func getToolType(_ index: Int) -> Int { pointers[index].toolType }
    public func findPointerIndex(_ pointerId: Int) -> Int { pointers.firstIndex { $0.id == pointerId } ?? -1 }

    #if os(Android)
    /// Android's own MotionEvent with the same positions, to hand on to a view. Only while this event is being handled; else nil.
    public func motionEvent() -> JavaObject? {
        JavaObject.call("dev.swiftmultiplatform.Bridge", "motionEvent", .long(eventTime), .float(Float(-offset.x)), .float(Float(-offset.y)), .bool(actionMasked == Self.ACTION_CANCEL)).object
    }
    #endif

    /// A mouse with no button down.
    static func mouse(_ action: Int, at p: CGPoint, uptime: Int64, toolType: Int = TOOL_TYPE_MOUSE) -> PlatformTouchEvent {
        PlatformTouchEvent(actionMasked: action, pointers: [.init(id: 0, x: p.x * PixelGrid.scale, y: p.y * PixelGrid.scale, pressure: 0, toolType: toolType)], eventTime: uptime, downTime: uptime)
    }

    /// Seen from `by`, in pixels, and as a cancel if `cancel` (PointerEvent.toMotionEventScope).
    func offsetLocation(_ by: CGPoint, cancel: Bool) -> PlatformTouchEvent {
        var e = self
        e.offset = CGPoint(x: offset.x + by.x, y: offset.y + by.y)
        for i in e.pointers.indices { e.pointers[i].x -= by.x; e.pointers[i].y -= by.y }
        if cancel { e.actionMasked = Self.ACTION_CANCEL }
        return e
    }
}

extension PointerEvent {
    /// Calls `block` with the event's MotionEvent as seen from `offset`, the element's corner in pixels.
    func toMotionEventScope(_ offset: CGPoint, _ block: (PlatformTouchEvent) -> Void) {
        if let platformEvent { block(platformEvent.offsetLocation(offset, cancel: false)) }
    }
    func toCancelMotionEventScope(_ offset: CGPoint, _ block: (PlatformTouchEvent) -> Void) {
        if let platformEvent { block(platformEvent.offsetLocation(offset, cancel: true)) } else { emptyCancelMotionEventScope(block: block) }
    }
}

func emptyCancelMotionEventScope(nowMillis: Int64 = Int64(CACurrentMediaTime() * 1000), block: (PlatformTouchEvent) -> Void) {
    block(PlatformTouchEvent(actionMasked: PlatformTouchEvent.ACTION_CANCEL, pointers: [.init(id: 0, x: 0, y: 0, pressure: 0, toolType: 0)], eventTime: nowMillis, downTime: nowMillis))
}
#endif
