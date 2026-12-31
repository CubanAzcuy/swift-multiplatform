import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformGlass
import SwiftMultiplatformRuntime

/// Glass over a scrolling picture: the controls, a card, a panel and a sheet. The controls also in their TV version.
@Composable
func GlassScreen() {
    let state = rememberHazeState(), tab = remember { mutableStateOf(0) }, volume = remember { mutableStateOf(Float(0.4)) }, blur = remember { mutableStateOf(Float(12)) }
    let sheet = remember { mutableStateOf(PanelSide?.none) }, panel = remember { mutableStateOf(false) }, clicks = remember { mutableStateOf(0) }
    let tv = remember { mutableStateOf(false) }, style = tv.value ? GlassControlStyle.tv : .platform
    let name = remember { mutableStateOf("") }, query = remember { mutableStateOf("") }, light = remember { mutableStateOf(false) }
    CompositionLocalProvider(LocalGlassColors.provides(GlassColors(isDark: !light.value, average: light.value ? Color(0xFFB0C4DE) : Color(0xFF3A2A5C)))) {
        Box(Modifier.empty.fillMaxSize()) {
            GlassPicture(Modifier.empty.fillMaxSize().hazeSource(state), light: light.value)
            Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(16), spacing: 16) {
                Row(Modifier.empty.fillMaxWidth(), spacing: 10, verticalAlignment: .center) {
                    CircleGlassButton(label: "Panel", hazeState: state, onClick: { panel.value.toggle() }, style: style) { Icon(imageVector: LabIcons.home, contentDescription: nil, modifier: Modifier.empty.size(20), tint: .white) }
                    CircleGlassButton(label: "Like", hazeState: state, onClick: { clicks.value += 1 }, style: style) { Icon(imageVector: LabIcons.heart, contentDescription: nil, modifier: Modifier.empty.size(20), tint: .white) }
                    GlassSearchField(query: query.value, onQueryChange: { query.value = $0 }, hazeState: state, modifier: Modifier.empty.weight(1, fill: false)) { Icon(imageVector: LabIcons.search, contentDescription: nil, modifier: Modifier.empty.size(20), tint: .white) }
                }
                GlassTabTray(["Home", "Films", "Series"], selected: tab.value, onSelect: { tab.value = $0 }, hazeState: state, style: style)
                Row(Modifier.empty.fillMaxWidth(), spacing: 10) {
                    GlassButton("Side sheet", hazeState: state, onClick: { sheet.value = .end }, style: style)
                    GlassButton("Bottom", hazeState: state, onClick: { sheet.value = .bottom }, style: style)
                }
                GlassCard(hazeState: state, modifier: Modifier.empty.fillMaxWidth(), spacing: 14, contentPadding: 20, tint: LocalGlassColors.current.shade(0.35), blurRadius: CGFloat(blur.value)) {
                    Text("Card, blur \(Int(blur.value)), \(clicks.value) likes", size: 18, color: .white)
                    GlassTextField(value: name.value, onValueChange: { name.value = $0 }, label: "Server", placeholder: "http://192.168.1.20", supportingText: name.value.contains(" ") ? nil : "A space makes it an error", errorText: name.value.contains(" ") ? "No spaces" : nil)
                }
                GlassSlider(value: blur.value, onValueChange: { blur.value = $0 }, hazeState: state, range: 0...40, step: 2, style: style)
                GlassSlider(value: volume.value, onValueChange: { volume.value = $0 }, hazeState: state, style: style)
                GlassCard(hazeState: state, modifier: Modifier.empty.fillMaxWidth(), contentPadding: 20, style: style, onClick: { clicks.value += 1 }) {
                    Text("A card that is a button", size: 18, color: .white)
                }
                GlassButton(tv.value ? "Touch version" : "TV version", hazeState: state, onClick: { tv.value.toggle() }, style: style)
                Row(Modifier.empty.fillMaxWidth(), spacing: 12) {
                    Box(Modifier.empty.size(110).hazeGlass(state, style: GlassStyle.clear.then { $0.shape(.circle) }), contentAlignment: .center) { Text("Clear", size: 16, color: .white) }
                    Box(Modifier.empty.size(110).hazeGlass(state, style: GlassStyle.regular.then { $0.shape(.rounded(30)) }), contentAlignment: .center) { Text("Regular", size: 16, color: .black) }
                }
                GlassButton(light.value ? "Dark picture" : "Light picture", hazeState: state, onClick: { light.value.toggle() }, style: style)
            }
            SidePanel(visible: panel.value, side: .start, hazeState: state, modifier: Modifier.empty.align(.centerStart), size: .small) {
                Text("Panel", size: 20, color: .white)
                GlassButton("Close", hazeState: state, onClick: { panel.value = false }, modifier: Modifier.empty.padding(top: 16))
            }
        }
        if let side = sheet.value {
            GlassSheet(onDismiss: { sheet.value = nil }, hazeState: state, side: side, size: .medium) {
                Text("Sheet", size: 22, color: .white)
                Text("The picture behind goes on moving.", modifier: Modifier.empty.padding(vertical: 12), size: 15, color: .white)
                GlassTextField(value: name.value, onValueChange: { name.value = $0 }, label: "Same field")
                GlassButton("Done", hazeState: state, onClick: { sheet.value = nil }, modifier: Modifier.empty.padding(top: 16))
            }
        }
    }
}

@Composable
private func GlassPicture(_ modifier: Modifier, light: Bool) {
    let t = rememberInfiniteTransition().animateFloat(initialValue: 0, targetValue: 1, animationSpec: infiniteRepeatable(tween(durationMillis: 6000, easing: LinearEasing), repeatMode: .reverse))
    let colors = light ? [Color(0xFFFFE0B2), Color(0xFFB3E5FC), Color(0xFFF8BBD0), Color(0xFFC8E6C9)] : [Color(0xFF7E57C2), Color(0xFFEF5350), Color(0xFF26A69A), Color(0xFFFFA726)]
    Box(modifier.background(light ? Color(0xFFECEFF1) : Color(0xFF1A1033)).drawBehind { s in
        for i in 0..<24 {
            let y = CGFloat(i) * 70 - 300 + CGFloat(t.value) * 300
            s.drawRoundRect(colors[i % 4], topLeft: CGPoint(x: CGFloat(i * 97 % 260), y: y), size: CGSize(width: 150, height: 46), cornerRadius: 12)
            s.drawLine(colors[(i + 1) % 4], start: CGPoint(x: 0, y: y + 58), end: CGPoint(x: s.size.width, y: y + 30), strokeWidth: 3)
        }
    }) {}
}
