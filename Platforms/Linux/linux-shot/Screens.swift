/*
 * Copyright 2026 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: the screens linux-shot draws first; the rest are the Android test app's.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformRuntime

// There are no Android views here: a grey box holds the place of the test app's.
@Composable
func AndroidView(id: Int32, modifier: Modifier) {
    Box(modifier.background(Color(0xFFE0E0E0)), contentAlignment: .center) { Text("Android view") }
}

struct Screen { let name: String; let content: () -> Void }

@Composable
func Shapes() {
    Column(Modifier.empty.fillMaxSize().padding(16), spacing: 12) {
        Text("Shapes and text", style: TextStyle(size: 24, role: .bold).copy(color: .black))
        Text("A paragraph long enough to wrap onto a second line, with an ellipsis when it would need a third one, which it does because it goes on and on.",
             overflow: .ellipsis, maxLines: 2)
        Row(spacing: 12) {
            Box(Modifier.empty.size(64).background(Color(0xFF6650A4), shape: .rounded(16)))
            Box(Modifier.empty.size(64).background(Color(0xFF386A20), shape: .circle))
            Box(Modifier.empty.size(64).background(Brush.linearGradient([Color(0xFFB3261E), Color(0xFF006874)])))
            Box(Modifier.empty.size(64).background(Brush.radialGradient([Color(0xFFFFD8E4), Color(0xFF984061)])))
        }
        Row(spacing: 24) {
            Box(Modifier.empty.size(80).shadow(8, shape: .rounded(16)).background(.white))
            Box(Modifier.empty.size(80).shadow(16, shape: .circle).background(.white))
            Box(Modifier.empty.size(80).graphicsLayer { $0.rotationZ = 15; $0.alpha = 0.5 }.background(Color(0xFF8B5000)))
        }
        Box(Modifier.empty.size(120, 60).clip(.rounded(30)).background(Color(0xFFE8DEF8))) {
            Box(Modifier.empty.size(60).background(Color(0xFF6650A4)))
        }
        Canvas(Modifier.empty.size(220, 80)) { s in
            s.drawCircle(Color(0xFF006874), radius: 30, center: CGPoint(x: 40, y: 40), style: .stroke(width: 4))
            s.drawLine(Color(0xFFB3261E), start: CGPoint(x: 90, y: 10), end: CGPoint(x: 200, y: 70), strokeWidth: 6, cap: .round)
            s.drawArc(Color(0xFF6650A4), startAngle: -90, sweepAngle: 240, useCenter: true, topLeft: CGPoint(x: 140, y: 0), size: CGSize(width: 70, height: 70))
        }
    }
}

@Composable
func SimpleList() {
    LazyColumn(Modifier.empty.fillMaxSize()) { scope in
        scope.items(Array(0..<40), key: { $0 }) { i in
            Row(Modifier.empty.fillMaxWidth().padding(horizontal: 16, vertical: 10), spacing: 12, verticalAlignment: .center) {
                Box(Modifier.empty.size(40).background(Color(0xFF6650A4), shape: .circle), contentAlignment: .center) { Text("\(i % 10)", color: .white) }
                Column(spacing: 2) {
                    Text("Conversation \(i)", style: TextStyle(size: 17, role: .semibold))
                    Text("Short message \(i * 7)", style: TextStyle(size: 14).copy(color: Color(0xFF49454F)))
                }
            }
        }
    }
}

@Composable
func Controls3() {
    MaterialTheme {
        Column(Modifier.empty.fillMaxSize().padding(16), spacing: 16) {
            Button(onClick: {}) { Text("Button") }
            FilledTonalButton(onClick: {}) { Text("Tonal") }
            OutlinedButton(onClick: {}) { Text("Outlined") }
            Row(spacing: 16) { Switch(checked: true, onCheckedChange: { _ in }); Switch(checked: false, onCheckedChange: { _ in }) }
            Row(spacing: 16) { Checkbox(checked: true, onCheckedChange: { _ in }); Checkbox(checked: false, onCheckedChange: { _ in }) }
            Slider(value: 0.4, onValueChange: { _ in })
            Surface(Modifier.empty.fillMaxWidth().height(80), shape: .rounded(12), color: Color(0xFFF3EDF7), shadowElevation: 6) { Text("A card", modifier: Modifier.empty.padding(16)) }
        }
    }
}

@Composable
func MiniMarkdown() {
    let _ = remember { blocks = parseMarkdown("# A heading\n\nText with **bold**, *italic*, `code` and a [link](https://example.com).\n\n## A list\n\n- first\n- second\n\n```\nlet x = 1\nprint(x)\n```\n\n> A quote.\n\n| Name | Count |\n|---|---|\n| One | 1 |\n| Two | 2 |\n") }
    Markdown()
}

let heart = ImageVector.Builder(defaultWidth: 24, defaultHeight: 24, viewportWidth: 24, viewportHeight: 24)
    .addPath(addPathNodes("M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z"), fill: SolidColor(.black)).build()

// Images, blur, vector icons and the text styles the other screens don't use.
@Composable
func Pictures() {
    let squares = ImageBitmap(pixels: (0..<64).map { ($0 / 8 + $0) % 2 == 0 ? UInt32(0xFF6650A4) : UInt32(0xFFFFD8E4) }, width: 8, height: 8)!
    MaterialTheme {
        Column(Modifier.empty.fillMaxSize().padding(16), spacing: 12) {
            Row(spacing: 12) {
                Image(bitmap: squares, contentDescription: nil, modifier: Modifier.empty.size(72), filterQuality: .none)
                Image(bitmap: squares, contentDescription: nil, modifier: Modifier.empty.size(72), filterQuality: .low)
                Image(bitmap: squares, contentDescription: nil, modifier: Modifier.empty.size(72).clip(.circle), filterQuality: .none)
                Image(bitmap: squares, contentDescription: nil, modifier: Modifier.empty.size(72).blur(6), filterQuality: .none)
            }
            Row(spacing: 16) {
                Icon(imageVector: heart, contentDescription: nil)
                Icon(imageVector: heart, contentDescription: nil, modifier: Modifier.empty.size(48), tint: Color(0xFFB3261E))
                Icon(bitmap: squares, contentDescription: nil, modifier: Modifier.empty.size(48), tint: Color(0xFF386A20))
            }
            Box(Modifier.empty.size(96).background(Brush.sweepGradient([Color(0xFFB3261E), Color(0xFF6650A4), Color(0xFF006874), Color(0xFFB3261E)]), shape: .circle))
            Text("Centered over the whole width", modifier: Modifier.empty.fillMaxWidth(), style: TextStyle(textAlign: .center))
            Text("To the end", modifier: Modifier.empty.fillMaxWidth(), style: TextStyle(textAlign: .end))
            Text("Three lines with a tall line height:\nsecond\nthird", modifier: Modifier.empty.background(Color(0xFFF3EDF7)), style: TextStyle(lineHeight: .sp(32)))
            Text("Underlined, and spaced out", style: TextStyle(letterSpacing: .sp(3), textDecoration: .underline))
            Text("\u{5E9}\u{5DC}\u{5D5}\u{5DD} \u{5E2}\u{5D5}\u{5DC}\u{5DD}, right to left", modifier: Modifier.empty.fillMaxWidth())
        }
    }
}

let screens: [Screen] = [
    Screen(name: "pictures") { Pictures() },
    Screen(name: "shapes") { Shapes() }, Screen(name: "list") { SimpleList() }, Screen(name: "controls") { Controls3() },
    Screen(name: "mini-app") { App() }, Screen(name: "mini-feed") { Feed() }, Screen(name: "mini-controls") { Controls() },
    Screen(name: "mini-fields") { Fields() }, Screen(name: "mini-markdown") { MiniMarkdown() },
]
#endif
