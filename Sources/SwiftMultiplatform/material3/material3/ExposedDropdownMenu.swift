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
// Modified for SwiftMultiplatform: translated to Swift, with the Android part. The scope's modifiers are functions of the scope.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// A text field with a menu under it. Give the field the scope's `menuAnchor` as its modifier, and put the scope's `ExposedDropdownMenu` next to it.
public func ExposedDropdownMenuBox(expanded: Bool, onExpandedChange: @escaping (Bool) -> Void, modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                   content: @escaping (ExposedDropdownMenuBoxScope) -> Void) {
    restartable(siteKey(file, line, column), [expanded, SameFunction(onExpandedChange), modifier, SameFunction(content)]) {
        let scope = remember(file: file, line: line, column: column) { ExposedDropdownMenuBoxScope() }, keyboard = LocalSoftwareKeyboardController.current
        scope.expanded = expanded; scope.onExpandedChange = onExpandedChange; scope.keyboard = keyboard
        // What the keyboard and the system bars leave free; heard only while open, as Compose listens to the window then.
        if expanded {
            let ime = WindowInsets.ime.union(.navigationBars).bottom, top = WindowInsets.statusBars.top, window = LocalWindowInfo.current.containerSize.height
            if scope.free != (top, window - ime) { scope.free = (top, window - ime) }
        }
        Box(modifier.onGloballyPositioned(file: file, line: line, column: column) { let b = $0.boundsInRoot(clipBounds: false); if scope.anchor.untrackedValue != b { scope.anchor.value = b } }, file: file, line: line, column: column) { content(scope) }
        SideEffect { if expanded { scope.focusRequester.requestFocus() } }
        BackHandler(enabled: expanded, file: file, line: line, column: column) { onExpandedChange(false) }
    }
}

public final class ExposedDropdownMenuBoxScope {
    fileprivate var expanded = false, onExpandedChange: (Bool) -> Void = { _ in }, keyboard: SoftwareKeyboardController?, free: (top: CGFloat, bottom: CGFloat) = (0, 0)
    fileprivate let focusRequester = FocusRequester(), anchor = mutableStateOf(CGRect.zero), type = mutableStateOf(ExposedDropdownMenuAnchorType.PrimaryNotEditable), alwaysFocusable = mutableStateOf(false)

    /// For the text field, or for its trailing icon with `.SecondaryEditable`.
    public func menuAnchor(_ type: ExposedDropdownMenuAnchorType, enabled: Bool = true, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        // The field decides, not its icon.
        if type != .SecondaryEditable, self.type.untrackedValue != type { self.type.value = type }
        let m = Modifier.empty.focusRequester(focusRequester)
        guard enabled else { return m }
        let toggle = { [unowned self] in
            if self.type.untrackedValue != type { self.type.value = type }
            onExpandedChange(!expanded)
        }
        return m.pointerInput(type) { scope in
            try await scope.awaitEachGesture { s in
                let down = try await s.awaitFirstDown(pass: .initial)
                if type == .SecondaryEditable { down.consume() }
                if try await s.waitForUpOrCancellation(pass: .initial) != nil { assumeMainActor { toggle() } }     // no turn of the queue later
            }
        }
        .onPreviewKeyEvent(file: file, line: line, column: column) { [unowned self] e in
            let isEnter = e.key == .Enter || e.key == .NumPadEnter
            if e.type == .keyUp, isEnter || e.key == .DirectionCenter || e.key == .Spacebar {
                if type != .PrimaryEditable { toggle() } else if isEnter || e.key == .DirectionCenter { toggle(); return true }
            }
            if type == .PrimaryEditable, expanded, [Key.Tab, .DirectionDown, .NumPadDirectionDown, .DirectionUp, .NumPadDirectionUp].contains(e.key) { alwaysFocusable.value = true; return true }
            if alwaysFocusable.untrackedValue { alwaysFocusable.value = false }
            return false
        }
        .semantics(file: file, line: line, column: column) { [unowned self] s in
            if type == .SecondaryEditable {
                s.role = .button; s.stateDescription = expanded ? composeString("m3c_dropdown_menu_expanded", "Expanded") : composeString("m3c_dropdown_menu_collapsed", "Collapsed"); s.contentDescription = composeString("m3c_dropdown_menu_toggle", "Toggle dropdown menu")
            } else { s.role = .dropdownList }
            s.onClick {
                if type == .PrimaryEditable { self.focusRequester.requestFocus() }
                toggle()
                if type == .PrimaryEditable { self.keyboard?.show() }
                return true
            }
        }
    }

    /// As wide as the field, and no higher than there is room for above or below it.
    public func exposedDropdownSize(_ matchAnchorWidth: Bool = true, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        Modifier.empty.layout(file: file, line: line, column: column) { [unowned self] m, k in
            var c = k
            c.maxH = k.constrainHeight(room)
            if matchAnchorWidth { let w = k.constrainWidth(anchor.value.width); c.minW = w; c.maxW = w }
            let p = m.measure(c)
            return layout(p.width, p.height) { _ in p.place(x: 0, y: 0) }
        }
    }
    private var room: CGFloat {
        let a = anchor.value, top = free.top + MenuVerticalMargin, bottom = free.bottom - MenuVerticalMargin
        return max(0, a.minY > free.bottom || a.maxY < free.top ? bottom - top : PixelGrid.round(max(a.minY - top, bottom - a.maxY)))
    }

    /// The menu. It stays where the field is, and leaves the field its focus if one can type there.
    public func ExposedDropdownMenu(expanded: Bool, onDismissRequest: @escaping () -> Void, modifier: Modifier = .empty, scrollState: ScrollState? = nil, matchAnchorWidth: Bool = true, shape: Shape? = nil, containerColor: Color? = nil,
                                    tonalElevation: CGFloat = 0, shadowElevation: CGFloat = 3, border: BorderStroke? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
        restartable(siteKey(file, line, column), [self, free.top, free.bottom, expanded, SameClosure(f: onDismissRequest), modifier, scrollState as Any, matchAnchorWidth, shape as Any, containerColor as Any, tonalElevation, shadowElevation, border as Any, SameClosure(f: content)]) {
            let state = remember(file: file, line: line, column: column) { MutableTransitionState(false) }
            if state.targetState != expanded { state.targetState = expanded }
            guard state.currentState || state.targetState else { return }
            let provider = remember(self.free.top, self.free.bottom, file: file, line: line, column: column) { ExposedDropdownMenuPositionProvider(bottom: self.free.bottom) }
            let services = LocalAccessibilityManager.current, reader = services.isVoiceOverRunning || services.isSwitchControlRunning || services.isVoiceAccessRunning, typing = self.type.value == .PrimaryEditable || self.type.value == .SecondaryEditable && !reader
            var properties = PopupProperties(focusable: !typing || self.alwaysFocusable.value)
            properties.notTouchModal = !reader
            Popup(popupPositionProvider: provider, onDismissRequest: onDismissRequest, properties: properties, file: file, line: line, column: column) {
                DropdownMenuContent(modifier.then(self.exposedDropdownSize(matchAnchorWidth)), state, { provider.transformOrigin }, scrollState ?? rememberScrollState(), shape ?? MenuDefaults.shape, containerColor ?? MenuDefaults.containerColor,
                                    tonalElevation, shadowElevation, border, content)
            }
        }
    }
}

/// What a `menuAnchor` is on.
public enum ExposedDropdownMenuAnchorType: Hashable {
    /// A field that can only be read.
    case PrimaryNotEditable
    /// A field to type in.
    case PrimaryEditable
    /// The icon of a field to type in: it opens the menu without the keyboard.
    case SecondaryEditable
}

public enum ExposedDropdownMenuDefaults {
    /// The arrow; it turns over when the menu opens.
    public static func TrailingIcon(expanded: Bool, modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [expanded, modifier]) {
            Icon(imageVector: MaterialIcons.arrowDropDown, contentDescription: nil, modifier: modifier.rotate(expanded ? 180 : 0), file: file, line: line, column: column)
        }
    }
    public static let ItemContentPadding = EdgeInsets(horizontal: 16, vertical: 0)
    /// For a `TextField`.
    public static func textFieldColors(focusedTextColor: Color? = nil, unfocusedTextColor: Color? = nil, disabledTextColor: Color? = nil, errorTextColor: Color? = nil,
        focusedContainerColor: Color? = nil, unfocusedContainerColor: Color? = nil, disabledContainerColor: Color? = nil, errorContainerColor: Color? = nil,
        cursorColor: Color? = nil, errorCursorColor: Color? = nil, textSelectionColors: TextSelectionColors? = nil, focusedIndicatorColor: Color? = nil,
        unfocusedIndicatorColor: Color? = nil, disabledIndicatorColor: Color? = nil, errorIndicatorColor: Color? = nil, focusedLeadingIconColor: Color? = nil,
        unfocusedLeadingIconColor: Color? = nil, disabledLeadingIconColor: Color? = nil, errorLeadingIconColor: Color? = nil, focusedTrailingIconColor: Color? = nil,
        unfocusedTrailingIconColor: Color? = nil, disabledTrailingIconColor: Color? = nil, errorTrailingIconColor: Color? = nil, focusedLabelColor: Color? = nil,
        unfocusedLabelColor: Color? = nil, disabledLabelColor: Color? = nil, errorLabelColor: Color? = nil, focusedPlaceholderColor: Color? = nil,
        unfocusedPlaceholderColor: Color? = nil, disabledPlaceholderColor: Color? = nil, errorPlaceholderColor: Color? = nil, focusedPrefixColor: Color? = nil,
        unfocusedPrefixColor: Color? = nil, disabledPrefixColor: Color? = nil, errorPrefixColor: Color? = nil, focusedSuffixColor: Color? = nil,
        unfocusedSuffixColor: Color? = nil, disabledSuffixColor: Color? = nil, errorSuffixColor: Color? = nil) -> TextFieldColors {
        let c = LocalMaterialColorScheme.current
        return TextFieldDefaults.colors(
            focusedTextColor: focusedTextColor ?? FilledAutocompleteTokens.fieldFocusInputTextColor(c), unfocusedTextColor: unfocusedTextColor ?? FilledAutocompleteTokens.fieldInputTextColor(c),
            disabledTextColor: disabledTextColor ?? FilledAutocompleteTokens.fieldDisabledInputTextColor(c).copy(alpha: FilledAutocompleteTokens.fieldDisabledInputTextOpacity), errorTextColor: errorTextColor ?? FilledAutocompleteTokens.fieldErrorInputTextColor(c),
            focusedContainerColor: focusedContainerColor ?? FilledAutocompleteTokens.textFieldContainerColor(c), unfocusedContainerColor: unfocusedContainerColor ?? FilledAutocompleteTokens.textFieldContainerColor(c),
            disabledContainerColor: disabledContainerColor ?? FilledAutocompleteTokens.textFieldContainerColor(c), errorContainerColor: errorContainerColor ?? FilledAutocompleteTokens.textFieldContainerColor(c),
            cursorColor: cursorColor ?? FilledAutocompleteTokens.textFieldCaretColor(c), errorCursorColor: errorCursorColor ?? FilledAutocompleteTokens.textFieldErrorFocusCaretColor(c),
            focusedIndicatorColor: focusedIndicatorColor ?? FilledAutocompleteTokens.textFieldFocusActiveIndicatorColor(c), unfocusedIndicatorColor: unfocusedIndicatorColor ?? FilledAutocompleteTokens.textFieldActiveIndicatorColor(c),
            disabledIndicatorColor: disabledIndicatorColor ?? FilledAutocompleteTokens.textFieldDisabledActiveIndicatorColor(c).copy(alpha: FilledAutocompleteTokens.textFieldDisabledActiveIndicatorOpacity), errorIndicatorColor: errorIndicatorColor ?? FilledAutocompleteTokens.textFieldErrorActiveIndicatorColor(c),
            focusedLeadingIconColor: focusedLeadingIconColor ?? FilledAutocompleteTokens.textFieldFocusLeadingIconColor(c), unfocusedLeadingIconColor: unfocusedLeadingIconColor ?? FilledAutocompleteTokens.textFieldLeadingIconColor(c),
            disabledLeadingIconColor: disabledLeadingIconColor ?? FilledAutocompleteTokens.textFieldDisabledLeadingIconColor(c).copy(alpha: FilledAutocompleteTokens.textFieldDisabledLeadingIconOpacity), errorLeadingIconColor: errorLeadingIconColor ?? FilledAutocompleteTokens.textFieldErrorLeadingIconColor(c),
            focusedTrailingIconColor: focusedTrailingIconColor ?? FilledAutocompleteTokens.textFieldFocusTrailingIconColor(c), unfocusedTrailingIconColor: unfocusedTrailingIconColor ?? FilledAutocompleteTokens.textFieldTrailingIconColor(c),
            disabledTrailingIconColor: disabledTrailingIconColor ?? FilledAutocompleteTokens.textFieldDisabledTrailingIconColor(c).copy(alpha: FilledAutocompleteTokens.textFieldDisabledTrailingIconOpacity), errorTrailingIconColor: errorTrailingIconColor ?? FilledAutocompleteTokens.textFieldErrorTrailingIconColor(c),
            focusedLabelColor: focusedLabelColor ?? FilledAutocompleteTokens.fieldFocusLabelTextColor(c), unfocusedLabelColor: unfocusedLabelColor ?? FilledAutocompleteTokens.fieldLabelTextColor(c),
            disabledLabelColor: disabledLabelColor ?? FilledAutocompleteTokens.fieldDisabledLabelTextColor(c), errorLabelColor: errorLabelColor ?? FilledAutocompleteTokens.fieldErrorLabelTextColor(c),
            focusedPlaceholderColor: focusedPlaceholderColor ?? FilledAutocompleteTokens.fieldSupportingTextColor(c), unfocusedPlaceholderColor: unfocusedPlaceholderColor ?? FilledAutocompleteTokens.fieldSupportingTextColor(c),
            disabledPlaceholderColor: disabledPlaceholderColor ?? FilledAutocompleteTokens.fieldDisabledSupportingTextColor(c).copy(alpha: FilledAutocompleteTokens.fieldDisabledSupportingTextOpacity), errorPlaceholderColor: errorPlaceholderColor ?? FilledAutocompleteTokens.fieldSupportingTextColor(c),
            focusedPrefixColor: focusedPrefixColor ?? FilledAutocompleteTokens.fieldSupportingTextColor(c), unfocusedPrefixColor: unfocusedPrefixColor ?? FilledAutocompleteTokens.fieldSupportingTextColor(c),
            disabledPrefixColor: disabledPrefixColor ?? FilledAutocompleteTokens.fieldDisabledSupportingTextColor(c).copy(alpha: FilledAutocompleteTokens.fieldDisabledSupportingTextOpacity), errorPrefixColor: errorPrefixColor ?? FilledAutocompleteTokens.fieldSupportingTextColor(c),
            focusedSuffixColor: focusedSuffixColor ?? FilledAutocompleteTokens.fieldSupportingTextColor(c), unfocusedSuffixColor: unfocusedSuffixColor ?? FilledAutocompleteTokens.fieldSupportingTextColor(c),
            disabledSuffixColor: disabledSuffixColor ?? FilledAutocompleteTokens.fieldDisabledSupportingTextColor(c).copy(alpha: FilledAutocompleteTokens.fieldDisabledSupportingTextOpacity), errorSuffixColor: errorSuffixColor ?? FilledAutocompleteTokens.fieldSupportingTextColor(c),
            textSelectionColors: textSelectionColors)
    }
    /// For an `OutlinedTextField`.
    public static func outlinedTextFieldColors(focusedTextColor: Color? = nil, unfocusedTextColor: Color? = nil, disabledTextColor: Color? = nil, errorTextColor: Color? = nil,
        focusedContainerColor: Color? = nil, unfocusedContainerColor: Color? = nil, disabledContainerColor: Color? = nil, errorContainerColor: Color? = nil,
        cursorColor: Color? = nil, errorCursorColor: Color? = nil, textSelectionColors: TextSelectionColors? = nil, focusedBorderColor: Color? = nil,
        unfocusedBorderColor: Color? = nil, disabledBorderColor: Color? = nil, errorBorderColor: Color? = nil, focusedLeadingIconColor: Color? = nil,
        unfocusedLeadingIconColor: Color? = nil, disabledLeadingIconColor: Color? = nil, errorLeadingIconColor: Color? = nil, focusedTrailingIconColor: Color? = nil,
        unfocusedTrailingIconColor: Color? = nil, disabledTrailingIconColor: Color? = nil, errorTrailingIconColor: Color? = nil, focusedLabelColor: Color? = nil,
        unfocusedLabelColor: Color? = nil, disabledLabelColor: Color? = nil, errorLabelColor: Color? = nil, focusedPlaceholderColor: Color? = nil,
        unfocusedPlaceholderColor: Color? = nil, disabledPlaceholderColor: Color? = nil, errorPlaceholderColor: Color? = nil, focusedPrefixColor: Color? = nil,
        unfocusedPrefixColor: Color? = nil, disabledPrefixColor: Color? = nil, errorPrefixColor: Color? = nil, focusedSuffixColor: Color? = nil,
        unfocusedSuffixColor: Color? = nil, disabledSuffixColor: Color? = nil, errorSuffixColor: Color? = nil) -> TextFieldColors {
        let c = LocalMaterialColorScheme.current
        return OutlinedTextFieldDefaults.colors(
            focusedTextColor: focusedTextColor ?? OutlinedAutocompleteTokens.fieldFocusInputTextColor(c), unfocusedTextColor: unfocusedTextColor ?? OutlinedAutocompleteTokens.fieldInputTextColor(c),
            disabledTextColor: disabledTextColor ?? OutlinedAutocompleteTokens.fieldDisabledInputTextColor(c).copy(alpha: OutlinedAutocompleteTokens.fieldDisabledInputTextOpacity), errorTextColor: errorTextColor ?? OutlinedAutocompleteTokens.fieldErrorInputTextColor(c),
            focusedContainerColor: focusedContainerColor ?? .clear, unfocusedContainerColor: unfocusedContainerColor ?? .clear,
            disabledContainerColor: disabledContainerColor ?? .clear, errorContainerColor: errorContainerColor ?? .clear,
            cursorColor: cursorColor ?? OutlinedAutocompleteTokens.textFieldCaretColor(c), errorCursorColor: errorCursorColor ?? OutlinedAutocompleteTokens.textFieldErrorFocusCaretColor(c),
            focusedIndicatorColor: focusedBorderColor ?? OutlinedAutocompleteTokens.textFieldFocusOutlineColor(c), unfocusedIndicatorColor: unfocusedBorderColor ?? OutlinedAutocompleteTokens.textFieldOutlineColor(c),
            disabledIndicatorColor: disabledBorderColor ?? OutlinedAutocompleteTokens.textFieldDisabledOutlineColor(c).copy(alpha: OutlinedAutocompleteTokens.textFieldDisabledOutlineOpacity), errorIndicatorColor: errorBorderColor ?? OutlinedAutocompleteTokens.textFieldErrorOutlineColor(c),
            focusedLeadingIconColor: focusedLeadingIconColor ?? OutlinedAutocompleteTokens.textFieldFocusLeadingIconColor(c), unfocusedLeadingIconColor: unfocusedLeadingIconColor ?? OutlinedAutocompleteTokens.textFieldLeadingIconColor(c),
            disabledLeadingIconColor: disabledLeadingIconColor ?? OutlinedAutocompleteTokens.textFieldDisabledLeadingIconColor(c).copy(alpha: OutlinedAutocompleteTokens.textFieldDisabledLeadingIconOpacity), errorLeadingIconColor: errorLeadingIconColor ?? OutlinedAutocompleteTokens.textFieldErrorLeadingIconColor(c),
            focusedTrailingIconColor: focusedTrailingIconColor ?? OutlinedAutocompleteTokens.textFieldFocusTrailingIconColor(c), unfocusedTrailingIconColor: unfocusedTrailingIconColor ?? OutlinedAutocompleteTokens.textFieldTrailingIconColor(c),
            disabledTrailingIconColor: disabledTrailingIconColor ?? OutlinedAutocompleteTokens.textFieldDisabledTrailingIconColor(c).copy(alpha: OutlinedAutocompleteTokens.textFieldDisabledTrailingIconOpacity), errorTrailingIconColor: errorTrailingIconColor ?? OutlinedAutocompleteTokens.textFieldErrorTrailingIconColor(c),
            focusedLabelColor: focusedLabelColor ?? OutlinedAutocompleteTokens.fieldFocusLabelTextColor(c), unfocusedLabelColor: unfocusedLabelColor ?? OutlinedAutocompleteTokens.fieldLabelTextColor(c),
            disabledLabelColor: disabledLabelColor ?? OutlinedAutocompleteTokens.fieldDisabledLabelTextColor(c).copy(alpha: OutlinedAutocompleteTokens.fieldDisabledLabelTextOpacity), errorLabelColor: errorLabelColor ?? OutlinedAutocompleteTokens.fieldErrorLabelTextColor(c),
            focusedPlaceholderColor: focusedPlaceholderColor ?? OutlinedAutocompleteTokens.fieldSupportingTextColor(c), unfocusedPlaceholderColor: unfocusedPlaceholderColor ?? OutlinedAutocompleteTokens.fieldSupportingTextColor(c),
            disabledPlaceholderColor: disabledPlaceholderColor ?? OutlinedAutocompleteTokens.fieldDisabledSupportingTextColor(c).copy(alpha: OutlinedAutocompleteTokens.fieldDisabledSupportingTextOpacity), errorPlaceholderColor: errorPlaceholderColor ?? OutlinedAutocompleteTokens.fieldSupportingTextColor(c),
            focusedPrefixColor: focusedPrefixColor ?? OutlinedAutocompleteTokens.fieldSupportingTextColor(c), unfocusedPrefixColor: unfocusedPrefixColor ?? OutlinedAutocompleteTokens.fieldSupportingTextColor(c),
            disabledPrefixColor: disabledPrefixColor ?? OutlinedAutocompleteTokens.fieldDisabledSupportingTextColor(c).copy(alpha: OutlinedAutocompleteTokens.fieldDisabledSupportingTextOpacity), errorPrefixColor: errorPrefixColor ?? OutlinedAutocompleteTokens.fieldSupportingTextColor(c),
            focusedSuffixColor: focusedSuffixColor ?? OutlinedAutocompleteTokens.fieldSupportingTextColor(c), unfocusedSuffixColor: unfocusedSuffixColor ?? OutlinedAutocompleteTokens.fieldSupportingTextColor(c),
            disabledSuffixColor: disabledSuffixColor ?? OutlinedAutocompleteTokens.fieldDisabledSupportingTextColor(c).copy(alpha: OutlinedAutocompleteTokens.fieldDisabledSupportingTextOpacity), errorSuffixColor: errorSuffixColor ?? OutlinedAutocompleteTokens.fieldSupportingTextColor(c),
            textSelectionColors: textSelectionColors)
    }
}

/// Below the field, above it, or at the window's edge, with the keyboard's place taken off.
final class ExposedDropdownMenuPositionProvider: DropdownMenuPopupPositionProvider {
    let bottom: CGFloat, margin = PixelGrid.round(MenuVerticalMargin)
    private let origin = mutableStateOf(TransformOrigin.center)
    var transformOrigin: TransformOrigin { origin.value }
    init(bottom: CGFloat) { self.bottom = bottom }

    func calculatePosition(anchorBounds: CGRect, windowSize: CGSize, layoutDirection: LayoutDirection, popupContentSize: CGSize) -> CGPoint {
        let window = CGSize(width: windowSize.width, height: min(windowSize.height, bottom)), size = popupContentSize, near: CGFloat = 0.001
        let s = MenuPositionScope(anchorBounds: anchorBounds, windowSize: window, menuSize: size, layoutDirection: layoutDirection)
        let x = [s.startToAnchorStart, s.endToAnchorEnd].first { $0 >= -near && $0 + size.width <= window.width + near } ?? s.nearSide
        let y = [s.topToAnchorBottom, s.bottomToAnchorTop].first { $0 >= -near && $0 + size.height <= window.height + near }
            ?? (size.height >= window.height - 2 * margin ? PixelGrid.round((window.height - size.height) / 2) : min(max(s.nearEnd, margin), window.height - margin - size.height))
        let to = calculateTransformOrigin(anchorBounds, CGRect(x: x, y: y, width: size.width, height: size.height))
        if origin.value != to { origin.value = to }
        return CGPoint(x: x, y: y)
    }
}
#endif
