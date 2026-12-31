/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.foundation.gestures: ForEachGesture, TapGestureDetector, DragGestureDetector,
// TransformGestureDetector, and the PointerEvent math helpers. Ported from the Kotlin sources.

public extension PointerInputScope {
    /// Repeats `block` for every gesture; between gestures waits until all pointers are up.
    func awaitEachGesture(_ block: @PointerInputActor (AwaitPointerEventScope) async throws -> Void) async throws {
        #if os(Android) || os(Linux)
        // One scope for all of them, as Compose: nothing that arrives between two gestures is missed.
        try await awaitPointerEventScope { scope in
            while !Task.isCancelled { try await scope.gesture(block) }
        }
        #else
        while !Task.isCancelled {
            try await awaitPointerEventScope { scope in try await scope.gesture(block) }
        }
        #endif
        throw CancellationError()
    }
}

private extension AwaitPointerEventScope {
    /// One round of awaitEachGesture.
    func gesture(_ block: @PointerInputActor (AwaitPointerEventScope) async throws -> Void) async throws {
        do {
            try await block(self)
            try await awaitAllPointersUp()
        } catch is PointerEventTimeoutCancellationException {
            try await awaitAllPointersUp()
        } catch is CancellationError where !Task.isCancelled {
            // Thrown by the block (awaitRelease): that gesture is over, not the handler.
            try await awaitAllPointersUp()
        }
    }
}

public extension AwaitPointerEventScope {
    func awaitAllPointersUp() async throws {
        if !currentEvent.changes.contains(where: { $0.pressed }) { return }
        while true {
            let e = try await awaitPointerEvent(.final)
            if !e.changes.contains(where: { $0.pressed }) { return }
        }
    }

    /// Compose's `awaitFirstDown(requireUnconsumed, pass)`.
    func awaitFirstDown(requireUnconsumed: Bool = true, pass: PointerEventPass = .main) async throws -> PointerInputChange {
        while true {
            let e = try await awaitPointerEvent(pass)
            #if os(Android)
            let secondaryOnly = false          // Google's Android starts a gesture with any mouse button
            #else
            let secondaryOnly = e.isSecondaryOnly
            #endif
            if !secondaryOnly, e.changes.allSatisfy({ requireUnconsumed ? $0.changedToDown : $0.changedToDownIgnoreConsumed }) {
                return e.changes[0]
            }
        }
    }

    /// Compose's `waitForUpOrCancellation`: the up change, or nil if consumed or moved out of bounds.
    func waitForUpOrCancellation(pass: PointerEventPass = .main) async throws -> PointerInputChange? { try await waitForUpOrCancellation(pass: pass, deepPressEnds: false) }
    /// `deepPressEnds`: a hard press ends the wait as its timeout does, since it is a long press.
    internal func waitForUpOrCancellation(pass: PointerEventPass = .main, deepPressEnds: Bool) async throws -> PointerInputChange? {
        while true {
            let e = try await awaitPointerEvent(pass)
            if deepPressEnds, e.isDeepPress { throw PointerEventTimeoutCancellationException() }
            if e.changes.allSatisfy({ $0.changedToUp }) { return e.changes[0] }
            if e.changes.contains(where: { $0.isConsumed || $0.isOutOfBounds(size, extendedTouchPadding: extendedTouchPadding) }) {
                return nil
            }
            // Someone consumed it in a later pass (a scroll container).
            let final = try await awaitPointerEvent(.final)
            if final.changes.contains(where: { $0.isConsumed }) { return nil }
        }
    }

    /// `waitForUpOrCancellation`, but leaving doesn't end it: `follow` hears when the pointer goes off and comes back, and only a release
    /// on it counts (the buttons of Apple's systems).
    internal func waitForUp(_ follow: PressFollower) async throws -> PointerInputChange? {
        while true {
            let e = try await awaitPointerEvent()
            let isOut = e.changes.contains { $0.isOutOfBounds(size, extendedTouchPadding: extendedTouchPadding) }
            if e.changes.allSatisfy({ $0.changedToUp }) { return isOut ? nil : e.changes[0] }
            if e.changes.contains(where: { $0.isConsumed }) { return nil }
            if isOut == follow.isInside { follow.isInside = !isOut; follow.hasLeft = true; follow.changed(!isOut, e.changes[0].position) }
            let final = try await awaitPointerEvent(.final)
            if final.changes.contains(where: { $0.isConsumed }) { return nil }
        }
    }

    /// Compose's `awaitTouchSlopOrCancellation`: the change that passed the touch slop (after
    /// `onTouchSlopReached` consumed it), or nil if the pointer went up or another handler consumed it.
    func awaitTouchSlopOrCancellation(_ pointerId: PointerId,
                                      orientation: Orientation? = nil,
                                      _ onTouchSlopReached: (PointerInputChange, CGPoint) -> Void) async throws -> PointerInputChange? {
        try await awaitSlop(pointerId, .touch, orientation: orientation, onTouchSlopReached)
    }

    /// Compose's awaitPointerSlopOrCancellation. `moved`: how far it came before. `defers`: whether a way past the slop is
    /// left to someone around for now.
    internal func awaitSlop(_ pointerId: PointerId, _ type: PointerType, orientation: Orientation?, moved: CGPoint = .zero,
                            defers: ((CGPoint) -> Bool)? = nil,
                            _ onTouchSlopReached: (PointerInputChange, CGPoint) -> Void) async throws -> PointerInputChange? {
        // Already up: don't wait for the next gesture's event.
        if !currentEvent.changes.contains(where: { $0.id == pointerId && $0.pressed }) { return nil }
        var pointer = pointerId
        var total = moved
        let slop = viewConfiguration.pointerSlop(type)
        while true {
            let e = try await awaitPointerEvent()
            guard let drag = e.changes.first(where: { $0.id == pointer }) else {
                if ComposeView.gestureDebug { NSLog("MCGESTURE slop: pointer %@ missing", "\(pointer)") }
                return nil
            }
            if drag.isConsumed { if ComposeView.gestureDebug { NSLog("MCGESTURE slop: consumed main") }; return nil }
            if drag.changedToUpIgnoreConsumed {
                guard let other = e.changes.first(where: { $0.pressed }) else { return nil }
                pointer = other.id
                continue
            }
            let d = drag.positionChange()
            total.x += d.x; total.y += d.y
            let distance: CGFloat
            switch orientation {
            case .horizontal?: distance = abs(total.x)
            case .vertical?: distance = abs(total.y)
            case nil: distance = hypot(total.x, total.y)
            }
            if distance >= slop, defers?(total) != true {
                let over: CGPoint
                switch orientation {
                #if os(Android) || os(Linux)
                // TouchSlopDetector: the other axis comes along whole.
                case .horizontal?: over = CGPoint(x: total.x - copysign(slop, total.x), y: total.y)
                case .vertical?: over = CGPoint(x: total.x, y: total.y - copysign(slop, total.y))
                #else
                case .horizontal?: over = CGPoint(x: total.x - copysign(slop, total.x), y: 0)
                case .vertical?: over = CGPoint(x: 0, y: total.y - copysign(slop, total.y))
                #endif
                case nil:
                    let len = hypot(total.x, total.y)
                    over = CGPoint(x: total.x - total.x / len * slop, y: total.y - total.y / len * slop)
                }
                onTouchSlopReached(drag, over)
                if drag.isConsumed { return drag }
                total = .zero
            } else {
                let final = try await awaitPointerEvent(.final)
                if final.changes.first(where: { $0.id == pointer })?.isConsumed == true {
                    if ComposeView.gestureDebug { NSLog("MCGESTURE slop: consumed final") }
                    return nil
                }
            }
        }
    }

    /// Compose's `drag(pointerId, onDrag)`: true if the pointer went up, false if cancelled.
    func drag(_ pointerId: PointerId, _ onDrag: (PointerInputChange) -> Void) async throws -> Bool {
        var pointer = pointerId
        #if os(Android) || os(Linux)
        // An up that somebody consumed cancels the drag.
        while true {
            guard let change = try await awaitDragOrCancellation(pointer) else { return false }
            if change.changedToUpIgnoreConsumed { return true }
            onDrag(change)
            pointer = change.id
        }
        #else
        while true {
            let e = try await awaitPointerEvent()
            guard let change = e.changes.first(where: { $0.id == pointer }) else { return false }
            if change.changedToUpIgnoreConsumed {
                if let other = e.changes.first(where: { $0.pressed }) { pointer = other.id; continue }
                return true
            }
            if change.isConsumed { return false }
            if change.positionChangedIgnoreConsumed() { onDrag(change) }
        }
        #endif
    }

    /// Compose's `awaitLongPressOrCancellation`: the change of the pointer (or of the one that took over) that was held long
    /// enough, or nil when it went up, left the bounds or somebody consumed it.
    func awaitLongPressOrCancellation(_ pointerId: PointerId) async throws -> PointerInputChange? {
        guard let initial = currentEvent.changes.first(where: { $0.id == pointerId }), initial.pressed else { return nil }
        initial.longPressWaits = true
        var held = initial
        do {
            return try await withTimeout(viewConfiguration.longPressTimeoutMillis) { scope -> PointerInputChange? in
                while true {
                    let e = try await scope.awaitPointerEvent()
                    if e.changes.allSatisfy({ $0.changedToUpIgnoreConsumed }) { return nil }
                    if e.changes.contains(where: { $0.isConsumed || $0.isOutOfBounds(scope.size, extendedTouchPadding: scope.extendedTouchPadding) }) {
                        return nil
                    }
                    if e.isDeepPress { throw PointerEventTimeoutCancellationException() }
                    // Someone consumed it in a later pass (a scroll container).
                    if try await scope.awaitPointerEvent(.final).changes.contains(where: { $0.isConsumed }) { return nil }
                    let change = e.changes.first { $0.id == held.id }
                    if change?.changedToUpIgnoreConsumed == true {
                        guard let other = e.changes.first(where: { $0.pressed }) else { return nil }
                        held = other
                    } else if let change {
                        held = change
                    }
                }
            }
        } catch is PointerEventTimeoutCancellationException {
            return held
        }
    }

    /// The pointer's next change that `hasDragged`, or its up; when it lifts while others are down, one of those takes over.
    private func awaitDragOrUp(_ pointerId: PointerId, _ hasDragged: (PointerInputChange) -> Bool) async throws -> PointerInputChange? {
        var pointer = pointerId
        while true {
            let e = try await awaitPointerEvent()
            guard let change = e.changes.first(where: { $0.id == pointer }) else { return nil }
            if change.changedToUpIgnoreConsumed {
                guard let other = e.changes.first(where: { $0.pressed }) else { return change }
                pointer = other.id
            } else if hasDragged(change) {
                return change
            }
        }
    }
    private func awaitDrag(_ pointerId: PointerId, _ hasDragged: (PointerInputChange) -> Bool) async throws -> PointerInputChange? {
        if !currentEvent.changes.contains(where: { $0.id == pointerId && $0.pressed }) { return nil }
        let change = try await awaitDragOrUp(pointerId, hasDragged)
        return change?.isConsumed == false ? change : nil
    }
    func awaitDragOrCancellation(_ pointerId: PointerId) async throws -> PointerInputChange? {
        try await awaitDrag(pointerId) { $0.positionChangedIgnoreConsumed() }
    }
    func awaitHorizontalDragOrCancellation(_ pointerId: PointerId) async throws -> PointerInputChange? {
        try await awaitDrag(pointerId) { $0.positionChangeIgnoreConsumed().x != 0 }
    }
    func awaitVerticalDragOrCancellation(_ pointerId: PointerId) async throws -> PointerInputChange? {
        try await awaitDrag(pointerId) { $0.positionChangeIgnoreConsumed().y != 0 }
    }

    private func drag(_ pointerId: PointerId, along: Orientation, _ onDrag: (PointerInputChange) -> Void) async throws -> Bool {
        var pointer = pointerId
        if !currentEvent.changes.contains(where: { $0.id == pointer && $0.pressed }) { return false }
        while true {
            guard let change = try await awaitDragOrUp(pointer, { along == .horizontal ? $0.positionChangeIgnoreConsumed().x != 0 : $0.positionChangeIgnoreConsumed().y != 0 }),
                  !change.isConsumed else { return false }
            if change.changedToUpIgnoreConsumed { return true }
            onDrag(change)
            pointer = change.id
        }
    }
    /// Compose's `horizontalDrag` and `verticalDrag`: true if the pointer went up.
    func horizontalDrag(_ pointerId: PointerId, _ onDrag: (PointerInputChange) -> Void) async throws -> Bool {
        try await drag(pointerId, along: .horizontal, onDrag)
    }
    func verticalDrag(_ pointerId: PointerId, _ onDrag: (PointerInputChange) -> Void) async throws -> Bool {
        try await drag(pointerId, along: .vertical, onDrag)
    }

    func awaitHorizontalTouchSlopOrCancellation(_ pointerId: PointerId,
                                                _ onTouchSlopReached: (PointerInputChange, CGFloat) -> Void) async throws -> PointerInputChange? {
        try await awaitSlop(pointerId, .touch, orientation: .horizontal) { onTouchSlopReached($0, $1.x) }
    }
    func awaitVerticalTouchSlopOrCancellation(_ pointerId: PointerId,
                                              _ onTouchSlopReached: (PointerInputChange, CGFloat) -> Void) async throws -> PointerInputChange? {
        try await awaitSlop(pointerId, .touch, orientation: .vertical) { onTouchSlopReached($0, $1.y) }
    }
    /// The same with a mouse's smaller slop.
    func awaitHorizontalPointerSlopOrCancellation(_ pointerId: PointerId, _ pointerType: PointerType,
                                                  _ onPointerSlopReached: (PointerInputChange, CGFloat) -> Void) async throws -> PointerInputChange? {
        try await awaitSlop(pointerId, pointerType, orientation: .horizontal) { onPointerSlopReached($0, $1.x) }
    }
    func awaitVerticalPointerSlopOrCancellation(_ pointerId: PointerId, _ pointerType: PointerType,
                                                _ onPointerSlopReached: (PointerInputChange, CGFloat) -> Void) async throws -> PointerInputChange? {
        try await awaitSlop(pointerId, pointerType, orientation: .vertical) { onPointerSlopReached($0, $1.y) }
    }

    func awaitPressOutcome(_ pointerId: PointerId,
                           longPressTimeoutMillis: Int64? = nil) async throws -> AwaitPressOutcome {
        let slop = viewConfiguration.touchSlop
        var total = CGPoint.zero
        do {
            return try await withTimeout(longPressTimeoutMillis ?? viewConfiguration.longPressTimeoutMillis) { s -> AwaitPressOutcome in
                while true {
                    let e = try await s.awaitPointerEvent()
                    if e.changes.allSatisfy({ $0.changedToUpIgnoreConsumed }) { return .up(e.changes[0]) }
                    if e.changes.contains(where: { $0.isConsumed && !$0.changedToUpIgnoreConsumed }) { return .moved }
                    if let c = e.changes.first(where: { $0.id == pointerId }) {
                        let d = c.positionChangeIgnoreConsumed()
                        total.x += d.x; total.y += d.y
                        if hypot(total.x, total.y) > slop { return .moved }
                    }
                }
            }
        } catch is PointerEventTimeoutCancellationException {
            return .held   // the timeout fired while the finger was still down within the slop
        }
    }
    func consumeUntilUp() async throws {
        while true {
            let e = try await awaitPointerEvent()
            for c in e.changes { c.consume() }
            if !e.changes.contains(where: { $0.pressed }) { return }
        }
    }
}

/// Outcome of `awaitPressOutcome` (a slop-tolerant press for text selection).
public enum AwaitPressOutcome {
    case up(PointerInputChange)
    case moved
    case held
}
public enum Orientation: Equatable { case horizontal, vertical
    public static let Horizontal = Orientation.horizontal, Vertical = Orientation.vertical
}

// MARK: - Taps

/// Thrown by `awaitRelease()` when the press was cancelled.
public typealias GestureCancellationException = CancellationError

/// Compose's PressGestureScope: `tryAwaitRelease()` in `onPress`.
@PointerInputActor
public final class PressGestureScope {
    /// Compose's scope is a `Density`; here it has one, as `PointerInputScope` does.
    public internal(set) var density = Density(density: 1, fontScale: 1)
    private var released: Bool?
    private var waiters: [CheckedContinuation<Bool, Never>] = []
    func reset() { released = nil }
    func release() { finish(true) }
    func cancel() { finish(false) }
    /// The gesture was taken away: what still waits hears of it.
    func abandon() { if released == nil { finish(false) } }
    private func finish(_ v: Bool) {
        released = v
        let w = waiters; waiters.removeAll()
        for c in w { c.resume(returning: v) }
    }
    /// True if the press ended with a release, false if it was cancelled.
    public func tryAwaitRelease() async -> Bool {
        if let r = released { return r }
        return await withCheckedContinuation { waiters.append($0) }
    }
    public func awaitRelease() async throws {
        if !(await tryAwaitRelease()) { throw GestureCancellationException() }
    }
}

/// Whether a held pointer is on what it pressed.
@PointerInputActor
final class PressFollower {
    var isInside = true, hasLeft = false
    let changed: (Bool, CGPoint) -> Void
    init(_ changed: @escaping (Bool, CGPoint) -> Void) { self.changed = changed }
}

public extension PointerInputScope {
    /// Compose's `detectTapGestures`.
    func detectTapGestures(onDoubleTap: ((CGPoint) -> Void)? = nil,
                           onLongPress: ((CGPoint) -> Void)? = nil,
                           onPress: (@PointerInputActor (PressGestureScope, CGPoint) async -> Void)? = nil,
                           onTap: ((CGPoint) -> Void)? = nil) async throws {
        try await detectTapGestures(onDoubleTap: onDoubleTap, onLongPress: onLongPress, onPress: onPress, onTap: onTap, onInside: nil)
    }

    /// `onInside`: the pointer went off or came back while held; without it, going off ends the press.
    internal func detectTapGestures(onDoubleTap: ((CGPoint) -> Void)?, onLongPress: ((CGPoint) -> Void)?,
                                    onPress: (@PointerInputActor (PressGestureScope, CGPoint) async -> Void)?,
                                    onTap: ((CGPoint) -> Void)?, onInside: ((Bool, CGPoint) -> Void)?) async throws {
        try await awaitEachGesture { scope in
            let down = try await scope.awaitFirstDown()
            down.consume()
            if onLongPress != nil { down.longPressWaits = true }
            // One for each press: an `onPress` that starts late still hears of its own.
            var press = PressGestureScope()
            press.density = scope.density
            defer { press.abandon() }
            func pressed(at position: CGPoint) {
                guard let onPress else { return }
                let own = press
                Task { @PointerInputActor in await onPress(own, position) }
            }
            pressed(at: down.position)
            let longPressTimeout = onLongPress != nil ? scope.viewConfiguration.longPressTimeoutMillis : Int64.max / 4
            var up: PointerInputChange?
            do {
                let follow = onInside.map { PressFollower($0) }
                do {
                    up = try await scope.withTimeout(longPressTimeout) { s in
                        if let follow { return try await s.waitForUp(follow) }
                        return try await s.waitForUpOrCancellation(deepPressEnds: onLongPress != nil)
                    }
                } catch is PointerEventTimeoutCancellationException where follow?.hasLeft == true {
                    up = try await scope.waitForUp(follow!)         // it moved: no long press any more, but still a click
                }
                if let up { up.consume(); press.release() } else { press.cancel() }
            } catch is PointerEventTimeoutCancellationException {
                onLongPress?(down.position)
                try await scope.consumeUntilUp()
                press.release()
                return
            }
            guard let firstUp = up else { return }
            guard let onDoubleTap else { onTap?(firstUp.position); return }
            // Second down within the double-tap timeout?
            let second = try await scope.withTimeoutOrNull(scope.viewConfiguration.doubleTapTimeoutMillis) { s -> PointerInputChange in
                while true {
                    let d = try await s.awaitFirstDown()
                    if d.uptimeMillis - firstUp.uptimeMillis >= s.viewConfiguration.doubleTapMinTimeMillis { return d }
                }
            }
            guard let secondDown = second else { onTap?(firstUp.position); return }
            press = PressGestureScope()
            press.density = scope.density
            pressed(at: secondDown.position)
            do {
                let secondUp = try await scope.withTimeout(longPressTimeout) { try await $0.waitForUpOrCancellation(deepPressEnds: onLongPress != nil) }
                if let secondUp {
                    secondUp.consume(); press.release(); onDoubleTap(secondUp.position)
                } else {
                    press.cancel(); onTap?(firstUp.position)
                }
            } catch is PointerEventTimeoutCancellationException {
                onLongPress?(secondDown.position)
                try await scope.consumeUntilUp()
                press.release()
            }
        }
    }
}

// MARK: - Drags

public extension PointerInputScope {
    /// Compose's `detectDragGestures`.
    func detectDragGestures(onDragStart: @escaping (CGPoint) -> Void = { _ in },
                            onDragEnd: @escaping () -> Void = {},
                            onDragCancel: @escaping () -> Void = {},
                            onDrag: @escaping (PointerInputChange, CGPoint) -> Void) async throws {
        try await detectDrag(nil, onDragStart, onDragEnd, onDragCancel, onDrag)
    }

    func detectHorizontalDragGestures(onDragStart: @escaping (CGPoint) -> Void = { _ in },
                                      onDragEnd: @escaping () -> Void = {},
                                      onDragCancel: @escaping () -> Void = {},
                                      onHorizontalDrag: @escaping (PointerInputChange, CGFloat) -> Void) async throws {
        // Compose's: given up where the slop wait is taken away, and only moves along the axis count.
        claimGestures(.horizontal)
        try await awaitEachGesture { scope in
            let down = try await scope.awaitFirstDown(requireUnconsumed: false)
            var over: CGFloat = 0
            guard let drag = try await scope.awaitHorizontalPointerSlopOrCancellation(down.id, down.type, { c, o in c.consume(); over = o }) else { return }
            onDragStart(drag.position)
            onHorizontalDrag(drag, over)
            let ended = try await scope.horizontalDrag(drag.id) { c in onHorizontalDrag(c, c.positionChange().x); c.consume() }
            if ended { onDragEnd() } else { onDragCancel() }
        }
    }

    func detectVerticalDragGestures(onDragStart: @escaping (CGPoint) -> Void = { _ in },
                                    onDragEnd: @escaping () -> Void = {},
                                    onDragCancel: @escaping () -> Void = {},
                                    onVerticalDrag: @escaping (PointerInputChange, CGFloat) -> Void) async throws {
        // Compose's: given up where the slop wait is taken away, and only moves along the axis count.
        claimGestures(.vertical)
        try await awaitEachGesture { scope in
            let down = try await scope.awaitFirstDown(requireUnconsumed: false)
            var over: CGFloat = 0
            guard let drag = try await scope.awaitVerticalPointerSlopOrCancellation(down.id, down.type, { c, o in c.consume(); over = o }) else { return }
            onDragStart(drag.position)
            onVerticalDrag(drag, over)
            let ended = try await scope.verticalDrag(drag.id) { c in onVerticalDrag(c, c.positionChange().y); c.consume() }
            if ended { onDragEnd() } else { onDragCancel() }
        }
    }

    /// Compose's `detectDragGestures(orientationLock, …)`: `orientationLock` is the axis the slop is measured along (nil: any way;
    /// the drag itself moves freely), `onDragStart` gets the down, the change that passed the slop and what was over it,
    /// `onDragEnd` the change that lifted, and `shouldAwaitTouchSlop` false starts at the down.
    func detectDragGestures(orientationLock: Orientation?,
                            onDragStart: @escaping (_ down: PointerInputChange, _ slopTriggerChange: PointerInputChange, _ overSlopOffset: CGPoint) -> Void = { _, _, _ in },
                            onDragEnd: @escaping (_ change: PointerInputChange) -> Void = { _ in },
                            onDragCancel: @escaping () -> Void = {},
                            shouldAwaitTouchSlop: @escaping () -> Bool = { true },
                            onDrag: @escaping (PointerInputChange, CGPoint) -> Void) async throws {
        try await dragGesture(orientationLock, alongAxis: false, onDragStart, onDragEnd, onDragCancel, immediately: { !shouldAwaitTouchSlop() }, onDrag)
    }

    /// `immediately`: no slop, for something that still moves (Compose's startDragImmediately).
    func detectDrag(_ orientation: Orientation?, _ onDragStart: @escaping (CGPoint) -> Void,
                            _ onDragEnd: @escaping () -> Void, _ onDragCancel: @escaping () -> Void, immediately: @escaping () -> Bool = { false },
                            _ onDrag: @escaping (PointerInputChange, CGPoint) -> Void) async throws {
        try await dragGesture(orientation, alongAxis: true, { _, drag, _ in onDragStart(drag.position) }, { _ in onDragEnd() }, onDragCancel,
                              immediately: immediately, onDrag)
    }

    /// `alongAxis`: the drag's amounts are only along `orientation`.
    internal func dragGesture(_ orientation: Orientation?, alongAxis: Bool, yields: ((_ total: CGPoint, _ at: CGPoint) -> Bool)? = nil,
                             _ onDragStart: @escaping (PointerInputChange, PointerInputChange, CGPoint) -> Void,
                             _ onDragEnd: @escaping (PointerInputChange) -> Void, _ onDragCancel: @escaping () -> Void,
                             immediately: @escaping () -> Bool, _ onDrag: @escaping (PointerInputChange, CGPoint) -> Void) async throws {
        claimGestures(orientation == nil ? .drag : orientation == .horizontal ? .horizontal : .vertical)
        try await awaitEachGesture { scope in
            #if os(Android) || os(Linux)
            // Without slop the down is taken before what is inside sees it in the Main pass.
            let initialDown = try await scope.awaitFirstDown(requireUnconsumed: false, pass: .initial)
            let now = immediately()
            if now { initialDown.consume() }
            let down = try await scope.awaitFirstDown(requireUnconsumed: false)
            #else
            let down = try await scope.awaitFirstDown(requireUnconsumed: false)
            let now = immediately()
            #endif
            var overSlop = CGPoint.zero
            if now {
                down.consume()
                onDragStart(down, down, .zero)
                onDrag(down, .zero)
            }
            let defers: ((CGPoint) -> Bool)? = yields.map { ask in { ask($0, down.position) } }
            var slopped = now ? down : try await scope.awaitSlop(down.id, down.type, orientation: orientation, defers: defers) { change, over in
                change.consume()
                overSlop = over
            }
            // Someone else had these moves. When it lets go, a finger that is still down may drag here.
            while slopped == nil, scope.currentEvent.changes.contains(where: { $0.pressed }) {
                var e: PointerEvent
                repeat { e = try await scope.awaitPointerEvent(.final) } while e.changes.contains(where: { $0.isConsumed }) && e.changes.contains(where: { $0.pressed })
                guard e.changes.contains(where: { $0.pressed }) else { break }
                let at = e.changes[0].position
                slopped = try await scope.awaitSlop(down.id, down.type, orientation: orientation, moved: CGPoint(x: at.x - down.position.x, y: at.y - down.position.y), defers: defers) { change, _ in
                    change.consume()
                    overSlop = change.positionChangeIgnoreConsumed()
                    if alongAxis, orientation == .horizontal { overSlop.y = 0 } else if alongAxis, orientation == .vertical { overSlop.x = 0 }
                }
            }
            guard let drag = slopped else { return }
            if drag !== down {
                onDragStart(down, drag, overSlop)
                onDrag(drag, overSlop)
            }
            let ended = try await scope.drag(drag.id) { change in
                var d = change.positionChange()
                if alongAxis, orientation == .horizontal { d.y = 0 } else if alongAxis, orientation == .vertical { d.x = 0 }
                onDrag(change, d)
                change.consume()
            }
            if ended { onDragEnd(scope.currentEvent.changes.first { $0.id == drag.id } ?? drag) } else { onDragCancel() }
        }
    }

    /// Compose's `detectDragGesturesAfterLongPress`.
    func detectDragGesturesAfterLongPress(onDragStart: @escaping (CGPoint) -> Void = { _ in },
                                          onDragEnd: @escaping () -> Void = {},
                                          onDragCancel: @escaping () -> Void = {},
                                          onDrag: @escaping (PointerInputChange, CGPoint) -> Void) async throws {
        try await awaitEachGesture { scope in
            let down = try await scope.awaitFirstDown(requireUnconsumed: false)
            do {
                guard let long = try await scope.awaitLongPressOrCancellation(down.id) else { return }
                onDragStart(long.position)
                let ended = try await scope.drag(long.id) { change in
                    onDrag(change, change.positionChange())
                    change.consume()
                }
                if ended {
                    for c in scope.currentEvent.changes where c.changedToUp { c.consume() }
                    onDragEnd()
                } else {
                    onDragCancel()
                }
            } catch let cancelled as CancellationError {
                onDragCancel()
                throw cancelled
            }
        }
    }
}

// MARK: - Transform (pan, zoom, rotate)

public extension PointerEvent {
    /// Of the pointers that were down before and still are: one that lands or lifts moves nothing.
    func calculateCentroid(useCurrent: Bool = true) -> CGPoint {
        var x: CGFloat = 0, y: CGFloat = 0, n = 0
        for c in changes where c.pressed && c.previousPressed { let p = useCurrent ? c.position : c.previousPosition; x += p.x; y += p.y; n += 1 }
        guard n > 0 else { return CGPoint(x: CGFloat.nan, y: .nan) }
        return CGPoint(x: x / CGFloat(n), y: y / CGFloat(n))
    }
    func calculateCentroidSize(useCurrent: Bool = true) -> CGFloat {
        let centroid = calculateCentroid(useCurrent: useCurrent)
        guard !centroid.x.isNaN else { return 0 }
        var total: CGFloat = 0, n = 0
        for c in changes where c.pressed && c.previousPressed {
            let p = useCurrent ? c.position : c.previousPosition
            total += hypot(p.x - centroid.x, p.y - centroid.y); n += 1
        }
        return total / CGFloat(max(1, n))
    }
    func calculatePan() -> CGPoint {
        let cur = calculateCentroid(useCurrent: true), prev = calculateCentroid(useCurrent: false)
        guard !cur.x.isNaN, !prev.x.isNaN else { return .zero }
        return CGPoint(x: cur.x - prev.x, y: cur.y - prev.y)
    }
    func calculateZoom() -> CGFloat {
        let cur = calculateCentroidSize(useCurrent: true), prev = calculateCentroidSize(useCurrent: false)
        return cur == 0 || prev == 0 ? 1 : cur / prev
    }
    /// Degrees.
    func calculateRotation() -> CGFloat {
        var n = 0
        for c in changes where c.previousPressed && c.pressed { n += 1 }
        guard n >= 2 else { return 0 }
        let cur = calculateCentroid(useCurrent: true), prev = calculateCentroid(useCurrent: false)
        var rotation: CGFloat = 0, weight: CGFloat = 0
        for c in changes where c.previousPressed && c.pressed {
            let a0 = atan2(c.previousPosition.y - prev.y, c.previousPosition.x - prev.x)
            let a1 = atan2(c.position.y - cur.y, c.position.x - cur.x)
            var d = a1 - a0
            if d > .pi { d -= 2 * .pi } else if d < -.pi { d += 2 * .pi }
            let w = hypot(c.position.x - cur.x + c.previousPosition.x - prev.x, c.position.y - cur.y + c.previousPosition.y - prev.y) / 2
            rotation += d * w; weight += w
        }
        return weight == 0 ? 0 : rotation / weight * 180 / .pi
    }
}

public extension PointerInputScope {
    /// Compose's `detectTransformGestures(panZoomLock) { centroid, pan, zoom, rotation -> }`.
    func detectTransformGestures(panZoomLock: Bool = false,
                                 onGesture: @escaping (CGPoint, CGPoint, CGFloat, CGFloat) -> Void) async throws {
        try await detectTransform(panZoomLock: panZoomLock, onEnd: {}, onGesture: onGesture)
    }

    /// `onEnd`: after each gesture, also one that is cancelled.
    internal func detectTransform(panZoomLock: Bool, canPan: @escaping (CGPoint) -> Bool = { _ in true }, onEnd: @escaping () -> Void, finalPass: Bool = false,
                                  onGesture: @escaping (CGPoint, CGPoint, CGFloat, CGFloat) -> Void) async throws {
        claimGestures([.drag, .multiTouch])
        try await awaitEachGesture { scope in
            var rotation: CGFloat = 0, zoom: CGFloat = 1, pan = CGPoint.zero
            var pastTouchSlop = false, lockedToPanZoom = false
            let slop = scope.viewConfiguration.touchSlop
            _ = try await scope.awaitFirstDown(requireUnconsumed: false)
            defer { onEnd() }
            while true {
                let e = try await scope.awaitPointerEvent()
                if e.changes.contains(where: { $0.isConsumed }) { break }
                let zoomChange = e.calculateZoom(), rotationChange = e.calculateRotation(), panChange = e.calculatePan()
                if !pastTouchSlop {
                    zoom *= zoomChange; rotation += rotationChange; pan.x += panChange.x; pan.y += panChange.y
                    let centroidSize = e.calculateCentroidSize(useCurrent: false)
                    let zoomMotion = abs(1 - zoom) * centroidSize
                    let rotationMotion = abs(rotation * .pi * centroidSize / 180)
                    let panMotion = hypot(pan.x, pan.y)
                    if zoomMotion > slop || rotationMotion > slop || (panMotion > slop && canPan(panChange)) {
                        pastTouchSlop = true
                        lockedToPanZoom = panZoomLock && rotationMotion < slop
                    }
                }
                if pastTouchSlop {
                    let centroid = e.calculateCentroid(useCurrent: false)
                    let effectiveRotation = lockedToPanZoom ? 0 : rotationChange
                    if effectiveRotation != 0 || zoomChange != 1 || (panChange != .zero && canPan(panChange)) {
                        onGesture(centroid, panChange, zoomChange, effectiveRotation)
                    }
                    for c in e.changes where c.positionChanged() { c.consume() }
                }
                if finalPass, try await scope.awaitPointerEvent(.final).changes.contains(where: { $0.isConsumed }), !pastTouchSlop { break }
                if !e.changes.contains(where: { $0.pressed }) { break }
            }
        }
    }
}
#endif
