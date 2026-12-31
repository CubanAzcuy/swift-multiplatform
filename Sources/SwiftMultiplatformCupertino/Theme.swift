#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

public struct Shapes: Equatable {
    public var small = Shape.rounded(8)
    public var medium = Shape.rounded(12)
    public var large = Shape.rounded(20)
    public init() {}
}

public let LocalShapes = staticCompositionLocalOf { Shapes() }

/// `UIUserInterfaceLevel` (addendum §1): depth inside sheets, popovers, alerts and floating panels. In
/// dark mode an elevated surface shifts the whole background ladder one step brighter
/// (systemBackground #000000 → #1C1C1E, secondarySystemGroupedBackground #1C1C1E → #2C2C2E,
/// tertiarySystemGroupedBackground #2C2C2E → #3A3A3C); in light mode base and elevated are identical.
public enum UserInterfaceLevel: Equatable { case base, elevated }

public let LocalUserInterfaceLevel = staticCompositionLocalOf { UserInterfaceLevel.base }
public let LocalHighContrast = staticCompositionLocalOf { false }

/// An elevated surface (sheet, popover, alert, floating panel): provides `LocalUserInterfaceLevel =
/// .elevated` and, in dark mode, re-resolves the color scheme with the `.elevated` trait so grouped and
/// system backgrounds lift per the addendum ladder. Light mode keeps the resolved scheme untouched.
@Composable
public func ElevatedSurface(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                            content: () -> Void) {
    let colors = LocalColorScheme.current
    let highContrast = LocalHighContrast.current || UIAccessibility.isDarkerSystemColorsEnabled
    let tint = LocalTint.current ?? colors.tint
    let uiTint = UIColor(red: CGFloat(tint.r), green: CGFloat(tint.g), blue: CGFloat(tint.b), alpha: 1)
    // Resolving a scheme asks UIKit for some forty colours: kept while the tint and the contrast stay.
    let system = remember(highContrast, tint, file: file, line: line, column: column) { Ref(Optional<(base: ColorScheme, up: ColorScheme)>.none) }
    var elevated = colors
    if colors.isDark {
        if system.value == nil {
            let dark = UITraitCollection(userInterfaceStyle: .dark)
            system.value = (ColorScheme.resolve(dark, elevated: false, highContrast: highContrast, tint: uiTint),
                            ColorScheme.resolve(dark, elevated: true, highContrast: highContrast, tint: uiTint))
        }
        let (base, up) = system.value!
        // Only what is still the system's is lifted: a palette of the app's own stays.
        elevated.tint = up.tint
        if colors.background == base.background { elevated.background = up.background }
        if colors.secondaryBackground == base.secondaryBackground { elevated.secondaryBackground = up.secondaryBackground }
        if colors.tertiaryBackground == base.tertiaryBackground { elevated.tertiaryBackground = up.tertiaryBackground }
        if colors.groupedBackground == base.groupedBackground { elevated.groupedBackground = up.groupedBackground }
        if colors.secondaryGroupedBackground == base.secondaryGroupedBackground { elevated.secondaryGroupedBackground = up.secondaryGroupedBackground }
        if colors.tertiaryGroupedBackground == base.tertiaryGroupedBackground { elevated.tertiaryGroupedBackground = up.tertiaryGroupedBackground }
    }
    CompositionLocalProvider(
        LocalUserInterfaceLevel.provides(.elevated),
        LocalHighContrast.provides(highContrast),
        LocalColorScheme.provides(elevated),
        LocalContentColor.provides(elevated.label),
        file: file, line: line, column: column, content: content)
}

extension Color {
    /// One step of Increase Contrast on a tint: a fifth darker, or in dark mode a quarter of the way to white.
    func contrastStep(dark: Bool) -> Color {
        dark ? Color(red + (1 - red) * 0.25, green + (1 - green) * 0.25, blue + (1 - blue) * 0.25, alpha) : Color(red * 0.8, green * 0.8, blue * 0.8, alpha)
    }
}
extension ColorScheme {
    /// The colours inside a `NavigationStack` or a `List`. With Increase Contrast SwiftUI strengthens the tint once more in each
    /// of them, and sliders and progress bars do it again, wherever they are (iPadOS 26.5: #1E6EF4, in a list or stack #1858C3, a list in a
    /// stack or a slider in a list #13469C). Only the device's own setting does this, not one put on a view as a trait.
    nonisolated(unsafe) static var stepsTint = true
    var insideContainer: ColorScheme {
        isHighContrast && Self.stepsTint && !Mac.isOn && !TV.isOn ? deeper : self
    }
    func controlTint(_ c: Color) -> Color { isHighContrast && Self.stepsTint && !Mac.isOn && !TV.isOn ? c.contrastStep(dark: isDark) : c }
    var deeper: ColorScheme { var s = self; s.tint = tint.contrastStep(dark: isDark); return s }
}

/// `MaterialTheme` equivalent: `Theme.colors.tint`, `Theme.typography.body`, `Theme.shapes.medium`.
public enum Theme {
    public static var colors: ColorScheme { LocalColorScheme.current }
    public static var typography: Typography { LocalTypography.current }
    public static var shapes: Shapes { LocalShapes.current }
}

/// Overrides theme values for a subtree. ComposeView already provides values from its trait collection;
/// use this for app tints or custom palettes.
public func ComposeTheme(colorScheme: ColorScheme? = nil, typography: Typography? = nil, shapes: Shapes? = nil,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                         content: () -> Void) {
    let colors = colorScheme ?? LocalColorScheme.current
    CompositionLocalProvider(
        LocalColorScheme.provides(colors),
        LocalTypography.provides(typography ?? LocalTypography.current),
        LocalShapes.provides(shapes ?? LocalShapes.current),
        LocalContentColor.provides(colors.label),
        file: file, line: line, column: column, content: content)
}
#endif
