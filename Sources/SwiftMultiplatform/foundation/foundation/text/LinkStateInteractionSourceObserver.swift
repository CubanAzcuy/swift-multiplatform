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
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

final class LinkStateInteractionSourceObserver {
    private let interactionSource: any InteractionSource
    private let Focused = 0b001, Hovered = 0b010, Pressed = 0b100
    private let interactionState = mutableStateOf(0b000)
    private var interactions: [any Interaction] = []

    init(_ interactionSource: any InteractionSource) { self.interactionSource = interactionSource }

    func collectInteractionsForLinks() async {
        for await interaction in interactionSource.interactions { collect(interaction) }
    }

    func collect(_ interaction: any Interaction) {
        func remove(_ start: AnyObject) { interactions.removeAll { $0 as AnyObject === start } }
        switch interaction {
        case is HoverInteraction.Enter, is FocusInteraction.Focus, is PressInteraction.Press: interactions.append(interaction)
        case let x as HoverInteraction.Exit: remove(x.enter)
        case let u as FocusInteraction.Unfocus: remove(u.focus)
        case let r as PressInteraction.Release: remove(r.press)
        case let c as PressInteraction.Cancel: remove(c.press)
        default: break
        }
        var state = 0
        for i in interactions {
            if i is HoverInteraction.Enter { state |= Hovered }
            if i is FocusInteraction.Focus { state |= Focused }
            if i is PressInteraction.Press { state |= Pressed }
        }
        if state != interactionState.value { interactionState.value = state }
    }

    var isFocused: Bool { interactionState.value & Focused != 0 }
    var isHovered: Bool { interactionState.value & Hovered != 0 }
    var isPressed: Bool { interactionState.value & Pressed != 0 }
}
#endif
