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
// Modified for SwiftMultiplatform: translated to Swift: a source that repeats another one's interactions, as sources are observed directly here.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// The same interactions with every press moved by `delta`, for a ripple in another place than what is pressed.
func rememberMappedInteractionSource(_ source: InteractionSource, _ delta: @escaping () -> CGPoint) -> MutableInteractionSource {
    let mapped = remember { MutableInteractionSource() }
    DisposableEffect(ObjectIdentifier(source)) {
        var presses: [ObjectIdentifier: PressInteraction.Press] = [:]
        let token = source.addObserver { i in
            switch i {
            case let p as PressInteraction.Press:
                let d = delta(), moved = PressInteraction.Press(pressPosition: CGPoint(x: p.pressPosition.x - d.x, y: p.pressPosition.y - d.y))
                presses[ObjectIdentifier(p)] = moved; mapped.emit(moved)
            case let r as PressInteraction.Release:
                if let p = presses.removeValue(forKey: ObjectIdentifier(r.press)) { mapped.emit(PressInteraction.Release(press: p)) } else { mapped.emit(r) }
            case let c as PressInteraction.Cancel:
                if let p = presses.removeValue(forKey: ObjectIdentifier(c.press)) { mapped.emit(PressInteraction.Cancel(press: p)) } else { mapped.emit(c) }
            default: mapped.emit(i)
            }
        }
        return {
            source.removeObserver(token)
            for p in presses.values { mapped.emit(PressInteraction.Cancel(press: p)) }
        }
    }
    return mapped
}
#endif
