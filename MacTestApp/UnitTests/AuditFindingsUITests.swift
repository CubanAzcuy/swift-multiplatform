import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3
@testable import SwiftMultiplatformGlass
@testable import SwiftMultiplatformRuntime

/// Skipped when the modifier it is given is the same.
@Composable
private func Card(_ modifier: Modifier) { Box(modifier) }

/// Found by the audit of 2026-12-25; the numbers are its own.
@MainActor
final class AuditFindingsUITests: XCTestCase {
    /// 012-1
    func testAZoomedPicturePansBackByWhatItIsAsked() {
        let s = ZoomableState()
        s.viewportState.value = CGSize(width: 400, height: 400)
        s.contentState.value = CGSize(width: 2000, height: 2000)
        s.rawOffset.x = 500
        XCTAssertEqual(s.scrollAxis(horizontal: true, -30), -30)
        XCTAssertEqual(s.rawOffset.x, 470)
        XCTAssertEqual(s.scrollAxis(horizontal: true, -1000), -470)
        XCTAssertEqual(s.rawOffset.x, 0)
    }

    /// 014-1
    func testAPolygonShapeIsFreedWithItsLastShape() {
        weak var gone: PolygonShape?
        var shape: Shape?
        do {
            let p = PolygonShape.regularPolygon(numVertices: 5)
            gone = p
            shape = p.shape
            XCTAssertEqual(p.shape, shape)
        }
        XCTAssertNotNil(gone, "the shape in use still needs it")
        shape = nil
        XCTAssertNil(gone)
        XCTAssertNil(shape)
    }

    /// 013-1
    func testAListLetsGoOfItsContent() {
        final class Held {}
        weak var gone: Held?
        do {
            let held = Held(), state = LazyListItemProviderState()
            gone = held
            _ = state.provider({ _ in _ = held }, localsUnchanged: false, scope: nil)
        }
        XCTAssertNil(gone)
    }

    /// 011-18
    func testAFlingOutlivesItsModifier() {
        var scrollable: NodeScrollable?
        do {
            let element = ScrollableElement(state: ScrollState(), vertical: true, enabled: true, reverseDirection: false, flingBehavior: nil,
                                            overscrollEffect: nil, interactionSource: nil, bringIntoViewSpec: nil)
            scrollable = NodeScrollable(element.create())
        }
        XCTAssertEqual(scrollable?.dispatchRawDelta(10), 0)
        XCTAssertEqual(scrollable?.canScrollForward, false)
    }

    /// 024-1
    func testAFadedShaderBrushKeepsItsShader() {
        let shader = RuntimeShader("half4 main(float2 p) { return half4(1); }"), faded = ShaderBrush(shader).multipliedAlpha(0.5)
        XCTAssertTrue(faded.shader === shader)
        XCTAssertEqual(faded.start.a, 0.5, accuracy: 0.001)
    }

    private func run(_ body: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { try body($0) }
    }

    /// 030-4, 031-15
    func testTheSameMeasurePolicyIsNotRunAgain() throws {
        let runs = Runs(), turn = mutableStateOf(0), width = mutableStateOf(CGFloat(10))
        try run { t in
            try t.setContent {
                _ = turn.value
                let w = width.value
                Layout(measurePolicy: { scope, _, _ in runs.measured += 1; return scope.layout(w, 10) })
            }
            try t.waitForIdle()
            let before = runs.measured
            for i in 1...10 { turn.value = i; try t.waitForIdle() }
            XCTAssertEqual(runs.measured, before, "nothing it captured changed")
            width.value = 20
            try t.waitForIdle()
            XCTAssertGreaterThan(runs.measured, before, "it captured another width")
        }
    }

    /// 030-3, 031-1
    func testAStateReadWhilePlacingPlacesAndMeasuresNothing() throws {
        let runs = Runs(), x = mutableStateOf(CGFloat(0))
        try run { t in
            try t.setContent {
                Box(Modifier.size(200)) {
                    Layout(content: { Box(Modifier.size(10).onPlaced { runs.at = $0.positionInRoot.x }) }, measurePolicy: { scope, ms, _ in
                        runs.measured += 1
                        let p = ms[0].measure(Constraints(maxW: 100, maxH: 100))
                        return scope.layout(100, 100) { _ in runs.placed += 1; p.place(x: x.value, y: 0) }
                    })
                }
            }
            try t.waitForIdle()
            let measured = runs.measured, placed = runs.placed
            for i in 1...10 { x.value = CGFloat(i); try t.waitForIdle() }
            XCTAssertEqual(runs.measured, measured)
            XCTAssertGreaterThanOrEqual(runs.placed, placed + 10)
            XCTAssertEqual(runs.at, 10, accuracy: 0.01)
        }
    }

    /// 028-22, 028-23
    func testAFadingPainterIsNotMeasuredAgain() throws {
        let runs = Runs(), alpha = mutableStateOf(CGFloat(1))
        try run { t in
            try t.setContent {
                Layout(Modifier.paint(ColorPainter(Color(1, 0, 0)), alpha: alpha.value), measurePolicy: { scope, _, _ in
                    runs.measured += 1; return scope.layout(20, 20)
                })
            }
            try t.waitForIdle()
            let before = runs.measured
            for i in 1...5 { alpha.value = 1 - CGFloat(i) / 10; try t.waitForIdle() }
            XCTAssertEqual(runs.measured, before)
        }
    }

    /// 031-6
    func testOnlyWhatDrawsIsRecordedAgain() throws {
        let runs = Runs(), step = mutableStateOf(0), red = mutableStateOf(CGFloat(1))
        try run { t in
            try t.setContent {
                let n = step.value
                Box(Modifier.size(50).graphicsLayer(alpha: 1 - CGFloat(n) / 20).clickable { runs.at = CGFloat(n) }.background(Color(Float(red.value), 0, 0))) {
                    Box(Modifier.size(10).drawBehind { _ in runs.drawn += 1 })
                }
            }
            try t.waitForIdle()
            // A picture draws everything again by itself: none is taken before the count.
            let before = runs.drawn
            for i in 1...5 { step.value = i; try t.waitForIdle() }
            XCTAssertEqual(runs.drawn, before, "a layer's alpha and a click draw nothing")
            red.value = 0.5
            try t.waitForIdle()
            _ = try t.onRoot().captureToImage()
            XCTAssertGreaterThan(runs.drawn, before)
        }
    }

    private static func red(_ img: UIImage) -> Int {
        guard let cg = img.cgImage else { return 0 }
        let w = cg.width, h = cg.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        return stride(from: 0, to: data.count, by: 4).filter { data[$0] > 128 && data[$0 + 1] < 128 }.count
    }

    /// How much red the next frame shows, stale recordings too.
    private func shown(_ t: ComposeUiTest) throws -> Double {
        Double(Self.red(UIImage(cgImage: try XCTUnwrap(try XCTUnwrap(t.view).captureImage(redrawAll: false)))))
    }

    /// 031-17
    func testAnOffsetInsideItsOwnLayerIsDrawnAgain() throws {
        let x = mutableStateOf(CGFloat(0))
        try run { t in
            try t.setContent { Box(Modifier.size(100).clip(RectangleShape).offset { CGPoint(x: x.value, y: 0) }.background(Color(1, 0, 0))) }
            try t.waitForIdle()
            let whole = try shown(t)
            XCTAssertGreaterThan(whole, 0)
            x.value = 50
            try t.waitForIdle()
            XCTAssertEqual(try shown(t), whole / 2, accuracy: whole / 20, "half of it is outside the clip now")
        }
    }

    /// 031-17: the same for a move that `animateBounds` makes. The offset changes once; from then on only the animation moves it.
    func testAnimatedBoundsInsideTheirOwnLayerAreDrawnAgain() throws {
        let moved = mutableStateOf(false)
        try run { t in
            try t.setContent {
                LookaheadScope { scope in
                    Box(Modifier.size(100).clip(RectangleShape).offset(x: moved.value ? 50 : 0, y: 0)
                        .animateBounds(scope, boundsTransform: BoundsTransform { _, _ in .tween(durationMillis: 1000, easing: .linear) }).background(Color(1, 0, 0)))
                }
            }
            try t.waitForIdle()
            let whole = try shown(t)
            XCTAssertGreaterThan(whole, 0)
            t.mainClock.autoAdvance = false
            moved.value = true
            t.mainClock.advanceTimeBy(100)
            // This picture takes the redraw that the new offset asked for; what follows is the animation alone.
            XCTAssertGreaterThan(try shown(t), whole * 0.8, "it has hardly moved")
            t.mainClock.advanceTimeBy(500)
            let middle = try shown(t)
            XCTAssertTrue(middle < whole * 0.8 && middle > whole * 0.6, "\(middle / whole) of it shows after 0.6 of the way")
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(try shown(t), whole / 2, accuracy: whole / 20, "half of it is outside the clip now")
        }
    }

    /// 028-17, 028-25
    func testABlockThatCapturedAnotherValueDrawsAgain() throws {
        let runs = Runs(), wide = mutableStateOf(false)
        try run { t in
            try t.setContent {
                let w: CGFloat = wide.value ? 12 : 4
                Card(Modifier.size(20).drawBehind { _ in runs.at = w })
                Box(Modifier.size(20).dropShadow(RectangleShape) { runs.radius = w; $0.radius = w })
            }
            try t.waitForIdle()
            _ = try t.onRoot().captureToImage()
            XCTAssertEqual(runs.at, 4); XCTAssertEqual(runs.radius, 4)
            wide.value = true
            try t.waitForIdle()
            _ = try t.onRoot().captureToImage()
            XCTAssertEqual(runs.at, 12); XCTAssertEqual(runs.radius, 12)
        }
    }

    /// 023-7, 023-8, 027-19
    func testAnUnspecifiedColourIsItselfAndDrawsNothing() {
        XCTAssertEqual(Color.unspecified, .unspecified)
        XCTAssertNotEqual(Color.unspecified, .clear)
        XCTAssertEqual(Set([Color.unspecified, .unspecified, .red]).count, 2)
        XCTAssertEqual(Color.unspecified.toArgb(), 0)
        XCTAssertEqual(lerp(.unspecified, .white, 1).toArgb(), Color.white.toArgb())
        XCTAssertEqual(lerp(.unspecified, .white, 0).a, 0)
        XCTAssertNil(TextStyle(color: .unspecified).color, "the content colour takes over")
        XCTAssertNil(SpanStyle(background: .unspecified).background)
    }

    /// 030-1, 030-2
    func testASubcomposedChildFollowsWhatIsReadWhilePlacing() throws {
        let runs = Runs(), x = mutableStateOf(CGFloat(0)), shown = mutableStateOf(true)
        try run { t in
            try t.setContent {
                Box {
                    SubcomposeLayout { scope, c in
                        let p = scope.subcompose("a") { Box(Modifier.size(10).testTag("a").onPlaced { runs.at = $0.positionInRoot.x }) }[0].measure(c)
                        return scope.layout(100, 100) { _ in if shown.value { p.place(x: x.value, y: 0) } }
                    }
                }
            }
            try t.waitForIdle()
            try t.onNodeWithTag("a").assertIsDisplayed()
            x.value = 30
            try t.waitForIdle()
            XCTAssertEqual(runs.at, 30, accuracy: 0.01)
            shown.value = false
            try t.waitForIdle()
            try t.onNodeWithTag("a").assertIsNotDisplayed()
        }
    }

    #if canImport(UIKit)
    /// 006-27, 006-28
    func testASwitchAndASliderActOnWhatTheyWereGivenLast() throws {
        let second = mutableStateOf(false), most = mutableStateOf(1.0), value = mutableStateOf(0.0), runs = Runs()
        try run { t in
            try t.setContent {
                let to: CGFloat = second.value ? 2 : 1
                Column {
                    Switch(checked: false, onCheckedChange: { _ in runs.at = to }, modifier: Modifier.testTag("switch"))
                    Slider(value: Binding(get: { value.value }, set: { value.value = $0 }), in: 0...most.value, modifier: Modifier.width(200).testTag("slider"))
                }
            }
            try t.waitForIdle()
            second.value = true
            most.value = 300
            try t.waitForIdle()
            try t.onNodeWithTag("switch").performClick()
            XCTAssertEqual(runs.at, 2)
            try t.onNodeWithTag("slider").performTouchInput { $0.swipe(start: CGPoint(x: 14, y: 17), end: CGPoint(x: 290, y: 17), durationMillis: 300) }
            try t.waitForIdle()
            XCTAssertGreaterThan(value.value, 200)
        }
    }
    #endif

    /// 006-1
    func testAskingForAnIntrinsicSizeStartsNoAnimation() throws {
        let runs = Runs()
        try run { t in
            try t.setContent {
                Row(Modifier.height(.min)) {
                    Box(Modifier.onSizeChanged { runs.at = $0.height }.animateContentSize()) { Box(Modifier.size(20, 30)) }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(runs.at, 30)
        }
    }

    /// 010-5
    func testPaddingFollowsWhatIsConsumedAbove() throws {
        let runs = Runs(), eaten = mutableStateOf(CGFloat(0))
        try run { t in
            try t.setContent {
                Box(Modifier.size(200).consumeWindowInsets(WindowInsets(left: 0, top: eaten.value, right: 0, bottom: 0))) {
                    Box(Modifier.size(100).windowInsetsPadding(WindowInsets(left: 0, top: 40, right: 0, bottom: 0))) {
                        Box(Modifier.size(10).onPlaced { runs.at = $0.positionInRoot.y })
                    }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(runs.at, 40, accuracy: 0.5)
            eaten.value = 30
            try t.waitForIdle()
            XCTAssertEqual(runs.at, 10, accuracy: 0.5)
        }
    }

    /// What is composed while its layout measures knows at its first measure what is consumed around it: a list's row, a slot.
    func testARowKnowsAtOnceWhatIsConsumedAround() throws {
        let row = Runs(), slot = Runs()
        try run { t in
            try t.setContent {
                Column(Modifier.size(200).consumeWindowInsets(WindowInsets(left: 0, top: 30, right: 0, bottom: 0))) {
                    LazyColumn(Modifier.size(100)) { s in
                        s.item { Box(Modifier.windowInsetsPadding(WindowInsets(left: 0, top: 40, right: 0, bottom: 0))) { Box(Modifier.size(10).onPlaced { row.at = $0.positionInRoot.y }) } }
                    }
                    SubcomposeLayout { scope, c in
                        let p = scope.subcompose(0) {
                            Box(Modifier.windowInsetsPadding(WindowInsets(left: 0, top: 40, right: 0, bottom: 0))) { Box(Modifier.size(10).onPlaced { slot.at = $0.positionInRoot.y }) }
                        }.map { $0.measure(Constraints(maxW: c.maxW, maxH: 100)) }
                        return scope.layout(100, 100) { _ in p.forEach { $0.place(x: 0, y: 0) } }
                    }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(row.at, 10, accuracy: 0.5)
            XCTAssertEqual(slot.at, 110, accuracy: 0.5)
        }
    }

    /// 012-15
    func testAListKeepsItsPlaceUntilItsItemsCome() throws {
        let count = mutableStateOf(0), state = LazyListState(firstVisibleItemIndex: 20)
        try run { t in
            try t.setContent { LazyColumn(Modifier.size(100), state: state) { scope in scope.items(count: count.value) { _ in Box(Modifier.size(20)) } } }
            try t.waitForIdle()
            count.value = 100
            try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, 20)
            count.value = 0; try t.waitForIdle()
            count.value = 100; try t.waitForIdle()
            XCTAssertEqual(state.firstVisibleItemIndex, 0, "it lost its items, so it starts over, as in Compose")
        }
    }

    /// 012-3
    func testAScaleBeyondItsBoundsGoesHomeWhicheverFingerLeavesFirst() {
        let s = ZoomableState(minScale: 1, maxScale: 4, bouncesZoom: false)
        s.rawScale = 6
        s.endPanGesture(velocity: .zero)
        XCTAssertEqual(s.rawScale, 4)
    }

    /// 012-9
    func testAPressThatRecomposesIsReleased() throws {
        let source = MutableInteractionSource(), runs = Runs()
        try run { t in
            try t.setContent {
                let pressed = source.collectIsPressedAsState().value
                runs.at = pressed ? 1 : 0
                Box(Modifier.size(pressed ? 60 : 50).testTag("b").clickable(interactionSource: source, indication: nil) { runs.placed += 1 })
            }
            try t.waitForIdle()
            try t.onNodeWithTag("b").performTouchInput { $0.down(CGPoint(x: 20, y: 20)); $0.advanceEventTime(300) }
            try t.waitForIdle()
            XCTAssertEqual(runs.at, 1)
            try t.onNodeWithTag("b").performTouchInput { $0.up() }
            try t.waitForIdle()
            XCTAssertEqual(runs.at, 0)
            XCTAssertEqual(runs.placed, 1)
        }
    }

    /// 029-15
    func testTwoFingersOnAButtonAreOnePress() throws {
        let source = MutableInteractionSource(), runs = Runs()
        try run { t in
            try t.setContent {
                runs.at = source.collectIsPressedAsState().value ? 1 : 0
                Box(Modifier.size(80).testTag("b").clickable(interactionSource: source, indication: nil) { runs.placed += 1 })
            }
            try t.waitForIdle()
            try t.onNodeWithTag("b").performTouchInput {
                $0.down(0, CGPoint(x: 20, y: 20)); $0.down(1, CGPoint(x: 60, y: 60)); $0.up(0); $0.up(1)
            }
            try t.waitForIdle()
            XCTAssertEqual(runs.at, 0)
            XCTAssertEqual(runs.placed, 1)
        }
    }

    /// 026-7
    func testTwoFingersScrollAList() throws {
        let state = LazyListState()
        try run { t in
            try t.setContent { LazyColumn(Modifier.size(200).testTag("l"), state: state) { scope in scope.items(count: 100) { _ in Box(Modifier.size(40)) } } }
            try t.waitForIdle()
            try t.onNodeWithTag("l").performTouchInput { s in
                s.multiTouchSwipe([{ CGPoint(x: 50, y: 180 - CGFloat($0) * 0.8) }, { CGPoint(x: 150, y: 180 - CGFloat($0) * 0.8) }], durationMillis: 200)
            }
            try t.waitForIdle()
            XCTAssertGreaterThan(state.firstVisibleItemIndex, 0)
        }
    }

    /// 024-28
    func testAGradientFromClearIsDrawn() throws {
        try run { t in
            try t.setContent {
                Box(Modifier.size(100).testTag("g").background(Brush.verticalGradient([Color(1, 0, 0, 0), Color(1, 0, 0)])))
            }
            try t.waitForIdle()
            XCTAssertGreaterThan(Self.red(try t.onNodeWithTag("g").captureToImage()), 0)
        }
    }

    /// The middle of `area` (in points) of a picture taken of a node, as red, green, blue, alpha.
    private static func colour(_ img: UIImage, _ x: CGFloat, _ y: CGFloat) -> [UInt8] {
        guard let cg = img.cgImage else { return [0, 0, 0, 0] }
        var data = [UInt8](repeating: 0, count: 4)
        let k = CGFloat(cg.width) / img.size.width
        let ctx = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: -(x * k).rounded(), y: (y * k).rounded() + 1 - CGFloat(cg.height), width: CGFloat(cg.width), height: CGFloat(cg.height)))
        return data
    }

    /// 033-11
    func testMoreGradientsThanTheTableHadRoomForKeepTheirColours() throws {
        try run { t in
            try t.setContent {
                Canvas(Modifier.size(300).testTag("g")) { s in
                    for i in 0..<600 {
                        let c = i == 0 ? Color(0, 1, 0) : Color(Float(i) / 600, 0, 1)
                        s.drawRect(Brush.horizontalGradient([c, c, i == 0 ? c : Color(1, 0, 0)]), topLeft: CGPoint(x: CGFloat(i % 30) * 10, y: CGFloat(i / 30) * 10),
                                   size: CGSize(width: 10, height: 10))
                    }
                }
            }
            try t.waitForIdle()
            let img = try t.onNodeWithTag("g").captureToImage()
            XCTAssertEqual(Array(Self.colour(img, 4, 4).prefix(3)), [0, 255, 0])
            XCTAssertGreaterThan(Self.colour(img, 293, 193)[0], 240, "the last one")
        }
    }

    /// 033-20
    func testAGradientAfterAFadedLayerKeepsItsColours() throws {
        try run { t in
            try t.setContent {
                Column(Modifier.testTag("g")) {
                    Box(Modifier.size(60).graphicsLayer(alpha: 0.5)) {
                        Box(Modifier.size(40).background(Color(0, 0, 1)))
                        Box(Modifier.size(30).background(Color(1, 0, 1)))
                    }
                    Box(Modifier.size(60).background(Brush.horizontalGradient([Color(1, 0, 0), Color(0, 1, 0), Color(0, 0, 1)])))
                }
            }
            try t.waitForIdle()
            let c = Self.colour(try t.onNodeWithTag("g").captureToImage(), 30, 90)
            XCTAssertGreaterThan(c[1], 230); XCTAssertLessThan(c[2], 40)
        }
    }

    /// 033-30
    func testAShaderInsideATranslationIsMovedOnce() throws {
        let shader = RuntimeShader("float4 effect(float2 p, Content content, constant Uniforms& u) { return float4(0.0, 1.0, 0.0, 1.0); }")
        try run { t in
            try t.setContent {
                Canvas(Modifier.size(300, 50).testTag("g")) { s in
                    s.translate(left: 100) { s.drawRect(ShaderBrush(shader), size: CGSize(width: 50, height: 50)) }
                }
            }
            try t.waitForIdle()
            let img = try t.onNodeWithTag("g").captureToImage()
            XCTAssertGreaterThan(Self.colour(img, 120, 25)[1], 200)
            XCTAssertNotEqual(Self.colour(img, 220, 25), Self.colour(img, 120, 25))
        }
    }

    /// 033-31
    func testAPathFilledWithAGradientFades() throws {
        try run { t in
            try t.setContent {
                Canvas(Modifier.size(60).background(Color(1, 1, 1)).testTag("g")) { s in
                    let p = Path()
                    p.moveTo(0, 0); p.lineTo(60, 0); p.lineTo(60, 60); p.lineTo(0, 60); p.close()
                    let black = Color(0, 0, 0)
                    s.drawPath(p, brush: Brush.horizontalGradient([black, black, black]), alpha: 0.3)
                }
            }
            try t.waitForIdle()
            let c = Self.colour(try t.onNodeWithTag("g").captureToImage(), 30, 30)
            XCTAssertEqual(Double(c[0]), 0.7 * 255, accuracy: 6)
        }
    }

    /// 013-6
    func testAPagerLeavesItsHolderAloneWhileItScrolls() throws {
        let state = PagerState(pageCount: { 5 }), runs = Runs()
        try run { t in
            try t.setContent { runs.placed += 1; HorizontalPager(state: state, Modifier.size(200).testTag("p")) { _ in Box(Modifier.fillMaxSize()) } }
            try t.waitForIdle()
            let before = runs.placed
            try t.onNodeWithTag("p").performTouchInput { $0.swipeLeft() }
            try t.waitForIdle()
            XCTAssertEqual(state.currentPage, 1)
            XCTAssertLessThanOrEqual(runs.placed - before, 1)
        }
    }

    /// 030-5
    func testAMeasurableNeedsNoPlaceOnTheHeap() { XCTAssertLessThanOrEqual(MemoryLayout<NodeMeasurable>.size, 3 * MemoryLayout<Int>.size) }

    /// Not in the audit: each drag event brings only its own step.
    func testASwipedRowStaysUnderTheFinger() throws {
        var archived = 0
        try run { t in
            try t.setContent {
                Box(Modifier.width(300)) {
                    SwipeActions(trailing: [SwipeAction("Archive") { archived += 1 }], allowsFullSwipe: false, modifier: Modifier.testTag("row")) {
                        Box(Modifier.fillMaxWidth().height(50).testTag("content"))
                    }
                }
            }
            try t.waitForIdle()
            let home = try t.onNodeWithTag("content").fetchSemanticsNode().unclippedBoundsInRoot.minX
            try t.onNodeWithTag("row").performTouchInput { s in
                s.down(CGPoint(x: 280, y: 25))
                for _ in 0..<30 { s.moveBy(CGPoint(x: -2, y: 0)) }
            }
            try t.waitForIdle()
            let moved = home - (try t.onNodeWithTag("content").fetchSemanticsNode().unclippedBoundsInRoot.minX)
            XCTAssertEqual(moved, 60, accuracy: 12, "all of the way but the slop")
            try t.onNodeWithTag("row").performTouchInput { $0.up() }
            try t.waitForIdle()
            try t.onNodeWithContentDescription("Archive", useUnmergedTree: true).performClick()
            try t.waitForIdle()
            XCTAssertEqual(archived, 1)
        }
    }

    /// 007-22
    func testARowSwipesTheOtherWayFromRightToLeft() throws {
        var pinned = 0
        try run { t in
            try t.setContent {
                CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                    Box(Modifier.width(300)) {
                        SwipeActions(leading: [SwipeAction("Pin") { pinned += 1 }], allowsFullSwipe: false, modifier: Modifier.testTag("row")) {
                            Box(Modifier.fillMaxWidth().height(50).testTag("content"))
                        }
                    }
                }
            }
            try t.waitForIdle()
            let home = try t.onNodeWithTag("content").fetchSemanticsNode().unclippedBoundsInRoot.minX
            try t.onNodeWithTag("row").performTouchInput { s in
                s.down(CGPoint(x: 280, y: 25))
                for _ in 0..<30 { s.moveBy(CGPoint(x: -2, y: 0)) }
            }
            try t.waitForIdle()
            XCTAssertEqual(home - (try t.onNodeWithTag("content").fetchSemanticsNode().unclippedBoundsInRoot.minX), 60, accuracy: 12)
            try t.onNodeWithTag("row").performTouchInput { $0.up() }
            try t.waitForIdle()
            let button = try t.onNodeWithContentDescription("Pin", useUnmergedTree: true).fetchSemanticsNode().boundsInRoot
            XCTAssertGreaterThan(button.midX, home + 200, "on the right, where the line starts")
            try t.onNodeWithContentDescription("Pin", useUnmergedTree: true).performClick()
            try t.waitForIdle()
            XCTAssertEqual(pinned, 1)
        }
    }

    /// 008-5
    func testSegmentsFromRightToLeftChooseWhatIsUnderTheFinger() throws {
        let chosen = mutableStateOf(1)
        try run { t in
            try t.setContent {
                CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                    Box(Modifier.width(300)) {
                        SegmentedControl(selection: Binding<Int>(get: { chosen.value }, set: { chosen.value = $0 }), segments: ["A", "B", "C"], modifier: Modifier.testTag("segments"))
                    }
                }
            }
            try t.waitForIdle()
            for (x, segment) in [(CGFloat(270), 0), (30, 2), (150, 1)] {
                try t.onNodeWithTag("segments").performTouchInput { $0.down(CGPoint(x: x, y: 16)); $0.up() }
                try t.waitForIdle()
                XCTAssertEqual(chosen.value, segment, "at \(x)")
            }
        }
    }

    /// 009-23
    func testTabsFromRightToLeftChooseWhatIsUnderTheFinger() throws {
        let chosen = mutableStateOf(0), entries = ["One", "Two", "Three"].map { TabRegistry.Entry(title: $0, systemImage: "circle", badge: nil, role: nil, content: {}) }
        try run { t in
            try t.setContent {
                CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                    FloatingTabBar(entries: entries, selected: chosen.value, onSelect: { chosen.value = $0 }, modifier: Modifier.testTag("bar"), file: #fileID, line: #line, column: #column)
                }
            }
            try t.waitForIdle()
            XCTAssertGreaterThan(try t.onNodeWithContentDescription("One").fetchSemanticsNode().boundsInRoot.minX, try t.onNodeWithContentDescription("Three").fetchSemanticsNode().boundsInRoot.minX)
            // From the first tab, which stands at the right, to the last one at the left.
            try t.onNodeWithTag("bar").performTouchInput { s in
                s.down(CGPoint(x: 240, y: 31))
                for _ in 0..<20 { s.moveBy(CGPoint(x: -10, y: 0)) }
                s.up()
            }
            try t.waitForIdle()
            XCTAssertEqual(chosen.value, 2)
        }
    }

    /// 035-21
    func testADialogStaysClearOfTheKeyboard() throws {
        for fits in [true, false] {
            try runComposeUiTest(size: CGSize(width: 300, height: 700)) { t in
                var height: CGFloat = 0
                try t.setContent {
                    Box(Modifier.fillMaxSize().onSizeChanged { height = $0.height }) {
                        DeviceConfigurationOverride.WindowInsets(WindowInsets(top: 50, bottom: 30), imeHeight: 300).Override {
                            Dialog(onDismissRequest: {}, properties: DialogProperties(decorFitsSystemWindows: fits)) { Box(Modifier.size(100, 2000).testTag("tall")) }
                        }
                    }
                }
                try t.waitForIdle()
                let r = try t.onNodeWithTag("tall").fetchSemanticsNode().boundsInRoot
                if fits { XCTAssertLessThanOrEqual(r.maxY, height - 300); XCTAssertGreaterThanOrEqual(r.minY, 50) }
                else { XCTAssertGreaterThan(r.maxY, height - 300) }
            }
        }
    }

    /// 035-11
    func testANativeViewIsCutByTheListItIsIn() throws {
        let native = UIView(), state = ScrollState(initial: 0)
        try run { t in
            try t.setContent {
                Column {
                    Box(Modifier.size(200, 100))
                    Column(Modifier.size(200, 200).verticalScroll(state)) {
                        UIKitView(factory: { native }, modifier: Modifier.size(200, 100))
                        Box(Modifier.size(200, 1000))
                    }
                }
            }
            try t.waitForIdle()
            state.dispatchRawDelta(60); try t.waitForIdle()
            let shown = try XCTUnwrap(native.superview)
            XCTAssertEqual(shown.frame.minY, 100, accuracy: 0.5, "nothing above the list")
            XCTAssertEqual(native.frame.minY, -60, accuracy: 0.5)
            state.dispatchRawDelta(100); try t.waitForIdle()
            XCTAssertTrue(shown.isHidden)
        }
    }

    /// 027-1, 027-15
    func testALineCutByTheLimitStaysInsideItsWidth() {
        func laid(_ text: String, _ lines: Int, _ width: CGFloat) -> TextLayoutResult {
            TextLayouter.shared.layout(TextLayoutInput(text: AnnotatedString(text), style: TextStyle(fontSize: .sp(16)), maxLines: lines, overflow: .ellipsis,
                                                       constraints: Constraints(maxW: width)))
        }
        let cut = laid("Title\n\nthe body, which is longer", 1, 300), whole = laid("Title\n\nthe body, which is longer", .max, 300)
        XCTAssertEqual(cut.maxIntrinsicWidth, whole.maxIntrinsicWidth, accuracy: 1)
        for l in cut.lines { XCTAssertLessThanOrEqual(l.x + l.width, cut.size.width + 0.5) }
        let one = laid("some words that go on one line", .max, 1000), two = laid("some words that go on one line", .max, one.size.width / 2)
        XCTAssertGreaterThan(two.lineCount, 1)
        XCTAssertEqual(two.maxIntrinsicWidth, one.maxIntrinsicWidth, accuracy: 1)
    }

    /// 017-11
    func testAGlassFieldGoesDarkWhenTheFocusLeaves() throws {
        let source = MutableInteractionSource(), other = FocusRequester(), field = FocusRequester()
        try run { t in
            try t.setContent {
                Column {
                    Box(Modifier.size(20).focusRequester(field).focusSource(source).focusTarget())
                    Box(Modifier.size(20).focusRequester(other).focusTarget())
                }
            }
            field.requestFocus(); try t.waitForIdle()
            XCTAssertTrue(source.focusedState.value)
            other.requestFocus(); try t.waitForIdle()
            XCTAssertFalse(source.focusedState.value)
            field.requestFocus(); try t.waitForIdle()
            XCTAssertTrue(source.focusedState.value)
        }
    }

    /// 031-30, 031-31
    func testReadersOfAStateAreCountedOnceAndForgotten() {
        final class Reader: Linked { let link = NodeLink(); init() { link.own = self }; deinit { link.own = nil } }
        let observer = OwnerObserver(), state = mutableStateOf(0)
        let kept = (0..<40).map { _ in Reader() }
        for _ in 0..<3 { for r in kept { observer.observe(r, action: { _ in }) { _ = state.value } } }
        XCTAssertEqual(observer.readers(of: state), 40)
        for _ in 0..<2000 { observer.observe(Reader(), action: { _ in }) { _ = state.value } }
        XCTAssertLessThan(observer.readers(of: state), 200)
    }
}

private final class Runs { var measured = 0, placed = 0, drawn = 0; var at: CGFloat = -1, radius: CGFloat = -1 }
