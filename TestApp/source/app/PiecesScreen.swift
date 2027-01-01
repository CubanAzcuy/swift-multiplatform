import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// One small case for each of the smaller Android pieces; every case says what is right.
@Composable
func PiecesScreen() {
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal: pagePadding, vertical: 8), spacing: 14) {
        SelectionRects()
        PlacementLayer()
        PathOps()
        BitmapDrawing()
        SwiftMultiplatformMaterial3.Text("5. Vector gradients: red to blue downwards, a white to green ball, a yellow to violet frame")
        Image(painter: painterResource("gradients"), contentDescription: nil)
        DirectionFlip()
        SharedKeys()
        SlotFlip()
        MouseMenu()
        ScrollBars()
        Spacer(Modifier.empty.height(200))
    }
}

@Composable
private func SelectionRects() {
    let held = remember { mutableStateOf(TextLayoutResult?.none) }
    SwiftMultiplatformMaterial3.Text("1. Yellow covers all but the first and last three characters, in Arabic and mixed lines too")
    BasicText("مرحبا بالعالم، هذا نص عربي طويل يقرأ من اليمين إلى اليسار ويستمر على أكثر من سطر واحد. English words في وسط السطر, and back.",
              modifier: Modifier.empty.fillMaxWidth().drawBehind { d in
                  if let t = held.value { d.drawPath(t.getPathForRange(3, t.layoutInput.text.text.utf16.count - 3), color: Color(0xFFFFE082)) }
              },
              style: TextStyle(color: MaterialThemeValues.colorScheme.onSurface), onTextLayout: { held.value = $0 })
}

@Composable
private func PlacementLayer() {
    let on = remember { mutableStateOf(false) }
    SwiftMultiplatformMaterial3.Text("2. The button turns the square and fades it; it stays where it is")
    Row(spacing: 16, verticalAlignment: .center) {
        Button(onClick: { on.value.toggle() }) { SwiftMultiplatformMaterial3.Text("Turn") }
        Box(Modifier.empty.layout { m, c in
            let p = m.measure(c)
            return layout(p.width, p.height) { _ in
                p.placeWithLayer(x: 0, y: 0) { g in
                    g.rotationZ = on.value ? 45 : 0
                    g.alpha = on.value ? 0.4 : 1
                }
            }
        }.size(48).background(Color(0xFF1976D2)))
    }
}

@Composable
private func PathOps() {
    SwiftMultiplatformMaterial3.Text("3. A square and a circle: difference, intersect, union, xor, reverse difference")
    Row(spacing: 8) {
        for (i, op) in [PathOperation.difference, .intersect, .union, .xor, .reverseDifference].enumerated() {
            key(i) {
                Canvas(Modifier.empty.size(56)) { d in
                    let square = Path(); square.addRect(CGRect(x: 2, y: 2, width: 34, height: 34))
                    let circle = Path(); circle.addOval(CGRect(x: 18, y: 18, width: 36, height: 36))
                    d.drawPath(Path.combine(op, square, circle), color: Color(0xFF2E7D32))
                    d.drawPath(square, color: Color(0xFF9E9E9E), style: .stroke(width: 1))
                    d.drawPath(circle, color: Color(0xFF9E9E9E), style: .stroke(width: 1))
                }
            }
        }
    }
}

private func drawnBitmap(_ density: CGFloat) -> ImageBitmap {
    let side = Int(32 * density)
    let image = ImageBitmap(width: side, height: side)!
    let canvas = Canvas(image), paint = Paint()
    paint.color = Color(0xFFFFC107); canvas.drawRect(left: 0, top: 0, right: 32, bottom: 32, paint)
    paint.color = Color(0xFFD32F2F); canvas.drawCircle(CGPoint(x: 16, y: 16), 10, paint)
    CanvasDrawScope().draw(Density(density: density), .ltr, canvas, CGSize(width: 32, height: 32)) { d in
        d.drawRect(Color(0xFF1565C0), size: CGSize(width: 8, height: 8))
    }
    return image
}

@Composable
private func BitmapDrawing() {
    let density = LocalDensity.current.density
    let image = remember(density) { drawnBitmap(density) }
    SwiftMultiplatformMaterial3.Text("4. Yellow, a red dot and a blue corner drawn into a bitmap; then the same tiled over a wide bar")
    Row(spacing: 12, verticalAlignment: .center) {
        Image(bitmap: image, contentDescription: nil)
        Box(Modifier.empty.size(200, 64).drawBehind { d in d.drawRect(ShaderBrush(ImageShader(image, .repeated, .repeated))) })
    }
}

@Composable
private func DirectionFlip() {
    let rtl = remember { mutableStateOf(false) }
    SwiftMultiplatformMaterial3.Text("6. After the flip the numbers and the dots change sides, in the list that is already open")
    Button(onClick: { rtl.value.toggle() }) { SwiftMultiplatformMaterial3.Text("Flip the direction") }
    CompositionLocalProvider(LocalLayoutDirection.provides(rtl.value ? .rtl : .ltr)) {
        LazyColumn(Modifier.empty.fillMaxWidth().height(120)) { list in
            list.items(Array(0..<20)) { i in
                Row(spacing: 8, verticalAlignment: .center) {
                    Box(Modifier.empty.size(12).background(Color(0xFFD32F2F)))
                    SwiftMultiplatformMaterial3.Text("Item \(i)")
                }
            }
        }
    }
}

@Composable
private func SharedKeys() {
    let shown = remember { mutableStateOf(true) }
    let holder = rememberSaveableStateHolder()
    SwiftMultiplatformMaterial3.Text("7. Tap the three counters to different numbers, hide and show: each keeps its own")
    Button(onClick: { shown.value.toggle() }) { SwiftMultiplatformMaterial3.Text(shown.value ? "Hide" : "Show") }
    if shown.value {
        holder.SaveableStateProvider("counters") {
            Row(spacing: 8) {
                for _ in 0..<3 {
                    let count = rememberSaveable { mutableStateOf(0) }
                    Button(onClick: { count.value += 1 }) { SwiftMultiplatformMaterial3.Text("\(count.value)") }
                }
            }
        }
    }
}

@Composable
private func SlotFlip() {
    let rtl = remember { mutableStateOf(false) }
    SwiftMultiplatformMaterial3.Text("8. After the flip both lines start at the other side, dot first from that side")
    Button(onClick: { rtl.value.toggle() }) { SwiftMultiplatformMaterial3.Text("Flip the direction") }
    CompositionLocalProvider(LocalLayoutDirection.provides(rtl.value ? .rtl : .ltr)) {
        BoxWithConstraints(Modifier.empty.fillMaxWidth()) { _ in DotRow("In a BoxWithConstraints") }
        Box(Modifier.empty.fillMaxWidth().height(48)) {
            Scaffold { _ in DotRow("In a Scaffold") }
        }
    }
}

@Composable
private func DotRow(_ text: String) {
    Row(spacing: 8, verticalAlignment: .center) {
        Box(Modifier.empty.size(12).background(Color(0xFFD32F2F)))
        SwiftMultiplatformMaterial3.Text(text)
    }
}

/// Read by both views of TwoViewsActivity: one tap changes both in the same frame.
nonisolated(unsafe) private let ofBoth = mutableStateOf(0)

/// Moves in one view only; the other one is not drawn for it.
@Composable
private func Turning(_ name: String) {
    let t = rememberInfiniteTransition().animateFloat(initialValue: 0, targetValue: 1, animationSpec: infiniteRepeatable(tween(durationMillis: 2000, easing: LinearEasing)))
    SwiftMultiplatformMaterial3.Text("\(name) \(Int(t.value * 100))")
    Box(Modifier.empty.fillMaxWidth().height(12).drawBehind { d in
        d.drawRect(Color(0xFF7E57C2), topLeft: Offset(x: d.size.width * CGFloat(t.value) * 0.8, y: 0), size: CGSize(width: d.size.width * 0.2, height: d.size.height))
    })
}

/// One of the two views of TwoViewsActivity: its own counter, saved with the view, and its own list and field.
@Composable
public func OneOfTwo(_ name: String) {
    let count = rememberSaveable { mutableStateOf(0) }
    let turns = remember { mutableStateOf(false) }
    let field = rememberTextFieldState()
    MaterialTheme {
        Surface(Modifier.empty.fillMaxSize()) {
            Column(Modifier.empty.padding(8), spacing: 8) {
                SwiftMultiplatformMaterial3.Text("\(name) view")
                Button(onClick: { count.value += 1 }) { SwiftMultiplatformMaterial3.Text("Count \(count.value)") }
                Button(onClick: { ofBoth.value += 1 }) { SwiftMultiplatformMaterial3.Text("Both \(ofBoth.value)") }
                Button(onClick: { turns.value.toggle() }) { SwiftMultiplatformMaterial3.Text(turns.value ? "Stop" : "Turn") }
                if turns.value { Turning(name) }
                TextField(state: field, modifier: Modifier.empty.fillMaxWidth())
                LazyColumn(Modifier.empty.fillMaxSize()) { list in
                    list.items(Array(0..<100)) { i in SwiftMultiplatformMaterial3.Text("\(name) item \(i)", modifier: Modifier.empty.padding(8)) }
                }
            }
        }
    }
}

@Composable
private func MouseMenu() {
    SwiftMultiplatformMaterial3.Text("9. With a mouse: select some words, right click: a small menu with Copy and Select all, the selection stays")
    SelectionContainer {
        SwiftMultiplatformMaterial3.Text("Right click in this sentence, which has enough words to select a few of them first.")
    }
}

@Composable
private func ScrollBars() {
    let list = rememberLazyListState(), c = MaterialThemeValues.colorScheme
    SwiftMultiplatformMaterial3.Text("10. The bar at the right drags the list to its last row, 999. A press above or below its thumb scrolls a page, held on it goes on")
    Box(Modifier.empty.fillMaxWidth().height(240).background(c.surfaceContainer)) {
        LazyColumn(Modifier.empty.fillMaxSize(), state: list) { scope in
            scope.items(count: 1000) { i in
                SwiftMultiplatformMaterial3.Text("Row \(i)", modifier: Modifier.empty.fillMaxWidth().padding(horizontal: 12, vertical: CGFloat(6 + i % 4 * 6)))
            }
        }
        VerticalScrollbar(rememberScrollbarAdapter(list), Modifier.empty.align(.centerEnd).fillMaxHeight(),
                          style: ScrollbarStyle(minimalHeight: 32, thickness: 8, shape: .rounded(4), hoverDurationMillis: 300,
                                                unhoverColor: c.onSurface.copy(alpha: 0.3), hoverColor: c.onSurface.copy(alpha: 0.6), trackThickness: 24))
    }
}
