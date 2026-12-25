/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift, with AndroidAlertDialog.android.kt. The screen reader's name for it, "Dialog", comes from Dialog and from the pane title on the box.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// A question over the screen, with its buttons: `onDismissRequest` is Back or a tap outside.
public func AlertDialog(onDismissRequest: @escaping () -> Void, confirmButton: @escaping () -> Void, modifier: Modifier = .empty, dismissButton: (() -> Void)? = nil, icon: (() -> Void)? = nil,
                        title: (() -> Void)? = nil, text: (() -> Void)? = nil, shape: Shape? = nil, containerColor: Color? = nil, iconContentColor: Color? = nil, titleContentColor: Color? = nil,
                        textContentColor: Color? = nil, tonalElevation: CGFloat = AlertDialogDefaults.TonalElevation, properties: DialogProperties = DialogProperties(), file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameClosure(f: onDismissRequest), SameClosure(f: confirmButton), modifier, SameClosure(f: dismissButton), SameClosure(f: icon), SameClosure(f: title), SameClosure(f: text), shape as Any, containerColor as Any, iconContentColor as Any, titleContentColor as Any, textContentColor as Any, tonalElevation, properties]) {
        BasicAlertDialog(onDismissRequest: onDismissRequest, modifier: modifier, properties: properties, file: file, line: line, column: column) {
            AlertDialogContent(buttons: {
                let room = LocalMinimumInteractiveComponentSize.current - ButtonDefaults.MinHeight
                AlertDialogFlowRow(mainAxisSpacing: 8, crossAxisSpacing: min(max(8 - room, 0), 8)) { confirmButton(); dismissButton?() }
            }, icon: icon, title: title, text: text, shape: shape ?? AlertDialogDefaults.shape, containerColor: containerColor ?? AlertDialogDefaults.containerColor, tonalElevation: tonalElevation,
               buttonContentColor: DialogTokens.actionLabelTextColor(LocalMaterialColorScheme.current), iconContentColor: iconContentColor ?? AlertDialogDefaults.iconContentColor,
               titleContentColor: titleContentColor ?? AlertDialogDefaults.titleContentColor, textContentColor: textContentColor ?? AlertDialogDefaults.textContentColor)
        }
    }
}

/// A dialog of the usual width with anything in it.
public func BasicAlertDialog(onDismissRequest: @escaping () -> Void, modifier: Modifier = .empty, properties: DialogProperties = DialogProperties(), file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onDismissRequest), modifier, properties, SameClosure(f: content)]) {
        Dialog(onDismissRequest: onDismissRequest, properties: properties, file: file, line: line, column: column) {
            var box = modifier.sizeIn(minWidth: 280, maxWidth: 560)
    #if os(Android) || os(Linux)
            box = box.semantics { $0.paneTitle = composeString("m3c_dialog", "Dialog") }
    #endif
            Box(box, propagateMinConstraints: true, content: content)
        }
    }
}

public enum AlertDialogDefaults {
    public static let IconSize = DialogTokens.iconSize, TonalElevation: CGFloat = 0
    public static var shape: Shape { DialogTokens.containerShape(LocalMaterialShapes.current) }
    public static var containerColor: Color { DialogTokens.containerColor(LocalMaterialColorScheme.current) }
    public static var iconContentColor: Color { DialogTokens.iconColor(LocalMaterialColorScheme.current) }
    public static var titleContentColor: Color { DialogTokens.headlineColor(LocalMaterialColorScheme.current) }
    public static var textContentColor: Color { DialogTokens.supportingTextColor(LocalMaterialColorScheme.current) }
}

func AlertDialogContent(buttons: @escaping () -> Void, modifier: Modifier = .empty, icon: (() -> Void)?, title: (() -> Void)?, text: (() -> Void)?, shape: Shape, containerColor: Color, tonalElevation: CGFloat,
                        buttonContentColor: Color, iconContentColor: Color, titleContentColor: Color, textContentColor: Color) {
    Surface(modifier, shape: shape, color: containerColor, tonalElevation: tonalElevation) {
        let precise = shouldUsePrecisionPointerComponentSizing
        Column(Modifier.empty.padding(precise ? 20 : 24)) {
            let type = LocalMaterialTypography.current
            if let icon {
                CompositionLocalProvider(LocalContentColor.provides(iconContentColor)) { Box(Modifier.empty.padding(EdgeInsets(bottom: 16)).align(.center), content: icon) }
            }
            if let title {
                var headline = DialogTokens.headlineFont(type)
                if precise { headline = type.headlineSmall.copy(size: 20); headline.lineHeight = .sp(26) }
                ProvideContentColorTextStyle(titleContentColor, headline) { Box(Modifier.empty.padding(EdgeInsets(bottom: 16)).align(icon == nil ? .centerStart : .center), content: title) }
            }
            if let text {
                ProvideContentColorTextStyle(textContentColor, DialogTokens.supportingTextFont(type)) {
                    Box(Modifier.empty.weight(1, fill: false).padding(EdgeInsets(bottom: precise ? 16 : 24)).align(.centerStart), content: text)
                }
            }
            Box(Modifier.empty.align(.centerEnd)) { ProvideContentColorTextStyle(buttonContentColor, DialogTokens.actionLabelTextFont(type), content: buttons) }
        }
    }
}

/// The buttons, the first one last; when they don't fit next to each other it is on top.
func AlertDialogFlowRow(mainAxisSpacing: CGFloat, crossAxisSpacing: CGFloat, content: @escaping () -> Void) {
    let direction = LocalLayoutDirection.current
    CompositionLocalProvider(LocalLayoutDirection.provides(direction == .ltr ? .rtl : .ltr)) {
        FlowRow(horizontalArrangement: .spacedBy(mainAxisSpacing), verticalArrangement: .spacedBy(crossAxisSpacing)) {
            CompositionLocalProvider(LocalLayoutDirection.provides(direction), content: content)
        }
    }
}
#endif
