import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Android's own views inside the content: size, clicks, text input, drawing order, clips, scrolling in both directions, web page, video surface.
@Composable
func NativeViewsScreen() {
    let clicks = remember { mutableStateOf(0) }, typed = remember { mutableStateOf("") }, faded = remember { mutableStateOf(false) }, menu = remember { mutableStateOf(false) }
    let ink = Int32(bitPattern: 0xFF7E57C2)
    // The views have the phone's theme, which can differ from the one chosen in this app.
    let text = JavaValue.int(Int32(bitPattern: MaterialThemeValues.colorScheme.onSurface.toArgb()))
    LazyColumn(Modifier.empty.fillMaxSize().padding(horizontal: pagePadding), verticalArrangement: .spacedBy(10)) { list in
        list.item {
            Column(Modifier.empty.fillMaxWidth(), spacing: 8) {
                SwiftMultiplatformMaterial3.Text("Android's button counts for Compose: \(clicks.value)")
                Row(spacing: 12, verticalAlignment: .center) {
                    AndroidView(factory: { c in
                        let b = JavaObject("android.widget.Button", .object(c))!
                        b.set("setOnClickListener", "android.view.View$OnClickListener") { _, _ in clicks.value += 1; return nil }
                        return b
                    }, update: { $0.call("setText", .string("Clicked \(clicks.value)×")) })
                    SwiftMultiplatformMaterial3.Button(onClick: { clicks.value += 1 }) { SwiftMultiplatformMaterial3.Text("Compose") }
                }
                AndroidView(factory: { c in
                    let e = JavaObject("android.widget.EditText", .object(c))!
                    e.call("setHint", "Android's text field")
                    e.call("setSingleLine", true)
                    e.set("addTextChangedListener", "android.text.TextWatcher") { m, a in if m == "afterTextChanged" { typed.value = a[0].object?.call("toString").string ?? "" }; return nil }
                    return e
                }, modifier: Modifier.empty.fillMaxWidth(), update: { $0.call("setTextColor", text); $0.call("setHintTextColor", text) })
                SwiftMultiplatformMaterial3.Text(typed.value.isEmpty ? "Nothing typed" : "Typed: \(typed.value)")
            }
        }
        list.item {
            Column(Modifier.empty.fillMaxWidth(), spacing: 8) {
                SwiftMultiplatformMaterial3.Text("Clipped, turned, half see-through, and under a Compose badge")
                Row(spacing: 12, verticalAlignment: .center) {
                    Label("Round", ink, Modifier.empty.size(76).clip(.circle))
                    Label("Turned", ink, Modifier.empty.size(76).rotate(20))
                    Label("Faded", ink, Modifier.empty.size(76).alpha(faded.value ? 0.3 : 0.6))
                    Box(Modifier.empty.size(76)) {
                        Label("Below", ink, Modifier.empty.fillMaxSize())
                        Box(Modifier.empty.align(.bottomEnd).size(34).background(Color(0xFFFF7043), in: .circle).clickable { menu.value = true }, contentAlignment: .center) { Text("3", size: 14) }
                        DropdownMenu(expanded: menu.value, onDismissRequest: { menu.value = false }) { DropdownMenuItem(text: { SwiftMultiplatformMaterial3.Text("Above the view") }, onClick: { menu.value = false; faded.value.toggle() }) }
                    }
                }
            }
        }
        list.item {
            Column(Modifier.empty.fillMaxWidth(), spacing: 8) {
                SwiftMultiplatformMaterial3.Text("An Android list in this list: at its end the page goes on")
                AndroidView(factory: { c in
                    let all = JavaObject("android.widget.LinearLayout", .object(c))!, scroll = JavaObject("android.widget.ScrollView", .object(c))!
                    all.call("setOrientation", 1)
                    for i in 1...20 { let t = JavaObject("android.widget.TextView", .object(c))!; t.call("setText", .string("Android row \(i)")); t.call("setTextColor", text); t.call("setPadding", 40, 30, 40, 30); all.call("addView", .object(t)) }
                    scroll.call("addView", .object(all)); scroll.call("setNestedScrollingEnabled", true)
                    return scroll
                }, modifier: Modifier.empty.fillMaxWidth().height(160).clip(.rounded(16)).background(MaterialThemeValues.colorScheme.surfaceContainerHigh))
            }
        }
        list.item {
            Column(Modifier.empty.fillMaxWidth(), spacing: 8) {
                SwiftMultiplatformMaterial3.Text("A web page, and a surface behind the app with Compose over it")
                AndroidView(factory: { c in
                    let w = JavaObject("android.webkit.WebView", .object(c))!
                    w.call("loadData", "<body style='font:20px sans-serif;background:%23ffe0b2'><h3>A web page</h3><p>Drawn by WebView.</p><input placeholder='Type here'></body>", "text/html", "utf-8")
                    return w
                }, modifier: Modifier.empty.fillMaxWidth().height(130).clip(.rounded(16)), onRelease: { $0.call("destroy") })
                Box(Modifier.empty.fillMaxWidth().height(110), contentAlignment: .center) {
                    AndroidView(factory: { c in
                        let s = JavaObject("android.view.SurfaceView", .object(c))!
                        s.call("getHolder").object?.set("addCallback", "android.view.SurfaceHolder$Callback") { m, a in
                            guard m == "surfaceChanged", let h = a[0].object, let canvas = h.call("lockCanvas").object else { return nil }
                            canvas.call("drawColor", .int(Int32(bitPattern: 0xFF00897B))); h.call("unlockCanvasAndPost", .object(canvas))
                            return nil
                        }
                        return s
                    }, modifier: Modifier.empty.fillMaxSize())
                    Text("Compose over a SurfaceView", size: 16)
                }
            }
        }
        list.items(count: 40) { i in
            AndroidView(factory: { c in Kept.made += 1; let t = JavaObject("android.widget.TextView", .object(c))!; t.call("setPadding", 0, 24, 0, 24); return t },
                        modifier: Modifier.empty.fillMaxWidth(), onReset: { $0.call("setText", "") }, update: { $0.call("setTextColor", text); $0.call("setText", .string("Kept row \(i + 1), \(Kept.made) views made")) })
        }
    }
}
private enum Kept { nonisolated(unsafe) static var made = 0 }

@Composable
private func Label(_ text: String, _ color: Int32, _ modifier: Modifier) {
    AndroidView(factory: { c in
        let t = JavaObject("android.widget.TextView", .object(c))!
        t.call("setBackgroundColor", .int(color)); t.call("setTextColor", .int(-1)); t.call("setGravity", 17); t.call("setText", .string(text))
        return t
    }, modifier: modifier)
}
