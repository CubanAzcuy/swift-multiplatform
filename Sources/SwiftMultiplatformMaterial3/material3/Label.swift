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
// Modified for SwiftMultiplatform: translated to Swift. A persistent TooltipState stands in for LabelStateImpl.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A label above `content` that shows while it is pressed, dragged or hovered (or always, with `isPersistent`).
/// `label` is composed like a tooltip: `{ $0.PlainTooltip { } }`.
public func Label(label: @escaping (TooltipScope) -> Void, modifier: Modifier = .empty, interactionSource: MutableInteractionSource? = nil,
                  isPersistent: Bool = false, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                  content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameFunction(label), modifier, interactionSource as Any, isPersistent, SameClosure(f: content)]) {
        let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }
        let source = interactionSource ?? own
        let positionProvider = TooltipDefaults.rememberTooltipPositionProvider(.above, file: file, line: line, column: column)
        let state = remember(isPersistent, file: file, line: line, column: column) {
            // Its own mutex: it neither dismisses the tooltip that is up nor is dismissed by one.
            TooltipState(initialIsVisible: isPersistent, isPersistent: true, mutatorMutex: MutatorMutex())
        }
        let anchor = remember(file: file, line: line, column: column) { mutableStateOf(LayoutCoordinates?.none) }
        let scope = remember(ObjectIdentifier(positionProvider), file: file, line: line, column: column) { TooltipScope({ anchor.value }, positionProvider) }
        BasicTooltipBox(positionProvider: positionProvider, tooltip: { label(scope) }, state: state, modifier: modifier, onDismissRequest: isPersistent ? {} : nil,
                        focusable: false, enableUserInput: false, hasAction: false, file: file, line: line, column: column) {
            Box(Modifier.empty.onGloballyPositioned { anchor.value = $0 }) { content() }
        }
        if !isPersistent {
            LaunchedEffect(ObjectIdentifier(source), file: file, line: line, column: column) { _ in
                var active: [AnyObject] = []
                var wasVisible = false
                for await interaction in source.interactions {
                    switch interaction {
                    case let i as PressInteraction.Press: active.append(i)
                    case let i as DragInteraction.Start: active.append(i)
                    case let i as HoverInteraction.Enter: active.append(i)
                    case let i as PressInteraction.Release: active.removeAll { $0 === i.press }
                    case let i as PressInteraction.Cancel: active.removeAll { $0 === i.press }
                    case let i as DragInteraction.Stop: active.removeAll { $0 === i.start }
                    case let i as DragInteraction.Cancel: active.removeAll { $0 === i.start }
                    case let i as HoverInteraction.Exit: active.removeAll { $0 === i.enter }
                    default: break
                    }
                    let isVisible = !active.isEmpty
                    if isVisible != wasVisible {
                        wasVisible = isVisible
                        if isVisible { Task { @MainActor in await state.show(.userInput) } } else { state.dismiss() }
                    }
                }
            }
        }
    }
}
#endif
