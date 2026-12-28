/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; events go in through the ComposeView's own pointer, hover, wheel, key and rotary handling. A held key is repeated on Android only: on Apple a ComposeView gets no key repeats.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

/// Pressed pointers, the mouse's place and buttons, and the keys that are down: they outlive an injection block.
/// A call that Compose refuses (lifting a pointer that is not down) is remembered and thrown when the block ends.
final class InputDispatcher {
    let touch = PersistentTouchState()
    var cursor = CursorInputState()
    var keys = KeyInputState()
    /// A touch pad's fingers that are down, and what its last event said of them.
    var indirectPointers: [Int: CGPoint] = [:]
    var indirectConverter = IndirectPointerConverter()
    /// A finger was moved and no event has said so yet.
    var indirectMoved = false
    private var failure: ComposeTestAssertionError?

    func check(_ condition: Bool, _ message: @autoclosure () -> String) -> Bool {
        if !condition, failure == nil { failure = ComposeTestAssertionError(message()) }
        return condition
    }
    func throwFailure() throws {
        if let f = failure { failure = nil; throw f }
    }
}

enum InputSource { case mouse, trackpad }

struct CursorInputState {
    var pressedButtons: Set<Int> = []
    /// In the view's coordinates.
    var lastPosition = CGPoint.zero
    var isEntered = false
    var source: InputSource?
    /// A press that went to closing a popup: nothing under it hears of it.
    var swallowed = false
    var pressCount = 0
    /// The drag as a pan recognizer sees it.
    let drag = PersistentTouchState()
    /// How far the trackpad's swipe has gone, and how much its pinch has scaled; nil while there is none.
    var panAccumulated: CGPoint?
    var scaleAccumulated: CGFloat?
    /// What the swipe scrolls, one way each, when no handler takes it.
    var panScroll: [Bool: (chain: ScrollChain, position: CGFloat, velocity: VelocityTracker)] = [:]
    var buttons: PointerButtons { PointerButtons(packedValue: pressedButtons.reduce(0, |)) }
}

enum LockKeyState {
    case upAndOff, downAndOn, upAndOn, downAndOptional
    var isOn: Bool { self != .upAndOff }
    var next: LockKeyState {
        switch self {
        case .upAndOff: return .downAndOn
        case .downAndOn: return .upAndOn
        case .upAndOn: return .downAndOptional
        case .downAndOptional: return .upAndOff
        }
    }
}

struct KeyInputState {
    private(set) var downKeys: Set<Key> = []
    var capsLock = LockKeyState.upAndOff, numLock = LockKeyState.upAndOff, scrollLock = LockKeyState.upAndOff

    func isKeyDown(_ key: Key) -> Bool { downKeys.contains(key) }
    mutating func setKeyDown(_ key: Key) { downKeys.insert(key); updateLockKeys(key) }
    mutating func setKeyUp(_ key: Key) { downKeys.remove(key); updateLockKeys(key); if repeatKey == key { repeatKey = nil } }
    /// The last key pressed, while it is held, and when Android sends its next repeat.
    var repeatKey: Key?, nextRepeat: Int64 = 0
    private mutating func updateLockKeys(_ key: Key) {
        switch key {
        case .CapsLock: capsLock = capsLock.next
        case .NumLock: numLock = numLock.next
        case .ScrollLock: scrollLock = scrollLock.next
        default: break
        }
    }
    private func any(_ a: Key, _ b: Key) -> Bool { isKeyDown(a) || isKeyDown(b) }
    var isShiftDown: Bool { any(.ShiftLeft, .ShiftRight) }
    var isCtrlDown: Bool { any(.CtrlLeft, .CtrlRight) }
    var isAltDown: Bool { any(.AltLeft, .AltRight) }
    var isMetaDown: Bool { any(.MetaLeft, .MetaRight) }
    /// The meta state pointer events and `LocalWindowInfo` see.
    var modifiers: PointerKeyboardModifiers {
        var m = 0
        if isShiftDown { m |= 0x1 }
        if isAltDown { m |= 0x2 }
        if isKeyDown(.Function) { m |= 0x8 }
        if isCtrlDown { m |= 0x1000 }
        if isMetaDown { m |= 0x10000 }
        if capsLock.isOn { m |= 0x100000 }
        if numLock.isOn { m |= 0x200000 }
        if scrollLock.isOn { m |= 0x400000 }
        return PointerKeyboardModifiers(packedValue: m)
    }
}

// MARK: - The mouse (and the trackpad's pointer), as ComposeView hears it

extension InjectionContext {
    private var isInView: Bool { view.bounds.contains(input.cursor.lastPosition) }

    /// The hover recognizer; while a button is down the dispatcher keeps it for after the release.
    private func hover(_ p: CGPoint?) {
        #if targetEnvironment(macCatalyst)
        view.hoverScrollers(p)
        #endif
        view.pointerDispatcher.hover(at: p, uptime: uptime)
    }

    private func sendPointer(pressed: Bool) {
        let c = input.cursor
        guard !c.swallowed else { return }
        var buttons = c.buttons
        // A click with Control held is a right click.
        #if !(os(Android) || os(Linux))      // Apple's Control-click; Android and Linux send the primary button with Control held
        if buttons.isPrimaryPressed, input.keys.isCtrlDown { buttons = PointerButtons(packedValue: 2) }
        #endif
        PointerTimeoutClock.advance(to: Double(test.mainClock.nanos) / 1e9)
        view.pointerDispatcher.process([.init(id: PointerId(value: -1000 - c.pressCount), position: c.lastPosition, pressed: pressed,
                                              pressure: pressed ? 1 : 0, type: .mouse, altitude: nil, azimuth: nil)],
                                       uptime: uptime, platform: nil, buttons: buttons)
    }

    private func name(_ s: InputSource) -> String { s == .mouse ? "mouse" : "trackpad" }

    func cursorPress(_ button: Int, _ source: InputSource) {
        let c = input.cursor
        guard input.check(!c.pressedButtons.contains(button), "Cannot send \(name(source)) button down event, button \(button) is already pressed"),
              input.check(isInView || !c.pressedButtons.isEmpty, "Cannot start a \(name(source)) gesture outside the Compose root bounds, "
                + "\(name(source)) position is \(c.lastPosition) and bounds are \(view.bounds)") else { return }
        if let other = c.source, other != source, !c.pressedButtons.isEmpty { cursorCancel(other) }
        cancelTouch()
        input.cursor.source = source
        let first = input.cursor.pressedButtons.isEmpty
        input.cursor.pressedButtons.insert(button)
        if first {
            input.cursor.pressCount += 1
            input.cursor.isEntered = false
            input.cursor.swallowed = view.dismissPopupIfOutside(input.cursor.lastPosition)
            let drag = input.cursor.drag
            drag.reset()
            if button == 1, !input.cursor.swallowed {
                drag.pointers[0] = input.cursor.lastPosition
                drag.downAt[0] = input.cursor.lastPosition
                drag.tracker.addPosition(timeMillis: Double(uptime), position: input.cursor.lastPosition)
            }
        }
        sendPointer(pressed: true)
        test.pump()
    }

    func cursorMove(_ position: CGPoint, _ source: InputSource) {
        if let other = input.cursor.source, other != source, !input.cursor.pressedButtons.isEmpty { cursorCancel(other) }
        cancelTouch()
        input.cursor.source = source
        let old = input.cursor.lastPosition
        input.cursor.lastPosition = position
        if input.cursor.pressedButtons.isEmpty {
            input.cursor.isEntered = isInView
            hover(isInView ? position : nil)
        } else {
            let drag = input.cursor.drag
            if drag.pointers[0] != nil {
                drag.pointers[0] = position
                drag.tracker.addPosition(timeMillis: Double(uptime), position: position); drag.lastMove = uptime
            }
            hover(isInView ? position : nil)
            if let chain = drag.chain {
                let d = -(drag.vertical ? position.y - old.y : position.x - old.x)
                MainActor.assumeIsolated { chain.dispatchDrag(d) }
            } else {
                sendPointer(pressed: true)
                #if !(os(Android) || os(Linux))      // there a mouse drag selects and does not scroll, also in the view
                drag.maybeStartPan(0, in: view)
                #endif
            }
        }
        test.pump()
    }

    func cursorRelease(_ button: Int, _ source: InputSource) {
        guard input.check(input.cursor.pressedButtons.contains(button), "Cannot send \(name(source)) button up event, button \(button) is not pressed") else { return }
        input.cursor.pressedButtons.remove(button)
        guard input.cursor.pressedButtons.isEmpty else { sendPointer(pressed: true); test.pump(); return }
        let drag = input.cursor.drag
        if let chain = drag.chain {
            if uptime - drag.lastMove > 40 { drag.tracker.addPosition(timeMillis: Double(uptime), position: input.cursor.lastPosition) }
            let v = drag.tracker.calculateVelocity()
            let r = -(drag.vertical ? v.y : v.x)
            MainActor.assumeIsolated { chain.release(velocity: r) }
        } else {
            // Comes back once the button is up.
            if isInView, !input.cursor.swallowed { hover(input.cursor.lastPosition) }
            sendPointer(pressed: false)
        }
        drag.reset()
        input.cursor.swallowed = false
        input.cursor.isEntered = isInView
        input.cursor.source = isInView ? source : nil
        test.pump()
    }

    func cursorEnter(_ position: CGPoint, _ source: InputSource) {
        let n = name(source)
        guard input.check(!input.cursor.isEntered, "Cannot send \(n) hover enter event, \(n) is already hovering"),
              input.check(input.cursor.pressedButtons.isEmpty, "Cannot send \(n) hover enter event, \(n) buttons are down"),
              input.check(view.bounds.contains(position), "Cannot send \(n) hover enter event, \(position) is out of bounds") else { return }
        input.cursor.source = source
        input.cursor.lastPosition = position
        input.cursor.isEntered = true
        hover(position)
        test.pump()
    }

    func cursorExit(_ position: CGPoint, _ source: InputSource) {
        let n = name(source)
        guard input.check(input.cursor.isEntered, "Cannot send \(n) hover exit event, \(n) is not hovering") else { return }
        input.cursor.lastPosition = position
        input.cursor.isEntered = false
        input.cursor.source = nil
        hover(nil)
        test.pump()
    }

    func cursorCancel(_ source: InputSource) {
        let n = name(source)
        guard input.check(!input.cursor.pressedButtons.isEmpty, "Cannot send \(n) cancel event, no \(n) buttons are pressed"),
              input.check(input.cursor.source == source, "Cannot send \(n) cancel event, since the current cursor input isn't a \(n)") else { return }
        input.cursor.pressedButtons.removeAll()
        view.pointerDispatcher.cancelAll()
        if let chain = input.cursor.drag.chain { MainActor.assumeIsolated { chain.release(velocity: 0) } }
        input.cursor.drag.reset()
        input.cursor.swallowed = false
        input.cursor.source = nil
        test.pump()
    }

    // MARK: A trackpad's two-finger swipe and pinch (Compose's enqueueTrackpadPan… and …Scale…)

    /// Buttons that are down are let go, and the pointer stops hovering: the fingers on the trackpad take over.
    private func startTrackpadGesture() {
        cancelTouch()
        if input.cursor.source == .mouse, !input.cursor.pressedButtons.isEmpty { cursorCancel(.mouse) }
        for button in input.cursor.pressedButtons.sorted() { cursorRelease(button, .trackpad) }
        if input.cursor.isEntered { cursorExit(input.cursor.lastPosition, .trackpad) }
    }
    private func endTrackpadGesture() {
        input.cursor.source = .trackpad
        if isInView, input.cursor.pressedButtons.isEmpty, !input.cursor.isEntered { cursorEnter(input.cursor.lastPosition, .trackpad) }
    }
    /// True if a handler consumed it.
    private func sendTrackpad(_ type: PointerEventType, at p: CGPoint, pan: CGPoint = .zero, scale: CGFloat = 1) -> Bool {
        PointerTimeoutClock.advance(to: Double(test.mainClock.nanos) / 1e9)
        return view.pointerDispatcher.trackpad(type, at: p, pan: pan, scale: scale, uptime: uptime, platform: nil)
    }

    func trackpadPanStart() {
        input.cursor.source = .trackpad
        guard input.check(input.cursor.panAccumulated == nil, "Cannot send trackpad pan start event, a pan gesture is already in progress") else { return }
        input.cursor.panAccumulated = .zero
        guard isInView else { return }
        startTrackpadGesture()
        input.cursor.source = .trackpad
        _ = sendTrackpad(.panStart, at: input.cursor.lastPosition)
        test.pump()
    }

    /// `delta`: the way the fingers go, and so the content; the event's `panOffset` is the other way round, as on Android.
    func trackpadPanMove(_ delta: CGPoint) {
        input.cursor.source = .trackpad
        guard input.check(input.cursor.panAccumulated != nil, "Cannot send trackpad pan move event, no pan gesture is in progress"),
              let before = input.cursor.panAccumulated else { return }
        let sum = CGPoint(x: before.x + delta.x, y: before.y + delta.y)
        input.cursor.panAccumulated = sum
        guard isInView else { return }
        let start = input.cursor.lastPosition, offset = CGPoint(x: -delta.x, y: -delta.y)
        if !sendTrackpad(.panMove, at: CGPoint(x: start.x + sum.x, y: start.y + sum.y), pan: offset) {
            for (vertical, d) in [(true, offset.y), (false, offset.x)] where d != 0 { panScroll(vertical: vertical, by: d, at: start) }
        }
        test.pump()
    }

    /// Positive goes toward the end, as the scroll chain counts.
    private func panScroll(vertical: Bool, by d: CGFloat, at p: CGPoint) {
        let clock = view.recomposer.frameClock
        if input.cursor.panScroll[vertical] == nil {
            let entries = view.rootNode.scrollChain(at: p, vertical: vertical)
            guard let chain = MainActor.assumeIsolated({ ScrollChain(entries: entries, vertical: vertical, clock: clock) }) else { return }
            MainActor.assumeIsolated { chain.begin() }
            var velocity = VelocityTracker()
            velocity.addPosition(timeMillis: Double(uptime - TouchInjectionScope.eventPeriodMillis), position: .zero)
            input.cursor.panScroll[vertical] = (chain, 0, velocity)
        }
        guard var s = input.cursor.panScroll[vertical] else { return }
        s.position += d
        s.velocity.addPosition(timeMillis: Double(uptime), position: CGPoint(x: s.position, y: 0))
        input.cursor.panScroll[vertical] = s
        MainActor.assumeIsolated { s.chain.dispatchDrag(d) }
    }

    func trackpadPanEnd() {
        input.cursor.source = .trackpad
        guard input.check(input.cursor.panAccumulated != nil, "Cannot send trackpad pan end event, no pan gesture is in progress"),
              let sum = input.cursor.panAccumulated else { return }
        input.cursor.panAccumulated = nil
        let scrolled = input.cursor.panScroll
        input.cursor.panScroll = [:]
        if isInView {
            let start = input.cursor.lastPosition
            _ = sendTrackpad(.panEnd, at: CGPoint(x: start.x + sum.x, y: start.y + sum.y))
        }
        for s in scrolled.values {
            let v = s.velocity.calculateVelocity().x
            MainActor.assumeIsolated { s.chain.release(velocity: v) }
        }
        endTrackpadGesture()
        test.pump()
    }

    func trackpadScaleStart() {
        input.cursor.source = .trackpad
        guard input.check(input.cursor.scaleAccumulated == nil, "Cannot send trackpad scale start event, a scale gesture is already in progress") else { return }
        input.cursor.scaleAccumulated = 1
        guard isInView else { return }
        startTrackpadGesture()
        input.cursor.source = .trackpad
        _ = sendTrackpad(.scaleStart, at: input.cursor.lastPosition)
        test.pump()
    }

    func trackpadScaleChange(_ factor: CGFloat) {
        input.cursor.source = .trackpad
        guard input.check(input.cursor.scaleAccumulated != nil, "Cannot send trackpad scale change event, no scale gesture is in progress"),
              let sum = input.cursor.scaleAccumulated else { return }
        input.cursor.scaleAccumulated = sum * factor
        guard isInView else { return }
        _ = sendTrackpad(.scaleChange, at: input.cursor.lastPosition, scale: factor)
        test.pump()
    }

    func trackpadScaleEnd() {
        input.cursor.source = .trackpad
        guard input.check(input.cursor.scaleAccumulated != nil, "Cannot send trackpad scale end event, no scale gesture is in progress") else { return }
        input.cursor.scaleAccumulated = nil
        if isInView { _ = sendTrackpad(.scaleEnd, at: input.cursor.lastPosition) }
        endTrackpadGesture()
        test.pump()
    }

    /// The wheel: offered to the pointer handlers, else it scrolls what is under the pointer. `delta` is in points.
    func cursorScroll(_ delta: CGPoint) {
        cursorMove(input.cursor.lastPosition, .mouse)
        let p = input.cursor.lastPosition
        guard view.bounds.contains(p) else { return }
        if !view.pointerDispatcher.scroll(at: p, delta: delta, uptime: uptime) {
            var vertical = abs(delta.y) >= abs(delta.x)
            var entries = view.rootNode.scrollChain(at: p, vertical: vertical)
            if entries.isEmpty { vertical.toggle(); entries = view.rootNode.scrollChain(at: p, vertical: vertical) }
            let clock = view.recomposer.frameClock, d = vertical ? delta.y : delta.x
            MainActor.assumeIsolated {
                if let chain = ScrollChain(entries: entries, vertical: vertical, clock: clock) {
                    chain.begin(); chain.dispatchDrag(d); chain.release(velocity: 0)
                }
            }
        }
        test.pump()
    }

    /// A finger coming down ends what the mouse was doing.
    func endCursorForTouch() {
        if let s = input.cursor.source, !input.cursor.pressedButtons.isEmpty { cursorCancel(s) }
        else if input.cursor.isEntered { cursorExit(input.cursor.lastPosition, input.cursor.source ?? .mouse) }
    }

    func cancelTouch() {
        let t = input.touch
        guard !t.pointers.isEmpty else { return }
        view.pointerDispatcher.cancelAll()
        if let chain = t.chain { MainActor.assumeIsolated { chain.release(velocity: 0) } }
        t.reset()
    }
}
#endif
