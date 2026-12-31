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
// Modified for SwiftMultiplatform: translated to Swift. With the androidMain part.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

private let dialogButtonsPadding = EdgeInsets(left: 0, top: 0, right: 6, bottom: 8)

/// A dialog made to hold a DatePicker or a DateRangePicker.
public func DatePickerDialog(onDismissRequest: @escaping () -> Void, confirmButton: @escaping () -> Void, modifier: Modifier = .empty, dismissButton: (() -> Void)? = nil, shape: Shape? = nil,
                             tonalElevation: CGFloat? = nil, colors: DatePickerColors? = nil, properties: DialogProperties = DialogProperties(usePlatformDefaultWidth: false),
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onDismissRequest), SameClosure(f: confirmButton), modifier, SameClosure(f: dismissButton), shape as Any, tonalElevation as Any, colors as Any, properties, SameClosure(f: content)]) {
        let shape = shape ?? DatePickerDefaults.shape, colors = colors ?? DatePickerDefaults.colors()
        BasicAlertDialog(onDismissRequest: onDismissRequest, modifier: modifier.wrapContentHeight(), properties: properties, file: file, line: line, column: column) {
            Surface(Modifier.empty.requiredWidth(DatePickerModalTokens.containerWidth).sizeIn(maxHeight: DatePickerModalTokens.containerHeight), shape: shape, color: colors.containerColor,
                    tonalElevation: tonalElevation ?? DatePickerDefaults.TonalElevation) {
                Column(verticalArrangement: .spaceBetween) {
                    let focusManager = LocalFocusManager.current, isRtl = LocalLayoutDirection.current == .rtl
                    Box(Modifier.empty.weight(1, fill: false)) { content() }
                    Box(Modifier.empty.align(.centerEnd).paddingRelative(dialogButtonsPadding)) {
                        ProvideContentColorTextStyle(DialogTokens.actionLabelTextColor(LocalMaterialColorScheme.current), DialogTokens.actionLabelTextFont(LocalMaterialTypography.current)) {
                            let room = LocalMinimumInteractiveComponentSize.current - ButtonDefaults.MinHeight
                            AlertDialogFlowRow(mainAxisSpacing: 8, crossAxisSpacing: min(max(8 - room, 0), 8)) {
                                Box(Modifier.empty.onKeyEvent { event in
                                    if event.type == .keyDown && event.key == .Tab && !event.isShiftPressed {
                                        focusManager.moveFocus(.next)
                                        if dismissButton != nil { focusManager.moveFocus(.next) }
                                        return true
                                    } else if event.type == .keyDown && event.key == .Tab && dismissButton != nil {
                                        focusManager.moveFocus(isRtl ? .right : .left)
                                        return true
                                    }
                                    return false
                                }) { confirmButton() }
                                Box(Modifier.empty.onKeyEvent { event in
                                    let toConfirm: FocusDirection = isRtl ? .left : .right
                                    if event.type == .keyDown && event.key == .Tab && !event.isShiftPressed {
                                        if !focusManager.moveFocus(toConfirm) { focusManager.moveFocus(.next) }
                                        return true
                                    } else if event.type == .keyDown && event.key == .Tab {
                                        focusManager.moveFocus(toConfirm)
                                        focusManager.moveFocus(.previous)
                                        return true
                                    }
                                    return false
                                }) { dismissButton?() }
                            }
                        }
                    }
                }
            }
        }
    }
}
#endif
