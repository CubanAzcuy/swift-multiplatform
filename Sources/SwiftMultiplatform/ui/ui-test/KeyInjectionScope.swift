/*
 * Copyright 2022 The Android Open Source Project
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
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

private let DefaultKeyPressDurationMillis: Int64 = 50
private let DefaultPauseDurationBetweenKeyPressesMillis: Int64 = 50

/// Compose's KeyInjectionScope: a hardware keyboard. The keys go to what has the focus, as a ComposeView's do; a printable key or
/// Backspace nothing handled goes on to the focused text field.
public final class KeyInjectionScope: InjectionScope {
    let context: InjectionContext
    init(_ context: InjectionContext) { self.context = context }

    public var visibleSize: CGSize { context.bounds.size }
    public var viewConfiguration: ViewConfiguration { context.viewConfiguration }
    public func advanceEventTime(_ millis: Int64 = TouchInjectionScope.eventPeriodMillis) {
        #if os(Android) || os(Linux)
        // As Google's: a held key repeats after 400 ms, then every 50.
        let end = context.uptime + millis
        while let key = context.input.keys.repeatKey, context.input.keys.nextRepeat <= end {
            context.advanceEventTime(max(0, context.input.keys.nextRepeat - context.uptime))
            context.input.keys.nextRepeat += 50
            send(key, .keyDown)
        }
        context.advanceEventTime(max(0, end - context.uptime))
        #else
        context.advanceEventTime(millis)
        #endif
    }

    public var isCapsLockOn: Bool { context.input.keys.capsLock.isOn }
    public var isNumLockOn: Bool { context.input.keys.numLock.isOn }
    public var isScrollLockOn: Bool { context.input.keys.scrollLock.isOn }
    public func isKeyDown(_ key: Key) -> Bool { context.input.keys.isKeyDown(key) }

    public func keyDown(_ key: Key) {
        guard context.input.check(!isKeyDown(key), "Cannot send key down event, \(key) is already pressed down.") else { return }
        context.input.keys.setKeyDown(key)
        context.input.keys.repeatKey = key; context.input.keys.nextRepeat = context.uptime + 400
        send(key, .keyDown)
    }
    public func keyUp(_ key: Key) {
        guard context.input.check(isKeyDown(key), "Cannot send key up event, \(key) is not pressed down.") else { return }
        context.input.keys.setKeyUp(key)
        send(key, .keyUp)
    }
    private func send(_ key: Key, _ type: KeyEventType) {
        let k = context.input.keys
        PointerKeyboardModifiers.hold(k.modifiers)
        let text = k.isCtrlDown || k.isMetaDown ? "" : typedCharacters(key, shift: k.isShiftDown, capsLock: k.capsLock.isOn)
        context.view.injectKeyEvent(KeyEvent(key: key, type: type, characters: text, shift: k.isShiftDown, ctrl: k.isCtrlDown,
                                             alt: k.isAltDown, meta: k.isMetaDown))
        context.test.pump()
    }

    public func pressKey(_ key: Key, pressDurationMillis: Int64 = 50) {
        keyDown(key)
        advanceEventTime(pressDurationMillis)
        keyUp(key)
    }
    public func withKeyDown(_ key: Key, _ block: () throws -> Void) rethrows {
        keyDown(key)
        defer { keyUp(key) }
        try block()
    }
    public func withKeysDown(_ keys: [Key], _ block: () throws -> Void) rethrows {
        keys.forEach { keyDown($0) }
        defer { keys.forEach { keyUp($0) } }
        try block()
    }
    private func pressKeys(_ keys: [Key]) {
        for (i, key) in keys.enumerated() {
            if i != 0 { advanceEventTime(DefaultPauseDurationBetweenKeyPressesMillis) }
            pressKey(key, pressDurationMillis: DefaultKeyPressDurationMillis)
        }
    }
    public func withKeyToggled(_ key: Key, _ block: () throws -> Void) rethrows {
        pressKey(key)
        defer { pressKey(key) }
        try block()
    }
    public func withKeysToggled(_ keys: [Key], _ block: () throws -> Void) rethrows {
        pressKeys(keys)
        defer { pressKeys(keys) }
        try block()
    }
    public var isFnDown: Bool { isKeyDown(.Function) }
    public var isCtrlDown: Bool { context.input.keys.isCtrlDown }
    public var isAltDown: Bool { context.input.keys.isAltDown }
    public var isMetaDown: Bool { context.input.keys.isMetaDown }
    public var isShiftDown: Bool { context.input.keys.isShiftDown }
}
#endif
