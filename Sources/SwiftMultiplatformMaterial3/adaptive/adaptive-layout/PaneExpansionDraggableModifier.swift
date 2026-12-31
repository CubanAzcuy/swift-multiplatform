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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

public extension Modifier {
    /// Makes a drag handle move the split between two panes, with accessibility actions to the anchors.
    /// `semanticsProperties` replaces those semantics; an `onClick` in it is also what a tap does.
    __consuming func paneExpansionDraggable(_ state: PaneExpansionState, minTouchTargetSize: Dp, interactionSource: MutableInteractionSource,
                                semanticsProperties: ((SemanticsPropertyReceiver) -> Void)? = nil,
                                file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        var m = draggable(state, orientation: .horizontal, interactionSource: interactionSource,
                          onDragStarted: { _ in state.onDragStarted() }, onDragStopped: { state.onDragStopped($0) },
                          file: file, line: line, column: column)
        if let semanticsProperties {
            let probe = SemanticsPropertyReceiver()
            semanticsProperties(probe)
            if let click = probe.onClick?.action {
                m = m.clickable(interactionSource: interactionSource, indication: nil, onClick: { _ = click() })
            }
        }
        #if os(Android) || os(Linux)
        m = m.systemGestureExclusion()
        #endif
        if let semanticsProperties {
            m = m.semantics(mergeDescendants: true, file: file, line: line, column: column, semanticsProperties)
        } else {
            m = m.semantics(mergeDescendants: true, file: file, line: line, column: column) { s in
                s.contentDescription = composeString("m3_adaptive_default_pane_expansion_drag_handle_content_description", "Pane expansion drag handle")
                if let current = state.currentAnchor { s.stateDescription = formatString(composeString("m3_adaptive_default_pane_expansion_drag_handle_state_description", "Current pane split, %1$s"), current.label) }
                guard let next = state.nextAnchor else { return }
                s.onClick(label: formatString(composeString("m3_adaptive_default_pane_expansion_drag_handle_action_description", "Change pane split to %1$s"), next.label)) {
                    _ = state.scope?.launch { await state.animateTo(next) }
                    return true
                }
            }
        }
        return m.then(MinTouchTargetSizeElement(size: minTouchTargetSize))
    }
}
#endif
