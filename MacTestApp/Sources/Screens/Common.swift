#if canImport(UIKit)
import UIKit
#endif
import MetalCompose

@Composable
func ScreenHeader(title: String, subtitle: String) {
    Column(Modifier.fillMaxWidth(), spacing: 4) {
        Text(title, size: 26, role: .semibold)
        Text(subtitle, size: 14, color: .gray)
    }
}

@Composable
func Card(label: String, value: String, color: Color) {
    Row(Modifier.fillMaxWidth().background(.surface, cornerRadius: 12).padding(14), spacing: 10) {
        Box(Modifier.size(10, 10).background(color, cornerRadius: 5))
        Text(label, modifier: Modifier.weight(1), size: 16)
        Text(value, size: 16, role: .mono, color: .gray)
    }
}
