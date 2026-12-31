#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// Leaf composables are restartable and skippable, as in Compose.


/// Compose's Text: wraps to the available width (CoreText line breaking), with TextAlign, maxLines/minLines,
/// overflow (Clip/Ellipsis/Visible/StartEllipsis/MiddleEllipsis), line height, letter spacing, decorations
/// and AnnotatedString spans. Defaults to `LocalTextStyle` (else `Theme.typography.body`) in `LocalContentColor`.
/// `fontWeight`, `italic` and `fontDesign` override the style's (Compose's fontWeight/fontStyle/fontFamily).
public func Text(_ string: String, modifier: Modifier = .empty, style: TextStyle? = nil, size: CGFloat? = nil,
                 role: FontRole? = nil, fontWeight: FontWeight? = nil, italic: Bool? = nil, fontDesign: FontDesign? = nil,
                 color: Color? = nil, fontSize: TextUnit = .unspecified, fontFamily: FontFamily? = nil,
                 letterSpacing: TextUnit = .unspecified, textDecoration: TextDecoration? = nil,
                 textAlign: TextAlign = .unspecified, lineHeight: TextUnit = .unspecified,
                 overflow: TextOverflow = .clip, softWrap: Bool = true, maxLines: Int = .max, minLines: Int = 1,
                 onTextLayout: ((TextLayoutResult) -> Void)? = nil, autoSize: TextAutoSize? = nil,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    Text(AnnotatedString(string), modifier: modifier, style: style, size: size, role: role, fontWeight: fontWeight,
         italic: italic, fontDesign: fontDesign, color: color, fontSize: fontSize, fontFamily: fontFamily,
         letterSpacing: letterSpacing, textDecoration: textDecoration, textAlign: textAlign, lineHeight: lineHeight,
         overflow: overflow, softWrap: softWrap, maxLines: maxLines, minLines: minLines, onTextLayout: onTextLayout,
         autoSize: autoSize, file: file, line: line, column: column)
}

public func Text(_ text: AnnotatedString, modifier: Modifier = .empty, style: TextStyle? = nil, size: CGFloat? = nil,
                 role: FontRole? = nil, fontWeight: FontWeight? = nil, italic: Bool? = nil, fontDesign: FontDesign? = nil,
                 color: Color? = nil, fontSize: TextUnit = .unspecified, fontFamily: FontFamily? = nil,
                 letterSpacing: TextUnit = .unspecified, textDecoration: TextDecoration? = nil,
                 textAlign: TextAlign = .unspecified, lineHeight: TextUnit = .unspecified,
                 overflow: TextOverflow = .clip, softWrap: Bool = true, maxLines: Int = .max, minLines: Int = 1,
                 onTextLayout: ((TextLayoutResult) -> Void)? = nil, autoSize: TextAutoSize? = nil,
                 inlineContent: [String: InlineTextContent] = [:],
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let local = LocalTextStyle.current
    var s = style ?? (local == .Default ? LocalTypography.current.body : local)
    // Explicit sizes follow Dynamic Type (as sp follows fontScale in Compose); theme styles already do.
    let configuration = LocalConfiguration.current, category = configuration.contentSizeCategory
    // A scale the app gives with `LocalDensity` takes the setting's place, for the theme's styles too.
    let own = LocalDensity.current.fontScale, isOwn = abs(own - configuration.fontScale) > 0.001
    let explicitSize = size != nil || fontSize.isSpecified
    if isOwn, !explicitSize, let l = s.styleLeading, l.size == s.size, s.size > 0 {
        let to = TextUnit.sp(s.size / l.textScale).scaledSp(own).value, k = to / s.size
        s.styleLeading = TextStyle.StyleLeading(size: to, leading: l.leading * k, textScale: own)
        s.paragraph.lineHeight = s.paragraph.lineHeight.timesSp(k)
        s.size = to
    }
    if let size { s.size = isOwn ? TextUnit.sp(size).scaledSp(own).value : scaledFontSize(size, category: category) }
    if case .sp(let v) = fontSize { s.size = isOwn ? TextUnit.sp(v).scaledSp(own).value : scaledFontSize(v, category: category) }
    else if let v = fontSize.toPoints(fontSize: s.size) {
        let inSp = s.spSize
        s.size = v
        s.spSize = inSp
    }
    // With an explicit size, BasicText would not know these were asked for at the normal setting.
    let textScale = explicitSize && !s.spSize ? LocalDensity.current.fontScale : 1
    // If the caller overrode font size without overriding lineHeight, clear the inherited body
    // point-fixed lineHeight so CoreText uses the new size's natural ascent+descent+leading.
    if explicitSize && !lineHeight.isSpecified && style == nil && local == .Default {
        s.paragraph.lineHeight = .unspecified
    }
    if explicitSize { s.styleLeading = nil }          // as `.font(.system(size:))`
    if let role { s.role = role }
    var design = fontDesign
    if let fam = fontFamily {
        if case .system(let d) = fam.kind { design = d; s.fontFamily = nil } else { s.fontFamily = fam }
    }
    s.role = s.role.with(weight: fontWeight, italic: italic, design: design)
    if letterSpacing.isSpecified { s.letterSpacing = letterSpacing.timesSp(textScale) }
    if let textDecoration { s.textDecoration = textDecoration }
    if textAlign != .unspecified { s.paragraph.textAlign = textAlign }
    if lineHeight.isSpecified { s.paragraph.lineHeight = lineHeight.timesSp(textScale) }
    let resolvedColor = color ?? s.color ?? modifier.glassTone?.labelColor ?? LocalContentColor.current
    if LocalRedactionReasons.current.contains(.placeholder) {
        let box = remember(file: file, line: line, column: column) { TextLayoutBox() }
        return BasicText(text, modifier: modifier.drawBehind { Redaction.bars($0, box.layout, resolvedColor) }, style: s, onTextLayout: { box.layout = $0; onTextLayout?($0) },
                         overflow: overflow, softWrap: softWrap, maxLines: maxLines, minLines: minLines, color: { .transparent }, autoSize: autoSize, file: file, line: line, column: column)
    }
    BasicText(text, modifier: modifier, style: s, onTextLayout: onTextLayout, overflow: overflow, softWrap: softWrap,
              maxLines: maxLines, minLines: minLines, color: { resolvedColor }, autoSize: autoSize,
              inlineContent: inlineContent, file: file, line: line, column: column)
}

public enum ButtonStyle: Equatable {
    /// The platform's own: on iOS tinted text (`.filled` for a button made from a string), on the Mac a gray rounded button.
    case automatic
    /// Tint background, white label (UIButton.Configuration.filled).
    case filled
    /// Translucent tint background, tint label (.tinted).
    case tinted
    /// Gray fill background (.gray).
    case gray
    /// Tint label only (.plain); black text on the Mac.
    case plain
    /// The same as `.plain` on iOS; gray text on the Mac.
    case borderless
    /// iOS 26 `.glass`: translucent glass capsule, label in the tint, elastic press scale.
    case glass
    /// iOS 26 `.glassProminent`: tinted glass capsule with a white label.
    case glassProminent
    /// A glass button of any other material than plain `.regular`: make it with `.glass(_:)`.
    case glassMaterial(Glass)
    /// An Apple TV's `.card`: a platter around the content that grows and shines with the remote's focus. Elsewhere as `.plain`.
    case card

    /// SwiftUI's `.buttonStyle(.glass(_:))`, e.g. `.glass(.clear)`; `.glass(.regular)` is `.glass`.
    public static func glass(_ glass: Glass) -> ButtonStyle { glass == .regular ? .glass : .glassMaterial(glass) }

    // SwiftUI names
    public static var borderedProminent: ButtonStyle { .filled }
    public static var bordered: ButtonStyle { .gray }
}

/// SwiftUI's ButtonRole: destructive buttons use the system red; cancel buttons are semibold.
public enum ButtonRole: Equatable { case destructive, cancel }

/// UIButton.Configuration.ButtonSize / SwiftUI controlSize.
public enum ControlSize: Equatable {
    case mini, small, regular, large, extraLarge

    var padding: (h: CGFloat, v: CGFloat) {
        switch self {
        case .mini, .small: return (10, 5)
        case .regular: return (12, 7)
        case .large: return (20, 15)
        case .extraLarge: return (24, 17)
        }
    }
    /// Each of the five accessibility text sizes has 2 pt more at both sides, whatever the button's size (`ButtonTextSizeTests`).
    static func widening(_ category: UIContentSizeCategory) -> CGFloat {
        switch category {
        case .accessibilityMedium: return 2
        case .accessibilityLarge: return 4
        case .accessibilityExtraLarge: return 6
        case .accessibilityExtraExtraLarge: return 8
        case .accessibilityExtraExtraExtraLarge: return 10
        default: return 0
        }
    }

    /// Otherwise a button is as high as its text and the padding: 28, 34.33 and 50.33 at the default text size.
    var minHeight: CGFloat { self == .extraLarge ? 58 : 0 }

    func style(_ t: Typography) -> TextStyle {
        switch self {
        case .mini, .small: return t.subheadline
        case .regular: return t.body
        case .large, .extraLarge: return t.body
        }
    }
}

/// SwiftUI's `ButtonBorderShape`, for the bordered and glass styles.
public struct ButtonBorderShape: Equatable {
    enum Kind: Equatable { case automatic, capsule, rounded(CGFloat?), circle }
    let kind: Kind
    public static let automatic = ButtonBorderShape(kind: .automatic), capsule = ButtonBorderShape(kind: .capsule)
    public static let roundedRectangle = ButtonBorderShape(kind: .rounded(nil)), circle = ButtonBorderShape(kind: .circle)
    public static func roundedRectangle(radius: CGFloat) -> ButtonBorderShape { ButtonBorderShape(kind: .rounded(radius)) }

    func shape(_ size: ControlSize) -> Shape {
        switch kind {
        case .automatic, .capsule: .continuous(percent: 50)
        // UIKit's own radius goes with the control size (read off SwiftUI's buttons, iOS 26.5).
        case .rounded(let r): .continuous(r ?? (size == .mini || size == .small ? 6 : size == .regular ? 8 : 10))
        case .circle: .circle
        }
    }
    /// A circle is smaller than the other shapes are high (measured; mini and extra large are not).
    static func diameter(_ size: ControlSize) -> CGFloat {
        switch size {
        case .mini, .small: 24.5
        case .regular: 30
        case .large: 46
        case .extraLarge: 54
        }
    }
}

/// SwiftUI's `.buttonBorderShape(_:)` for everything inside.
public let LocalButtonBorderShape = compositionLocalOf { ButtonBorderShape.automatic }

/// iOS-style button. Pressed state dims through a graphicsLayer lambda: draw phase only, so pressing
/// never recomposes or relayouts. `systemImage` puts an SF Symbol before the title; `isLoading` swaps the
/// label for a spinner (UIButton.Configuration.showsActivityIndicator).
public func Button(_ label: String, systemImage: String? = nil, modifier: Modifier = .empty, style: ButtonStyle = .automatic,
                   role: ButtonRole? = nil, controlSize: ControlSize = .regular, enabled: Bool = true, isLoading: Bool = false,
                   borderShape: ButtonBorderShape? = nil,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                   onClick: @escaping () -> Void) {
    let typography = LocalTypography.current
    let textStyle = TV.isOn && (controlSize == .small || controlSize == .mini) ? typography.caption1 : TV.isOn && LocalTVSuggestions.current ? typography.headline : controlSize.style(typography)
    let mac = Mac.isOn
    let iconOnly = (borderShape ?? LocalButtonBorderShape.current) == .circle
    let underline = style == .borderless && LocalAccessibilityManager.current.isButtonShapesEnabled
    // In a list a button is a row of tinted text, as in SwiftUI.
    let row = LocalListContext.current?.inSection == true && !TV.isOn
    // A circle shows only the symbol; the title still names it.
    let named = modifier.semantics(mergeDescendants: true) { if iconOnly && systemImage != nil { $0.contentDescription = label } }
    ButtonImpl(modifier: named, style: style == .automatic && !mac && !row ? .filled : style, role: role,
               controlSize: controlSize, enabled: enabled, isLoading: isLoading, borderShape: borderShape, file: file, line: line, column: column,
               onClick: onClick) { fg, weight in
        if mac {
            return Row(spacing: 5, verticalAlignment: .center) {
                if let systemImage { Icon(systemName: systemImage, contentDescription: nil, pointSize: Mac.fontSize(controlSize), tint: fg) }
                if !(iconOnly && systemImage != nil) { Text(label, style: Mac.text(controlSize), color: fg, maxLines: 1) }
            }
        }
        Row(spacing: 8, verticalAlignment: .center) {
            if let systemImage { Icon(systemName: systemImage, contentDescription: nil, pointSize: textStyle.size,
                                                 scale: !TV.isOn && LocalConfiguration.current.contentSizeCategory.isAccessibilityCategory ? .small : .medium, tint: fg) }
            // A circle holds only the symbol.
            if !(iconOnly && systemImage != nil) { Text(label, style: textStyle, fontWeight: weight, color: fg, textDecoration: underline ? .underline : nil, maxLines: 1) }
        }
    }
}

/// SwiftUI's `Button(action:) { label }`: any content, styled by `style`. `LocalContentColor` carries the
/// label color into the content.
public func Button(action: @escaping () -> Void, modifier: Modifier = .empty, style: ButtonStyle = .automatic,
                   role: ButtonRole? = nil, controlSize: ControlSize = .regular, enabled: Bool = true, borderShape: ButtonBorderShape? = nil,
                   file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, label: @escaping () -> Void) {
    ButtonImpl(modifier: modifier.semantics(mergeDescendants: true) { _ in }, style: style, role: role, controlSize: controlSize,
               enabled: enabled, isLoading: false, borderShape: borderShape, file: file, line: line, column: column, onClick: action) { fg, _ in
        CompositionLocalProvider(LocalContentColor.provides(fg), content: label)
    }
}

func ButtonImpl(modifier: Modifier, style: ButtonStyle, role: ButtonRole?, controlSize: ControlSize, enabled: Bool,
                isLoading: Bool, borderShape: ButtonBorderShape? = nil, file: StaticString, line: UInt, column: UInt, onClick: @escaping () -> Void,
                content: @escaping (Color, FontWeight?) -> Void) {
    guard let c = Composer.current else { preconditionFailure("Button outside composition") }
    let key = siteKey(file, line, column)
    let callback = c.rememberCallback(key &+ 1, onClick)   // caller-side memoization: stable identity
    let colors = LocalColorScheme.current
    let tint = currentTint
    let border = borderShape ?? LocalButtonBorderShape.current
    // Button Shapes underlines a text button; a list row, which is all button, gets none.
    let underline = LocalAccessibilityManager.current.isButtonShapesEnabled && !Mac.isOn && !TV.isOn
        && (style == .borderless || (style == .automatic && LocalListContext.current?.inSection != true))
    let named = style == .plain || style == .card
    let mac = Mac.isOn, tv = TV.isOn, style = (mac && style != .card) || tv && style == .card || (style != .automatic && style != .borderless && style != .card) ? style : .plain
    restartable(key, [mac, tv, modifier, style, role as Any, controlSize, enabled, isLoading, callback, colors, tint, border, underline, named] as [Any] + [content as Any]) {
        if mac {        // a destructive button is a plain gray one there
            return MacButton(modifier: modifier, style: style, controlSize: controlSize, enabled: enabled, isLoading: isLoading, callback: callback, tint: tint,
                             circle: border == .circle, content: content)
        }
        if tv {
            return TVButton(modifier: modifier, style: style, role: role, controlSize: controlSize, enabled: enabled, isLoading: isLoading, callback: callback,
                            file: file, line: line, column: column, content: content)
        }
        let accent = role == .destructive ? colors.red : tint
        let background: Color?
        let foreground: Color
        let off = colors.tertiaryLabel.copy(alpha: colors.tertiaryLabel.a * 0.75)
        let material: Glass? = if case .glassMaterial(let glass) = style { glass } else { nil }
        let isGlass = style == .glass || style == .glassProminent || material != nil
        let tone = rememberGlassTone()
        let adapts = style == .glass && enabled && !isLoading
        switch style {
        // Disabled as SwiftUI's .borderedProminent and .bordered (measured); .tinted only exists in UIKit.
        case .filled: background = enabled ? accent : colors.secondaryFill; foreground = enabled ? colors.onTint : off
        case .tinted: background = enabled ? accent.copy(alpha: colors.isDark ? 0.25 : 0.18) : colors.tertiaryFill; foreground = enabled ? accent : colors.tertiaryLabel
        case .gray: background = colors.secondaryFill; foreground = enabled ? accent : off
        case .plain, .borderless, .automatic, .card: background = nil; foreground = !enabled ? colors.tertiaryLabel : named && role != .destructive ? colors.label : accent      // `.plain` has no color (measured)
        case .glass: background = nil; foreground = enabled ? (role == .destructive ? colors.red : adapts ? tone.labelColor : colors.label) : colors.tertiaryLabel
        case .glassProminent: background = nil; foreground = enabled ? Color(1, 1, 1) : colors.tertiaryLabel
        case .glassMaterial: background = nil; foreground = enabled ? (role == .destructive ? colors.red : colors.label) : colors.tertiaryLabel
        }
        // UIKit (iOS 26.5 probe): every configuration label is regular weight; only cancel is semibold.
        // Left to the style otherwise, so Bold Text applies.
        let weight: FontWeight? = role == .cancel ? .semiBold : nil
        var pad = controlSize.padding
        pad.h += ControlSize.widening(LocalConfiguration.current.contentSizeCategory)
        let outline = border.shape(controlSize), round = border == .circle && style != .plain && style != .borderless
        // A glass capsule keeps its round ends.
        let glassOutline: Shape = border == .automatic || border == .capsule ? .rounded(percent: 50) : outline
        var m: Modifier
        if let material {
            m = modifier.glassEffect(material.interactive(enabled && !isLoading), in: glassOutline)
        } else if isGlass {
            // Interactive Liquid Glass platter (T05): rises toward the finger, radial touch-point glow,
            // two-stage elevation ramp, and finger-follow rubber-band wobble (draw/layer phase only).
            m = modifier.glassEffect(glassOutline,
                                     tint: style == .glassProminent && enabled ? accent : nil,
                                     prominent: style == .glassProminent && enabled,
                                     interactive: enabled && !isLoading, tone: adapts ? tone : nil)
        } else {
            // UIKit (iOS 26.5 film): pressed, the fill gets lighter and the label dims; the size stays.
            m = modifier
            if let background {
                m = m.background(background, shape: outline).drawBehind { s in
                    if callback.isPressed { s.drawContinuousRect(Color(1, 1, 1, 0.2), topLeft: .zero, size: s.size, radii: outline.radii(for: s.size)) }
                }
            }
        }
        let ink = material != nil && enabled && role != .destructive ? m.glassTone?.labelColor ?? foreground : foreground
        m = m.clickable(callback, enabled: enabled && !isLoading, role: .button)   // a disabled button is still a button
        // A plain button in a list row is just its label; the row brings the space.
        if style == .plain, LocalListContext.current?.inSection == true { pad = (h: 0, v: 0) } else if !round { m = m.heightIn(min: controlSize.minHeight) }
        let d = ButtonBorderShape.diameter(controlSize)
        Box(round ? m.size(d, d) : m.padding(horizontal: pad.h, vertical: pad.v), contentAlignment: .center) {
            if isLoading {
                Box(Modifier.graphicsLayer { $0.alpha = 0 }) { content(foreground, weight) }   // keeps the size
                ActivityIndicator(style: .medium, color: foreground)
            } else if isGlass {
                content(ink, weight)
            } else {
                Box(Modifier.graphicsLayer { $0.alpha = callback.isPressed ? (background == nil ? 0.55 : 0.75) : 1 }) {
                    var text = LocalTextStyle.current
                    if underline { text.textDecoration = .underline }
                    CompositionLocalProvider(LocalTextStyle.provides(text)) { content(foreground, weight) }
                }
            }
        }
    }
}
#endif
