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
// Modified for SwiftMultiplatform: translated to Swift, with ModalBottomSheet.android.kt; the dialog is internal/BasicEdgeToEdgeDialog.android.swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// The dialog's window: whether it can be in screenshots, what closes it, and dark (`true`) or light system bar icons (nil follows the content colour).
public struct ModalBottomSheetProperties: Equatable {
    public var securePolicy: SecureFlagPolicy
    public var shouldDismissOnBackPress, shouldDismissOnClickOutside: Bool
    var isAppearanceLightStatusBars: Bool?, isAppearanceLightNavigationBars: Bool?
    public init(securePolicy: SecureFlagPolicy = .inherit, shouldDismissOnBackPress: Bool = true, shouldDismissOnClickOutside: Bool = true) {
        self.securePolicy = securePolicy
        self.shouldDismissOnBackPress = shouldDismissOnBackPress; self.shouldDismissOnClickOutside = shouldDismissOnClickOutside
    }
    public init(isAppearanceLightStatusBars: Bool, isAppearanceLightNavigationBars: Bool, securePolicy: SecureFlagPolicy = .inherit,
                shouldDismissOnBackPress: Bool = true, shouldDismissOnClickOutside: Bool = true) {
        self.init(securePolicy: securePolicy, shouldDismissOnBackPress: shouldDismissOnBackPress, shouldDismissOnClickOutside: shouldDismissOnClickOutside)
        self.isAppearanceLightStatusBars = isAppearanceLightStatusBars; self.isAppearanceLightNavigationBars = isAppearanceLightNavigationBars
    }
}
public enum ModalBottomSheetDefaults {
    public static let properties = ModalBottomSheetProperties()
    @available(*, deprecated, message: "'isFocusable' param is no longer used. Use properties without this parameter.")
    public static func properties(securePolicy: SecureFlagPolicy = .inherit, isFocusable: Bool = true, shouldDismissOnBackPress: Bool = true) -> ModalBottomSheetProperties {
        ModalBottomSheetProperties(securePolicy: securePolicy, shouldDismissOnBackPress: shouldDismissOnBackPress)
    }
}

/// A sheet over the whole screen, with what is behind it darkened. It opens by itself; `onDismissRequest` is called once it has gone, and must take it out of the composition.
public func ModalBottomSheet(onDismissRequest: @escaping () -> Void, modifier: Modifier = .empty, sheetState: SheetState? = nil, sheetMaxWidth: CGFloat = BottomSheetDefaults.SheetMaxWidth, sheetGesturesEnabled: Bool = true,
                             shape: Shape? = nil, containerColor: Color? = nil, contentColor: Color? = nil, tonalElevation: CGFloat = 0, scrimColor: Color? = nil,
                             dragHandle: (() -> Void)? = { BottomSheetDefaults.DragHandle() }, contentWindowInsets: WindowInsets? = nil, properties: ModalBottomSheetProperties = ModalBottomSheetProperties(),
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    modalSheet(onDismissRequest, modifier, sheetState, sheetMaxWidth, sheetGesturesEnabled, shape, containerColor, contentColor, tonalElevation, scrimColor, dragHandle,
               { contentWindowInsets ?? BottomSheetDefaults.modalWindowInsets }, contentWindowInsets as Any, properties, file, line, column, content)
}

/// As the one above, with the insets worked out inside the sheet's own window.
public func ModalBottomSheet(onDismissRequest: @escaping () -> Void, modifier: Modifier = .empty, sheetState: SheetState? = nil, sheetMaxWidth: CGFloat = BottomSheetDefaults.SheetMaxWidth, sheetGesturesEnabled: Bool = true,
                             shape: Shape? = nil, containerColor: Color? = nil, contentColor: Color? = nil, tonalElevation: CGFloat = 0, scrimColor: Color? = nil,
                             dragHandle: (() -> Void)? = { BottomSheetDefaults.DragHandle() }, contentWindowInsets: @escaping () -> WindowInsets, properties: ModalBottomSheetProperties = ModalBottomSheetProperties(),
                             file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    modalSheet(onDismissRequest, modifier, sheetState, sheetMaxWidth, sheetGesturesEnabled, shape, containerColor, contentColor, tonalElevation, scrimColor, dragHandle,
               contentWindowInsets, SameFunction(contentWindowInsets), properties, file, line, column, content)
}

private func modalSheet(_ onDismissRequest: @escaping () -> Void, _ modifier: Modifier, _ sheetState: SheetState?, _ sheetMaxWidth: CGFloat, _ sheetGesturesEnabled: Bool, _ shape: Shape?,
                        _ containerColor: Color?, _ contentColor: Color?, _ tonalElevation: CGFloat, _ scrimColor: Color?, _ dragHandle: (() -> Void)?,
                        _ contentWindowInsets: @escaping () -> WindowInsets, _ insetsInput: Any, _ properties: ModalBottomSheetProperties,
                        _ file: StaticString, _ line: UInt, _ column: UInt, _ content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onDismissRequest), modifier, sheetState as Any, sheetMaxWidth, sheetGesturesEnabled, shape as Any, containerColor as Any, contentColor as Any, tonalElevation, scrimColor as Any, SameClosure(f: dragHandle), insetsInput, properties, SameClosure(f: content)]) {
        let own = rememberBottomSheetState(initialValue: .hidden, file: file, line: line, column: column), state = sheetState ?? own
        let scope = rememberCoroutineScope(file: file, line: line, column: column), dismissed = rememberUpdatedState(onDismissRequest, file: file, line: line, column: column)
        let animateToDismiss = { if state.confirmValueChange(.hidden) { scope.launch { await state.hide(); if !state.isVisible { dismissed.value() } } } }
        let settleToDismiss = {
            if state.currentValue == .expanded, state.hasPartiallyExpandedState { scope.launch { await state.partialExpand() } } else { scope.launch { await state.hide(); dismissed.value() } }
            return
        }
        let content_ = contentColor ?? contentColorFor(containerColor ?? BottomSheetDefaults.ContainerColor)
        let darkContent = content_ != .clear && content_.luminance() <= 0.5
        BasicEdgeToEdgeDialog(settleToDismiss, DialogProperties(dismissOnBackPress: properties.shouldDismissOnBackPress, securePolicy: properties.securePolicy),
                              lightStatusBars: properties.isAppearanceLightStatusBars ?? darkContent,
                              lightNavigationBars: properties.isAppearanceLightNavigationBars ?? darkContent, file, line, column) {
            let insets = contentWindowInsets()
            Box(Modifier.empty.fillMaxSize().semantics { $0.isTraversalGroup = true }) {
                let alpha = animateFloatState(state.targetValue != .hidden ? 1 : 0, animationSpec: MotionSchemeKeyTokens.defaultEffects)
                Scrim(contentDescription: composeString("close_sheet", "Close sheet"), onClick: properties.shouldDismissOnClickOutside ? { _ = animateToDismiss() } : nil, alpha: { alpha.value }, color: scrimColor ?? BottomSheetDefaults.ScrimColor)
                BottomSheetImpl(modifier.align(.topCenter), state, onDismissRequest, sheetMaxWidth, sheetGesturesEnabled, properties.shouldDismissOnBackPress, dragHandle, insets, topInsetFollowsSheet: true, shape,
                                containerColor, contentColor, tonalElevation, 0, file, line, column &+ 1, content)
            }
        }
        if state.hasExpandedState {
            LaunchedEffect(ObjectIdentifier(state), file: file, line: line, column: column) { _ in if state.targetValue == .hidden { await state.show() } }
        }
    }
}

public func rememberModalBottomSheetState(skipPartiallyExpanded: Bool = false, confirmValueChange: @escaping (SheetValue) -> Bool = { _ in true }, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SheetState {
    rememberSheetState(skipPartiallyExpanded ? [.hidden, .expanded] : [.hidden, .partiallyExpanded, .expanded], confirmValueChange, .hidden, false, file, line, column)
}
#endif
