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
// Modified for MetalCompose: the screens linux-shot draws first; the rest are the Android test app's.
#if os(Linux)
import ComposeFoundation
import MetalCompose
import MetalComposeRuntime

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

let screens: [Screen] = [
    Screen(name: "shapes") { Shapes() }, Screen(name: "list") { SimpleList() }, Screen(name: "controls") { Controls3() },
]
#endif
