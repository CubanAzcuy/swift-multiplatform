#if canImport(UIKit)
import UIKit
#endif
import ImageIO
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// ui-graphics: ImageBitmap/Image with ContentScale and ColorFilter, Path fill/stroke/effects/ops,
/// ovals, arcs, points, PathMeasure, Painter and Modifier.paint.
@Composable
func GraphicsScreen() {
    let progress = remember { mutableStateOf(CGFloat(0.65)) }
    let ring = remember { RingPainter() }      // a new one at each recomposition would draw the box again
    let scroll = rememberScrollState()
    // MC_SCROLL_END=1: jump to the bottom after the first layout (screenshot checks).
    LaunchedEffect("scrollEnd") { _ in
        let env = ProcessInfo.processInfo.environment
        guard env["MC_SCROLL_END"] != nil || env["MC_SCROLL_Y"] != nil else { return }
        try? await Task.sleep(nanoseconds: 300_000_000)
        if let y = env["MC_SCROLL_Y"].flatMap(Double.init) { scroll.scrollTo(CGFloat(y)); return }
        scroll.scrollTo(scroll.maxValue.isFinite ? scroll.maxValue : 100_000)
    }
    Column(Modifier.fillMaxSize().padding(24).verticalScroll(scroll), spacing: 16) {
        ScreenHeader(title: "Graphics", subtitle: "Images, ContentScale, ColorFilter, Path, arcs, PathEffect, Painter.")
        Text("SF Symbols (Icon, rendering modes, variable value)", size: 13, fontWeight: .semiBold)
        FlowRow(horizontalArrangement: .spacedBy(14), verticalArrangement: .spacedBy(10)) {
            Icon(systemName: "heart.fill", contentDescription: "Like", pointSize: 28, tint: Color(1, 0.3, 0.4))
            Icon(systemName: "star.fill", contentDescription: "Star", pointSize: 28, weight: .bold, tint: Color(1, 0.8, 0.2))
            Icon(systemName: "gearshape", contentDescription: "Settings", pointSize: 28)
            Image(painter: rememberSymbolPainter("cloud.sun.rain.fill", pointSize: 28, renderingMode: .multicolor),
                  contentDescription: "Weather")
            Image(painter: rememberSymbolPainter("square.stack.3d.up.fill", pointSize: 28, renderingMode: .hierarchical(Color(0.3, 0.7, 1))),
                  contentDescription: "Stack")
            Image(painter: rememberSymbolPainter("person.crop.circle.badge.plus", pointSize: 28,
                                                 renderingMode: .palette([Color(0.2, 0.8, 0.5), Color(0.9, 0.9, 0.9)])),
                  contentDescription: "Add person")
            Image(painter: rememberSymbolPainter("wifi", pointSize: 28, renderingMode: .hierarchical(.white),
                                                 variableValue: Double(progress.value)),
                  contentDescription: "Signal")
        }
        Text("Wide colour: sRGB vs Display P3 (left half sRGB, right half P3)", size: 13, fontWeight: .semiBold)
        FlowRow(horizontalArrangement: .spacedBy(10), verticalArrangement: .spacedBy(10)) {
            for (r, g, b) in [(Float(1), Float(0), Float(0)), (0, 1, 0), (0, 0, 1), (1, 0.5, 0)] {
                Row {
                    Box(Modifier.size(36, 36).background(Color(r, g, b)))
                    Box(Modifier.size(36, 36).background(Color(red: r, green: g, blue: b, colorSpace: .displayP3)))
                }
            }
        }
        Text("ImageVector (PathParser incl. arcs, groups, stroke, Icon tint)", size: 13, fontWeight: .semiBold)
        FlowRow(horizontalArrangement: .spacedBy(14), verticalArrangement: .spacedBy(10)) {
            Image(imageVector: Vectors.favorite, contentDescription: "Favorite", modifier: Modifier.size(48))
            Image(imageVector: Vectors.ring, contentDescription: "Ring", modifier: Modifier.size(48))
            Image(imageVector: Vectors.windmill, contentDescription: "Windmill", modifier: Modifier.size(48))
            Icon(painter: rememberVectorPainter(Vectors.favorite), contentDescription: "Tinted", tint: Color(0.3, 0.8, 1))
            Image(imageVector: Vectors.favorite, contentDescription: "Big", modifier: Modifier.size(96, 64), contentScale: .fit)
        }
        Text("Shapes: rounded vs continuous, cut, absolute, GenericShape", size: 13, fontWeight: .semiBold)
        FlowRow(horizontalArrangement: .spacedBy(12), verticalArrangement: .spacedBy(12)) {
            Box(Modifier.size(70).background(Color(0.3, 0.5, 0.9), shape: RoundedCornerShape(22)))
            Box(Modifier.size(70).background(Color(0.3, 0.5, 0.9), shape: ContinuousRoundedCornerShape(22)))
            Box(Modifier.size(70).background(Color(0.9, 0.5, 0.3), shape: CutCornerShape(16)))
            Box(Modifier.size(70).background(Color(0.9, 0.5, 0.3), shape: CutCornerShape(topStart: 24, bottomEnd: 24)))
            Box(Modifier.size(70).border(3, Color(0.4, 0.9, 0.6), shape: AbsoluteRoundedCornerShape(topLeft: 30, bottomRight: 30)))
            Box(Modifier.size(70).background(Color(0.9, 0.3, 0.5), shape: Shapes.heart))
            Box(Modifier.size(70).border(4, Color(1, 0.8, 0.2), shape: Shapes.triangle))
            Box(Modifier.size(70).graphicsLayer { $0.clip = true; $0.shape = ContinuousRoundedCornerShape(20) }
                .background(Brush.linearGradient([Color(0.2, 0.8, 0.9), Color(0.5, 0.2, 0.9)])))
        }
        Text("Gradients: multi-stop, radial, sweep, TileMode", size: 13, fontWeight: .semiBold)
        FlowRow(horizontalArrangement: .spacedBy(12), verticalArrangement: .spacedBy(12)) {
            let rainbow = [Color(1, 0.2, 0.2), Color(1, 0.8, 0.1), Color(0.2, 0.9, 0.3), Color(0.2, 0.5, 1), Color(0.7, 0.3, 1)]
            Box(Modifier.size(100, 70).background(Brush.horizontalGradient(rainbow), shape: RoundedCornerShape(10)))
            Box(Modifier.size(100, 70).background(Brush.linearGradient(colorStops: [ColorStop(0, .black), ColorStop(0.8, Color(0.2, 0.6, 1)), ColorStop(1, .white)],
                                                                         start: .zero, end: CGPoint(x: 100, y: 0)), shape: RoundedCornerShape(10)))
            Box(Modifier.size(100, 70).background(Brush.radialGradient([.white, Color(1, 0.5, 0.2), Color(0.3, 0, 0.2)]), shape: RoundedCornerShape(10)))
            Box(Modifier.size(70).background(Brush.sweepGradient(rainbow + [rainbow[0]]), shape: CircleShape))
            Box(Modifier.size(100, 70).background(Brush.linearGradient([Color(0.1, 0.1, 0.1), Color(0.9, 0.9, 0.9)], start: .zero,
                                                                         end: CGPoint(x: 20, y: 0), tileMode: .repeated), shape: RoundedCornerShape(10)))
            Box(Modifier.size(100, 70).background(Brush.linearGradient([Color(0.1, 0.1, 0.1), Color(0.9, 0.9, 0.9)], start: .zero,
                                                                         end: CGPoint(x: 20, y: 0), tileMode: .mirror), shape: RoundedCornerShape(10)))
            Box(Modifier.size(100, 70).background(Brush.radialGradient([Color(1, 1, 0.4), Color(1, 0.3, 0.3)], radius: 20, tileMode: .decal),
                                                  shape: RoundedCornerShape(10)))
            Canvas(Modifier.size(70)) { s in
                s.drawPath(starPath(center: CGPoint(x: 35, y: 35), outer: 34, inner: 15), brush: Brush.sweepGradient(rainbow + [rainbow[0]]))
            }
        }
        Text("clipPath (exact), GenericShape clip, blend modes", size: 13, fontWeight: .semiBold)
        FlowRow(horizontalArrangement: .spacedBy(12), verticalArrangement: .spacedBy(12)) {
            Canvas(Modifier.size(80)) { s in
                s.clipPath(starPath(center: CGPoint(x: 40, y: 40), outer: 39, inner: 17)) {
                    s.drawImage(SampleImages.landscape, topLeft: .zero)
                }
            }
            Box(Modifier.size(80).clip(GenericShape { p, size, _ in
                p.moveTo(size.width / 2, 0); p.lineTo(size.width, size.height); p.lineTo(0, size.height); p.close()
            }).background(Brush.verticalGradient([Color(1, 0.6, 0.2), Color(0.8, 0.2, 0.5)])))
            for mode in [BlendMode.multiply, .screen, .difference, .overlay, .hue, .xor] {
                Column(spacing: 2) {
                    Canvas(Modifier.size(60)) { s in
                        s.drawCircle(Color(1, 0.3, 0.3), radius: 22, center: CGPoint(x: 22, y: 26))
                        s.drawCircle(Color(0.2, 0.6, 1), radius: 22, center: CGPoint(x: 38, y: 34), blendMode: mode)
                    }
                    Text("\(mode)", size: 10, color: .gray)
                }
            }
        }
        RenderEffectsRow()
        Text("clipRect, async decode (ImageIO thumbnail, background upload)", size: 13, fontWeight: .semiBold)
        FlowRow(horizontalArrangement: .spacedBy(12), verticalArrangement: .spacedBy(12)) {
            Canvas(Modifier.size(120, 80).border(1, Color(0.4, 0.4, 0.4))) { s in
                s.clipRect(left: 10, top: 10, right: 110, bottom: 70) {
                    s.drawCircle(Color(0.3, 0.7, 1), radius: 50, center: CGPoint(x: 30, y: 40))
                    s.rotate(20) { s.drawText("clipped text", topLeft: CGPoint(x: 30, y: 30), size: 20, color: .white) }
                    s.drawImage(SampleImages.landscape, topLeft: CGPoint(x: 70, y: 40))
                }
            }
            AnimatedImage(SampleImages.spinnerGif, contentDescription: "gif", modifier: Modifier.size(80, 80))
            let url = SampleImages.landscapeFile
            let loaded = rememberImageBitmap(url: url, maxPixelSize: 120, density: 2)
            if let bmp = loaded.value {
                Image(bitmap: bmp, contentDescription: "decoded", modifier: Modifier.size(120, 80))
                Text("\(bmp.width)×\(bmp.height) px", size: 12)
            } else {
                Text("decoding…", size: 12)
            }
        }
        Text("Image + ContentScale", size: 13, fontWeight: .semiBold)
        FlowRow(horizontalArrangement: .spacedBy(12), verticalArrangement: .spacedBy(12)) {
            for (name, scale) in [("Fit", ContentScale.fit), ("Crop", .crop), ("FillBounds", .fillBounds), ("Inside", .inside)] {
                Column(spacing: 4) {
                    Image(bitmap: SampleImages.landscape, contentDescription: name,
                          modifier: Modifier.size(110, 80).background(.both(Color(0.9, 0.9, 0.92), Color(0.2, 0.2, 0.22)), cornerRadius: 8),
                          contentScale: scale)
                    Text(name, size: 12)
                }
            }
        }
        Text("ColorFilter", size: 13, fontWeight: .semiBold)
        FlowRow(horizontalArrangement: .spacedBy(12), verticalArrangement: .spacedBy(12)) {
            Image(bitmap: SampleImages.landscape, contentDescription: "tint",
                  modifier: Modifier.size(90, 64), contentScale: .crop, colorFilter: .tint(Color(0.3, 0.7, 1)))
            Image(bitmap: SampleImages.landscape, contentDescription: "grayscale",
                  modifier: Modifier.size(90, 64), contentScale: .crop,
                  colorFilter: .colorMatrix({ var m = ColorMatrix(); m.setToSaturation(0); return m }()))
            Image(bitmap: SampleImages.landscape, contentDescription: "lighting",
                  modifier: Modifier.size(90, 64), contentScale: .crop,
                  colorFilter: .lighting(multiply: Color(1, 0.6, 0.6), add: Color(0.1, 0, 0)))
            Image(bitmap: SampleImages.landscape, contentDescription: "alpha",
                  modifier: Modifier.size(90, 64), contentScale: .crop, alpha: 0.4)
            Image(bitmap: SampleImages.checker, contentDescription: "nearest",
                  modifier: Modifier.size(64), contentScale: .fillBounds, filterQuality: .none)
        }
        Text("Path, Stroke, PathEffect, Path.op", size: 13, fontWeight: .semiBold)
        Canvas(Modifier.fillMaxWidth().height(140)) { s in
            let star = starPath(center: CGPoint(x: 60, y: 70), outer: 55, inner: 24)
            s.drawPath(star, brush: .verticalGradient([Color(1, 0.8, 0.2), Color(1, 0.4, 0.1)]))
            s.drawPath(star, color: .white, style: Stroke(width: 2, join: .round))

            let dashed = Path()
            dashed.addRoundRect(RoundRect(left: 130, top: 15, right: 240, bottom: 125, radiusX: 18, radiusY: 18), .clockwise)
            s.drawPath(dashed, color: Color(0.3, 0.8, 1),
                       style: Stroke(width: 3, cap: .round, pathEffect: .dashPathEffect([10, 8])))

            let a = Path(); a.addOval(CGRect(x: 265, y: 20, width: 70, height: 70))
            let b = Path(); b.addOval(CGRect(x: 300, y: 50, width: 70, height: 70))
            s.drawPath(Path.combine(.xor, a, b), color: Color(0.7, 0.4, 1))

            let zig = Path()
            zig.moveTo(390, 120)
            for i in 1...6 { zig.lineTo(390 + CGFloat(i) * 18, i % 2 == 0 ? 120 : 30) }
            s.drawPath(zig, color: Color(0.3, 0.9, 0.5), style: Stroke(width: 4, pathEffect: .cornerPathEffect(12)))
        }
        Text("drawOval, drawArc, drawPoints, PathMeasure", size: 13, fontWeight: .semiBold)
        Canvas(Modifier.fillMaxWidth().height(130)) { s in
            s.drawOval(Color(0.9, 0.3, 0.4), topLeft: CGPoint(x: 0, y: 20), size: CGSize(width: 110, height: 70))
            s.drawArc(Color(0.25, 0.25, 0.28), startAngle: 0, sweepAngle: 360, useCenter: false,
                      topLeft: CGPoint(x: 130, y: 10), size: CGSize(width: 100, height: 100), style: Stroke(width: 12))
            s.drawArc(Color(0.2, 0.6, 1), startAngle: -90, sweepAngle: 360 * progress.value, useCenter: false,
                      topLeft: CGPoint(x: 130, y: 10), size: CGSize(width: 100, height: 100),
                      style: Stroke(width: 12, cap: .round))
            s.drawArc(Color(1, 0.7, 0.2), startAngle: -30, sweepAngle: 240, useCenter: true,
                      topLeft: CGPoint(x: 250, y: 10), size: CGSize(width: 100, height: 100))
            let pts = (0..<12).map { CGPoint(x: 370 + CGFloat($0) * 10, y: 60 + 30 * sin(CGFloat($0) * 0.6)) }
            s.drawPoints(pts, pointMode: .points, color: .white, strokeWidth: 6, cap: .round)
            s.drawPoints(pts, pointMode: .polygon, color: Color(1, 1, 1, 0.4), strokeWidth: 1.5)
            // PathMeasure: the first `progress` of a wave.
            let wave = Path()
            wave.moveTo(0, 120)
            for i in 0..<8 { wave.quadraticTo(CGFloat(i) * 60 + 30, i % 2 == 0 ? 100 : 140, CGFloat(i + 1) * 60, 120) }
            let pm = PathMeasure(); pm.setPath(wave, forceClosed: false)
            let part = Path(); pm.getSegment(0, pm.length * progress.value, part)
            s.drawPath(part, color: Color(0.4, 1, 0.8), style: Stroke(width: 3, cap: .round))
        }
        FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
            Button("Progress −") { progress.value = max(0, progress.value - 0.1) }
            Button("Progress +") { progress.value = min(1, progress.value + 0.1) }
        }
        Text("Painter + Modifier.paint", size: 13, fontWeight: .semiBold)
        FlowRow(horizontalArrangement: .spacedBy(12), verticalArrangement: .spacedBy(12)) {
            Box(Modifier.size(80).paint(ColorPainter(Color(0.2, 0.7, 0.5)))) {}
            Box(Modifier.size(80).paint(BrushPainter(.linearGradient([Color(0.9, 0.2, 0.5), Color(0.2, 0.3, 0.9)])))) {}
            Box(Modifier.paint(BitmapPainter(SampleImages.landscape), contentScale: .fit).size(120, 80)) {}
            Box(Modifier.size(80).paint(ring, alpha: 0.8)) {}
        }
    }
}

enum Vectors {
    /// Material "Favorite" icon path data.
    static let favorite = ImageVector.Builder(name: "Favorite", defaultWidth: 24, defaultHeight: 24, viewportWidth: 24, viewportHeight: 24)
        .addPath(addPathNodes("M12,21.35l-1.45,-1.32C5.4,15.36 2,12.28 2,8.5 2,5.42 4.42,3 7.5,3c1.74,0 3.41,0.81 4.5,2.09C13.09,3.81 14.76,3 16.5,3 19.58,3 22,5.42 22,8.5c0,3.78 -3.4,6.86 -8.55,11.54L12,21.35z"),
                 fill: .solid(Color(1, 0.3, 0.45)))
        .build()
    /// Arcs (A/a) and stroke.
    static let ring = ImageVector.Builder(defaultWidth: 24, defaultHeight: 24, viewportWidth: 24, viewportHeight: 24)
        .addPath(addPathNodes("M12,2A10,10 0,1 1,2 12A10,10 0,0 1,12 2z"), stroke: .solid(Color(1, 0.8, 0.2)), strokeLineWidth: 2)
        .addPath(addPathNodes("M7,12a5,3 30,1 0,10 0a5,3 30,1 0,-10 0z"), fill: .solid(Color(0.4, 0.8, 1)))
        .build()
    /// Groups with rotation around a pivot.
    static let windmill: ImageVector = {
        let b = ImageVector.Builder(defaultWidth: 24, defaultHeight: 24, viewportWidth: 24, viewportHeight: 24)
        for k in 0..<4 {
            b.group(rotate: CGFloat(k) * 90, pivotX: 12, pivotY: 12) { g in
                g.path(fill: .solid(Color(0.5 + 0.12 * Float(k), 0.4, 1))) { p in
                    p.moveTo(12, 12).lineTo(12, 2).quadTo(18, 4, 12, 12).close()
                }
            }
        }
        return b.build()
    }()
}

enum Shapes {
    static let heart = GenericShape { p, size, _ in
        let w = size.width, h = size.height
        p.moveTo(w / 2, h * 0.9)
        p.cubicTo(w * 0.05, h * 0.55, w * 0.1, h * 0.05, w / 2, h * 0.28)
        p.cubicTo(w * 0.9, h * 0.05, w * 0.95, h * 0.55, w / 2, h * 0.9)
        p.close()
    }
    static let triangle = GenericShape { p, size, _ in
        p.moveTo(size.width / 2, 0); p.lineTo(size.width, size.height); p.lineTo(0, size.height); p.close()
    }
}

func starPath(center c: CGPoint, outer: CGFloat, inner: CGFloat) -> Path {
    let p = Path()
    for i in 0..<10 {
        let r = i % 2 == 0 ? outer : inner
        let a = -CGFloat.pi / 2 + CGFloat(i) * .pi / 5
        let pt = CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
        if i == 0 { p.moveTo(pt.x, pt.y) } else { p.lineTo(pt.x, pt.y) }
    }
    p.close()
    return p
}

/// A custom Painter (Compose's `object : Painter()`).
final class RingPainter: Painter {
    override var intrinsicSize: CGSize { CGSize(width: 64, height: 64) }
    override func onDraw(_ scope: DrawScope) {
        scope.drawCircle(Color(1, 0.5, 0.2), style: .stroke(width: 8))
        scope.drawCircle(Color(1, 0.8, 0.3), radius: scope.size.width / 5)
    }
}

/// Generated bitmaps (no asset catalog in the lab app).
enum SampleImages {
    static let landscape: ImageBitmap = {
        let size = CGSize(width: 320, height: 200)
        let img = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            let colors = [UIColor(red: 0.35, green: 0.6, blue: 0.95, alpha: 1).cgColor, UIColor(red: 0.9, green: 0.7, blue: 0.5, alpha: 1).cgColor]
            let grad = CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: [0, 1])!
            cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: 140), options: [])
            UIColor(red: 1, green: 0.85, blue: 0.3, alpha: 1).setFill()
            cg.fillEllipse(in: CGRect(x: 230, y: 30, width: 50, height: 50))
            UIColor(red: 0.2, green: 0.5, blue: 0.3, alpha: 1).setFill()
            cg.move(to: CGPoint(x: 0, y: 200)); cg.addLine(to: CGPoint(x: 0, y: 130))
            cg.addCurve(to: CGPoint(x: 320, y: 110), control1: CGPoint(x: 100, y: 60), control2: CGPoint(x: 200, y: 170))
            cg.addLine(to: CGPoint(x: 320, y: 200)); cg.fillPath()
        }
        return img.asImageBitmap()
    }()

    /// The landscape as a PNG file (exercises ImageIO decode + downsampling).
    static let landscapeFile: URL = {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("landscape.png")
        if let data = UIImage(cgImage: landscape.cgImage).pngData() { try? data.write(to: url) }
        return url
    }()

    /// A 12-frame GIF encoded with ImageIO at startup (exercises AnimatedImage decode + playback).
    static let spinnerGif: AnimatedImageBitmap = {
        let data = NSMutableData()
        let n = 12
        guard let dest = CGImageDestinationCreateWithData(data, "com.compuserve.gif" as CFString, n, nil) else { fatalError() }
        CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        for i in 0..<n {
            let r = UIGraphicsImageRenderer(size: CGSize(width: 80, height: 80), format: { let f = UIGraphicsImageRendererFormat(); f.scale = 2; return f }())
            let img = r.image { ctx in
                UIColor(white: 0.15, alpha: 1).setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 80, height: 80))
                for k in 0..<n {
                    let a = CGFloat(k) / CGFloat(n) * 2 * .pi
                    let alpha = CGFloat((k - i + n) % n) / CGFloat(n)
                    UIColor(red: 0.3, green: 0.8, blue: 1, alpha: 1 - alpha).setFill()
                    UIBezierPath(ovalIn: CGRect(x: 40 + 26 * cos(a) - 5, y: 40 + 26 * sin(a) - 5, width: 10, height: 10)).fill()
                }
            }
            CGImageDestinationAddImage(dest, img.cgImage!, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.06]] as CFDictionary)
        }
        CGImageDestinationFinalize(dest)
        return AnimatedImageBitmap(data: data as Data, density: 2)!
    }()

    static let checker: ImageBitmap = {
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 1
        let img = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8), format: fmt).image { ctx in
            for y in 0..<8 { for x in 0..<8 where (x + y) % 2 == 0 {
                UIColor.white.setFill(); ctx.fill(CGRect(x: x, y: y, width: 1, height: 1))
            } }
        }
        return img.asImageBitmap()
    }()
}

/// RenderEffect demos: blur edge treatments, a chain, an animated RuntimeShader, and a rotated clip that
/// clips an overflowing child layer exactly (stencil).
@Composable
func RenderEffectsRow() {
    let wave = remember { RuntimeShader("""
        struct Uniforms { float time; };
        float4 effect(float2 p, Content content, constant Uniforms& u) {
            float2 q = p + float2(sin(p.y * 0.15 + u.time * 4.0) * 5.0, 0.0);
            return content.eval(q);
        }
        """) }
    let wave2 = remember { RuntimeShader("""
        struct Uniforms { float time; };
        float4 effect(float2 p, Content content, constant Uniforms& u) {
            float v = 0.5 + 0.5 * sin(p.x * 0.12 + p.y * 0.08 + u.time * 3.0);
            return float4(mix(float3(0.2, 0.5, 1.0), float3(1.0, 0.4, 0.7), v), 1.0);
        }
        """) }
    let t = rememberInfiniteTransition(label: "fx")
    let time = t.animateFloat(initialValue: 0, targetValue: 6.2832,
                              animationSpec: infiniteRepeatable(.tween(durationMillis: 1600, easing: .linear)))
    let spin = t.animateFloat(initialValue: 0, targetValue: 360,
                              animationSpec: infiniteRepeatable(.tween(durationMillis: 6000, easing: .linear)))
    Text("RenderEffect (blur edge treatments, chain, RuntimeShader), exact rotated clip", size: 13, fontWeight: .semiBold)
    FlowRow(horizontalArrangement: .spacedBy(16), verticalArrangement: .spacedBy(12)) {
        Column(spacing: 2) {
            Image(bitmap: SampleImages.landscape, contentDescription: nil, modifier: Modifier.size(80, 60).blur(6))
            Text("blur Rectangle", size: 10, color: .gray)
        }
        Column(spacing: 2) {
            Image(bitmap: SampleImages.landscape, contentDescription: nil, modifier: Modifier.size(80, 60).blur(6, edgeTreatment: .Unbounded))
            Text("blur Unbounded", size: 10, color: .gray)
        }
        Column(spacing: 2) {
            Text("Chain", modifier: Modifier.graphicsLayer {
                $0.renderEffect = RenderEffect.createChainEffect(.createColorFilterEffect(.tint(Color(1, 0.4, 0.8))),
                                                                  BlurEffect(3, 3, .decal)).then(OffsetEffect(4, 4))
            }, size: 28, fontWeight: .bold)
            Text("blur → tint → offset", size: 10, color: .gray)
        }
        Column(spacing: 2) {
            Image(bitmap: SampleImages.landscape, contentDescription: nil, modifier: Modifier.size(80, 60).graphicsLayer {
                wave.setFloatUniform("time", time.value)
                wave2.setFloatUniform("time", time.value)
                $0.renderEffect = .createRuntimeShaderEffect(wave, "content")
            })
            Text("RuntimeShader (MSL)", size: 10, color: .gray)
        }
        Column(spacing: 2) {
            Box(Modifier.size(80).padding(12).graphicsLayer { $0.rotationZ = CGFloat(spin.value); $0.shape = RoundedCornerShape(10); $0.clip = true }) {
                Canvas(Modifier.graphicsLayer { $0.translationX = 0 }.fillMaxSize()) { s in
                    s.drawRect(Brush.linearGradient([Color(0.2, 0.8, 1), Color(0.6, 0.2, 1)]),
                               topLeft: CGPoint(x: -40, y: -40), size: CGSize(width: 136, height: 136))
                }
            }
            Text("stencil clip", size: 10, color: .gray)
        }
        Column(spacing: 2) {
            Box(Modifier.size(80, 60).shadow(12, shape: RoundedCornerShape(12)).background(Color(0.95, 0.95, 0.97)))
            Text("shadow(12)", size: 10, color: .gray)
        }
        Column(spacing: 2) {
            Box(Modifier.size(80, 60).background(ShaderBrush(wave2), shape: RoundedCornerShape(12)))
            Text("ShaderBrush", size: 10, color: .gray)
        }
    }
}
