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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

let platformDefaultKeyMapping: KeyMapping = AndroidKeyMapping()

private struct AndroidKeyMapping: KeyMapping {
    func map(_ event: KeyEvent) -> KeyCommand? {
        var command: KeyCommand?
        switch event.modifiers {
        case .AltShift:
            switch event.key {
            case .DirectionLeft: command = .SELECT_LINE_LEFT
            case .DirectionRight: command = .SELECT_LINE_RIGHT
            case .DirectionUp: command = .SELECT_HOME
            case .DirectionDown: command = .SELECT_END
            default: break
            }
        case .Alt:
            switch event.key {
            case .DirectionLeft: command = .LINE_LEFT
            case .DirectionRight: command = .LINE_RIGHT
            case .DirectionUp: command = .HOME
            case .DirectionDown: command = .END
            case .Backspace: command = .DELETE_FROM_LINE_START
            default: break
            }
        default: break
        }
        return command ?? defaultKeyMapping.map(event)
    }
}
#endif
