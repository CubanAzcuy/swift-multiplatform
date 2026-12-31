import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// The rest of the comparison with Compose 1.13.1: scrims compared as closures, a state observer's scopes keyed by callback, and more.
@MainActor final class CompareRestTests: XCTestCase {
    private final class Scope {}
    private final class Log { var lines: [String] = [] }

    private func scrim(_ n: Int) -> () -> Void { { _ = n } }
    // One place each that hands the closure over: every place may wrap it in its own way.
    private func levitate(_ n: Int) -> AdaptStrategy { .Levitate(scrim: scrim(n)) }
    private func levitated(_ n: Int) -> PaneAdaptedValue { .levitated(alignment: .center, scrim: scrim(n)) }

    func testScrimsAreComparedByWhatTheyCaptured() {
        let a = levitate(1)
        XCTAssertEqual(a, levitate(1))
        XCTAssertNotEqual(a, levitate(2))
        XCTAssertNotEqual(a, AdaptStrategy.Levitate())
        XCTAssertEqual(AdaptStrategy.Levitate(), AdaptStrategy.Levitate())
        let v = levitated(1)
        XCTAssertEqual(v, levitated(1))
        XCTAssertNotEqual(v, levitated(2))
        XCTAssertNotEqual(v, .levitated(alignment: .center, scrim: nil))
        #if os(Android) || os(Linux)
        // These builds are optimized: the wrappers of two places are found equal.
        XCTAssertEqual(AdaptStrategy.Levitate(scrim: scrim(1)), AdaptStrategy.Levitate(scrim: scrim(1)))
        #endif
    }

    func testAScopeKeepsTheReadsOfEachCallback() {
        let a = mutableStateOf(0), b = mutableStateOf(0)
        let log = Log(), scope = Scope()
        let observer = SnapshotStateObserver { $0() }
        observer.start()
        defer { observer.stop() }
        func layout() { observer.observeReads(scope, onValueChangedForScope: { _ in log.lines.append("layout") }) { _ = a.value } }
        func draw() { observer.observeReads(scope, onValueChangedForScope: { _ in log.lines.append("draw") }) { _ = b.value } }
        layout(); draw()
        a.value = 1
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(log.lines, ["layout"])
        b.value = 1
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(log.lines, ["layout", "draw"])
        // The same callback again replaces its reads rather than adding to them.
        for _ in 0..<3 { layout() }
        a.value = 2
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(log.lines, ["layout", "draw", "layout"])
        observer.clear(scope)
        a.value = 3; b.value = 3
        Snapshot.sendApplyNotifications()
        XCTAssertEqual(log.lines.count, 3)
    }

    func testAnnotationsComeInTheOrderAdded() {
        let text = buildAnnotatedString { b in
            b.addStringAnnotation(tag: "a", annotation: "1", start: 0, end: 0)
            b.withStyle(SpanStyle(fontWeight: .bold)) { $0.append("ab") }
            b.addStringAnnotation(tag: "b", annotation: "2", start: 1, end: 2)
        }
        func kinds(_ t: AnnotatedString) -> [String] { t.annotations.map { $0.item.base is SpanStyle ? "span" : $0.tag } }
        XCTAssertEqual(kinds(text), ["a", "span", "b"])
        XCTAssertEqual(kinds(AnnotatedString("ab", annotations: text.annotations)), ["a", "span", "b"])
        XCTAssertEqual(AnnotatedString("ab", annotations: text.annotations), text)
        XCTAssertEqual(kinds(text.subSequence(1, 2)), ["span", "b"])
        XCTAssertEqual(kinds(AnnotatedString("x") + text), ["a", "span", "b"])
        XCTAssertEqual(kinds(text.mapAnnotations { $0 }), ["a", "span", "b"])
    }

#if canImport(UIKit)
    /// Two brushes in one, and a gradient turned askew, become a picture of their alpha for the blur's shader.
    func testACompositeMasksAProgressiveBlur() throws {
        let clear = Color(0, 0, 0, 0), full = Color(0, 0, 0, 1), size = CGSize(width: 200, height: 100)
        func alphas(_ b: Brush) throws -> (left: UInt32, right: UInt32, low: UInt32) {
            let made = BrushAlpha.readable(b, size)
            let image = try XCTUnwrap(made.image)
            XCTAssertEqual(CGFloat(image.width) / image.density, 200, accuracy: 1)
            var p: [UInt32] = []
            image.readPixels(&p)
            return (p[2] >> 24, p[image.width - 3] >> 24, p[(image.height - 2) * image.width + image.width - 3] >> 24)
        }
        // Grows to the right, and only in the upper half.
        let across = Brush.horizontalGradient([clear, full]), upper = Brush.verticalGradient(colorStops: [ColorStop(0, full), ColorStop(0.5, full), ColorStop(0.5, clear), ColorStop(1, clear)])
        let both = try alphas(.composite(across, upper, .srcIn))
        XCTAssertLessThan(both.left, 12); XCTAssertGreaterThan(both.right, 243); XCTAssertEqual(both.low, 0)
        let either = try alphas(.composite(across, upper, .srcOver))
        XCTAssertEqual(either.left, 255); XCTAssertGreaterThan(either.low, 243)
        XCTAssertEqual(BrushAlpha.readable(across, size).kind, .linear, "read by the shader itself")
    }

    /// A picture as the mask of a progressive blur: its alpha is the share of the radius, tiled as the shader says.
    func testAPictureMasksAProgressiveBlur() throws {
        // Clear above, opaque below.
        let c = try XCTUnwrap(CGContext(data: nil, width: 200, height: 200, bitsPerComponent: 8, bytesPerRow: 800,
                                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        c.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
        c.fill(CGRect(x: 0, y: 0, width: 200, height: 100))        // Core Graphics counts from the bottom
        let mask = ImageBitmap(cgImage: try XCTUnwrap(c.makeImage()))
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize().background(.white).testTag("all")) {
                    Box(Modifier.size(200, 200).blur(.shader(maxRadius: 24) { _, _ in ImageShader(mask) }).drawBehind { s in
                        for i in 0..<20 { s.drawRect(Color(0, 0, 0), topLeft: CGPoint(x: CGFloat(i) * 10, y: 0), size: CGSize(width: 5, height: 200)) }
                    }) {}
                }
            }
            let image = try XCTUnwrap(t.onNodeWithTag("all").captureToImage().cgImage), w = image.width, h = image.height
            var data = [UInt8](repeating: 0, count: w * h * 4)
            let out = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            out.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            func red(_ x: Int, _ y: Int) -> Int { Int(data[(y * w / 200 * w + x * w / 200) * 4]) }
            XCTAssertLessThan(red(102, 40), 60, "sharp where the picture is clear")
            XCTAssertGreaterThan(red(107, 40), 200)
            XCTAssertLessThan(abs(red(102, 160) - red(107, 160)), 40, "blurred where it is opaque")
        }
    }
#endif

    /// What a value-based field does with the app's value while the keyboard is composing.
    func testTheAppsTextEndsAComposition() {
        let s = TextFieldState(initialText: "abc")
        s.restore("abc", TextRange(3), composition: TextRange(0, 3))
        XCTAssertEqual(s.composition, TextRange(0, 3))
        s.restore("abc", TextRange(1), composition: s.composition)
        XCTAssertEqual(s.composition, TextRange(0, 3), "another selection keeps it")
        s.replaceByApp("AB", TextRange(2))
        XCTAssertEqual(s.text, "AB"); XCTAssertNil(s.composition)
    }

#if canImport(UIKit)
    /// captureToImage holds the native views too: on top of Compose, and behind it through the hole.
    func testACaptureHasTheNativeViews() throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 100)) { t in
            func view(_ color: UIColor) -> UIView { let v = UIView(); v.backgroundColor = color; return v }
            try t.setContent {
                Box(Modifier.fillMaxSize().testTag("all")) {
                    UIKitView(factory: { view(.red) }, modifier: Modifier.size(50, 50))
                    UIKitView(factory: { view(.blue) }, modifier: Modifier.offset(x: 100, y: 0).size(50, 50),
                              properties: UIKitInteropProperties(placedAsOverlay: false))
                    Box(Modifier.offset(x: 100, y: 0).size(10, 10).background(Color(0, 1, 0)))
                }
            }
            try t.waitForIdle()
            let image = try XCTUnwrap(t.onNodeWithTag("all").captureToImage().cgImage), w = image.width, h = image.height
            var data = [UInt8](repeating: 0, count: w * h * 4)
            let c = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            func pixel(_ x: Int, _ y: Int) -> [Int] { let i = (y * w / 200 * w + x * w / 200) * 4; return (0..<3).map { Int(data[i + $0]) } }
            XCTAssertGreaterThan(pixel(25, 25)[0], 200, "on top: \(pixel(25, 25))")
            XCTAssertGreaterThan(pixel(130, 25)[2], 200, "behind, through the hole: \(pixel(130, 25))")
            XCTAssertGreaterThan(pixel(105, 5)[1], 200, "Compose over the view behind: \(pixel(105, 5))")
        }
    }
#endif
}
