import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Pictures: the app's drawables, decoded files, scaling, colour filters, blend modes, and a list of them.
@Composable
func ImagesScreen() {
    let photo = painterResource("photo"), boat = painterResource("boat"), ink = MaterialThemeValues.colorScheme.primary
    let tiny = remember { checks() }
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal: pagePadding, vertical: 8), spacing: 10) {
        SwiftMultiplatformMaterial3.Text("Crop, fit, stretch and inside")
        Row(spacing: 8) {
            for (i, s) in [ContentScale.crop, .fit, .fillBounds, .inside].enumerated() {
                key(i) { Image(painter: photo, contentDescription: "A boat on a lake", modifier: frame(76, 76), contentScale: s) }
            }
        }
        SwiftMultiplatformMaterial3.Text("A vector drawable at three sizes, and tinted")
        Row(spacing: 12, verticalAlignment: .center) {
            Image(painter: boat, contentDescription: "A boat", modifier: Modifier.empty.size(24))
            Image(painter: boat, contentDescription: nil)
            Image(painter: boat, contentDescription: nil, modifier: Modifier.empty.size(88))
            Image(painter: boat, contentDescription: nil, modifier: Modifier.empty.size(48), colorFilter: .tint(ink))
        }
        SwiftMultiplatformMaterial3.Text("Plain, half see-through, grey, warm, tinted, lit")
        FlowRow(horizontalArrangement: .spacedBy(8)) {
            for (i, f) in filters().enumerated() {
                key(i) { Image(painter: photo, contentDescription: nil, modifier: Modifier.empty.padding(bottom: 8).size(104, 70).clip(.rounded(12)), contentScale: .crop, alpha: i == 1 ? 0.5 : 1, colorFilter: f) }
            }
        }
        SwiftMultiplatformMaterial3.Text("Eight pixels wide: exact, and smoothed")
        Row(spacing: 8) {
            if let tiny {
                Image(bitmap: tiny, contentDescription: "Squares", modifier: Modifier.empty.size(72), filterQuality: .none)
                Image(bitmap: tiny, contentDescription: "Squares", modifier: Modifier.empty.size(72), filterQuality: .low)
            }
        }
        SwiftMultiplatformMaterial3.Text("Files, decoded away from the main thread")
        Row(spacing: 8) {
            Decoded("asset:turned.jpg", nil, "Turned by its note")
            Decoded("asset:turned.jpg", 60, "60 pixels at most")
            Decoded("asset:small.webp", nil, "WebP")
            Decoded("asset:nothing.png", nil, "Not there")
        }
        SwiftMultiplatformMaterial3.Text("Blend modes: an orange circle over the picture")
        FlowRow(horizontalArrangement: .spacedBy(8)) {
            for (i, m) in modes.enumerated() { key(i) { Blend(photo, m) } }
        }
        SwiftMultiplatformMaterial3.Text("A row of 60: swipe it")
        LazyRow(Modifier.empty.fillMaxWidth().height(110), horizontalArrangement: .spacedBy(8)) { l in
            l.items(count: 60) { i in
                Image(painter: photo, contentDescription: "Picture \(i)", modifier: Modifier.empty.size(110).clip(i % 3 == 0 ? .circle : .rounded(CGFloat(6 + i % 5 * 6))), contentScale: .crop,
                      colorFilter: i % 4 == 1 ? .tint(Color(0xFFFFB74D), blendMode: .multiply) : nil)
            }
        }
    }
}

private func frame(_ w: CGFloat, _ h: CGFloat) -> Modifier { Modifier.empty.size(w, h).background(Color(0x33808080)) }
private let modes: [BlendMode] = [.srcOver, .multiply, .screen, .overlay, .darken, .lighten, .colorDodge, .colorBurn, .hardlight, .softlight, .difference, .exclusion, .hue, .saturation, .color, .luminosity, .plus, .srcAtop]

private func filters() -> [ColorFilter?] {
    var grey = ColorMatrix(); grey.setToSaturation(0)
    let warm = ColorMatrix([0.39, 0.77, 0.19, 0, 0, 0.35, 0.69, 0.17, 0, 0, 0.27, 0.53, 0.13, 0, 0, 0, 0, 0, 1, 0])
    return [nil, nil, .colorMatrix(grey), .colorMatrix(warm), .tint(Color(0xFF7E57C2), blendMode: .screen), .lighting(multiply: Color(0xFFFFCC80), add: Color(0xFF001A33))]
}
private func checks() -> ImageBitmap? {
    var pixels = [UInt32](repeating: 0xFFFFFFFF, count: 64)
    for i in 0..<64 where (i % 8 + i / 8) % 2 == 0 { let red = UInt32(i * 4), blue = UInt32(255 - i * 3); pixels[i] = 0xFF000000 | red << 16 | blue }
    return ImageBitmap(pixels: pixels, width: 8, height: 8)
}

@Composable
private func Decoded(_ uri: String, _ most: Int?, _ name: String) {
    let image = rememberImageBitmap(uri: uri, maxPixelSize: most).value
    Column(Modifier.empty.width(76), spacing: 4) {
        Box(frame(76, 76)) { if let image { Image(bitmap: image, contentDescription: name, modifier: Modifier.empty.fillMaxSize()) } }
        Text(image.map { "\(name), \($0.width) × \($0.height)" } ?? name, size: 11)
    }
}

@Composable
private func Blend(_ p: Painter, _ m: BlendMode) {
    Column(Modifier.empty.padding(bottom: 6).width(76), spacing: 2) {
        Canvas(Modifier.empty.size(76, 52).clip(.rounded(6))) { d in
            p.draw(d, size: d.size)
            d.drawCircle(Color(0xFFFF7043), radius: 20, center: CGPoint(x: d.size.width / 2, y: d.size.height / 2), blendMode: m)
        }
        Text("\(m)", size: 11)
    }
}
