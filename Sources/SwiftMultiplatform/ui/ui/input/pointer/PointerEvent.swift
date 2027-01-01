/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
import simd
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.ui.input.pointer: PointerEvent, PointerInputChange, passes, PointerInputModifierNode.

public struct PointerId: Hashable, CustomStringConvertible {
    public let value: Int
    public var description: String { "PointerId(\(value))" }
}

public enum PointerType: Equatable {
    case touch, mouse, stylus, eraser, unknown
    public static let Touch = PointerType.touch, Mouse = PointerType.mouse, Stylus = PointerType.stylus
}

public enum PointerEventType: Equatable {
    case press, release, move, enter, exit, scroll, unknown
    /// A trackpad's two-finger swipe and pinch: one pointer at the cursor, with `panOffset` or `scaleFactor`.
    case panStart, panMove, panEnd, scaleStart, scaleChange, scaleEnd
    public static let Press = PointerEventType.press, Release = PointerEventType.release, Move = PointerEventType.move
    public static let Enter = PointerEventType.enter, Exit = PointerEventType.exit, Scroll = PointerEventType.scroll
    public static let PanStart = PointerEventType.panStart, PanMove = PointerEventType.panMove, PanEnd = PointerEventType.panEnd
    public static let ScaleStart = PointerEventType.scaleStart, ScaleChange = PointerEventType.scaleChange, ScaleEnd = PointerEventType.scaleEnd
}

/// Compose's three dispatch passes: Initial (ancestors first), Main (descendants first), Final (ancestors first).
public enum PointerEventPass: Equatable {
    case initial, main, final
    public static let Initial = PointerEventPass.initial, Main = PointerEventPass.main, Final = PointerEventPass.final
}

final class ConsumedFlag {
    var value = false
    /// A handler waits for a long press from this down: a context menu around it leaves the press to it.
    var longPressWaits = false
}

/// Compose's HistoricalChange: where a pointer was between the last event and this one. Android batches the screen's samples into one
/// event a frame; on Apple's systems the list is empty.
public struct HistoricalChange: Equatable, CustomStringConvertible {
    public let uptimeMillis: Int64
    public private(set) var position: CGPoint
    public let scaleFactor: CGFloat
    public let panOffset: CGPoint
    /// Compose's originalEventPosition: in the ComposeView.
    private(set) var rootPosition: CGPoint

    public init(uptimeMillis: Int64, position: CGPoint, scaleFactor: CGFloat = 1, panOffset: CGPoint = .zero) {
        self.uptimeMillis = uptimeMillis; self.position = position; self.scaleFactor = scaleFactor; self.panOffset = panOffset
        rootPosition = position
    }
    func local(_ map: (CGPoint) -> CGPoint) -> HistoricalChange {
        var c = self
        c.position = map(rootPosition)
        return c
    }
    public var description: String {
        "HistoricalChange(uptimeMillis=\(uptimeMillis), position=\(position), scaleFactor=\(scaleFactor), panOffset=\(panOffset))"
    }
}

/// One pointer's change (Compose's PointerInputChange). Every handler gets its own copy in its local
/// coordinates; consumption is shared, so `consume()` is visible to the handlers that run after.
public final class PointerInputChange {
    public let id: PointerId
    public let uptimeMillis: Int64
    public let position: CGPoint
    public let pressed: Bool
    public let pressure: CGFloat
    public let previousUptimeMillis: Int64
    public let previousPosition: CGPoint
    public let previousPressed: Bool
    public let type: PointerType
    public let scrollDelta: CGPoint
    /// How far a trackpad swipe moved (the way the content goes), and how much a pinch scaled, since the last event.
    public internal(set) var panOffset = CGPoint.zero
    public internal(set) var scaleFactor: CGFloat = 1
    /// Apple Pencil: angle from the screen (radians, π/2 = perpendicular) and direction (radians).
    public let altitudeAngle: CGFloat?
    public let azimuthAngle: CGFloat?
    /// Apple Pencil Pro barrel roll (radians; iOS 17.5+), nil for other pointers.
    public internal(set) var rollAngle: CGFloat? = nil
    /// The samples before this one that came with the same event, oldest first.
    public internal(set) var historical: [HistoricalChange] = []
    let consumed: ConsumedFlag
    private(set) var rootPosition: CGPoint
    private(set) var rootPreviousPosition: CGPoint

    init(id: PointerId, uptimeMillis: Int64, position: CGPoint, pressed: Bool, pressure: CGFloat,
         previousUptimeMillis: Int64, previousPosition: CGPoint, previousPressed: Bool, type: PointerType,
         scrollDelta: CGPoint = .zero, altitudeAngle: CGFloat? = nil, azimuthAngle: CGFloat? = nil,
         consumed: ConsumedFlag = ConsumedFlag()) {
        self.id = id; self.uptimeMillis = uptimeMillis; self.position = position; self.pressed = pressed
        self.pressure = pressure; self.previousUptimeMillis = previousUptimeMillis
        self.previousPosition = previousPosition; self.previousPressed = previousPressed; self.type = type
        self.scrollDelta = scrollDelta; self.altitudeAngle = altitudeAngle; self.azimuthAngle = azimuthAngle
        self.consumed = consumed
        rootPosition = position; rootPreviousPosition = previousPosition
    }

    /// Compose's public constructor.
    public convenience init(id: PointerId, uptimeMillis: Int64, position: CGPoint, pressed: Bool, pressure: CGFloat = 1,
                            previousUptimeMillis: Int64, previousPosition: CGPoint, previousPressed: Bool, isInitiallyConsumed: Bool,
                            type: PointerType = .touch, scrollDelta: CGPoint = .zero, scaleFactor: CGFloat = 1, panOffset: CGPoint = .zero) {
        let flag = ConsumedFlag(); flag.value = isInitiallyConsumed
        self.init(id: id, uptimeMillis: uptimeMillis, position: position, pressed: pressed, pressure: pressure,
                  previousUptimeMillis: previousUptimeMillis, previousPosition: previousPosition, previousPressed: previousPressed,
                  type: type, scrollDelta: scrollDelta, consumed: flag)
        self.scaleFactor = scaleFactor; self.panOffset = panOffset
    }

    /// Compose's `copy`: the same pointer with other values. Consuming the copy consumes this change.
    public func copy(id: PointerId? = nil, currentTime: Int64? = nil, currentPosition: CGPoint? = nil, currentPressed: Bool? = nil,
                     pressure: CGFloat? = nil, previousTime: Int64? = nil, previousPosition: CGPoint? = nil, previousPressed: Bool? = nil,
                     type: PointerType? = nil, historical: [HistoricalChange]? = nil, scrollDelta: CGPoint? = nil,
                     scaleFactor: CGFloat? = nil, panOffset: CGPoint? = nil) -> PointerInputChange {
        let position = currentPosition ?? self.position, before = previousPosition ?? self.previousPosition
        let c = PointerInputChange(id: id ?? self.id, uptimeMillis: currentTime ?? uptimeMillis, position: position,
                                   pressed: currentPressed ?? pressed, pressure: pressure ?? self.pressure,
                                   previousUptimeMillis: previousTime ?? previousUptimeMillis, previousPosition: before,
                                   previousPressed: previousPressed ?? self.previousPressed, type: type ?? self.type,
                                   scrollDelta: scrollDelta ?? self.scrollDelta, altitudeAngle: altitudeAngle, azimuthAngle: azimuthAngle,
                                   consumed: consumed)
        // A handler's copy is in its own coordinates; what another handler reads of it starts from the ComposeView's.
        c.rootPosition = CGPoint(x: rootPosition.x + position.x - self.position.x, y: rootPosition.y + position.y - self.position.y)
        c.rootPreviousPosition = CGPoint(x: rootPreviousPosition.x + before.x - self.previousPosition.x,
                                         y: rootPreviousPosition.y + before.y - self.previousPosition.y)
        c.historical = historical ?? self.historical
        c.scaleFactor = scaleFactor ?? self.scaleFactor; c.panOffset = panOffset ?? self.panOffset; c.rollAngle = rollAngle
        return c
    }

    private init(_ c: PointerInputChange, position: CGPoint, previousPosition: CGPoint) {
        id = c.id; uptimeMillis = c.uptimeMillis; self.position = position; pressed = c.pressed
        pressure = c.pressure; previousUptimeMillis = c.previousUptimeMillis; self.previousPosition = previousPosition
        previousPressed = c.previousPressed; type = c.type; scrollDelta = c.scrollDelta
        panOffset = c.panOffset; scaleFactor = c.scaleFactor
        altitudeAngle = c.altitudeAngle; azimuthAngle = c.azimuthAngle; rollAngle = c.rollAngle; consumed = c.consumed
        rootPosition = c.rootPosition; rootPreviousPosition = c.rootPreviousPosition
    }

    func local(_ map: (CGPoint) -> CGPoint) -> PointerInputChange {
        let c = PointerInputChange(self, position: map(rootPosition), previousPosition: map(rootPreviousPosition))
        if !historical.isEmpty { c.historical = historical.map { $0.local(map) } }
        return c
    }

    public var isConsumed: Bool { consumed.value }
    public func consume() { consumed.value = true }
    package var longPressWaits: Bool { get { consumed.longPressWaits } set { consumed.longPressWaits = newValue } }

    public var changedToDown: Bool { !isConsumed && !previousPressed && pressed }
    public var changedToDownIgnoreConsumed: Bool { !previousPressed && pressed }
    public var changedToUp: Bool { !isConsumed && previousPressed && !pressed }
    public var changedToUpIgnoreConsumed: Bool { previousPressed && !pressed }
    public func positionChange() -> CGPoint { isConsumed ? .zero : positionChangeIgnoreConsumed() }
    public func positionChangeIgnoreConsumed() -> CGPoint {
        CGPoint(x: position.x - previousPosition.x, y: position.y - previousPosition.y)
    }
    public func positionChanged() -> Bool { positionChange() != .zero }
    public func positionChangedIgnoreConsumed() -> Bool { positionChangeIgnoreConsumed() != .zero }
    /// The padding counts for fingers only: a mouse and a pen are exact.
    public func isOutOfBounds(_ size: CGSize, extendedTouchPadding: CGSize = .zero) -> Bool {
        let e = type == .touch ? extendedTouchPadding : .zero
        return position.x < -e.width || position.x > size.width + e.width || position.y < -e.height || position.y > size.height + e.height
    }
}

public extension VelocityTracker {
    /// Compose's `addPointerInputChange`: a press starts anew, and one that was held still for 40 ms before it is let go has no speed.
    func addPointerInputChange(_ event: PointerInputChange, offset: CGPoint = .zero) {
        if event.changedToDownIgnoreConsumed { resetTracking() }
        if !event.changedToUpIgnoreConsumed {
            for h in event.historical {
                addPosition(timeMillis: Double(h.uptimeMillis), position: CGPoint(x: h.rootPosition.x + offset.x, y: h.rootPosition.y + offset.y))
            }
            addPosition(timeMillis: Double(event.uptimeMillis), position: CGPoint(x: event.rootPosition.x + offset.x, y: event.rootPosition.y + offset.y))
        } else if event.uptimeMillis - lastMove > 40 { resetTracking() }
        lastMove = event.uptimeMillis
    }
}

#if !(os(Android) || os(Linux))
/// Raw UIKit input behind a pointer event (Compose's `motionEvent` on Android), for interop filters. Android's is in PointerInteropUtils.
public struct PlatformTouchEvent {
    public let touches: [UITouch]
    public let event: UIEvent?
    public let phase: UITouch.Phase
}
#endif

/// Compose's PointerButtons: the mouse buttons that are down. Empty for fingers and pencils.
public struct PointerButtons: Hashable {
    public let packedValue: Int
    public init(packedValue: Int = 0) { self.packedValue = packedValue }
    public var isPrimaryPressed: Bool { packedValue & 1 != 0 }
    public var isSecondaryPressed: Bool { packedValue & 2 != 0 }
    public var isTertiaryPressed: Bool { packedValue & 4 != 0 }
    public var isBackPressed: Bool { packedValue & 8 != 0 }
    public var isForwardPressed: Bool { packedValue & 16 != 0 }
    public var areAnyPressed: Bool { packedValue != 0 }
    public func isPressed(_ buttonIndex: Int) -> Bool {
        precondition(buttonIndex >= 0 && buttonIndex < Int.bitWidth, "Invalid button index: \(buttonIndex)")
        return packedValue & (1 << buttonIndex) != 0
    }
    /// -1: none.
    public func indexOfFirstPressed() -> Int { packedValue == 0 ? -1 : packedValue.trailingZeroBitCount }
    public func indexOfLastPressed() -> Int { packedValue == 0 ? -1 : Int.bitWidth - 1 - packedValue.leadingZeroBitCount }
}

/// The keys held during an event: Android's meta state, on Apple made from UIKit's flags.
public struct PointerKeyboardModifiers: Hashable {
    let packedValue: Int
    public init(packedValue: Int = 0) { self.packedValue = packedValue }
    public var isShiftPressed: Bool { packedValue & 0x1 != 0 }
    public var isAltPressed: Bool { packedValue & 0x2 != 0 }
    public var isSymPressed: Bool { packedValue & 0x4 != 0 }
    public var isFunctionPressed: Bool { packedValue & 0x8 != 0 }
    /// The Alt key on the right.
    public var isAltGraphPressed: Bool { packedValue & 0x20 != 0 }
    public var isCtrlPressed: Bool { packedValue & 0x1000 != 0 }
    public var isMetaPressed: Bool { packedValue & 0x10000 != 0 }
    public var isCapsLockOn: Bool { packedValue & 0x100000 != 0 }
    public var isNumLockOn: Bool { packedValue & 0x200000 != 0 }
    public var isScrollLockOn: Bool { packedValue & 0x400000 != 0 }
    #if canImport(UIKit)
    init(_ f: UIKeyModifierFlags) {
        packedValue = (f.contains(.shift) ? 0x1 : 0) | (f.contains(.alternate) ? 0x2 : 0) | (f.contains(.control) ? 0x1000 : 0)
            | (f.contains(.command) ? 0x10000 : 0) | (f.contains(.alphaShift) ? 0x100000 : 0)
    }
    #endif
    /// Compose's GlobalKeyboardModifiers: of the last key or pointer event.
    static let global = mutableStateOf(PointerKeyboardModifiers())
    static func hold(_ m: PointerKeyboardModifiers) { if global.untrackedValue != m { global.value = m } }
}

public struct PointerEvent {
    public let changes: [PointerInputChange]
    public let type: PointerEventType
    public let platformEvent: PlatformTouchEvent?
    /// The mouse buttons that are down during this event (none on the release of the last one).
    public let buttons: PointerButtons
    /// The keys held during this event.
    public let keyboardModifiers = PointerKeyboardModifiers.global.untrackedValue
    #if os(Android) || os(Linux)
    /// MotionEvent.CLASSIFICATION_*: none, ambiguous gesture, deep press, two-finger swipe, pinch.
    public let classification = PointerEvent.currentClassification
    #endif
    #if os(Android)
    /// Android's own MotionEvent, at this handler's place; only while the event is being handled.
    public var motionEvent: JavaObject? { platformEvent?.motionEvent() }
    #endif
    init(changes: [PointerInputChange], type: PointerEventType, platformEvent: PlatformTouchEvent? = nil, buttons: PointerButtons = PointerButtons()) {
        self.changes = changes; self.type = type; self.platformEvent = platformEvent; self.buttons = buttons
    }
    /// Pressed hard: a long press at once (Android's CLASSIFICATION_DEEP_PRESS).
    var isDeepPress: Bool { PointerEvent.currentClassification == 2 }      // MotionEvent.CLASSIFICATION_DEEP_PRESS
    /// Android's MotionEvent.getClassification of the touch being handled; 0 elsewhere.
    static var currentClassification = 0
    /// A mouse press without the primary button: not a first down, so it neither clicks nor drags.
    var isSecondaryOnly: Bool { buttons.areAnyPressed && !buttons.isPrimaryPressed && changes.allSatisfy { $0.type == .mouse } }
}

/// Compose's PointerInputModifierNode. `onTap(at:)` is the earlier tap-only hook, still honoured.
public protocol PointerInputModifierNode: ModifierNode {
    func onPointerEvent(_ event: PointerEvent, pass: PointerEventPass, bounds: CGSize)
    func onCancelPointerInput()
    /// Return true to consume the tap (legacy).
    func onTap(at point: CGPoint) -> Bool
    /// Receive events that land on siblings drawn below this node too.
    var sharePointerInputWithSiblings: Bool { get }
    /// How far outside the bounds a pen still reaches this node.
    var touchBoundsExpansion: TouchBoundsExpansion { get }
    /// Whether a touch outside this node that lands on a child of it (one that lies past the edge) comes here too.
    var interceptOutOfBoundsChildEvents: Bool { get }
    /// The touch slop, the timeouts or the like changed.
    func onViewConfigurationChange()
}

public extension PointerInputModifierNode {
    var touchBoundsExpansion: TouchBoundsExpansion { .None }
    var interceptOutOfBoundsChildEvents: Bool { false }
    func onViewConfigurationChange() { onCancelPointerInput() }
    func onPointerEvent(_ event: PointerEvent, pass: PointerEventPass, bounds: CGSize) {}
    func onCancelPointerInput() {}
    func onTap(at point: CGPoint) -> Bool { false }
    var sharePointerInputWithSiblings: Bool { false }
}

/// Compose's `PointerIcon` → iPad pointer / Mac cursor styles.
public enum PointerIcon: Equatable {
    case `default`, hand, text, crosshair
    #if os(Android) || os(Linux)
    /// One of android.view.PointerIcon's types, such as 1021 (TYPE_GRABBING).
    case type(Int)
    #endif
    public static let Default = PointerIcon.default, Hand = PointerIcon.hand, Text = PointerIcon.text
    public static let Crosshair = PointerIcon.crosshair
}

#if os(Android)   // Android only
public extension PointerIcon {
    /// Compose's `PointerIcon(pointerIcon:)`: an android.view.PointerIcon object, for example one made from a bitmap.
    init(_ pointerIcon: JavaObject) {
        let n = JavaObject.call("dev.swiftmultiplatform.ui.input.pointer.PointerIcons", "add", .object(pointerIcon)).int
        self = n.map { .type($0) } ?? .default
    }
}
#endif

// MARK: - Hit path

/// One handler on a pointer's hit path.
struct TargetKey: Hashable { let object: ObjectIdentifier; let index: Int }

package final class PointerTarget {
    enum Kind {
        case node(PointerInputModifierNode)
        case clickable(Callback, enabled: Bool)
        case tap(Lambda<(CGPoint) -> Void>)
        case interop(Lambda<(PlatformTouchEvent) -> Bool>)
    }
    @WeakNode package var layoutNode: LayoutNode?
    /// Where the handler stands among the node's elements. A press can put another one before it, such as a shadow that was not there.
    package var index: Int { if !stands(at: place) { find() }; return place }
    private var place: Int
    let kind: Kind
    var pressed = false
    /// Whether the mouse that is held was over it at the last event (HitPathTracker's `wasIn`).
    var wasIn = true
    /// Held, but the pointer went off it: on Apple's systems it is pressed again when it comes back, as their buttons are. In
    /// Compose leaving ends it for good.
    private var left = false

    init(_ node: LayoutNode, _ index: Int, _ kind: Kind) {
        layoutNode = node; place = index; self.kind = kind
        switch kind {
        case .node(let n): key = TargetKey(object: ObjectIdentifier(n), index: -1)
        default: key = TargetKey(object: ObjectIdentifier(node), index: index)
        }
    }
    /// Identity of the handler (stable across pointers' hit paths).
    let key: TargetKey
    /// Stands at the root of the dispatcher's tree; it has no handler.
    static var none: PointerTarget { PointerTarget(root: ()) }
    private init(root: Void) { place = -1; kind = .tap(Lambda { _ in }); key = TargetKey(object: ObjectIdentifier(PointerTarget.self), index: -1) }

    var identity: ObjectIdentifier {
        if case .node(let n) = kind { return ObjectIdentifier(n) }
        return ObjectIdentifier(self)
    }

    /// Still in the content: what has left gets no more events.
    var isAttached: Bool {
        if case .node(let n) = kind { return n.isAttached }
        return layoutNode?.rootOwner != nil && stands(at: index)
    }

    private func stands(at k: Int) -> Bool {
        guard let n = layoutNode, n.modifier.elements.indices.contains(k) else { return false }
        switch (kind, n.modifier.elements[k]) {
        case let (.clickable(cb, _), .clickable(now, _, _, _)): return cb === now
        case (.tap, .onTap), (.interop, .pointerInteropFilter): return true
        case let (.node(m), .node): return n.slots[k]?.custom?.anyFlattened { $0 === m } == true
        default: return false
        }
    }
    /// Stays where it was when the handler is gone.
    private func find() {
        guard let n = layoutNode, let k = n.modifier.elements.indices.first(where: stands) else { return }
        place = k
    }

    func localPoint(_ p: CGPoint) -> CGPoint {
        guard let n = layoutNode else { return p }
        let m = n.mapThroughLayers(p, upTo: index)
        let r = n.elementRect(index)
        return CGPoint(x: m.x - r.minX, y: m.y - r.minY)
    }

    var bounds: CGSize { layoutNode?.elementRect(index).size ?? .zero }

    func dispatch(_ event: PointerEvent, _ pass: PointerEventPass) { dispatch(local: localized(event), bounds: nil, pass) }

    /// The event in this handler's coordinates, its consumption shared.
    func localized(_ event: PointerEvent) -> PointerEvent {
        PointerEvent(changes: event.changes.map { $0.local(localPoint) }, type: event.type,
                     platformEvent: event.platformEvent, buttons: event.buttons)
    }

    func dispatch(local: PointerEvent, bounds made: CGSize?, _ pass: PointerEventPass) {
        switch kind {
        case .node(let n):
            n.onPointerEvent(local, pass: pass, bounds: made ?? bounds)
        case let .clickable(cb, enabled):
            if pass == .final { cancelIfTaken(local) { cb.setPressed(false, cancelled: true) } }
            guard enabled, pass == .main else { return }
            clickable(local) { cb() } press: { p, cancelled, pos in cb.setPressed(p, cancelled: cancelled, at: pos) }
        case .tap(let l):
            if pass == .final { cancelIfTaken(local) {} }
            guard pass == .main else { return }
            clickable(local) { [weak self] in
                guard let self, let c = local.changes.first else { return }
                l.fn(c.position)
                _ = self
            } press: { _, _, _ in }
        case .interop(let l):
            guard pass == .main, let raw = local.platformEvent else { return }
            if l.fn(raw) { for c in local.changes { c.consume() } }
        }
    }

    /// Compose's clickable: press on an unconsumed down, click on an unconsumed up inside the bounds,
    /// cancel when someone else consumed the gesture (scrolling) or the pointer left.
    private func clickable(_ e: PointerEvent, click: () -> Void, press: (Bool, Bool, CGPoint) -> Void) {
        guard let c = e.changes.first else { return }
        if c.changedToDown {
            if e.isSecondaryOnly { return }
            c.consume()
            pressed = true; left = false
            press(true, false, c.position)
        } else if Self.isUp(e) {
            #if os(Android) || os(Linux)
            let fire = pressed && !c.isConsumed      // Compose clicks on any up of a press that was not cancelled
            #else
            let fire = pressed && !c.isConsumed && !c.isOutOfBounds(bounds, extendedTouchPadding: reach(c))
            #endif
            if pressed { press(false, !fire, c.position) }
            pressed = false; left = false
            if fire { c.consume(); click() }
        } else if pressed {
            if e.changes.contains(where: { $0.isConsumed || $0.isOutOfBounds(bounds, extendedTouchPadding: reach($0)) }) {
                pressed = false
                #if !(os(Android) || os(Linux))
                left = !c.isConsumed
                #endif
                press(false, true, c.position)
            }
        } else if left {
            if c.isConsumed { left = false } else if !c.isOutOfBounds(bounds, extendedTouchPadding: reach(c)) {
                left = false; pressed = true
                press(true, false, c.position)
            }
        }
    }

    private static func isUp(_ e: PointerEvent) -> Bool {
        #if os(Android) || os(Linux)
        return e.changes.allSatisfy(\.changedToUpIgnoreConsumed)      // with two fingers on it, when the last one lifts
        #else
        return e.changes.first?.changedToUpIgnoreConsumed == true
        #endif
    }

    private lazy var least = layoutNode.map { LocalViewConfiguration.value(in: $0.compositionLocals).minimumTouchTargetSize } ?? ViewConfiguration().minimumTouchTargetSize
    /// How far beside it a finger may be (Compose's extendedTouchPadding; on Apple's systems at least 16 pt).
    private func reach(_ c: PointerInputChange) -> CGSize {
        guard c.type != .mouse else { return .zero }
        let least = self.least, b = bounds
        #if os(Android) || os(Linux)
        let floor: CGFloat = 0
        #else
        let floor: CGFloat = 16
        #endif
        return CGSize(width: max(floor, (least.width - b.width) / 2), height: max(floor, (least.height - b.height) / 2))
    }

    /// A parent handles a move after this one and may take it for a drag: no click then (the Final pass in Compose's
    /// waitForUpOrCancellation).
    private func cancelIfTaken(_ e: PointerEvent, _ cancelled: () -> Void) {
        guard pressed || left, let c = e.changes.first, c.pressed, c.previousPressed, c.isConsumed else { return }
        left = false
        guard pressed else { return }
        pressed = false
        cancelled()
    }

    func cancel() {
        switch kind {
        case .node(let n): n.onCancelPointerInput()
        case .clickable(let cb, _): if pressed { cb.setPressed(false, cancelled: true) }
        default: break
        }
        pressed = false; left = false
    }
}

/// The nodes below the start of a hit path that have handlers there, and whether these share the touch with their siblings.
package final class HitMemo { var shares: [ObjectIdentifier: Bool] = [:] }

extension LayoutNode {
    /// Maps a root point into the space inside the graphics layers of elements before `k`
    /// (hit testing through translation, scale and rotation).
    package func mapThroughLayers(_ p: CGPoint, upTo k: Int) -> CGPoint {
        var q = p
        var i = 0
        let elems = modifier.elements
        while i < min(k, elems.count) {
            let transforms = elems[i].isLayer || slots[i]?.placed == true
            if transforms, let layer = slots[i]?.layer {
                q = layer.untransform(q)
            }
            i += 1
        }
        return q
    }

    /// Pointer handlers hit at `p`, outermost first (the hit path).
    /// `memo` takes down which nodes inside have some.
    package func pointerHitPath(_ p: CGPoint, pen: Bool = false, memo: HitMemo? = nil) -> [PointerTarget] {
        if transformLayer?.props.clip == true, !frame.contains(p) { return [] }
        let base = transformLayer.map { $0.untransform(p) } ?? p
        if transformLayer?.clipsOut(base) == true { return [] }
        var own: [PointerTarget] = []
        let elems = modifier.elements
        var shared = false, speculative: Set<Int> = []       // places in `own` that count only when something inside is hit
        for k in 0..<elems.count where k <= unplacedAt ?? .max {
            let q = mapThroughLayers(base, upTo: k)
            if elems[k].isLayer, let l = slots[k]?.layer, !l.takes(l.untransform(q)) { return Self.settled(own, speculative) }
            guard elementRect(k).contains(q) else {
                if case .node = elems[k] {
                    for case let pn as PointerInputModifierNode in slots[k]?.custom?.flattened ?? [] {
                        if pen, pn.touchBoundsExpansion.expanded(elementRect(k), layoutDirection).contains(q) { own.append(PointerTarget(self, k, .node(pn))) }
                        else if pn.interceptOutOfBoundsChildEvents { speculative.insert(own.count); own.append(PointerTarget(self, k, .node(pn))) }
                    }
                }
                continue
            }
            switch elems[k] {
            case let .clickable(cb, enabled, _, _):
                own.append(PointerTarget(self, k, .clickable(cb, enabled: enabled)))
            case .onTap(let l):
                own.append(PointerTarget(self, k, .tap(l)))
            case .pointerInteropFilter(let l):
                own.append(PointerTarget(self, k, .interop(l)))
            case .node:
                for m in slots[k]?.custom?.flattened ?? [] {
                    if let pn = m as? PointerInputModifierNode {
                        own.append(PointerTarget(self, k, .node(pn)))
                        if pn.sharePointerInputWithSiblings { shared = true }
                    }
                }
            default: break
            }
        }
        let inner = mapThroughLayers(base, upTo: elems.count)
        var result = own
        for ch in drawOrder.reversed() {
            let sub = ch.pointerHitPath(inner, pen: pen, memo: memo)
            if !sub.isEmpty {
                result += sub
                let subShares = sub.contains { if case .node(let n) = $0.kind { return n.sharePointerInputWithSiblings } else { return false } }
                memo?.shares[ObjectIdentifier(ch)] = subShares
                if !shared && !subShares { break }
            }
        }
        return Self.settled(result, speculative)
    }
    /// Without the last ones of those that wait for something inside them to be hit.
    private static func settled(_ path: [PointerTarget], _ speculative: Set<Int>) -> [PointerTarget] {
        var n = path.count
        while n > 0, speculative.contains(n - 1) { n -= 1 }
        return n == path.count ? path : Array(path.prefix(n))
    }

    /// The nearest handler that is smaller than a finger's least target and has `p` just beside it (HitTestResult.hitInMinimumTouchTarget).
    /// `inside`: only what is within this node, the innermost one that is touched directly.
    func nearbyTarget(_ p: CGPoint, inside: LayoutNode?, active: Bool = false) -> (path: [PointerTarget], distance: CGFloat)? {
        let active = active || inside == nil
        let elems = modifier.elements
        let base = transformLayer.map { $0.untransform(p) } ?? p
        var cut = transformLayer?.props.clip == true && !frame.contains(p) || transformLayer?.clipsOut(base) == true
        if active, !elems.isEmpty {
            let least = LocalViewConfiguration.value(in: compositionLocals).minimumTouchTargetSize
            var own: [PointerTarget] = [], nearest = CGFloat.infinity
            for k in 0..<elems.count where k <= unplacedAt ?? .max {
                let q = mapThroughLayers(base, upTo: k)
                if elems[k].isLayer, let l = slots[k]?.layer, !l.takes(l.untransform(q)) { cut = true }
                let r = elementRect(k)
                guard r.width < least.width || r.height < least.height, r.width > 0, r.height > 0, cut || !r.contains(q) else { continue }
                let dx = max(r.minX - q.x, q.x - r.maxX, 0), dy = max(r.minY - q.y, q.y - r.maxY, 0)
                guard dx <= max(0, (least.width - r.width) / 2), dy <= max(0, (least.height - r.height) / 2) else { continue }
                let before = own.count
                switch elems[k] {
                case let .clickable(cb, enabled, _, _) where enabled: own.append(PointerTarget(self, k, .clickable(cb, enabled: enabled)))
                case .onTap(let l): own.append(PointerTarget(self, k, .tap(l)))
                case .node:
                    for case let pn as PointerInputModifierNode in slots[k]?.custom?.flattened ?? [] { own.append(PointerTarget(self, k, .node(pn))) }
                default: break
                }
                if own.count > before { nearest = min(nearest, dx * dx + dy * dy) }
            }
            if !own.isEmpty { return (own, nearest) }
        }
        if cut { return nil }
        let inner = mapThroughLayers(base, upTo: elems.count)
        var best: (path: [PointerTarget], distance: CGFloat)?
        for ch in drawOrder.reversed() {
            if let r = ch.nearbyTarget(inner, inside: inside, active: active || inside === self), r.distance < best?.distance ?? .infinity { best = r }
        }
        return best
    }

    /// The outermost icon that is shown for everything inside too.
    private func overridingIcon(at p: CGPoint) -> (PointerIcon, CGRect)? {
        guard modifier.kinds.contains(.node) else { return nil }
        for k in modifier.elements.indices {
            for m in slots[k]?.custom?.flattened ?? [] {
                if let h = m as? PointerHoverIconNode, h.overrideDescendants, elementRect(k).contains(mapThroughLayers(p, upTo: k)) { return (h.icon, elementRect(k)) }
            }
        }
        return nil
    }

#if os(Android) || os(Linux)
    /// Hover icon of the deepest element under `p`. Compose's clickable sets no hand on Android.
    func pointerIcon(at p: CGPoint) -> (PointerIcon, CGRect)? {
        if transformLayer?.props.clip == true, !frame.contains(p) { return nil }
        if let r = overridingIcon(at: p) { return r }
        let inner = mapThroughLayers(p, upTo: modifier.elements.count)
        for ch in drawOrder.reversed() { if let r = ch.pointerIcon(at: inner) { return r } }
        for k in stride(from: modifier.elements.count - 1, through: 0, by: -1) {
            let q = mapThroughLayers(p, upTo: k)
            guard elementRect(k).contains(q) else { continue }
            for m in slots[k]?.custom?.flattened ?? [] {
                if let h = m as? PointerHoverIconNode { return (h.icon, elementRect(k)) }
            }
        }
        return nil
    }

    /// The icon for a pen that hovers at `p` (`stylusHoverIcon`): the deepest, or an outer one that overrides.
    func stylusHoverIcon(at p: CGPoint) -> PointerIcon? {
        if transformLayer?.props.clip == true, !frame.contains(p) { return nil }
        func nodes(_ k: Int) -> [StylusHoverIconNode] {
            (slots[k]?.custom?.flattened ?? []).compactMap { m in
                (m as? StylusHoverIconNode).flatMap { $0.touchBoundsExpansion.expanded(elementRect(k), layoutDirection).contains(mapThroughLayers(p, upTo: k)) ? $0 : nil }
            }
        }
        let own = modifier.kinds.contains(.node)
        if own { for k in modifier.elements.indices { if let n = nodes(k).first(where: \.overrideDescendants) { return n.icon } } }
        let inner = mapThroughLayers(p, upTo: modifier.elements.count)
        for ch in drawOrder.reversed() { if let i = ch.stylusHoverIcon(at: inner) { return i } }
        if own { for k in modifier.elements.indices.reversed() { if let n = nodes(k).last { return n.icon } } }
        return nil
    }
#else
    /// Hover icon of the deepest element under `p`.
    func pointerIcon(at p: CGPoint) -> (PointerIcon, CGRect)? { hoverTarget(at: p).map { ($0.icon, $0.rect) } }

    /// What the pointer is over: the frontmost node with a `hoverEffect`, a pointer icon or a click.
    func hoverTarget(at p: CGPoint) -> HoverTarget? {
        if transformLayer?.props.clip == true, !frame.contains(p) { return nil }
        // `hoverEffectDisabled` covers this node and what is inside.
        for k in modifier.elements.indices where (slots[k]?.custom?.flattened ?? []).contains(where: { ($0 as? HoverEffectNode)?.disabled == true }) {
            if elementRect(k).contains(mapThroughLayers(p, upTo: k)) { return nil }
        }
        if let r = overridingIcon(at: p) { return HoverTarget(rect: r.1, icon: r.0) }
        let inner = mapThroughLayers(p, upTo: modifier.elements.count)
        for ch in drawOrder.reversed() { if let r = ch.hoverTarget(at: inner) { return r } }
        for k in stride(from: modifier.elements.count - 1, through: 0, by: -1) {
            let q = mapThroughLayers(p, upTo: k)
            guard elementRect(k).contains(q) else { continue }
            for m in slots[k]?.custom?.flattened ?? [] {
                if let h = m as? PointerHoverIconNode { return HoverTarget(rect: elementRect(k), icon: h.icon) }
                if let h = m as? HoverEffectNode, let e = h.effect { return HoverTarget(rect: elementRect(k), effect: e, shape: h.shape) }
            }
            if case .clickable(_, true, _, _) = modifier.elements[k] { return HoverTarget(rect: elementRect(k), icon: .hand) }
        }
        return nil
    }
#endif
}

extension RenderNode {
    /// The layer's own transform and its inverse (nil: scaled to nothing), kept until what they are made of changes
    /// (GraphicsLayerOwnerLayer's matrixCache and inverseMatrixCache).
    func layerMatrix(_ props: GraphicsLayerScope) -> LayerMatrix {
        if let c = matrixCache, c.size == bounds.size, !props.movesDifferently(from: c.props) { return c }
        let m = props.matrix(size: bounds.size)
        let made = LayerMatrix(props: props, size: bounds.size, matrix: m, inverse: abs(m.determinant) < 1e-12 ? nil : m.inverse)
        matrixCache = made
        return made
    }

    /// Where a point of the layer's content shows.
    func transform(_ p: CGPoint) -> CGPoint {
        let props = resolvedProps()
        if !props.moves { return p }
        guard p.x.isFinite, p.y.isFinite else { return CGPoint(x: CGFloat.infinity, y: CGFloat.infinity) }
        var r = layerMatrix(props).matrix * SIMD4<Float>(Float(p.x - bounds.minX), Float(p.y - bounds.minY), 0, 1)
        if abs(r.w) > 1e-6 { r /= r.w }
        return CGPoint(x: CGFloat(r.x) + bounds.minX, y: CGFloat(r.y) + bounds.minY)
    }
    /// A layer clipped to part of itself (a carousel item) takes no touches outside it. `p` is untransformed.
    func clipsOut(_ p: CGPoint) -> Bool {
        #if os(Android) || os(Linux)
        if let r = resolvedProps().outlineRect { return !r.offsetBy(dx: bounds.minX, dy: bounds.minY).contains(p) }
        #endif
        return false
    }

    /// Whether a touch at `p` (untransformed) is in what this layer shows: inside its shape if it clips.
    func takes(_ p: CGPoint) -> Bool {
        let props = resolvedProps()
        guard props.clip else { return true }
        guard p.x >= bounds.minX, p.x < bounds.maxX, p.y >= bounds.minY, p.y < bounds.maxY else { return false }
        let at = CGPoint(x: p.x - bounds.minX, y: p.y - bounds.minY)
        switch props.shape.createOutline(size: bounds.size, layoutDirection: node?.layoutDirection ?? .ltr) {
        case .rectangle: return true
        case .generic(let path): return path.cgPath.contains(at)
        case .rounded(_, _, _, _, _, let oval?): return oval.path.cgPath.contains(at)
        case let .rounded(r, tl, tr, br, bl, _):
            // Only the corner it is in can cut it off.
            let left = at.x < r.midX, top = at.y < r.midY, c = min(top ? (left ? tl : tr) : (left ? bl : br), min(r.width, r.height) / 2)
            let dx = c - (left ? at.x : r.width - at.x), dy = c - (top ? at.y : r.height - at.y)
            return dx <= 0 || dy <= 0 || dx * dx + dy * dy <= c * c
        }
    }

    /// Root point → this layer's untransformed space (inverse of the layer's own transform). Infinitely far away in a layer scaled to nothing.
    func untransform(_ p: CGPoint) -> CGPoint {
        let props = resolvedProps()
        if !props.moves { return p }
        guard p.x.isFinite, p.y.isFinite, let inv = layerMatrix(props).inverse else { return CGPoint(x: CGFloat.infinity, y: CGFloat.infinity) }
        let local = SIMD4<Float>(Float(p.x - bounds.minX), Float(p.y - bounds.minY), 0, 1)
        var r = inv * local
        if abs(r.w) > 1e-6 { r /= r.w }
        return CGPoint(x: CGFloat(r.x) + bounds.minX, y: CGFloat(r.y) + bounds.minY)
    }
}

struct LayerMatrix {
    let props: GraphicsLayerScope, size: CGSize, matrix: simd_float4x4, inverse: simd_float4x4?
}

/// Node with a hover pointer icon (Compose's PointerHoverIconModifierNode).
public protocol PointerHoverIconNode: ModifierNode {
    var icon: PointerIcon { get }
    /// Also over what is inside, whatever icon that has.
    var overrideDescendants: Bool { get }
}
public extension PointerHoverIconNode { var overrideDescendants: Bool { false } }

#if os(Android) || os(Linux)
/// Compose's StylusHoverIconModifierNode. Only Android shows an icon under a pen.
protocol StylusHoverIconNode: ModifierNode {
    var icon: PointerIcon { get }
    var overrideDescendants: Bool { get }
    var touchBoundsExpansion: TouchBoundsExpansion { get }
}
struct StylusHoverIconElement: ModifierNodeElement {
    let icon: PointerIcon, overrideDescendants: Bool, touchBoundsExpansion: TouchBoundsExpansion
    func create() -> StylusHoverIconModifierNode { StylusHoverIconModifierNode(icon, overrideDescendants, touchBoundsExpansion) }
    func update(_ node: StylusHoverIconModifierNode) { node.icon = icon; node.overrideDescendants = overrideDescendants; node.touchBoundsExpansion = touchBoundsExpansion }
}
final class StylusHoverIconModifierNode: ModifierNode, StylusHoverIconNode {
    var icon: PointerIcon, overrideDescendants: Bool, touchBoundsExpansion: TouchBoundsExpansion
    init(_ i: PointerIcon, _ overrideDescendants: Bool, _ expansion: TouchBoundsExpansion) {
        icon = i; self.overrideDescendants = overrideDescendants; touchBoundsExpansion = expansion
    }
}
#endif

struct PointerHoverIconElement: ModifierNodeElement {
    let icon: PointerIcon, overrideDescendants: Bool
    func create() -> PointerHoverIconModifierNodeImpl { PointerHoverIconModifierNodeImpl(icon, overrideDescendants) }
    func update(_ node: PointerHoverIconModifierNodeImpl) { node.icon = icon; node.overrideDescendants = overrideDescendants }
}
final class PointerHoverIconModifierNodeImpl: ModifierNode, PointerHoverIconNode {
    var icon: PointerIcon, overrideDescendants: Bool
    init(_ i: PointerIcon, _ overrideDescendants: Bool) { icon = i; self.overrideDescendants = overrideDescendants }
}

public extension Modifier {
    /// Compose's `pointerHoverIcon`: iPad pointer shape / Mac cursor while hovering this element.
    __consuming func pointerHoverIcon(_ icon: PointerIcon, overrideDescendants: Bool = false) -> Modifier {
        then(PointerHoverIconElement(icon: icon, overrideDescendants: overrideDescendants))
    }

    /// Compose's `stylusHoverIcon`: the icon while a pen hovers. Only Android draws one; elsewhere it does nothing.
    __consuming func stylusHoverIcon(_ icon: PointerIcon, overrideDescendants: Bool = false, touchBoundsExpansion: DpTouchBoundsExpansion? = nil) -> Modifier {
        #if os(Android) || os(Linux)
        then(StylusHoverIconElement(icon: icon, overrideDescendants: overrideDescendants, touchBoundsExpansion: touchBoundsExpansion ?? .None))
        #else
        self
        #endif
    }

    #if !(os(Android) || os(Linux))
    /// Compose's `pointerInteropFilter` (Android MotionEvent → the UIKit touches): return true to consume.
    __consuming func pointerInteropFilter(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                              _ onTouchEvent: @escaping (PlatformTouchEvent) -> Bool) -> Modifier {
        adding(.pointerInteropFilter(memoLambda(file, line, column, onTouchEvent)))
    }
    #endif
}

// MARK: - Dispatcher (Compose's HitPathTracker + PointerInputEventProcessor)

final class PointerInputDispatcher {
    unowned let root: LayoutNode
    var overlays: () -> [LayoutNode] = { [] }
    private struct Tracked { var position: CGPoint; var pressed: Bool; var uptime: Int64; var path: [PointerTarget]; var type = PointerType.touch; var pressure: CGFloat = 1 }
    private var tracked: [PointerId: Tracked] = [:]
    private var hoverPath: [PointerTarget] = []
    private var hoverPosition: CGPoint = .zero
    /// Where the mouse went (nil inside: out of the view) while a button was held.
    private var heldHover: (at: CGPoint?, uptime: Int64)?
    /// Was the latest event's change for this pointer consumed (the host's scroll arbitration reads it).
    private(set) var consumedMovement = false
    /// The latest batch moved a pointer and something consumed it (ProcessResult.anyMovementConsumed).
    var anyMovementConsumed = false

    /// Compose's scrollable takes a drag by consuming the finger's changes: the handlers go on getting every event. So on Android
    /// and Linux; on Apple's systems the handlers are cancelled, as UIKit does when a pan is recognised. A test sets it elsewhere.
    #if os(Android) || os(Linux)
    var keepsScrolled = true
    #else
    var keepsScrolled = false
    #endif
    /// The finger whose drag the host's scroll chain has, the node that scrolls, and whether that one was still moving when the
    /// finger landed (`startDragImmediately`: then it takes the finger before anything else does).
    private var scrolled: (node: LayoutNode?, pointer: PointerId, caught: Bool)?

    /// A scroll chain takes `pointer`'s drag: handlers inside `node` have its moves unconsumed in the Initial and Main passes and
    /// consumed in the Final one, those outside it have them consumed from the Main pass on.
    func takeDrag(by node: LayoutNode?, pointer: PointerId, caught: Bool = false) {
        guard keepsScrolled else { return cancelAll() }
        scrolled = (node, pointer, caught)
    }

    private func consumeScrolled(_ changes: [PointerInputChange]) {
        guard let s = scrolled else { return }
        for c in changes where c.id == s.pointer && c.pressed && (c.previousPressed || s.caught) { c.consume() }
    }

    init(root: LayoutNode) { self.root = root }

    var hasActivePointers: Bool { !tracked.isEmpty }

    /// Union of the gesture claims of the pointerInput handlers under `p` (from active tracked path if down, else hitPath).
    private func activeOrHitTargets(at p: CGPoint) -> [PointerTarget] {
        if let first = tracked.values.first(where: { $0.pressed }) { return first.path }
        return hitPath(p)
    }

    func gestureClaims(at p: CGPoint, inside container: LayoutNode? = nil) -> GestureClaim {
        var c: GestureClaim = []
        for t in activeOrHitTargets(at: p) {
            if let container, let n = t.layoutNode, !n.isAttached(to: container) { continue }
            if case .node(let n) = t.kind, let s = n as? SuspendingPointerInputNode, !s.claims.contains(.yieldsToScroll), s.claimsWhile?() != false { c.formUnion(s.claims) }
        }
        return c
    }

    /// Claims that give way to scrolling (`GestureClaim.yieldsToScroll`), without the flag.
    func yieldingClaims(at p: CGPoint) -> GestureClaim {
        var c: GestureClaim = []
        for t in activeOrHitTargets(at: p) {
            if case .node(let n) = t.kind, let s = n as? SuspendingPointerInputNode, s.claims.contains(.yieldsToScroll), s.claimsWhile?() != false { c.formUnion(s.claims) }
        }
        return c.subtracting(.yieldsToScroll)
    }

    /// Does a pointer handler win a pan that starts at `start` moving by `t` (UIKit's pan arbitration)?
    /// Strong claims always do; yielding ones only where no scroll container can move that way.
    @MainActor func claimsPan(at start: CGPoint, translation t: CGPoint, horizontal: Bool, touches: Int, root: LayoutNode) -> Bool {
        #if os(Android) || os(Linux)
        // The innermost one wins, as in Compose: a drag handler around a scroll container gets nothing of what it scrolls.
        let under = root.scrollHit(at: start)[!horizontal], scroller = under?.owner
        let strong = touches >= 2 ? gestureClaims(at: start) : gestureClaims(at: start, inside: scroller)
        #else
        let under = root.scrollHit(at: start, vertical: !horizontal)[!horizontal]
        let strong = gestureClaims(at: start)
        #endif
        if touches >= 2, strong.contains(.multiTouch) { return true }
        let dir: GestureClaim = horizontal ? .horizontal : .vertical
        if strong.contains(dir) { return true }
        guard yieldingClaims(at: start).contains(dir) else { return false }
        guard let s = under?.target else { return true }
        // Finger moving right/down shows earlier content: the container scrolls if it can go backward.
        let towardStart = (horizontal ? t.x : t.y) > 0
        return towardStart ? !s.canScrollBackward : !s.canScrollForward
    }

    /// Handlers under `p` (topmost overlay first, else the root); interop touch routing reads it.
    func targets(at p: CGPoint) -> [PointerTarget] { hitPath(p) }
    #if os(Android) || os(Linux)
    func targets(at p: CGPoint, finger: Bool) -> [PointerTarget] { hitPath(p, finger: finger, pen: false) }
    #endif

    /// `finger`: something small just beside `p` is touched too, unless something else lies right under it.
    private func hitPath(_ p: CGPoint, finger: Bool, pen: Bool) -> [PointerTarget] {
        let path = hitPath(p, pen: pen)
        guard finger else { return path }
        var top = root
        for o in overlays().reversed() {
            if let t = o.overlay?.touches, !t.contains(p) { continue }
            if o.overlay?.kind != nil && o.frame.contains(p) || !path.isEmpty && !o.pointerHitPath(p).isEmpty { top = o; break }
        }
        guard let near = top.nearbyTarget(p, inside: path.last?.layoutNode) else { return path }
        return path + near.path
    }

    private func hitPath(_ p: CGPoint, pen: Bool = false) -> [PointerTarget] {
        for o in overlays().reversed() {
            if let t = o.overlay?.touches, !t.contains(p) { continue }
            let path = o.pointerHitPath(p, pen: pen)
            if !path.isEmpty || o.overlay?.kind != nil && o.frame.contains(p) { return path }
        }
        return root.pointerHitPath(p, pen: pen)
    }

    /// A handler hears all fingers on it, as one node does in Compose: a finger that joins gets the target the others have.
    private func shared(_ path: [PointerTarget]) -> [PointerTarget] {
        if tracked.isEmpty { return path }
        let held = tracked.values.flatMap(\.path)
        return path.map { t in held.first { $0.key == t.key } ?? t }
    }

    struct Input {
        let id: PointerId
        let position: CGPoint
        let pressed: Bool
        let pressure: CGFloat
        let type: PointerType
        let altitude: CGFloat?
        let azimuth: CGFloat?
        var roll: CGFloat? = nil
        var historical: [HistoricalChange] = []
    }

    /// Processes one batch of pointer changes through every pass. Returns whether any change was consumed.
    @discardableResult
    func process(_ inputs: [Input], uptime: Int64, platform: PlatformTouchEvent?, buttons: PointerButtons = PointerButtons()) -> Bool {
        var changes: [PointerInputChange] = []
        for i in inputs {
            var t = tracked[i.id]
            if t == nil {
                guard i.pressed else { continue }
                t = Tracked(position: i.position, pressed: false, uptime: uptime, path: shared(hitPath(i.position, finger: i.type == .touch, pen: i.type == .stylus || i.type == .eraser)))
                listen(t!.path)
            }
            guard var state = t else { continue }
            let c = PointerInputChange(id: i.id, uptimeMillis: uptime, position: i.position, pressed: i.pressed,
                                       pressure: i.pressure, previousUptimeMillis: state.uptime,
                                       previousPosition: state.position, previousPressed: state.pressed, type: i.type,
                                       altitudeAngle: i.altitude, azimuthAngle: i.azimuth)
            c.rollAngle = i.roll
            c.historical = i.historical
            changes.append(c)
            state.position = i.position; state.pressed = i.pressed; state.uptime = uptime; state.type = i.type; state.pressure = i.pressure
            tracked[i.id] = state
        }
        guard !changes.isEmpty else { return false }
        // Compose's PointerEvent holds every pointer that is down, not only the ones UIKit reported as
        // changed (two pinch fingers often move in alternate events): add the others as unchanged.
        let changedIds = Set(changes.map(\.id))
        for (id, t) in tracked where !changedIds.contains(id) && t.pressed {
            changes.append(PointerInputChange(id: id, uptimeMillis: uptime, position: t.position, pressed: true,
                                              pressure: t.pressure, previousUptimeMillis: t.uptime, previousPosition: t.position,
                                              previousPressed: true, type: t.type, altitudeAngle: nil, azimuthAngle: nil))
        }
        changes.sort { $0.id.value < $1.id.value }      // as Compose: the same pointer is first from event to event
        let type: PointerEventType = changes.contains { $0.changedToDownIgnoreConsumed } ? .press
            : changes.contains { $0.changedToUpIgnoreConsumed } ? .release : .move
        #if os(Android) || os(Linux)
        PointerInteropFilterNode.suppressMovementConsumption = false
        #endif
        if scrolled?.caught == true { consumeScrolled(changes) }
        dispatch(changes, type: type, platform: platform, buttons: changes.contains { $0.pressed } ? buttons : PointerButtons())
        var suppressed = false
        #if os(Android) || os(Linux)
        suppressed = PointerInteropFilterNode.suppressMovementConsumption
        #endif
        anyMovementConsumed = !suppressed && changes.contains { $0.isConsumed && $0.positionChangedIgnoreConsumed() }
        for c in changes where !c.pressed { tracked[c.id] = nil }
        let consumed = changes.contains { $0.isConsumed }
        if type == .move { consumedMovement = consumedMovement || consumed }
        if tracked.isEmpty { consumedMovement = false; scrolled = nil; hoverAfterRelease() }
        return consumed
    }

    /// A handler in the tree of the pointers' hit paths (HitPathTracker's Node): paths that begin with the same handlers share them.
    private final class HitNode {
        let target: PointerTarget
        var ids: Set<PointerId> = []
        var children: [HitNode] = []
        /// What the event is to this handler: a held mouse that comes or goes is an Enter or Exit.
        var type: PointerEventType = .move
        /// The event and size in the handler's coordinates, made once and given in all three passes (Node.buildCache).
        var local: (event: PointerEvent, bounds: CGSize)?
        init(_ target: PointerTarget) { self.target = target }
    }

    private func hitTree(_ changes: [PointerInputChange]) -> HitNode {
        let root = HitNode(PointerTarget.none)
        // In the order the pointers came, as Compose's tree grows.
        for c in changes {
            var parent = root
            for t in tracked[c.id]?.path ?? [] where t.isAttached {
                let node = parent.children.first { $0.target.key == t.key } ?? {
                    let n = HitNode(t); parent.children.append(n); return n
                }()
                node.ids.insert(c.id)
                parent = node
            }
        }
        return root
    }

    private func dispatch(_ changes: [PointerInputChange], type: PointerEventType, platform: PlatformTouchEvent?, buttons: PointerButtons) {
        let root = hitTree(changes)
        let traced = ComposeView.gestureDebug && type == .move
        func event(_ node: HitNode) -> PointerEvent {
            PointerEvent(changes: changes.filter { node.ids.contains($0.id) }, type: node.type, platformEvent: platform, buttons: buttons)
        }
        func give(_ node: HitNode, _ pass: PointerEventPass) {
            let made = node.local ?? (node.target.localized(event(node)), node.target.bounds)
            node.local = made
            node.target.dispatch(local: made.event, bounds: made.bounds, pass)
        }
        func send(_ node: HitNode, _ pass: PointerEventPass) {
            guard traced else { return give(node, pass) }
            let before = changes.map(\.isConsumed)
            give(node, pass)
            if changes.map(\.isConsumed) != before { NSLog("MCGESTURE consumed by %@ in %@", "\(node.target.kind)", "\(pass)") }
        }
        // A handler that is not placed any more, and what is inside it, hears nothing (Node.dispatchIfNeeded).
        func live(_ n: HitNode) -> Bool { n.target.isAttached && n.target.layoutNode?.isPlaced != false }
        // Initial on the way down and Main on the way back, one branch after the other; then Final the same way down.
        func main(_ node: HitNode) {
            node.type = type
            // A mouse is one pointer that hovers and presses: held and dragged off a handler it has left it (Node.buildCache).
            if let c = changes.first(where: { $0.type == .mouse && node.ids.contains($0.id) }) {
                let t = node.target
                let isIn = !c.local(t.localPoint).isOutOfBounds(t.bounds)
                if isIn != t.wasIn, type == .move {
                    node.type = isIn ? .enter : .exit
                    if isIn { if !hoverPath.contains(where: { $0.identity == t.identity }) { hoverPath.append(t) } }
                    else { hoverPath.removeAll { $0.identity == t.identity } }
                }
                t.wasIn = isIn
            }
            send(node, .initial)
            if node.target.isAttached { for child in node.children where live(child) { main(child) } }
            // The scroll container's turn: what is outside it (and the node's own outer modifiers) sees the finger consumed.
            if let s = scrolled?.node, let n = node.target.layoutNode,
               n === s || !n.isAttached(to: s) { consumeScrolled(changes) }
            if node.target.isAttached { send(node, .main) }
        }
        func final(_ node: HitNode) {
            send(node, .final)
            if node.target.isAttached { for child in node.children where live(child) { final(child) } }
        }
        dispatching = true
        for child in root.children where live(child) { main(child) }
        consumeScrolled(changes)
        for child in root.children where live(child) { final(child) }
        dispatching = false
        // What left is taken off the paths and told.
        if !removed.isEmpty {
            let gone = removed
            removed = []
            gone.forEach(remove)
        }
        for (id, state) in tracked where state.path.contains(where: { !$0.isAttached }) {
            for t in state.path where !t.isAttached { t.cancel() }
            tracked[id]?.path = state.path.filter(\.isAttached)
        }
    }

    /// Scroll wheel / trackpad: a Scroll event to the handlers under the pointer. True if consumed.
    func scroll(at p: CGPoint, delta: CGPoint, uptime: Int64, consumed: Bool = false) -> Bool {
        let path = hitPath(p)
        guard !path.isEmpty else { return false }
        let c = PointerInputChange(id: PointerId(value: -2), uptimeMillis: uptime, position: p, pressed: false,
                                   pressure: 0, previousUptimeMillis: uptime, previousPosition: p, previousPressed: false,
                                   type: .mouse, scrollDelta: delta)
        if consumed { c.consume() }
        #if os(Android) || os(Linux)
        let e = PointerEvent(changes: [c], type: .scroll, platformEvent: .mouse(PlatformTouchEvent.ACTION_SCROLL, at: p, uptime: uptime))
        #else
        let e = PointerEvent(changes: [c], type: .scroll)
        #endif
        // One that a handler before it took out of the content hears no more.
        for t in path where t.isAttached { t.dispatch(e, .initial) }
        for t in path.reversed() where t.isAttached { t.dispatch(e, .main) }
        for t in path where t.isAttached { t.dispatch(e, .final) }
        return c.isConsumed
    }

    private var trackpadPath: [PointerTarget] = []
    /// A Pan or Scale event to the handlers under the cursor. True if consumed.
    func trackpad(_ type: PointerEventType, at p: CGPoint, pan: CGPoint, scale: CGFloat, uptime: Int64, platform: PlatformTouchEvent?,
                  consumed: Bool = false) -> Bool {
        if type == .panStart || type == .scaleStart || trackpadPath.isEmpty { trackpadPath = hitPath(p) }
        let path = trackpadPath.filter(\.isAttached)
        if type == .panEnd || type == .scaleEnd { trackpadPath = [] }
        guard !path.isEmpty else { return false }
        let c = PointerInputChange(id: PointerId(value: -3), uptimeMillis: uptime, position: p, pressed: false,
                                   pressure: 0, previousUptimeMillis: uptime, previousPosition: p, previousPressed: false, type: .mouse)
        c.panOffset = pan; c.scaleFactor = scale
        if consumed { c.consume() }
        let e = PointerEvent(changes: [c], type: type, platformEvent: platform)
        // One that a handler before it took out of the content hears no more.
        for t in path where t.isAttached { t.dispatch(e, .initial) }
        for t in path.reversed() where t.isAttached { t.dispatch(e, .main) }
        for t in path where t.isAttached { t.dispatch(e, .final) }
        return c.isConsumed
    }

    /// Hover (iPad pointer, Mac mouse): Enter/Exit/Move to handlers as the hovered path changes.
    /// While a button is held there is none, as in Compose, where the mouse is one pointer. UIKit goes on reporting hover then, and once more
    /// right before the release: a handler that waits for its pointer took that for the end of the gesture.
    /// `type`: a pen that is held over the screen hovers too.
    func hover(at p: CGPoint?, uptime: Int64, type pointer: PointerType = .mouse, id: Int = -1) {
        guard tracked.isEmpty else { heldHover = (p, uptime); return }
        #if os(Android) || os(Linux)
        hoverKind = pointer; hoverId = id
        #endif
        let newPath = p.map { hitPath($0) } ?? []
        let old = Dictionary(hoverPath.map { ($0.identity, $0) }, uniquingKeysWith: { a, _ in a })
        let new = Dictionary(newPath.map { ($0.identity, $0) }, uniquingKeysWith: { a, _ in a })
        let pos = p ?? hoverPosition
        // One change for the whole path, so that a handler sees what another consumed.
        let c = PointerInputChange(id: PointerId(value: id), uptimeMillis: uptime, position: pos, pressed: false,
                                   pressure: 0, previousUptimeMillis: uptime, previousPosition: hoverPosition,
                                   previousPressed: false, type: pointer)
        func event(_ type: PointerEventType) -> PointerEvent {
            #if os(Android) || os(Linux)
            let e = PointerEvent(changes: [c], type: type, platformEvent: .mouse(type == .enter ? PlatformTouchEvent.ACTION_HOVER_ENTER : type == .exit ? PlatformTouchEvent.ACTION_HOVER_EXIT : PlatformTouchEvent.ACTION_HOVER_MOVE, at: pos, uptime: uptime, toolType: pointer == .stylus ? PlatformTouchEvent.TOOL_TYPE_STYLUS : pointer == .eraser ? PlatformTouchEvent.TOOL_TYPE_ERASER : PlatformTouchEvent.TOOL_TYPE_MOUSE))
            #else
            let e = PointerEvent(changes: [c], type: type)
            #endif
            return e
        }
        // Initial down the whole path, Main back up, then Final (HitPathTracker).
        func run(_ sends: [(PointerTarget, PointerEvent)]) {
            for (t, e) in sends where t.isAttached { t.dispatch(e, .initial) }
            for (t, e) in sends.reversed() where t.isAttached { t.dispatch(e, .main) }
            for (t, e) in sends where t.isAttached { t.dispatch(e, .final) }
        }
        run(hoverPath.filter { new[$0.identity] == nil }.map { ($0, event(.exit)) })
        run(newPath.map { ($0, event(old[$0.identity] == nil ? .enter : .move)) })
        listen(newPath)
        hoverPath = newPath.filter(\.isAttached)
        hoverPosition = pos
    }

    #if os(Android) || os(Linux)
    private var hoverKind = PointerType.mouse, hoverId = -1
    /// After a layout, what has come under a pointer that lies still is told (AndroidComposeView's resend of the last hover).
    func resendHover(uptime: Int64) {
        guard !hoverPath.isEmpty, tracked.isEmpty else { return }
        hover(at: hoverPosition, uptime: uptime, type: hoverKind, id: hoverId)
    }
    #endif
    #if !(os(Android) || os(Linux))
    /// After a layout, what has come under a pointer that lies still is told (iPad and Mac, as Android).
    func resendHover(uptime: Int64) {
        guard !hoverPath.isEmpty, tracked.isEmpty else { return }
        hover(at: hoverPosition, uptime: uptime)
    }
    #endif

    /// A node on a path has left the content: it is told that the gesture is over and hears no more of it
    /// (HitPathTracker.removePointerInputModifierNode). During a dispatch it is taken off afterwards.
    private func remove(_ node: ModifierNode) {
        if dispatching { removed.append(node); return }
        // As NodeParent.removePointerInputModifierNode: what was inside it leaves the gesture with it, told innermost first.
        var gone: [PointerTarget] = []
        func cut(_ path: inout [PointerTarget]) {
            guard let i = path.firstIndex(where: { if case .node(let n) = $0.kind { return n === node }; return false }) else { return }
            gone += path[i...]
            path.removeSubrange(i...)
        }
        for id in Array(tracked.keys) { if var p = tracked[id]?.path { cut(&p); tracked[id]?.path = p } }
        cut(&hoverPath)
        var told = Set<TargetKey>()
        for t in gone.reversed() where told.insert(t.key).inserted { t.cancel() }
    }
    private var dispatching = false
    private var removed: [ModifierNode] = []
    private func listen(_ path: [PointerTarget]) {
        for case let .node(n) in path.map(\.kind) {
            guard let node = n as? ModifierNode else { continue }
            node.detachedListener = { [weak self, unowned node] in self?.remove(node) }
        }
    }

    /// The host took the gesture (scrolling) or the system cancelled touches.
    func cancelAll() {
        var seen = Set<ObjectIdentifier>()
        for t in tracked.values.flatMap(\.path) where seen.insert(ObjectIdentifier(t)).inserted { t.cancel() }
        tracked.removeAll()
        consumedMovement = false
        scrolled = nil
        hoverAfterRelease()
    }

    private func hoverAfterRelease() {
        guard let h = heldHover else { return }
        heldHover = nil
        hover(at: h.at, uptime: h.uptime)
    }
}
#endif
