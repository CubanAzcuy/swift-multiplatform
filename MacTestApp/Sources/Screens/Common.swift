#if canImport(UIKit)
import UIKit
#endif
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// The space around a page: Material's 16 on a phone, more on a Mac.
#if os(Android) || os(Linux)
let pagePadding: CGFloat = 16
#else
let pagePadding: CGFloat = 24
#endif

/// Card colours of these pages, light and dark. Read them while composing.
extension SwiftMultiplatform.Color {
    static func both(_ light: SwiftMultiplatform.Color, _ dark: SwiftMultiplatform.Color) -> SwiftMultiplatform.Color { LocalColorScheme.current.isDark ? dark : light }
    static var card: SwiftMultiplatform.Color { both(SwiftMultiplatform.Color(0.949, 0.949, 0.969), .surface) }
    static var cardHigh: SwiftMultiplatform.Color { both(SwiftMultiplatform.Color(0.898, 0.898, 0.918), .surfaceHigh) }
    /// The system's grey is too faint to read on the light cards; in dark it is as it was.
    static var secondaryText: SwiftMultiplatform.Color { both(SwiftMultiplatform.Color(0.38, 0.38, 0.4), .gray) }
    /// An accent colour as the colour of text: deeper in light.
    static func ink(_ c: SwiftMultiplatform.Color) -> SwiftMultiplatform.Color { both(c.shaded(0.55), c) }
    /// An accent colour with the theme's text on it. Android's and Linux's dark theme has a paler text than Apple's white.
    static func fill(_ c: SwiftMultiplatform.Color) -> SwiftMultiplatform.Color {
        #if os(Android) || os(Linux)
        both(c, c.shaded(0.65))
        #else
        c
        #endif
    }
    private func shaded(_ by: Float) -> SwiftMultiplatform.Color { SwiftMultiplatform.Color(red * by, green * by, blue * by) }
}

@Composable
func ScreenHeader(title: String, subtitle: String) {
    Column(Modifier.fillMaxWidth(), spacing: 4) {
        #if !(os(Android) || os(Linux))        // there the bar at the top has the title
        Text(title, size: 26, role: .semibold)
        #endif
        Text(subtitle, size: 14, color: .secondaryText)
    }
}

/// The row of buttons that picks what a screen shows. On a phone it is one line that scrolls sideways.
@Composable
func ModeButtons(_ content: @escaping () -> Void) {
    #if os(Android) || os(Linux)
    Row(Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()), horizontalArrangement: .spacedBy(8)) { content() }
    #else
    FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) { content() }
    #endif
}

@Composable
func Card(label: String, value: String, color: Color) {
    Row(Modifier.fillMaxWidth().background(.card, cornerRadius: 12).padding(14), spacing: 10) {
        Box(Modifier.size(10, 10).background(color, cornerRadius: 5))
        Text(label, modifier: Modifier.weight(1), size: 16)
        Text(value, size: 16, role: .mono, color: .secondaryText)
    }
}
