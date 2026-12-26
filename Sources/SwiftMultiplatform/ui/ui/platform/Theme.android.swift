#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

public struct ColorScheme: Equatable {
    public var label = Color(0, 0, 0), secondaryLabel = Color(0.4, 0.4, 0.42), background = Color(1, 1, 1), tint = Color(0.4, 0.31, 0.64)
    public var isDark = false
    public static let light = ColorScheme()
    public static let dark = ColorScheme(label: Color(1, 1, 1), secondaryLabel: Color(0.75, 0.75, 0.78), background: Color(0.08, 0.07, 0.09), tint: Color(0.82, 0.74, 1), isDark: true)
}
public struct Typography: Equatable { public var body = TextStyle(size: 16); public static let `default` = Typography() }
public let LocalColorScheme = staticCompositionLocalOf { ColorScheme.light }
public let LocalTypography = staticCompositionLocalOf { Typography.default }
extension Modifier {
    __consuming func scrollIndicator(_ s: ScrollState, vertical: Bool) -> Modifier { self }
    __consuming func lazyScrollIndicator(_ s: LazyListState, vertical: Bool) -> Modifier { self }
}
public let LocalContentColor = compositionLocalOf { Color(0, 0, 0) }

extension Modifier {
    /// Liquid Glass is Apple's; nothing here lights up by itself.
    var hasInteractiveGlass: Bool { false }
}
#endif
