/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.ui.text: TextStyle, SpanStyle, ParagraphStyle and their value types.

public enum FontStyle: Hashable { case normal, italic
    public static let Normal = FontStyle.normal, Italic = FontStyle.italic
}

/// Compose's TextAlign.
public enum TextAlign: Hashable {
    case left, right, center, justify, start, end, unspecified
    public static let Left = TextAlign.left, Right = TextAlign.right, Center = TextAlign.center
    public static let Justify = TextAlign.justify, Start = TextAlign.start, End = TextAlign.end
    public static let Unspecified = TextAlign.unspecified

    public static func values() -> [TextAlign] { [.left, .right, .center, .justify, .start, .end] }
    /// Compose's numbers: 0 unspecified, then as `values()`.
    public static func valueOf(_ value: Int) -> TextAlign {
        precondition((0...6).contains(value), "The given value is not recognized by TextAlign.")
        return value == 0 ? .unspecified : values()[value - 1]
    }
    public var isSpecified: Bool { self != .unspecified }
    public func takeOrElse(_ block: () -> TextAlign) -> TextAlign { isSpecified ? self : block() }
}

/// Compose's TextDirection.
public enum TextDirection: Hashable {
    case ltr, rtl, content, contentOrLtr, contentOrRtl, unspecified
    public static let Ltr = TextDirection.ltr, Rtl = TextDirection.rtl, Content = TextDirection.content
    public static let ContentOrLtr = TextDirection.contentOrLtr, ContentOrRtl = TextDirection.contentOrRtl
}

/// Compose's TextOverflow.
public enum TextOverflow: Hashable {
    case clip, ellipsis, visible, startEllipsis, middleEllipsis
    public static let Clip = TextOverflow.clip, Ellipsis = TextOverflow.ellipsis, Visible = TextOverflow.visible
    public static let StartEllipsis = TextOverflow.startEllipsis, MiddleEllipsis = TextOverflow.middleEllipsis
}

/// Compose's TextDecoration (combinable).
public struct TextDecoration: OptionSet, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let none = TextDecoration([])
    public static let underline = TextDecoration(rawValue: 1)
    public static let lineThrough = TextDecoration(rawValue: 2)
    public static let None = none, Underline = underline, LineThrough = lineThrough
    public static func combine(_ list: [TextDecoration]) -> TextDecoration { list.reduce(.none) { $0.union($1) } }
    public static func + (a: TextDecoration, b: TextDecoration) -> TextDecoration { a.union(b) }
}

/// Compose's text Shadow (`blurRadius`: a Gaussian of Skia's sigma for it).
public struct Shadow: Hashable {
    public var color: Color
    public var offset: CGPoint
    public var blurRadius: CGFloat
    public init(color: Color = Color(0, 0, 0, 1), offset: CGPoint = .zero, blurRadius: CGFloat = 0) {
        self.color = color; self.offset = offset; self.blurRadius = blurRadius
    }
    public static let None = Shadow()      // Compose's: opaque black, at no offset and not blurred, and not drawn
    public func hash(into h: inout Hasher) { h.combine(color); h.combine(offset.x); h.combine(offset.y); h.combine(blurRadius) }
    public func copy(color: Color? = nil, offset: CGPoint? = nil, blurRadius: CGFloat? = nil) -> Shadow {
        Shadow(color: color ?? self.color, offset: offset ?? self.offset, blurRadius: blurRadius ?? self.blurRadius)
    }
}

public func lerp<F: BinaryFloatingPoint>(_ start: Shadow, _ stop: Shadow, _ fraction: F) -> Shadow {
    Shadow(color: lerp(start.color, stop.color, Float(fraction)), offset: lerp(start.offset, stop.offset, fraction),
           blurRadius: lerp(start.blurRadius, stop.blurRadius, fraction))
}

/// Compose's BaselineShift (fraction of the font size; positive moves up).
public struct BaselineShift: Hashable {
    public var multiplier: CGFloat
    public init(_ multiplier: CGFloat) { self.multiplier = multiplier }
    public static let superscript = BaselineShift(0.5), `subscript` = BaselineShift(-0.5), none = BaselineShift(0)
    public static let Superscript = superscript, Subscript = `subscript`, None = none
    public static let Unspecified = BaselineShift(.nan)
    public var isSpecified: Bool { !multiplier.isNaN }
    public func takeOrElse(_ block: () -> BaselineShift) -> BaselineShift { isSpecified ? self : block() }
    // Unspecified is NaN, and two of them are the same (a style with it must still find its cached layout).
    public static func == (a: BaselineShift, b: BaselineShift) -> Bool { a.multiplier == b.multiplier || (!a.isSpecified && !b.isSpecified) }
    public func hash(into h: inout Hasher) { h.combine(isSpecified ? multiplier : CGFloat.greatestFiniteMagnitude) }
}

public func lerp<F: BinaryFloatingPoint>(_ start: BaselineShift, _ stop: BaselineShift, _ fraction: F) -> BaselineShift {
    BaselineShift(lerp(start.multiplier, stop.multiplier, fraction))
}

public extension FontWeight {
    static let W100 = FontWeight(100), W200 = FontWeight(200), W300 = FontWeight(300), W400 = FontWeight(400), W500 = FontWeight(500),
        W600 = FontWeight(600), W700 = FontWeight(700), W800 = FontWeight(800), W900 = FontWeight(900)
    static let Thin = W100, ExtraLight = W200, Light = W300, Normal = W400, Medium = W500, SemiBold = W600, Bold = W700, ExtraBold = W800,
        Black = W900
}

public func lerp<F: BinaryFloatingPoint>(_ start: FontWeight, _ stop: FontWeight, _ fraction: F) -> FontWeight {
    FontWeight(min(max(lerp(start.weight, stop.weight, fraction), 1), 1000))
}

/// Compose's TextIndent.
public struct TextIndent: Hashable {
    public var firstLine: TextUnit
    public var restLine: TextUnit
    public init(firstLine: TextUnit = .sp(0), restLine: TextUnit = .sp(0)) { self.firstLine = firstLine; self.restLine = restLine }
    public static let None = TextIndent()
    public func copy(firstLine: TextUnit? = nil, restLine: TextUnit? = nil) -> TextIndent {
        TextIndent(firstLine: firstLine ?? self.firstLine, restLine: restLine ?? self.restLine)
    }
}

public func lerp<F: BinaryFloatingPoint>(_ start: TextIndent, _ stop: TextIndent, _ fraction: F) -> TextIndent {
    // lerpTextUnitInheritable: with an unspecified or mixed end it switches half way.
    func unit(_ a: TextUnit, _ b: TextUnit) -> TextUnit {
        a.isSpecified && b.isSpecified && a.type == b.type ? lerp(a, b, fraction) : fraction < 0.5 ? a : b
    }
    return TextIndent(firstLine: unit(start.firstLine, stop.firstLine), restLine: unit(start.restLine, stop.restLine))
}

/// Compose's LineHeightStyle.
public struct LineHeightStyle: Hashable {
    /// How much of the room beyond the font's height goes above the text (0 ... 1), or -1: in proportion to the font's ascent.
    public struct Alignment: Hashable {
        public let topRatio: CGFloat
        public init(topRatio: CGFloat) {
            precondition((0...1).contains(topRatio) || topRatio == -1, "topRatio should be in [0..1] range or -1")
            self.topRatio = topRatio
        }
        public static let top = Alignment(topRatio: 0), center = Alignment(topRatio: 0.5)
        public static let proportional = Alignment(topRatio: -1), bottom = Alignment(topRatio: 1)
        public static let Top = top, Center = center, Proportional = proportional, Bottom = bottom
    }
    public struct Trim: OptionSet, Hashable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let firstLineTop = Trim(rawValue: 1), lastLineBottom = Trim(rawValue: 2)
        public static let both: Trim = [.firstLineTop, .lastLineBottom], none: Trim = []
        public static let FirstLineTop = firstLineTop, LastLineBottom = lastLineBottom, Both = both, None = none
    }
    /// What happens to a line height smaller than the font's own.
    public enum Mode: Hashable {
        /// The line is that high.
        case fixed
        /// The line keeps the font's height.
        case minimum
        /// The line is that high, and the text's first and last line never take what trim would add back.
        case tight
        /// As minimum, each line by its own font.
        case perLine
        public static let Fixed = Mode.fixed, Minimum = Mode.minimum, Tight = Mode.tight, PerLine = Mode.perLine
    }
    public var alignment: Alignment
    public var trim: Trim
    public var mode: Mode
    public init(alignment: Alignment, trim: Trim, mode: Mode = .fixed) { self.alignment = alignment; self.trim = trim; self.mode = mode }
    public func copy(alignment: Alignment? = nil, trim: Trim? = nil, mode: Mode? = nil) -> LineHeightStyle {
        LineHeightStyle(alignment: alignment ?? self.alignment, trim: trim ?? self.trim, mode: mode ?? self.mode)
    }
    public static let Default = LineHeightStyle(alignment: .proportional, trim: .both)
}

/// Compose's LineBreak. Android takes all three. CoreText has no setting for strictness or for breaking by phrase, so on
/// Apple's platforms only the strategy counts.
public struct LineBreak: Hashable {
    public struct Strategy: Hashable {
        let rawValue: Int
        public static let Simple = Strategy(rawValue: 0), HighQuality = Strategy(rawValue: 1), Balanced = Strategy(rawValue: 2)
    }
    public struct Strictness: Hashable {
        let rawValue: Int
        public static let Default = Strictness(rawValue: 0), Loose = Strictness(rawValue: 1), Normal = Strictness(rawValue: 2), Strict = Strictness(rawValue: 3)
    }
    public struct WordBreak: Hashable {
        let rawValue: Int
        public static let Default = WordBreak(rawValue: 0), Phrase = WordBreak(rawValue: 1)
    }
    /// Compose's "not given": a ParagraphStyle keeps it as nil.
    public static let Unspecified = LineBreak(strategy: Strategy(rawValue: -1), strictness: Strictness(rawValue: -1), wordBreak: WordBreak(rawValue: -1))
    public var isSpecified: Bool { self != .Unspecified }
    public var strategy: Strategy
    public var strictness: Strictness
    public var wordBreak: WordBreak
    public init(strategy: Strategy, strictness: Strictness, wordBreak: WordBreak) {
        self.strategy = strategy; self.strictness = strictness; self.wordBreak = wordBreak
    }
    public func copy(strategy: Strategy? = nil, strictness: Strictness? = nil, wordBreak: WordBreak? = nil) -> LineBreak {
        LineBreak(strategy: strategy ?? self.strategy, strictness: strictness ?? self.strictness, wordBreak: wordBreak ?? self.wordBreak)
    }
    public static let simple = LineBreak(strategy: .Simple, strictness: .Normal, wordBreak: .Default)
    public static let heading = LineBreak(strategy: .Balanced, strictness: .Loose, wordBreak: .Phrase)
    public static let paragraph = LineBreak(strategy: .HighQuality, strictness: .Strict, wordBreak: .Default)
    public static let Simple = simple, Paragraph = paragraph, Heading = heading
}

/// Compose's Hyphens.
public enum Hyphens: Hashable { case none, auto, unspecified
    public static let None = Hyphens.none, Auto = Hyphens.auto
    public static let Unspecified = Hyphens.unspecified
    public static func valueOf(_ value: Int) -> Hyphens {
        precondition((0...2).contains(value), "The given value is not recognized by Hyphens.")
        return value == 1 ? .none : value == 2 ? .auto : .unspecified
    }
    public var isSpecified: Bool { self != .unspecified }
    public func takeOrElse(_ block: () -> Hyphens) -> Hyphens { isSpecified ? self : block() }
}

/// One font face: a PostScript/family name, a font file, an Android resource or an app's own loader (Compose's Font).
public struct Font: Hashable {
    public enum Source: Hashable { case name(String), file(URL), resource(Int), custom(AndroidFont) }
    public var source: Source
    public var weight: FontWeight
    public var style: FontStyle
    public var variationSettings: [String: CGFloat]
    /// How it is loaded (Compose's FontLoadingStrategy).
    public var loadingStrategy: FontLoadingStrategy { didSet { if loadingStrategy != .Blocking { FontLoads.used = true } } }
    /// The axes whose value is a size in sp (opsz): it grows with the font scale.
    var densityAxes: Set<String> = []
    /// Compose's `Font.MaximumAsyncTimeoutMillis`.
    public static let MaximumAsyncTimeoutMillis: Int64 = 15_000

    public init(_ name: String, weight: FontWeight = .normal, style: FontStyle = .normal, variationSettings: [String: CGFloat] = [:],
                loadingStrategy: FontLoadingStrategy = .Blocking) {
        source = .name(name); self.weight = weight; self.style = style; self.variationSettings = variationSettings
        self.loadingStrategy = loadingStrategy
        if loadingStrategy != .Blocking { FontLoads.used = true }
    }
    /// A bundled .ttf/.otf file; registered with CTFontManager on first use. Without `variationSettings` a variable
    /// file is set to the weight and style it is declared with, as Compose's default.
    public init(file: URL, weight: FontWeight = .normal, style: FontStyle = .normal, variationSettings: [String: CGFloat]? = nil,
                loadingStrategy: FontLoadingStrategy = .Blocking) {
        source = .file(file); self.weight = weight; self.style = style
        self.variationSettings = variationSettings ?? FontVariation.Settings(weight: weight, style: style).dictionary
        self.loadingStrategy = loadingStrategy
        if loadingStrategy != .Blocking { FontLoads.used = true }
    }
    /// Compose's `Font(resId, weight, style, loadingStrategy, variationSettings)`: a font resource of the Android app
    /// (`R.font.…`). Other platforms have no resource ids, so it does not load there.
    public init(resId: Int, weight: FontWeight = .normal, style: FontStyle = .normal,
                loadingStrategy: FontLoadingStrategy = .Blocking, variationSettings: FontVariation.Settings? = nil) {
        source = .resource(resId); self.weight = weight; self.style = style
        self.variationSettings = [:]; self.loadingStrategy = loadingStrategy
        set(variationSettings ?? FontVariation.Settings(weight: weight, style: style))
        if loadingStrategy != .Blocking { FontLoads.used = true }
    }
    /// A font with its own loader.
    public init(_ font: AndroidFont) {
        source = .custom(font); weight = font.weight; style = font.style; variationSettings = [:]
        loadingStrategy = font.loadingStrategy
        set(font.variationSettings)
        FontLoads.used = true
    }
    private mutating func set(_ settings: FontVariation.Settings) {
        variationSettings = settings.dictionary
        densityAxes = Set(settings.settings.filter(\.needsDensity).map(\.axisName))
    }
}

public extension Font {
    func toFontFamily() -> FontFamily { FontFamily(self) }
    /// Compose's `Font(..., variationSettings = FontVariation.Settings(...))`.
    init(_ name: String, weight: FontWeight = .normal, style: FontStyle = .normal, variationSettings: FontVariation.Settings,
         loadingStrategy: FontLoadingStrategy = .Blocking) {
        self.init(name, weight: weight, style: style, variationSettings: variationSettings.dictionary, loadingStrategy: loadingStrategy)
        densityAxes = Set(variationSettings.settings.filter(\.needsDensity).map(\.axisName))
    }
    init(file: URL, weight: FontWeight = .normal, style: FontStyle = .normal, variationSettings: FontVariation.Settings,
         loadingStrategy: FontLoadingStrategy = .Blocking) {
        self.init(file: file, weight: weight, style: style, variationSettings: variationSettings.dictionary, loadingStrategy: loadingStrategy)
        densityAxes = Set(variationSettings.settings.filter(\.needsDensity).map(\.axisName))
    }
}

/// Compose's FontVariation: typed OpenType variation axes (wght, ital, slnt, wdth, opsz, GRAD) plus custom.
public enum FontVariation {
    public struct Setting: Hashable {
        public let axisName: String
        public let value: CGFloat
        /// Whether the value scales with font size (Compose's `needsDensity`; opsz in points here).
        public let needsDensity: Bool
        init(axisName: String, value: CGFloat, needsDensity: Bool) {
            self.axisName = axisName; self.value = value; self.needsDensity = needsDensity
        }
        /// Compose's `FontVariation.Setting(name, value)`: a custom axis (four-character tag).
        public init(_ name: String, _ value: CGFloat) {
            precondition(name.utf8.count == 4, "Axis names are 4 characters")
            self.init(axisName: name, value: value, needsDensity: false)
        }
        /// The number the font gets: a size in sp grows with the font scale.
        public func toVariationValue(_ density: Density?) -> CGFloat {
            guard needsDensity else { return value }
            guard let density else { preconditionFailure("density must not be null") }
            return value * CGFloat(density.fontScale)
        }
    }

    public struct Settings: Hashable {
        public let settings: [Setting]
        public init(_ settings: Setting...) { self.init(settings) }
        public init(_ settings: [Setting]) {
            self.settings = settings
#if os(Android) || os(Linux)
            precondition(Set(settings.map(\.axisName)).count == settings.count, "'axisName' must be unique")
#endif
        }
        public static let Empty = Settings([Setting]())
        /// These settings with `overrides` in place of the same axes, and the new axes after them.
        public func merge(_ overrides: Setting...) -> Settings { merge(overrides) }
        public func merge(_ overrides: [Setting]) -> Settings {
            var result = settings
            for o in overrides {
                if let i = result.firstIndex(where: { $0.axisName == o.axisName }) { result[i] = o } else { result.append(o) }
            }
            return Settings(result)
        }
        public init(weight: FontWeight, style: FontStyle, _ settings: Setting...) {
            self.init([FontVariation.weight(weight.weight), FontVariation.italic(style == .italic ? 1 : 0)] + settings)
        }
        var dictionary: [String: CGFloat] {
            var d: [String: CGFloat] = [:]
            for s in settings { d[s.axisName] = s.value }
            return d
        }
    }

    public static func weight(_ weight: Int) -> Setting {
        precondition((1...1000).contains(weight), "'wght' must be in 1...1000")
        return .init(axisName: "wght", value: CGFloat(weight), needsDensity: false)
    }
    public static func italic(_ value: CGFloat) -> Setting {
        precondition((0...1).contains(value), "'ital' must be in 0...1")
        return .init(axisName: "ital", value: value, needsDensity: false)
    }
    public static func slant(_ degrees: CGFloat) -> Setting {
        precondition((-90...90).contains(degrees), "'slnt' must be in -90...90")
        return .init(axisName: "slnt", value: degrees, needsDensity: false)
    }
    public static func width(_ percent: CGFloat) -> Setting {
        precondition(percent > 0, "'wdth' must be > 0")
        return .init(axisName: "wdth", value: percent, needsDensity: false)
    }
    public static func opticalSizing(_ size: TextUnit) -> Setting {
        .init(axisName: "opsz", value: size.isSpecified ? size.value : 0, needsDensity: true)
    }
    public static func grade(_ value: Int) -> Setting {
        precondition((-1000...1000).contains(value), "'GRAD' must be in -1000...1000")
        return .init(axisName: "GRAD", value: CGFloat(value), needsDensity: false)
    }
}

/// Compose's FontFamily: a system design, a list of faces (best weight/style match is used) or a loaded Typeface.
public struct FontFamily: Hashable {
    public enum Kind: Hashable { case system(FontDesign), faces([Font]), loaded(Typeface) }
    public var kind: Kind
    /// Compose's GenericFontFamily.name ("sans-serif", "serif", "monospace", "cursive"); nil for other families.
    public private(set) var name: String?
    public init(_ fonts: Font...) { self.init(fonts) }
    public init(_ fonts: [Font]) {
#if os(Android) || os(Linux)
        precondition(!fonts.isEmpty, "At least one font should be passed to FontFamily")
#endif
        kind = .faces(fonts)
    }
    /// Compose's LoadedFontFamily: `FontFamily(typeface)`.
    public init(_ typeface: Typeface) { kind = .loaded(typeface) }
    init(design: FontDesign, name: String? = nil) { kind = .system(design); self.name = name }

    public static let Default = FontFamily(design: .default)
    public static let SansSerif = FontFamily(design: .default, name: "sans-serif")
    public static let Serif = FontFamily(design: .serif, name: "serif")
    public static let Monospace = FontFamily(design: .monospaced, name: "monospace")
    public static let Rounded = FontFamily(design: .rounded)
#if os(Android) || os(Linux)
    public static let Cursive: FontFamily = { var f = FontFamily(Font("cursive")); f.name = "cursive"; return f }()
#else
    /// iOS has no system cursive design; Snell Roundhand is the closest built-in face.
    public static let Cursive: FontFamily = { var f = FontFamily(Font("SnellRoundhand")); f.name = "cursive"; return f }()
#endif

    /// Whether TextStyle keeps the family itself: a system design is kept as its role's design instead.
    var isKept: Bool {
        guard case .system = kind else { return true }
#if os(Android) || os(Linux)
        return name == "sans-serif"        // Android's "sans-serif" need not be its default typeface
#else
        return false
#endif
    }
}

/// Compose's LocaleList (BCP-47 tags); the first locale drives CoreText's language-specific shaping
/// and line breaking (e.g. Japanese vs Chinese glyph variants for unified Han).
public struct LocaleList: Hashable {
    public var tags: [String]
    /// Each string may hold several tags with commas between them.
    public init(_ tags: String...) {
        self.tags = tags.flatMap { $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
    }
    public init(tags: [String]) { self.tags = tags }
    /// Compose's `LocaleList(vararg locales)`.
    public init(_ first: Locale, _ rest: Locale...) { tags = ([first] + rest).map { $0.toLanguageTag() } }
    public init(locales: [Locale]) { tags = locales.map { $0.toLanguageTag() } }
    /// Compose's `localeList` and its list members, as Locale objects.
    public var localeList: [Locale] { tags.map { Locale(identifier: $0) } }
    public var size: Int { tags.count }
    public var isEmpty: Bool { tags.isEmpty }
    public subscript(_ index: Int) -> Locale { Locale(identifier: tags[index]) }
    public func contains(_ locale: Locale) -> Bool { tags.contains(locale.toLanguageTag()) }
    /// The user's languages, the preferred one first.
    public static var current: LocaleList {
#if canImport(UIKit)
        let preferred = Locale.preferredLanguages
        if !preferred.isEmpty { return LocaleList(tags: preferred) }
#elseif os(Android) || os(Linux)
        // LocaleList.getDefault(), which Kotlin's Bridge.string answers.
        if let tags = androidString?("locales:"), !tags.isEmpty { return LocaleList(tags: tags.split(separator: ",").map(String.init)) }
#endif
        return LocaleList(tags: [Locale.current.identifier.prefix { $0 != "@" }.split(separator: "_").joined(separator: "-")])
    }
}

public extension Locale {
    /// Compose's `Locale.toLanguageTag()`: BCP-47, such as "zh-Hant-TW". The other members are Foundation's own:
    /// `language.languageCode`, `language.script` and `region`.
    func toLanguageTag() -> String { identifier.prefix { $0 != "@" }.split(separator: "_").joined(separator: "-") }
}

/// Character-level styling (Compose's SpanStyle). nil/unspecified fields inherit.
public struct SpanStyle: Hashable {
    /// A colour given here takes the brush's place.
    public var color: Color? { didSet { color = color.specified; if color != nil { brush = nil; alpha = nil } } }
    /// Compose's `brush`: a gradient or shader for the letters (a SolidColor is kept as `color`).
    public var brush: Brush? { didSet { if brush != nil { color = nil } } }
    /// Opacity of `brush`; nil: not given.
    public var alpha: CGFloat?
    /// Compose's `drawStyle`: filled, or outlined with a Stroke.
    public var drawStyle: DrawStyle?
    public var textGeometricTransform: TextGeometricTransform?
    public var fontSize: TextUnit
    public var fontWeight: FontWeight?
    public var fontStyle: FontStyle?
    public var fontFamily: FontFamily?
    public var fontFeatureSettings: String?
    public var letterSpacing: TextUnit
    public var baselineShift: BaselineShift?
    public var background: Color? { didSet { background = background.specified } }
    public var textDecoration: TextDecoration?
    public var shadow: Shadow?
    public var localeList: LocaleList?
    /// Whether bold and italic may be made up for a family without such a face; nil: not given (all).
    public var fontSynthesis: FontSynthesis?

    public init(color: Color? = nil, fontSize: TextUnit = .unspecified, fontWeight: FontWeight? = nil,
                fontStyle: FontStyle? = nil, fontFamily: FontFamily? = nil, fontFeatureSettings: String? = nil,
                letterSpacing: TextUnit = .unspecified, baselineShift: BaselineShift? = nil, background: Color? = nil,
                textDecoration: TextDecoration? = nil, shadow: Shadow? = nil, localeList: LocaleList? = nil,
                drawStyle: DrawStyle? = nil, textGeometricTransform: TextGeometricTransform? = nil,
                fontSynthesis: FontSynthesis? = nil) {
        self.drawStyle = drawStyle; self.textGeometricTransform = textGeometricTransform
        self.localeList = localeList
        self.color = color.specified; self.fontSize = fontSize; self.fontWeight = fontWeight; self.fontStyle = fontStyle
        self.fontFamily = fontFamily; self.fontFeatureSettings = fontFeatureSettings; self.letterSpacing = letterSpacing
        self.baselineShift = baselineShift; self.background = background.specified; self.textDecoration = textDecoration
        self.shadow = shadow; self.fontSynthesis = fontSynthesis
    }

    /// Compose's `SpanStyle(brush, alpha, ...)`.
    public init(brush: Brush?, alpha: CGFloat? = nil, fontSize: TextUnit = .unspecified, fontWeight: FontWeight? = nil,
                fontStyle: FontStyle? = nil, fontFamily: FontFamily? = nil, fontFeatureSettings: String? = nil,
                letterSpacing: TextUnit = .unspecified, baselineShift: BaselineShift? = nil, background: Color? = nil,
                textDecoration: TextDecoration? = nil, shadow: Shadow? = nil, localeList: LocaleList? = nil,
                drawStyle: DrawStyle? = nil, textGeometricTransform: TextGeometricTransform? = nil,
                fontSynthesis: FontSynthesis? = nil) {
        self.init(fontSize: fontSize, fontWeight: fontWeight, fontStyle: fontStyle, fontFamily: fontFamily,
                  fontFeatureSettings: fontFeatureSettings, letterSpacing: letterSpacing, baselineShift: baselineShift,
                  background: background, textDecoration: textDecoration, shadow: shadow, localeList: localeList,
                  drawStyle: drawStyle, textGeometricTransform: textGeometricTransform, fontSynthesis: fontSynthesis)
        foreground = .from(brush, alpha)
    }

    var foreground: TextForegroundStyle {
        get { TextForegroundStyle(color: color, brush: brush, alpha: alpha) }
        set { color = newValue.color; brush = newValue.brush; alpha = newValue.alpha }
    }

    /// `other` wins where specified (a brush stays over a colour, as in Compose).
    public func merge(_ other: SpanStyle?) -> SpanStyle {
        guard let o = other else { return self }
        var s = self
        s.foreground = foreground.merge(o.foreground)
        if let v = o.drawStyle { s.drawStyle = v }
        if let v = o.textGeometricTransform { s.textGeometricTransform = v }
        if o.fontSize.isSpecified { s.fontSize = o.fontSize }
        if let v = o.fontWeight { s.fontWeight = v }
        if let v = o.fontStyle { s.fontStyle = v }
        if let v = o.fontFamily { s.fontFamily = v }
        if let v = o.fontFeatureSettings { s.fontFeatureSettings = v }
        if o.letterSpacing.isSpecified { s.letterSpacing = o.letterSpacing }
        if let v = o.baselineShift { s.baselineShift = v }
        if let v = o.background { s.background = v }
        if let v = o.textDecoration { s.textDecoration = v }
        if let v = o.shadow { s.shadow = v }
        if let v = o.localeList { s.localeList = v }
        if let v = o.fontSynthesis { s.fontSynthesis = v }
        return s
    }
    public static func + (a: SpanStyle, b: SpanStyle) -> SpanStyle { a.merge(b) }

    public func copy(color: Color? = nil, fontSize: TextUnit? = nil, fontWeight: FontWeight? = nil, fontStyle: FontStyle? = nil,
                     fontFamily: FontFamily? = nil, fontFeatureSettings: String? = nil, letterSpacing: TextUnit? = nil,
                     baselineShift: BaselineShift? = nil, background: Color? = nil, textDecoration: TextDecoration? = nil,
                     shadow: Shadow? = nil, localeList: LocaleList? = nil, brush: Brush? = nil, alpha: CGFloat? = nil,
                     drawStyle: DrawStyle? = nil, textGeometricTransform: TextGeometricTransform? = nil,
                     fontSynthesis: FontSynthesis? = nil) -> SpanStyle {
        var s = SpanStyle(color: color ?? self.color, fontSize: fontSize ?? self.fontSize, fontWeight: fontWeight ?? self.fontWeight,
                  fontStyle: fontStyle ?? self.fontStyle, fontFamily: fontFamily ?? self.fontFamily,
                  fontFeatureSettings: fontFeatureSettings ?? self.fontFeatureSettings, letterSpacing: letterSpacing ?? self.letterSpacing,
                  baselineShift: baselineShift ?? self.baselineShift, background: background ?? self.background,
                  textDecoration: textDecoration ?? self.textDecoration, shadow: shadow ?? self.shadow,
                  localeList: localeList ?? self.localeList, drawStyle: drawStyle ?? self.drawStyle,
                  textGeometricTransform: textGeometricTransform ?? self.textGeometricTransform,
                  fontSynthesis: fontSynthesis ?? self.fontSynthesis)
        if let brush { s.foreground = .from(brush, alpha ?? self.alpha) }
        else if color == nil { s.foreground = TextForegroundStyle(color: self.color, brush: self.brush, alpha: alpha ?? self.alpha) }
        return s
    }
}

/// With an unspecified or mixed end it switches half way (lerpTextUnitInheritable).
private func lerpInheritable<F: BinaryFloatingPoint>(_ a: TextUnit, _ b: TextUnit, _ fraction: F) -> TextUnit {
    a.isSpecified && b.isSpecified && a.type == b.type ? lerp(a, b, fraction) : fraction < 0.5 ? a : b
}

/// Compose's `lerp` of two SpanStyles: sizes, weights, colours and shadows blend, the rest switches half way.
public func lerp(_ start: SpanStyle, _ stop: SpanStyle, _ fraction: Float) -> SpanStyle {
    let early = fraction < 0.5
    func color(_ a: Color?, _ b: Color?) -> Color? { a == nil && b == nil ? nil : lerp(a ?? .clear, b ?? .clear, fraction) }
    var shadow: Shadow?
    if start.shadow != nil || stop.shadow != nil {
        // A missing shadow is the other one without its colour.
        let a = start.shadow ?? stop.shadow!.copy(color: stop.shadow!.color.copy(alpha: 0))
        let b = stop.shadow ?? start.shadow!.copy(color: start.shadow!.color.copy(alpha: 0))
        shadow = lerp(a, b, fraction)
    }
    var out = SpanStyle(
        fontSize: lerpInheritable(start.fontSize, stop.fontSize, fraction),
        fontWeight: lerp(start.fontWeight ?? .normal, stop.fontWeight ?? .normal, fraction),
        fontStyle: early ? start.fontStyle : stop.fontStyle,
        fontFamily: early ? start.fontFamily : stop.fontFamily,
        fontFeatureSettings: early ? start.fontFeatureSettings : stop.fontFeatureSettings,
        letterSpacing: lerpInheritable(start.letterSpacing, stop.letterSpacing, fraction),
        baselineShift: lerp(start.baselineShift ?? BaselineShift(0), stop.baselineShift ?? BaselineShift(0), fraction),
        background: color(start.background, stop.background),
        textDecoration: early ? start.textDecoration : stop.textDecoration,
        shadow: shadow,
        localeList: early ? start.localeList : stop.localeList,
        drawStyle: early ? start.drawStyle : stop.drawStyle,
        textGeometricTransform: start.textGeometricTransform == nil && stop.textGeometricTransform == nil ? nil
            : lerp(start.textGeometricTransform ?? .None, stop.textGeometricTransform ?? .None, fraction),
        fontSynthesis: early ? start.fontSynthesis : stop.fontSynthesis)
    out.foreground = lerp(start.foreground, stop.foreground, fraction)
    return out
}

/// Paragraph-level styling (Compose's ParagraphStyle).
public struct ParagraphStyle: Hashable {
    public var textAlign: TextAlign
    public var textDirection: TextDirection
    public var lineHeight: TextUnit
    public var textIndent: TextIndent?
    public var lineHeightStyle: LineHeightStyle?
    /// nil: not given, and so is `LineBreak.Unspecified`.
    public var lineBreak: LineBreak? { didSet { if lineBreak == .Unspecified { lineBreak = nil } } }
    public var hyphens: Hyphens
    public var platformStyle: PlatformTextStyle?
    public var textMotion: TextMotion?

    public init(textAlign: TextAlign = .unspecified, textDirection: TextDirection = .unspecified,
                lineHeight: TextUnit = .unspecified, textIndent: TextIndent? = nil,
                lineHeightStyle: LineHeightStyle? = nil, lineBreak: LineBreak? = nil, hyphens: Hyphens = .unspecified,
                platformStyle: PlatformTextStyle? = nil, textMotion: TextMotion? = nil) {
        self.textAlign = textAlign; self.textDirection = textDirection; self.lineHeight = lineHeight
        self.textIndent = textIndent; self.lineHeightStyle = lineHeightStyle
        self.lineBreak = lineBreak == .Unspecified ? nil : lineBreak
        self.hyphens = hyphens; self.platformStyle = platformStyle; self.textMotion = textMotion
    }

    public func merge(_ other: ParagraphStyle?) -> ParagraphStyle {
        guard let o = other else { return self }
        var s = self
        if o.textAlign != .unspecified { s.textAlign = o.textAlign }
        if o.textDirection != .unspecified { s.textDirection = o.textDirection }
        if o.lineHeight.isSpecified { s.lineHeight = o.lineHeight }
        if let v = o.textIndent { s.textIndent = v }
        if let v = o.lineHeightStyle { s.lineHeightStyle = v }
        if let v = o.lineBreak { s.lineBreak = v }
        if o.hyphens != .unspecified { s.hyphens = o.hyphens }
        if let v = o.platformStyle { s.platformStyle = v }
        if let v = o.textMotion { s.textMotion = v }
        return s
    }
    public static func + (a: ParagraphStyle, b: ParagraphStyle) -> ParagraphStyle { a.merge(b) }

    public func copy(textAlign: TextAlign? = nil, textDirection: TextDirection? = nil, lineHeight: TextUnit? = nil,
                     textIndent: TextIndent? = nil, lineHeightStyle: LineHeightStyle? = nil, lineBreak: LineBreak? = nil,
                     hyphens: Hyphens? = nil, platformStyle: PlatformTextStyle? = nil, textMotion: TextMotion? = nil) -> ParagraphStyle {
        ParagraphStyle(textAlign: textAlign ?? self.textAlign, textDirection: textDirection ?? self.textDirection,
                       lineHeight: lineHeight ?? self.lineHeight, textIndent: textIndent ?? self.textIndent,
                       lineHeightStyle: lineHeightStyle ?? self.lineHeightStyle, lineBreak: lineBreak ?? self.lineBreak,
                       hyphens: hyphens ?? self.hyphens, platformStyle: platformStyle ?? self.platformStyle,
                       textMotion: textMotion ?? self.textMotion)
    }
}

/// Compose's `lerp` of two ParagraphStyles.
public func lerp(_ start: ParagraphStyle, _ stop: ParagraphStyle, _ fraction: Float) -> ParagraphStyle {
    let early = fraction < 0.5
    return ParagraphStyle(
        textAlign: early ? start.textAlign : stop.textAlign,
        textDirection: early ? start.textDirection : stop.textDirection,
        lineHeight: lerpInheritable(start.lineHeight, stop.lineHeight, fraction),
        textIndent: lerp(start.textIndent ?? .None, stop.textIndent ?? .None, fraction),
        lineHeightStyle: early ? start.lineHeightStyle : stop.lineHeightStyle,
        lineBreak: early ? start.lineBreak : stop.lineBreak,
        hyphens: early ? start.hyphens : stop.hyphens,
        platformStyle: early ? start.platformStyle : stop.platformStyle,
        textMotion: early ? start.textMotion : stop.textMotion)
}

/// Compose's TextStyle: a SpanStyle plus a ParagraphStyle. `size`/`role` are the iOS text-style fields
/// (points; weight/italic/design) that Typography resolves from Dynamic Type.
public struct TextStyle: Hashable {
    public var size: CGFloat { didSet { given.insert(.size); spSize = false } }
    /// On Apple's platforms: `size` was given in sp and is still to be multiplied by the text size setting. A size in points
    /// (`init(size:)`, and Typography's, which already follows the setting) is used as it is.
    package var spSize = false
    /// The sp of this style are multiplied by the setting already.
    private var atTextSize = false
    public var role: FontRole {
        didSet {
            if role.weight != oldValue.weight { given.insert(.weight) }
            if role.italic != oldValue.italic { given.insert(.italic) }
            if role.design != oldValue.design {
                given.insert(.design)
                if role.design != .default { fontFamily = nil }      // the design asked for takes the family's place (the theme names "sans-serif")
            }
        }
    }
    /// Which of `size` and `role` were asked for: the others are the default size, regular, and give way in `merge`.
    var given: Given = []
    struct Given: OptionSet, Hashable {
        let rawValue: UInt8
        static let size = Given(rawValue: 1), weight = Given(rawValue: 2), italic = Given(rawValue: 4), design = Given(rawValue: 8)
    }
    /// A colour given here takes the brush's place.
    public var color: Color? { didSet { color = color.specified; if color != nil { brush = nil; alpha = nil } } }
    public var brush: Brush? { didSet { if brush != nil { color = nil } } }
    public var alpha: CGFloat?
    public var drawStyle: DrawStyle?
    public var textGeometricTransform: TextGeometricTransform?
    public var fontFamily: FontFamily?
    public var fontFeatureSettings: String?
    public var letterSpacing: TextUnit
    public var baselineShift: BaselineShift?
    public var background: Color? { didSet { background = background.specified } }
    public var textDecoration: TextDecoration?
    public var shadow: Shadow?
    public var localeList: LocaleList?
    public var fontSynthesis: FontSynthesis?
    public var paragraph: ParagraphStyle
    /// The space Apple's text styles put between lines (body: 1.71, to 22 pt a line), and the size it belongs to: another size has none.
    package var styleLeading: StyleLeading?
    package struct StyleLeading: Hashable {
        package var size: CGFloat, leading: CGFloat
        /// How much of `size` is the text size setting's doing (Typography's styles).
        package var textScale: CGFloat = 1
        package init(size: CGFloat, leading: CGFloat, textScale: CGFloat = 1) { self.size = size; self.leading = leading; self.textScale = textScale }
    }
    var lineGap: CGFloat { fontFamily == nil && !lineHeight.isSpecified ? styleLeading.flatMap { $0.size == size ? $0.leading : nil } ?? 0 : 0 }

    public init(size: CGFloat, role: FontRole = .regular) {
        self.size = size; self.role = role
        given = role.design == .default ? [.size, .weight, .italic] : [.size, .weight, .italic, .design]
        letterSpacing = .unspecified
        paragraph = ParagraphStyle()
    }

    /// Compose-shaped initializer.
    public init(color: Color? = nil, fontSize: TextUnit = .unspecified, fontWeight: FontWeight? = nil,
                fontStyle: FontStyle? = nil, fontFamily: FontFamily? = nil, fontFeatureSettings: String? = nil,
                letterSpacing: TextUnit = .unspecified, baselineShift: BaselineShift? = nil, background: Color? = nil,
                textDecoration: TextDecoration? = nil, shadow: Shadow? = nil, textAlign: TextAlign = .unspecified,
                textDirection: TextDirection = .unspecified, lineHeight: TextUnit = .unspecified,
                textIndent: TextIndent? = nil, lineHeightStyle: LineHeightStyle? = nil, lineBreak: LineBreak? = nil,
                hyphens: Hyphens = .unspecified, localeList: LocaleList? = nil, drawStyle: DrawStyle? = nil,
                textGeometricTransform: TextGeometricTransform? = nil, platformStyle: PlatformTextStyle? = nil,
                textMotion: TextMotion? = nil, fontSynthesis: FontSynthesis? = nil) {
        self.drawStyle = drawStyle; self.textGeometricTransform = textGeometricTransform; self.localeList = localeList
        size = fontSize.toPoints(fontSize: Self.defaultSize) ?? Self.defaultSize
        var r = FontRole()
        if let w = fontWeight { r.weight = w }
        if fontStyle == .italic { r.italic = true }
        if case .system(let d)? = fontFamily?.kind { r.design = d }
        role = r
        if fontSize.isSpecified { given.insert(.size) }
        spSize = fontSize.isSp
        if fontWeight != nil { given.insert(.weight) }
        if fontStyle != nil { given.insert(.italic) }
        if case .system? = fontFamily?.kind { given.insert(.design) }
        self.color = color.specified
        if fontFamily?.isKept == true { self.fontFamily = fontFamily }
        self.fontFeatureSettings = fontFeatureSettings; self.letterSpacing = letterSpacing
        self.baselineShift = baselineShift; self.background = background.specified; self.textDecoration = textDecoration
        self.shadow = shadow; self.fontSynthesis = fontSynthesis
        paragraph = ParagraphStyle(textAlign: textAlign, textDirection: textDirection, lineHeight: lineHeight,
                                   textIndent: textIndent, lineHeightStyle: lineHeightStyle, lineBreak: lineBreak,
                                   hyphens: hyphens, platformStyle: platformStyle, textMotion: textMotion)
    }

    /// Compose's `TextStyle(brush, alpha, ...)`.
    public init(brush: Brush?, alpha: CGFloat? = nil, fontSize: TextUnit = .unspecified, fontWeight: FontWeight? = nil,
                fontStyle: FontStyle? = nil, fontFamily: FontFamily? = nil, fontFeatureSettings: String? = nil,
                letterSpacing: TextUnit = .unspecified, baselineShift: BaselineShift? = nil, background: Color? = nil,
                textDecoration: TextDecoration? = nil, shadow: Shadow? = nil, textAlign: TextAlign = .unspecified,
                textDirection: TextDirection = .unspecified, lineHeight: TextUnit = .unspecified,
                textIndent: TextIndent? = nil, lineHeightStyle: LineHeightStyle? = nil, lineBreak: LineBreak? = nil,
                hyphens: Hyphens = .unspecified, localeList: LocaleList? = nil, drawStyle: DrawStyle? = nil,
                textGeometricTransform: TextGeometricTransform? = nil, platformStyle: PlatformTextStyle? = nil,
                textMotion: TextMotion? = nil, fontSynthesis: FontSynthesis? = nil) {
        self.init(fontSize: fontSize, fontWeight: fontWeight, fontStyle: fontStyle, fontFamily: fontFamily,
                  fontFeatureSettings: fontFeatureSettings, letterSpacing: letterSpacing, baselineShift: baselineShift,
                  background: background, textDecoration: textDecoration, shadow: shadow, textAlign: textAlign,
                  textDirection: textDirection, lineHeight: lineHeight, textIndent: textIndent, lineHeightStyle: lineHeightStyle,
                  lineBreak: lineBreak, hyphens: hyphens, localeList: localeList, drawStyle: drawStyle,
                  textGeometricTransform: textGeometricTransform, platformStyle: platformStyle, textMotion: textMotion,
                  fontSynthesis: fontSynthesis)
        foreground = .from(brush, alpha)
    }

    var foreground: TextForegroundStyle {
        get { TextForegroundStyle(color: color, brush: brush, alpha: alpha) }
        set { color = newValue.color; brush = newValue.brush; alpha = newValue.alpha }
    }

    public var platformStyle: PlatformTextStyle? { get { paragraph.platformStyle } set { paragraph.platformStyle = newValue } }
    public var textMotion: TextMotion? { get { paragraph.textMotion } set { paragraph.textMotion = newValue } }
    public var fontWeight: FontWeight { role.weight }
    public var fontStyle: FontStyle { role.italic ? .italic : .normal }
    /// In sp: a Typography style's size without what the text size setting added to it.
    public var fontSize: TextUnit { .sp(styleLeading.flatMap { $0.size == size && $0.textScale != 1 ? size / $0.textScale : nil } ?? size) }

    /// This style with its sp multiplied by the text size setting (`Density.fontScale`), as Compose's sp are. Android and Linux
    /// do that where they make the text. Points and Typography's sizes stay; a line height or letter spacing in sp on top of a
    /// Typography style is scaled with its text.
    func atTextSize(_ scale: CGFloat) -> TextStyle {
        #if os(Android) || os(Linux)
        return self
        #else
        guard scale != 1, !atTextSize, spSize || styleLeading != nil else { return self }
        var s = self
        if spSize {
            s.size = TextUnit.sp(size).scaledSp(scale).value
            s.paragraph.textIndent = paragraph.textIndent.map { TextIndent(firstLine: $0.firstLine.scaledSp(scale), restLine: $0.restLine.scaledSp(scale)) }
        }
        s.letterSpacing = spSize ? letterSpacing.scaledSp(scale) : letterSpacing.timesSp(scale)
        // Compose's resolveLineHeightInPx: the line keeps its proportion to the text.
        s.paragraph.lineHeight = paragraph.lineHeight.timesSp(spSize && size > 0 ? s.size / size : scale)
        s.atTextSize = true
        return s
        #endif
    }
    public var textAlign: TextAlign { get { paragraph.textAlign } set { paragraph.textAlign = newValue } }
    public var textDirection: TextDirection { get { paragraph.textDirection } set { paragraph.textDirection = newValue } }
    public var lineHeight: TextUnit { get { paragraph.lineHeight } set { paragraph.lineHeight = newValue } }

    /// The span part of this style (the base span every AnnotatedString range merges onto).
    public var spanStyle: SpanStyle {
        var s = SpanStyle(color: color, fontSize: fontSize, fontWeight: role.weight, fontStyle: role.italic ? .italic : .normal,
                  fontFamily: fontFamily ?? FontFamily(design: role.design), fontFeatureSettings: fontFeatureSettings,
                  letterSpacing: letterSpacing, baselineShift: baselineShift, background: background,
                  textDecoration: textDecoration, shadow: shadow, localeList: localeList, drawStyle: drawStyle,
                  textGeometricTransform: textGeometricTransform, fontSynthesis: fontSynthesis)
        s.foreground = foreground
        return s
    }
    public var paragraphStyle: ParagraphStyle { paragraph }

    /// Compose's `TextStyle.copy(...)`.
    public func copy(size: CGFloat? = nil, fontWeight: FontWeight? = nil, italic: Bool? = nil, design: FontDesign? = nil,
                     color: Color? = nil, fontSize: TextUnit = .unspecified, fontFamily: FontFamily? = nil,
                     letterSpacing: TextUnit = .unspecified, textDecoration: TextDecoration? = nil,
                     background: Color? = nil, shadow: Shadow? = nil, baselineShift: BaselineShift? = nil,
                     fontFeatureSettings: String? = nil, textAlign: TextAlign = .unspecified,
                     textDirection: TextDirection = .unspecified, lineHeight: TextUnit = .unspecified,
                     textIndent: TextIndent? = nil, lineHeightStyle: LineHeightStyle? = nil, fontStyle: FontStyle? = nil,
                     localeList: LocaleList? = nil, lineBreak: LineBreak? = nil, hyphens: Hyphens = .unspecified,
                     brush: Brush? = nil, alpha: CGFloat? = nil, drawStyle: DrawStyle? = nil,
                     textGeometricTransform: TextGeometricTransform? = nil, platformStyle: PlatformTextStyle? = nil,
                     textMotion: TextMotion? = nil, fontSynthesis: FontSynthesis? = nil) -> TextStyle {
        var s = self
        if let v = size { s.size = v }
        if let v = fontSize.toPoints(fontSize: self.size) {
            let inSp = s.spSize
            s.size = v
            s.spSize = fontSize.isSp || inSp        // an em of an sp size is one too
        }
        var d = design
        if design != nil { s.fontFamily = nil }        // as above; a family given here counts
        if let fam = fontFamily {
            if case .system(let sd) = fam.kind { d = sd }
            s.fontFamily = fam.isKept ? fam : nil
        }
        let slanted = italic ?? fontStyle.map { $0 == .italic }
        s.role = role.with(weight: fontWeight, italic: slanted, design: d)
        if let fam = fontFamily, fam.isKept { s.fontFamily = fam }        // given together with a design: the family counts
        if fontWeight != nil { s.given.insert(.weight) }
        if slanted != nil { s.given.insert(.italic) }
        if let v = localeList { s.localeList = v }
        if d != nil { s.given.insert(.design) }
        if let brush { s.foreground = .from(brush, alpha ?? self.alpha) }
        else if let v = color { s.color = v }
        else if let alpha { s.alpha = alpha }
        if let v = drawStyle { s.drawStyle = v }
        if let v = textGeometricTransform { s.textGeometricTransform = v }
        if letterSpacing.isSpecified { s.letterSpacing = letterSpacing }
        if let v = textDecoration { s.textDecoration = v }
        if let v = background { s.background = v }
        if let v = shadow { s.shadow = v }
        if let v = baselineShift { s.baselineShift = v }
        if let v = fontFeatureSettings { s.fontFeatureSettings = v }
        if let v = fontSynthesis { s.fontSynthesis = v }
        s.paragraph = s.paragraph.merge(ParagraphStyle(textAlign: textAlign, textDirection: textDirection,
                                                       lineHeight: lineHeight, textIndent: textIndent,
                                                       lineHeightStyle: lineHeightStyle, lineBreak: lineBreak, hyphens: hyphens,
                                                       platformStyle: platformStyle, textMotion: textMotion))
        return s
    }

    /// Compose's `TextStyle.merge(other)`: other's specified fields win.
    public func merge(_ other: TextStyle?) -> TextStyle {
        guard let o = other else { return self }
        var s = o
        s.foreground = foreground.merge(o.foreground)
        if s.drawStyle == nil { s.drawStyle = drawStyle }
        if s.textGeometricTransform == nil { s.textGeometricTransform = textGeometricTransform }
        if s.styleLeading == nil { s.styleLeading = styleLeading }
        // What the other one was not given stays as it is here.
        if !o.given.contains(.size) { s.size = size; s.spSize = spSize }
        s.role = role.with(weight: o.given.contains(.weight) ? o.role.weight : nil, italic: o.given.contains(.italic) ? o.role.italic : nil,
                           design: o.given.contains(.design) ? o.role.design : o.fontFamily != nil ? .default : nil)
        s.given = given.union(o.given)
        if s.fontFamily == nil, !o.given.contains(.design) { s.fontFamily = fontFamily }
        if s.fontFeatureSettings == nil { s.fontFeatureSettings = fontFeatureSettings }
        if !s.letterSpacing.isSpecified { s.letterSpacing = letterSpacing }
        if s.baselineShift == nil { s.baselineShift = baselineShift }
        if s.background == nil { s.background = background }
        if s.textDecoration == nil { s.textDecoration = textDecoration }
        if s.shadow == nil { s.shadow = shadow }
        if s.localeList == nil { s.localeList = localeList }
        if s.fontSynthesis == nil { s.fontSynthesis = fontSynthesis }
        s.paragraph = paragraph.merge(o.paragraph)
        return s
    }
    public func merge(_ span: SpanStyle) -> TextStyle {
        var s = self
        s.foreground = foreground.merge(span.foreground)
        if let v = span.drawStyle { s.drawStyle = v }
        if let v = span.textGeometricTransform { s.textGeometricTransform = v }
        if let v = span.fontSize.toPoints(fontSize: size) {
            s.size = v
            s.spSize = span.fontSize.isSp || spSize
        }
        var d: FontDesign? = nil
        if let fam = span.fontFamily {
            if case .system(let sd) = fam.kind { d = sd }
            s.fontFamily = fam.isKept ? fam : nil
        }
        s.role = role.with(weight: span.fontWeight, italic: span.fontStyle.map { $0 == .italic }, design: d)
        if span.fontWeight != nil { s.given.insert(.weight) }
        if span.fontStyle != nil { s.given.insert(.italic) }
        if d != nil { s.given.insert(.design) }
        if span.letterSpacing.isSpecified { s.letterSpacing = span.letterSpacing }
        if let v = span.textDecoration { s.textDecoration = v }
        if let v = span.background { s.background = v }
        if let v = span.shadow { s.shadow = v }
        if let v = span.baselineShift { s.baselineShift = v }
        if let v = span.fontFeatureSettings { s.fontFeatureSettings = v }
        if let v = span.localeList { s.localeList = v }
        if let v = span.fontSynthesis { s.fontSynthesis = v }
        return s
    }
    public func merge(_ p: ParagraphStyle) -> TextStyle { var s = self; s.paragraph = paragraph.merge(p); return s }
    public static func + (a: TextStyle, b: TextStyle) -> TextStyle { a.merge(b) }

    /// iOS's `.bold()` on a text style: the emphasized weight UIKit uses for that style.
    public func bold() -> TextStyle { copy(fontWeight: role.weight >= .semiBold ? .heavy : .semiBold) }
    public func italic() -> TextStyle { copy(italic: true) }

    public static let Default = TextStyle()      // nothing given: merging it changes nothing
    /// SpanStyle.kt's DefaultFontSize; on Apple's systems the body text's.
    #if os(Android) || os(Linux)
    static let defaultSize: CGFloat = 14
    #else
    static let defaultSize: CGFloat = 17
    #endif
}

/// Compose's `lerp(start, stop, fraction)` for text styles: what `lerp` does for its SpanStyle and ParagraphStyle.
public func lerp(_ a: TextStyle, _ b: TextStyle, _ f: Float) -> TextStyle {
    if f == 0 { return a }
    if f == 1 { return b }
    let span = lerp(a.spanStyle, b.spanStyle, f)
    var s = f < 0.5 ? a : b
    let inSp = s.spSize
    s.size = a.size + (b.size - a.size) * CGFloat(f)
    s.spSize = inSp
    s.role = s.role.with(weight: span.fontWeight, italic: nil, design: nil)
    s.foreground = span.foreground      // also where only one of the two has a colour: it blends from or to clear
    s.drawStyle = span.drawStyle
    s.textGeometricTransform = span.textGeometricTransform
    s.letterSpacing = span.letterSpacing
    s.baselineShift = a.baselineShift == nil && b.baselineShift == nil ? nil : span.baselineShift
    s.background = span.background
    s.shadow = span.shadow
    s.paragraph = lerp(a.paragraph, b.paragraph, f)
    return s
}

/// Compose's LocalTextStyle (ProvideTextStyle). Text merges its `style` onto this.
public let LocalTextStyle = compositionLocalOf { TextStyle.Default }

/// Compose's `ProvideTextStyle(value) { }`: merges onto the current LocalTextStyle.
public func ProvideTextStyle(_ value: TextStyle, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                             content: () -> Void) {
    CompositionLocalProvider(LocalTextStyle.provides(LocalTextStyle.current.merge(value)),
                             file: file, line: line, column: column, content: content)
}
#endif

#if canImport(UIKit) || os(Android) || os(Linux)
/// Compose's TextAutoSize: the largest font size (in steps) at which the text fits its constraints.
public enum TextAutoSize: Hashable {
    case stepBased(minFontSize: CGFloat, maxFontSize: CGFloat, stepSize: CGFloat)
    /// A size search of the app's own (a `CustomTextAutoSize`).
    case custom(AnyHashable)
    public static func StepBased(minFontSize: CGFloat = 12, maxFontSize: CGFloat = 112, stepSize: CGFloat = 0.25) -> TextAutoSize {
        precondition(minFontSize >= 0 && maxFontSize >= 0, "AutoSize.StepBased: font sizes must not be negative")
        precondition(stepSize >= 0.0001, "AutoSize.StepBased: stepSize must be greater than or equal to 0.0001f.sp")
        return .stepBased(minFontSize: min(minFontSize, maxFontSize), maxFontSize: maxFontSize, stepSize: stepSize)
    }
    public static func Custom(_ autoSize: some CustomTextAutoSize) -> TextAutoSize { .custom(AnyHashable(autoSize)) }
}

/// Compose's TextAutoSize as an app implements it. Equal values give equal sizes.
public protocol CustomTextAutoSize: Hashable {
    /// The font size in points; `scope.performLayout` measures the text at a size to try.
    func getFontSize(_ scope: any TextAutoSizeLayoutScope, constraints: Constraints, text: AnnotatedString) -> CGFloat
}

/// Compose's TextAutoSizeLayoutScope.
public protocol TextAutoSizeLayoutScope {
    func performLayout(_ constraints: Constraints, _ text: AnnotatedString, fontSize: CGFloat) -> TextLayoutResult
}
#endif
