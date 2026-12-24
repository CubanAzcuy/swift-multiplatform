/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: InputMode and InputModeManager, translated to Swift. There is one manager, as the app has one window; Kotlin tells it when Android leaves or enters touch mode.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

public enum InputMode: Equatable {
    case touch, keyboard
    public static let Touch = InputMode.touch, Keyboard = InputMode.keyboard
}

public final class InputModeManager {
    nonisolated(unsafe) static let shared = InputModeManager()
    private let state = mutableStateOf(InputMode.touch)
    var onChange: (InputMode) -> Void = { _ in }
    var current: InputMode { state.untrackedValue }
    public var inputMode: InputMode { state.value }
    /// Android can't be put in touch mode from here.
    @discardableResult public func requestInputMode(_ mode: InputMode) -> Bool {
        if mode == .keyboard { set(.keyboard) }
        return current == mode
    }
    func set(_ mode: InputMode) {
        if mode == current { return }
        state.value = mode
        onChange(mode)
    }
}

public let LocalInputModeManager = staticCompositionLocalOf { InputModeManager.shared }
#endif
