import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Shadows, blur, several contents, inspectable values: parts of ui that were missing beside Compose 1.13.1.
@MainActor
final class CompareUiPartsTests: XCTestCase {
    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent { Box(Modifier.empty.fillMaxSize().background(.white).testTag("all")) { content() } }
            try check(t)
        }
    }
#if canImport(UIKit)
    /// Red, green and blue of the node's picture, in points.
    private func pixels(_ t: ComposeUiTest, _ tag: String = "all") throws -> (CGFloat, CGFloat) -> [Int] {
        let image = try XCTUnwrap(t.onNodeWithTag(tag).captureToImage().cgImage), w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let c = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = CGFloat(w) / 200
        return { x, y in let i = (Int(y * scale) * w + Int(x * scale)) * 4; return (0..<3).map { Int(data[i + $0]) } }
    }
#endif

    // DropShadowTest: behind, moved by the offset, grown by the spread, and the shape isn't cut out.
#if canImport(UIKit)
    /// A border without a width is one pixel, and one round an own shape has its whole width inside it.
    func testBorders() throws {
        try run({
            Row {
                Box(Modifier.size(40).border(0, Color(1, 0, 0))) {}
                Box(Modifier.size(40).border(6, Color(1, 0, 0), shape: GenericShape { p, size, _ in p.addRect(CGRect(origin: .zero, size: size)) })) {}
            }
        }) { t in
            let at = try pixels(t)
            XCTAssertGreaterThan(at(20, 0.2)[0], 200); XCTAssertLessThan(at(20, 0.2)[1], 60, "a hairline")
            XCTAssertGreaterThan(at(20, 2)[1], 230, "and no more than that")
            XCTAssertLessThan(at(60, 5)[1], 60, "six points of it are inside")
            XCTAssertGreaterThan(at(60, 8)[1], 230)
        }
    }
#endif

#if canImport(UIKit)
    /// `setContent` shows something else, also after the composition was disposed.
    func testContentAfterDisposing() throws {
        try run({ Text("one") }) { t in
            let v = try XCTUnwrap(t.view)
            v.setContent { Text("two") }
            try t.waitForIdle()
            try t.onNodeWithText("two").assertExists()
            v.disposeComposition()
            XCTAssertFalse(v.hasComposition)
            v.setContent { Text("three") }
            XCTAssertTrue(v.hasComposition)
            try t.waitForIdle()
            try t.onNodeWithText("three").assertExists()
            XCTAssertNotEqual(v.lifecycle.currentStateUntracked, .destroyed)
        }
    }
#endif

#if canImport(UIKit)
    func testDropShadow() throws {
        try run({
            Box(Modifier.empty.offset(x: 50, y: 50).size(50, 50).dropShadow(.rectangle, GraphicsShadow(radius: 0, color: .red, spread: 5, offset: DpOffset(x: 10, y: 0)))) {}
        }) { t in
            let p = try pixels(t)
            XCTAssertEqual(p(75, 75), p(112, 75), "under the element too")
            XCTAssertGreaterThan(p(75, 75)[0], 200); XCTAssertLessThan(p(75, 75)[2], 90)
            XCTAssertEqual(p(52, 75), [255, 255, 255]); XCTAssertEqual(p(118, 75), [255, 255, 255])
            XCTAssertLessThan(p(75, 47)[2], 90, "the spread goes up as well")
        }
    }

    func testAShadowsBlockFollowsStateWithoutComposing() throws {
        let wide = mutableStateOf(CGFloat(0)); var composed = 0
        try run({
            composed += 1
            Box(Modifier.empty.offset(x: 50, y: 50).size(50, 50).dropShadow(.rectangle) { $0.color = .blue; $0.spread = wide.value }) {}
        }) { t in
            XCTAssertEqual(try pixels(t)(45, 75), [255, 255, 255]); let n = composed
            wide.value = 10; try t.waitForIdle()
            XCTAssertLessThan(try pixels(t)(45, 75)[0], 90); XCTAssertEqual(composed, n)
        }
    }
#endif

    // InnerShadowTest: along the edge, never outside, the middle stays.
#if canImport(UIKit)
    func testInnerShadow() throws {
        try run({
            Box(Modifier.empty.offset(x: 50, y: 50).size(80, 80).background(.white).innerShadow(.rectangle, GraphicsShadow(radius: 0, color: .black, spread: 8))) {}
        }) { t in
            let p = try pixels(t)
            XCTAssertLessThan(p(54, 90)[0], 60); XCTAssertEqual(p(90, 90), [255, 255, 255]); XCTAssertEqual(p(45, 90), [255, 255, 255])
        }
    }
#endif

    // BlurTest: no blur unless both radii are over zero; a bounded one cuts all the same.
#if canImport(UIKit)
    func testBlurNeedsBothRadii() throws {
        try run({
            Box(Modifier.empty.offset(x: 50, y: 50).size(40, 40).blur(radiusX: 0, radiusY: 10, edgeTreatment: .Rectangle).drawBehind { $0.drawRect(.red, topLeft: CGPoint(x: -20, y: 0), size: CGSize(width: 80, height: 40)) }) {}
        }) { t in
            let p = try pixels(t)
            XCTAssertEqual(p(40, 70), [255, 255, 255], "cut"); XCTAssertEqual(p(70, 52), p(70, 70), "sharp"); XCTAssertLessThan(p(70, 52)[2], 90)
        }
    }
#endif

    // MultiContentLayoutTest: measured with stand-ins, or answered by the policy.
    func testIntrinsicsOfSeveralContents() throws {
        struct Own: MultiContentMeasurePolicy {
            func measure(_ s: MeasureScope, _ m: [[Measurable]], _ c: Constraints) -> MeasureResult { layout(10, 10) { _ in } }
            func maxIntrinsicWidth(_ s: IntrinsicMeasureScope, _ m: [[Measurable]], _ height: CGFloat) -> CGFloat? { CGFloat(m.count * 33) }
        }
        var sum: CGFloat = 0, own: CGFloat = 0
        let a: () -> Void = { Box(Modifier.empty.size(20, 10)) {} }, b: () -> Void = { Box(Modifier.empty.size(30, 10)) {} }
        try run({
            Box(Modifier.empty.width(IntrinsicSize.Max).onSizeChanged { sum = $0.width }) {
                Layout(contents: [a, b]) { _, m, c in
                    let p = m.flatMap { $0 }.map { $0.measure(c) }
                    return layout(p.reduce(0) { $0 + $1.width }, 10) { _ in p.forEach { $0.place(x: 0, y: 0) } }
                }
            }
            Box(Modifier.empty.width(IntrinsicSize.Max).onSizeChanged { own = $0.width }) { Layout(contents: [a, b], measurePolicy: Own()) }
        }) { _ in XCTAssertEqual(sum, 50); XCTAssertEqual(own, 66) }
    }

    // A node's coordinates are those of its place in the chain; LayoutCoordinates.kt's parents and root.
    func testCoordinatesOfANodeInTheMiddle() throws {
        final class N: ModifierNode {}
        struct E: ModifierNodeElement { let n: N; static func == (a: E, b: E) -> Bool { a.n === b.n }; func create() -> N { n }; func update(_ n: N) {} }
        let n = N(); var height: CGFloat = 0
        try run({
            Box(Modifier.empty.padding(7)) {
                Box(Modifier.empty.offset(x: 20, y: 30).padding(5).then(E(n: n)).padding(3).graphicsLayer { height = $0.size.height }.size(40, 40)) {}
            }
        }) { _ in
            let c = n.requireLayoutCoordinates()
            XCTAssertEqual(c.positionInRoot, CGPoint(x: 32, y: 42)); XCTAssertEqual(c.size, CGSize(width: 46, height: 46))
            XCTAssertEqual(c.parentLayoutCoordinates?.positionInRoot, CGPoint(x: 7, y: 7))
            XCTAssertEqual(c.parentLayoutCoordinates?.localPositionOf(c, .zero), c.positionInParent)
            XCTAssertEqual(c.findRootCoordinates().size, CGSize(width: 200, height: 200)); XCTAssertNil(c.findRootCoordinates().parentLayoutCoordinates)
            var m = CGAffineTransform.identity; c.transformFrom(c.findRootCoordinates(), &m)
            XCTAssertEqual(CGPoint(x: 32, y: 42).applying(m), .zero)
            let p = c.localToScreen(CGPoint(x: 3, y: 4)); XCTAssertEqual(c.screenToLocal(p), CGPoint(x: 3, y: 4))
            XCTAssertEqual(height, 40)
        }
    }

    func testInspectorInfo() {
        var i = InspectorInfo(); i.name = "x"; i.properties["a"] = 1; i.properties["b"] = nil
        XCTAssertEqual(i.properties.map(\.name), ["a", "b"]); XCTAssertEqual("\(i)", "x(a=1, b=nil)")
        let v = InspectorValueInfo { $0.name = "n"; $0.value = 5 }
        XCTAssertEqual(v.nameFallback, "n"); XCTAssertEqual(v.valueOverride as? Int, 5); XCTAssertTrue(v.inspectableElements.isEmpty)
        var asked = 0
        var none = InspectorInfo(); debugInspectorInfo { _ in asked += 1 }(&none); XCTAssertEqual(asked, 0)
    }

    // PlatformVelocityTracker: a press starts anew, a finger that was held before the lift has no speed.
    func testVelocityOfPointerChanges() {
        func change(_ t: Int64, _ y: CGFloat, _ was: Bool, _ now: Bool) -> PointerInputChange {
            PointerInputChange(id: PointerId(value: 1), uptimeMillis: t, position: CGPoint(x: 0, y: y), pressed: now, pressure: 1, previousUptimeMillis: t, previousPosition: CGPoint(x: 0, y: y), previousPressed: was, type: .touch)
        }
        let v = VelocityTracker()
        for i in 0..<5 { v.addPointerInputChange(change(Int64(i * 10), CGFloat(i * 10), i > 0, true)) }
        v.addPointerInputChange(change(50, 50, true, false))
        XCTAssertEqual(v.calculateVelocity().y, 1000, accuracy: 60)
        for i in 0..<5 { v.addPointerInputChange(change(Int64(100 + i * 10), CGFloat(i * 10), i > 0, true)) }
        v.addPointerInputChange(change(200, 50, true, false))
        XCTAssertEqual(v.calculateVelocity().y, 0)
    }
}

final class CompareAlignmentTests: XCTestCase {
    // AlignmentTest.kt: biases, both directions, sums and own rules.
    func testBiases() {
        let size = CGSize(width: 0, height: 0), space = CGSize(width: 100, height: 100)
        XCTAssertEqual(BiasAlignment(0.5, -0.5).align(size, space, .ltr), CGPoint(x: 75, y: 25))
        XCTAssertEqual(BiasAlignment(0.5, -0.5).align(size, space, .rtl), CGPoint(x: 25, y: 25))
        XCTAssertEqual(BiasAbsoluteAlignment(0.5, -0.5).align(size, space, .rtl), CGPoint(x: 75, y: 25))
        XCTAssertEqual(Alignment.topStart.align(size, space, .rtl), CGPoint(x: 100, y: 0))
        XCTAssertEqual(AbsoluteAlignment.TopLeft.align(size, space, .rtl), .zero)
        XCTAssertEqual(HAlign.end + VAlign.center, .centerEnd); XCTAssertEqual(BiasAlignment(-1, 1), .bottomStart)
        XCTAssertEqual(Alignment.bottomCenter.offset(CGSize(width: 40, height: 10), in: space, rtl: true), CGPoint(x: 30, y: 90))
        let own = HAlign { size, space, _ in (space - size) / 4 }
        XCTAssertEqual((own + VAlign.top).align(CGSize(width: 20, height: 5), space, .ltr), CGPoint(x: 20, y: 0))
        XCTAssertEqual(own, own); XCTAssertNotEqual(own, HAlign { _, _, _ in 0 })
        XCTAssertEqual(Arrangement.aligned(HAlign(bias: 0.5)).arrange(100, [10, 10]), [60, 70])
        XCTAssertEqual(Arrangement.spacedBy(10, alignment: HAlign(bias: -0.5)).arrange(100, [20, 30]), [10, 40])
    }
}
