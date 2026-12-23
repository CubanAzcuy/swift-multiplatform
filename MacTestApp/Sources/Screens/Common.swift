import UIKit
import MetalCompose

/// Card colours of these pages, light and dark. Read them while composing.
extension MetalCompose.Color {
    static func both(_ light: MetalCompose.Color, _ dark: MetalCompose.Color) -> MetalCompose.Color { LocalColorScheme.current.isDark ? dark : light }
    static var card: MetalCompose.Color { both(MetalCompose.Color(0.949, 0.949, 0.969), .surface) }
    static var cardHigh: MetalCompose.Color { both(MetalCompose.Color(0.898, 0.898, 0.918), .surfaceHigh) }
}

@Composable
func ScreenHeader(title: String, subtitle: String) {
    Column(Modifier.fillMaxWidth(), spacing: 4) {
        Text(title, size: 26, role: .semibold)
        Text(subtitle, size: 14, color: .gray)
    }
}

@Composable
func Card(label: String, value: String, color: Color) {
    Row(Modifier.fillMaxWidth().background(.card, cornerRadius: 12).padding(14), spacing: 10) {
        Box(Modifier.size(10, 10).background(color, cornerRadius: 5))
        Text(label, modifier: Modifier.weight(1), size: 16)
        Text(value, size: 16, role: .mono, color: .gray)
    }
}
