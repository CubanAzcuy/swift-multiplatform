#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// TextField, SecureField, SearchField (Compose text input styled as UIKit), and system pickers that are
// hosted natively (DatePicker, ColorPicker, ShareLink): their panels, wheels and physics are the system's.

public enum TextFieldStyle: Equatable {
    /// Plain inside a List row; rounded border elsewhere (SwiftUI's automatic).
    case automatic
    /// No decoration.
    case plain
    /// UITextField.BorderStyle.roundedRect: 34 pt, radius 5, the text field background.
    case roundedBorder
}

/// SwiftUI's `TextField(_:text:)`. The placeholder shows while empty; in a List row it is plain.
public func TextField(_ placeholder: String, text: some BindingConvertible<String>, style: TextFieldStyle = .automatic,
                      modifier: Modifier = .empty, enabled: Bool = true, keyboardOptions: KeyboardOptions = .Default,
                      keyboardActions: KeyboardActions = .Default, axis: Axis = .horizontal,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    FieldImpl(placeholder, text: text.binding, secure: false, style: style, modifier: modifier, enabled: enabled,
              keyboardOptions: keyboardOptions, keyboardActions: keyboardActions, singleLine: axis == .horizontal,
              file: file, line: line, column: column)
}

/// SwiftUI's `SecureField(_:text:)`.
public func SecureField(_ placeholder: String, text: some BindingConvertible<String>, style: TextFieldStyle = .automatic,
                        modifier: Modifier = .empty, enabled: Bool = true, keyboardActions: KeyboardActions = .Default,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    FieldImpl(placeholder, text: text.binding, secure: true, style: style, modifier: modifier, enabled: enabled,
              keyboardOptions: KeyboardOptions(autoCorrectEnabled: false, keyboardType: .password, textContentType: .password),
              keyboardActions: keyboardActions, singleLine: true, file: file, line: line, column: column)
}

public enum Axis: Equatable { case horizontal, vertical }

func FieldImpl(_ placeholder: String, text: Binding<String>, secure: Bool, style: TextFieldStyle, modifier: Modifier,
               enabled: Bool, keyboardOptions: KeyboardOptions, keyboardActions: KeyboardActions, singleLine: Bool,
               file: StaticString, line: UInt, column: UInt) {
    let colors = LocalColorScheme.current
    let typography = LocalTypography.current
    let inList = LocalListContext.current?.inSection == true
    let resolved: TextFieldStyle = style == .automatic ? (inList ? .plain : .roundedBorder) : style
    let value = text.wrappedValue
    var textStyle = typography.body
    textStyle.color = enabled ? colors.label : colors.tertiaryLabel
    let mac = Mac.isOn, macSize = LocalControlSize.current
    if mac { textStyle = Mac.text(macSize); textStyle.color = Mac.label(colors.isDark, enabled: enabled) }
    let promptStyle = mac ? Mac.text(macSize) : typography.body, promptColor = mac ? Mac.ink(colors.isDark, colors.isDark ? 0.549 : 0.498) : colors.tertiaryLabel
    if TV.isOn {
        return TVField(placeholder, text: text, secure: secure, systemImage: nil, modifier: modifier, enabled: enabled, keyboardOptions: keyboardOptions,
                       keyboardActions: keyboardActions, file: file, line: line, column: column)
    }
    let editing = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    var m = modifier.fillMaxWidth()
    if resolved == .roundedBorder, mac {
        m = m.macField(.continuous(7), dark: colors.isDark, minHeight: min(24, Mac.height(macSize) + (macSize == .mini ? 6 : macSize == .small ? 1 : 0)))
            .macFocusRing(.continuous(7), focused: editing.value, dark: colors.isDark).onFocusChanged { editing.value = $0.isFocused }
            .padding(horizontal: 6, vertical: 2)
    } else if resolved == .roundedBorder {
        // UITextField(borderStyle: .roundedRect) on iOS 26.5: 34 pt tall, the system background (measured: black in
        // dark mode, white in light mode), hairline border.
        // Same colours with Increase Contrast and on raised surfaces.
        let ground = colors.isDark ? Color(0, 0, 0) : enabled ? Color(1, 1, 1) : Color(0.98, 0.98, 0.98)
        m = m.heightIn(min: 34).background(ground, shape: .rounded(5))
            .border(1 / LocalDensity.current.density, colors.isDark ? Color(1, 1, 1, 0.2) : Color(0, 0, 0, 0.2), shape: .rounded(5))
            // Above the standard text size an empty field is 1.7 pt shorter than one with text in it.
            .padding(horizontal: 7, vertical: value.isEmpty && LocalConfiguration.current.contentSizeCategory > .large ? 4.17 : 5)
    }
    // UITextField aligns by the writing direction of what it shows, not by the layout's: Latin text stands left in a right-to-left app.
    // Only inside the field: the caller's modifier keeps the layout's direction.
    let layoutDirection = LocalLayoutDirection.current
    BasicTextField(value: value, onValueChange: { text.wrappedValue = $0 }, modifier: m.semantics {
                       $0.textPlaceholder = placeholder
                       if value.isEmpty { $0.contentDescription = placeholder }
                   },
                   enabled: enabled, textStyle: textStyle, keyboardOptions: keyboardOptions,
                   keyboardActions: keyboardActions, singleLine: singleLine,
                   visualTransformation: secure ? PasswordVisualTransformation() : nil,
                   cursorBrush: .solid(currentTint),
                   decorationBox: { inner in
                       CompositionLocalProvider(LocalLayoutDirection.provides(writingDirection(value.isEmpty ? placeholder : value) ?? layoutDirection)) {
                           // As tall as the field's inside, so a single line sits centred like UITextField's.
                           Box(Modifier.fillMaxWidth().heightIn(min: resolved == .roundedBorder ? (mac ? 15 : 24) : inList && !mac ? (CupertinoMetrics.isGlass ? 22 : 31) : 0),
                               contentAlignment: singleLine ? .centerStart : .topStart) {
                               if value.isEmpty {
                                   Text(placeholder, style: promptStyle, color: promptColor, maxLines: 1)
                               }
                               inner()
                           }
                       }
                   }, file: file, line: line, column: column)
}

/// The direction of the first letter that has one.
private func writingDirection(_ s: String) -> LayoutDirection? {
    for c in s.unicodeScalars where c.properties.isAlphabetic {
        let rtl = (0x0590...0x08FF).contains(c.value) || (0xFB1D...0xFDFF).contains(c.value) || (0xFE70...0xFEFF).contains(c.value)
        return rtl ? .rtl : .ltr
    }
    return nil
}

/// UISearchBar / SwiftUI `.searchable`: a 44 pt capsule (iOS 26; 36 pt rounded rect earlier) with the
/// magnifying glass, placeholder and a clear button; "Cancel" appears while editing (pre-iOS 26).
public func SearchField(text: some BindingConvertible<String>, placeholder: String = "Search", modifier: Modifier = .empty,
                        onSubmit: (() -> Void)? = nil,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = text.binding
    if TV.isOn {
        return TVField(placeholder, text: b, secure: false, systemImage: "magnifyingglass", modifier: modifier, enabled: true,
                       keyboardOptions: KeyboardOptions(autoCorrectEnabled: false, imeAction: .search), keyboardActions: KeyboardActions(onSearch: { onSubmit?() }),
                       file: file, line: line, column: column)
    }
    let value = b.wrappedValue
    let colors = LocalColorScheme.current
    let typography = LocalTypography.current
    let focused = remember(file: file, line: line, column: column) { mutableStateOf(false) }
    let focus = LocalFocusManager.current
    let glass = CupertinoMetrics.isGlass
    let mac = Mac.isOn, macSize = LocalControlSize.current, prompt = mac ? Mac.ink(colors.isDark, colors.isDark ? 0.549 : 0.498) : colors.secondaryLabel
    let body = mac ? Mac.text(macSize) : typography.body
    let h: CGFloat = mac ? max(16, Mac.height(macSize)) : glass ? 44 : 36
    // Since macOS 27 a search field in the window has a text field's corners.
    let macShape: Shape = mac && Mac.is27 && !LocalSearchOnGlass.current ? .continuous(7) : .capsule
    Row(modifier.fillMaxWidth(), spacing: 8, verticalAlignment: .center) {
        Row((mac ? Modifier.weight(1).height(h).macField(macShape, dark: colors.isDark, minHeight: h).macFocusRing(macShape, focused: focused.value, dark: colors.isDark)
                 : Modifier.weight(1).height(h).background(colors.tertiaryFill, shape: glass ? .rounded(percent: 50) : .continuous(10)))
                .padding(start: glass && !mac ? 12 : mac && macShape != .capsule ? 6 : 8, end: mac ? 4 : 8), spacing: mac ? (macShape != .capsule ? 2 : 4) : 6, verticalAlignment: .center) {
            Icon(systemName: "magnifyingglass", contentDescription: nil, pointSize: mac ? body.size : 17, tint: prompt)
            var style = body
            style.color = colors.label
            BasicTextField(value: value, onValueChange: { b.wrappedValue = $0 },
                           modifier: Modifier.weight(1).onFocusChanged { focused.value = $0.isFocused }
                               .semantics { $0.contentDescription = placeholder; $0.textPlaceholder = placeholder; $0.isSearchField = true },
                           textStyle: style,
                           keyboardOptions: KeyboardOptions(autoCorrectEnabled: false, imeAction: .search, showsSuggestions: true),
                           keyboardActions: KeyboardActions(onSearch: { onSubmit?() }),
                           singleLine: true, cursorBrush: .solid(currentTint),
                           decorationBox: { inner in
                               Box(Modifier.fillMaxWidth(), contentAlignment: .centerStart) {
                                   if value.isEmpty { Text(placeholder, style: body, color: prompt, maxLines: 1) }
                                   inner()
                               }
                           }, file: file, line: line, column: column)
            if !value.isEmpty {
                Box(Modifier.size(mac ? 16 : 24).clickable(interactionSource: nil, indication: nil, role: .button) { b.wrappedValue = "" }
                        .semantics { $0.contentDescription = "Clear text" }, contentAlignment: .center) {
                    Icon(systemName: "xmark.circle.fill", contentDescription: nil, pointSize: mac ? body.size : 16, tint: colors.tertiaryLabel)
                }
            }
        }
        if focused.value && !glass {
            Box(Modifier.clickable(interactionSource: nil, indication: nil, role: .button) { b.wrappedValue = ""; focus.clearFocus() }) {
                Text("Cancel", style: typography.body, color: currentTint)
            }
        }
    }
}

// MARK: - Natively hosted system pickers

public enum DatePickerStyle: Equatable { case compact, graphical, wheel }

public struct DatePickerComponents: OptionSet, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let date = DatePickerComponents(rawValue: 1)
    public static let hourAndMinute = DatePickerComponents(rawValue: 2)
}

#if !os(tvOS)          // SwiftUI has no DatePicker, ColorPicker and ShareLink on a TV either
/// SwiftUI's `DatePicker(_:selection:displayedComponents:)`: the system UIDatePicker (compact button + popover
/// calendar, inline calendar, or wheels), hosted natively so every panel and animation is the system's.
public func DatePicker(_ title: String, selection: some BindingConvertible<Date>,
                       in range: ClosedRange<Date>? = nil,
                       displayedComponents: DatePickerComponents = [.date, .hourAndMinute],
                       style: DatePickerStyle = .compact, modifier: Modifier = .empty,
                       file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = selection.binding
    if Mac.isOn {
        return MacDatePicker(title, selection: b, in: range, date: displayedComponents.contains(.date), time: displayedComponents.contains(.hourAndMinute), graphical: style == .graphical,
                             modifier: modifier, file: file, line: line, column: column)
    }
    let date = b.wrappedValue
    let tint = currentTint
    let mode: UIDatePicker.Mode = displayedComponents == [.date] ? .date : displayedComponents == [.hourAndMinute] ? .time : .dateAndTime
    let latest = rememberUpdatedState(b, file: file, line: line, column: column &+ 1)     // the picker outlives a composition
    let host = {
        UIKitView(factory: { () -> UIDatePicker in
            let p = UIDatePicker()
            p.addAction(UIAction { [weak p] _ in if let p { latest.value.wrappedValue = p.date } }, for: .valueChanged)
            return p
        }, modifier: style == .compact ? Modifier.empty            // wraps the picker's own pills
                                       : Modifier.fillMaxWidth().height(style == .graphical ? 360 : 216),
           update: { p in
            switch style {
            case .compact: p.preferredDatePickerStyle = .compact
            case .graphical: p.preferredDatePickerStyle = .inline
            #if targetEnvironment(macCatalyst)
            case .wheel: p.preferredDatePickerStyle = .compact          // UIKit stops a Mac app that asks for wheels
            #else
            case .wheel: p.preferredDatePickerStyle = .wheels
            #endif
            }
            p.accessibilityLabel = title.isEmpty ? nil : title
            p.datePickerMode = mode
            p.minimumDate = range?.lowerBound; p.maximumDate = range?.upperBound
            p.tintColor = tint.uiColor
            if abs(p.date.timeIntervalSince(date)) > 0.5 { p.setDate(date, animated: p.window != nil) }
        }, file: file, line: line, column: column)
    }
    if style == .compact, CupertinoMetrics.isGlass, LocalConfiguration.current.contentSizeCategory.isAccessibilityCategory {
        // The label stands on top at the accessibility sizes (SwiftUI, iOS 26.5).
        Column(modifier.fillMaxWidth().semantics(mergeDescendants: false) { _ in }, spacing: 4) {
            if !title.isEmpty { Text(title) }
            host()
        }
    } else if style == .compact {
        Row(modifier.fillMaxWidth().semantics(mergeDescendants: false) { _ in }, spacing: 8, verticalAlignment: .center) {
            Text(title, modifier: Modifier.weight(1))
            host()
        }
    } else {
        Column(modifier.fillMaxWidth(), spacing: 8) {
            if !title.isEmpty, style == .wheel { Text(title) }
            host()
        }
    }
}

/// SwiftUI's `ColorPicker(_:selection:)`: the system UIColorWell (opens the system color picker).
public func ColorPicker(_ title: String, selection: some BindingConvertible<Color>, supportsOpacity: Bool = true,
                        modifier: Modifier = .empty,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = selection.binding
    let color = b.wrappedValue
    let latest = rememberUpdatedState(b, file: file, line: line, column: column &+ 1)
    Row(modifier.fillMaxWidth(), spacing: 8, verticalAlignment: .center) {
        Text(title, modifier: Modifier.weight(1))
        UIKitView(factory: { () -> UIColorWell in
            let w = UIColorWell()
            w.addAction(UIAction { [weak w] _ in if let c = w?.selectedColor { latest.value.wrappedValue = Color(c) } }, for: .valueChanged)
            return w
        }, modifier: Modifier.size(28, 28), update: { w in
            w.title = title; w.accessibilityLabel = title.isEmpty ? nil : title
            w.supportsAlpha = supportsOpacity
            if w.selectedColor.map({ Color($0) }) != color { w.selectedColor = color.uiColor }
        }, file: file, line: line, column: column)
    }
}

/// SwiftUI's `ShareLink(item:)`: presents the system share sheet (UIActivityViewController).
public func ShareLink(_ title: String = "Share", items: [Any], systemImage: String = "square.and.arrow.up",
                      modifier: Modifier = .empty,
                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let view = LocalView.current
    let cb = rememberCallback(file: file, line: line, column: column) { [weak view] in
        // The button's own window: with two scenes, each has a key window.
        guard let root = view?.window?.rootViewController else { return }
        var top = root
        while let p = top.presentedViewController { top = p }
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        vc.popoverPresentationController?.sourceView = top.view
        vc.popoverPresentationController?.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 1, height: 1)
        top.present(vc, animated: true)
    }
    Row(modifier.graphicsLayer { $0.alpha = cb.isPressed ? 0.3 : 1 }.clickable(cb, role: .button), spacing: 6,
        verticalAlignment: .center) {
        Icon(systemName: systemImage, contentDescription: title.isEmpty ? "Share" : nil, pointSize: 17, tint: currentTint)
        if !title.isEmpty { Text(title, color: currentTint) }
    }
}
#endif

/// SwiftUI's `Link(_:destination:)`: tint text that opens the URL.
public func Link(_ title: String, destination: URL, modifier: Modifier = .empty) {
    Box(modifier.clickable(interactionSource: nil, indication: nil, role: .button) { UIApplication.shared.open(destination) }
            .semantics { $0.contentDescription = title }) {
        Text(title, color: currentTint)
    }
}
#endif
