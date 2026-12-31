import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime
import SwiftMultiplatformFoundation

/// The harder screen: rows that scroll sideways, shadows, gradients, clipping, drawn charts, wrapping chips, and an
/// endless animation in every fourth row. Feed.kt is the same screen in Jetpack Compose.
let posts = Array(0..<400)
let gradients: [[Color]] = [[Color(0xFF6650A4), Color(0xFFEFB8C8)], [Color(0xFF006874), Color(0xFF97F0FF)], [Color(0xFF8B5000), Color(0xFFFFDCBE)], [Color(0xFF386A20), Color(0xFFB7F397)]]
let tags = ["Compose", "Swift", "Rendering", "Android", "Performance", "120 Hz", "Layout", "Text"]
let ink = Color(0xFF1D1B20), soft = Color(0xFF49454F)

private let stories = Array(0..<20)     // one list, as the twin's

@Composable
func StoryStrip(_ id: Int) {
    LazyRow(Modifier.empty.fillMaxWidth(), contentPadding: EdgeInsets(horizontal: 16), horizontalArrangement: .spacedBy(12)) { scope in
        scope.items(stories, key: { $0 }) { i in
            Box(Modifier.empty.size(120, 150).shadow(3, shape: .rounded(16)).background(.linearGradient(gradients[(id + i) % 4]), shape: .rectangle).padding(12), contentAlignment: .bottomStart) {
                BasicText("Story \(i)", style: TextStyle(size: 15, role: .semibold).copy(color: .white), maxLines: 1)
            }
        }
    }
}

@Composable
func Card(content: @escaping () -> Void) {
    Column(Modifier.empty.fillMaxWidth().padding(horizontal: 16).shadow(4, shape: .rounded(16)).background(.white).padding(16), spacing: 12) { content() }
}

@Composable
func PostCard(_ id: Int) {
    Card {
        Row(Modifier.empty.fillMaxWidth(), spacing: 12, verticalAlignment: .center) {
            Box(Modifier.empty.size(40).clip(.circle).background(.linearGradient(gradients[id % 4])))
            Column(Modifier.empty.weight(1).semantics(mergeDescendants: true) { _ in }, spacing: 2) {
                BasicText("Author \(id)", style: TextStyle(size: 16, role: .semibold).copy(color: ink), maxLines: 1)
                BasicText("\(id % 59 + 1) minutes ago", style: TextStyle(size: 13).copy(color: soft), maxLines: 1)
            }
            CounterButton(id)
        }
        BasicText("Post \(id) has a body that wraps over a few lines, so text layout does real work each time a new card comes in while the list is moving quickly.",
                  style: TextStyle(size: 15).copy(color: ink), overflow: .ellipsis, maxLines: 4)
        Box(Modifier.empty.fillMaxWidth().height(140).clip(.rounded(12)).background(.horizontalGradient(gradients[(id + 1) % 4])))
        FlowRow(Modifier.empty.fillMaxWidth(), horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
            for t in tags {
                Box(Modifier.empty.border(1, Color(0xFFCAC4D0), shape: .rounded(8)).padding(horizontal: 12, vertical: 6)) {
                    BasicText(t, style: TextStyle(size: 13).copy(color: soft), maxLines: 1)
                }
            }
        }
    }
}

@Composable
func ChartCard(_ id: Int) {
    Card {
        BasicText("Chart \(id)", style: TextStyle(size: 16, role: .semibold).copy(color: ink), maxLines: 1)
        Canvas(Modifier.empty.fillMaxWidth().height(120)) { d in
            let w = d.size.width, h = d.size.height, bar = w / 24
            for i in 0..<24 {
                let v = CGFloat((i * 37 + id * 13) % 100) / 100
                d.drawRoundRect(Color(0xFFE8DEF8), topLeft: CGPoint(x: CGFloat(i) * bar + 2, y: h * (1 - v)), size: CGSize(width: bar - 4, height: h * v), cornerRadius: 3)
            }
            let p = Path()
            for i in 0..<48 {
                let y = h * (1 - CGFloat((i * 53 + id * 29) % 97) / 97), x = w * CGFloat(i) / 47
                if i == 0 { p.moveTo(x, y) } else { p.lineTo(x, y) }
            }
            d.drawPath(p, color: Color(0xFF6650A4), style: .stroke(width: 2))
        }
    }
}

@Composable
func LiveCard(_ id: Int) {
    let t = rememberInfiniteTransition()
    let pulse = t.animateFloat(initialValue: 0.3, targetValue: 1, animationSpec: infiniteRepeatable(.tween(durationMillis: 900), repeatMode: .reverse))
    let bar = t.animateFloat(initialValue: 0, targetValue: 1, animationSpec: infiniteRepeatable(.tween(durationMillis: 1600, easing: .linear)))
    Card {
        Row(Modifier.empty.fillMaxWidth(), spacing: 12, verticalAlignment: .center) {
            Box(Modifier.empty.graphicsLayer { $0.alpha = CGFloat(pulse.value) }.size(12).background(Color(0xFFB3261E), shape: .circle))
            BasicText("Live \(id)", style: TextStyle(size: 16, role: .semibold).copy(color: ink), maxLines: 1)
        }
        Box(Modifier.empty.fillMaxWidth().height(8).background(Color(0xFFE8DEF8))) {
            Box(Modifier.empty.graphicsLayer { $0.scaleX = CGFloat(bar.value); $0.transformOrigin = TransformOrigin(0, 0.5) }.fillMaxSize().background(Color(0xFF6650A4)))
        }
    }
}

@Composable
func Feed() {
    Column(Modifier.empty.fillMaxSize().background(Color(0xFFF7F2FA))) {
        Header()
        LazyColumn(Modifier.empty.fillMaxWidth().weight(1), spacing: 16) { scope in
            scope.items(posts, key: { $0 }, contentType: { $0 % 4 }) { id in
                rowBodies += 1
                switch id % 4 {
                case 0: StoryStrip(id)
                case 1: PostCard(id)
                case 2: ChartCard(id)
                default: LiveCard(id)
                }
            }
        }
    }
}
