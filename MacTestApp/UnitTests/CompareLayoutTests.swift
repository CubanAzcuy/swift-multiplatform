import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

private final class Padded: ModifierNode, LayoutModifierNode {
    var measures = 0
    func measure(_ measurable: Measurable, _ constraints: Constraints) -> MeasureResult {
        measures += 1
        let p = measurable.measure(constraints.offset(horizontal: -20, vertical: 0))
        return layout(p.width + 20, p.height) { _ in p.place(x: 10, y: 0) }
    }
}
private struct PaddedElement: ModifierNodeElement {
    let node: Padded
    static func == (a: Self, b: Self) -> Bool { a.node === b.node }
    func create() -> Padded { node }
    func update(_ node: Padded) {}
}
/// Two words that wrap: narrow at the least, wide at the most.
private struct Words: MeasurePolicy {
    func measure(_ scope: MeasureScope, _ measurables: [Measurable], _ c: Constraints) -> MeasureResult {
        scope.layout(c.constrainWidth(80), c.constrainHeight(10))
    }
    func minIntrinsicWidth(_ measurables: [Measurable], _ height: CGFloat) -> CGFloat? { 30 }
    func maxIntrinsicWidth(_ measurables: [Measurable], _ height: CGFloat) -> CGFloat? { 80 }
}

/// Layout as Compose's ui.layout and ui.node.
@MainActor
final class CompareLayoutTests: XCTestCase {
    private func run(_ body: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { try body($0) }
    }

    func testMeasuredSizeBeyondTheConstraints() throws {
        var sizes: [CGFloat] = []
        try run { t in
            try t.setContent {
                Layout(content: {
                    Box(Modifier.requiredWidth(200).height(10))
                    Box(Modifier.width(40).height(10))
                    Layout(measurePolicy: { scope, _, _ in scope.layout(150, 10) })
                }, measurePolicy: { scope, ms, _ in
                    let ps = ms.map { $0.measure(Constraints(maxW: 100, maxH: 100)) }
                    sizes = ps.flatMap { [$0.width, $0.measuredWidth] }
                    return scope.layout(100, 100) { _ in for p in ps { p.place(x: 0, y: 0) } }
                })
            }
            try t.waitForIdle()
            XCTAssertEqual(sizes, [100, 200, 40, 40, 100, 150])
        }
    }

    func testPlacedIsHeardWhilePlacing() throws {
        var first: CGFloat = -1, seen: CGFloat = -1
        try run { t in
            try t.setContent {
                Column {
                    Box(Modifier.size(20, 30).onPlaced { first = $0.size.height })
                    Box(Modifier.layout { m, c in
                        let p = m.measure(c)
                        return layout(p.width, p.height) { _ in seen = first; p.place(x: 0, y: 0) }
                    }.size(10, 10))
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(seen, 30)
        }
    }

    func testPositionsAreToldParentFirst() throws {
        var order: [String] = []
        try run { t in
            try t.setContent {
                Box(Modifier.size(100, 100).onGloballyPositioned { _ in order.append("parent") }) {
                    Box(Modifier.size(10, 10).onGloballyPositioned { _ in order.append("child") })
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(order, ["parent", "child"])
        }
    }

    func testPositionIsToldWhenAnAncestorChangesSize() throws {
        let height = mutableStateOf(CGFloat(100))
        var shown: [CGFloat] = []
        try run { t in
            try t.setContent {
                Box(Modifier.width(100).height(height.value).clipToBounds()) {
                    Box(Modifier.requiredSize(50, 80).onGloballyPositioned { shown.append($0.boundsInRoot(clipBounds: true).height) })
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(shown.count, 1)
            height.value = 40; try t.waitForIdle()
            XCTAssertEqual(shown.count, 2)
            XCTAssertEqual(shown.last, 40)
        }
    }

    func testIntrinsicsOfANodeAskWithoutMeasuringWhatIsInside() throws {
        let narrow = Padded(), wide = Padded()
        try run { t in
            try t.setContent {
                Column {
                    Box(Modifier.width(IntrinsicSize.Min).testTag("min").then(PaddedElement(node: narrow))) { Layout(measurePolicy: Words()) }
                    Box(Modifier.width(IntrinsicSize.Max).testTag("max").then(PaddedElement(node: wide))) { Layout(measurePolicy: Words()) }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("min").getBoundsInRoot().width, 50)
            XCTAssertEqual(try t.onNodeWithTag("max").getBoundsInRoot().width, 100)
        }
    }

    func testRemeasureNow() throws {
        let node = Padded()
        try run { t in
            try t.setContent { Box(Modifier.empty.then(PaddedElement(node: node)).size(10, 10)) }
            try t.waitForIdle()
            let before = node.measures
            node.remeasureSync()
            XCTAssertGreaterThan(node.measures, before)
        }
    }

    func testAPrecomposedSlotInUseStaysAndItsNodesAreFound() throws {
        let state = SubcomposeLayoutState()
        try run { t in
            try t.setContent {
                SubcomposeLayout(state: state) { scope, c in
                    let ps = scope.subcompose("a") { Box(Modifier.size(10, 10).testTag("a")) }.map { $0.measure(c) }
                    return scope.layout(10, 10) { _ in for p in ps { p.place(x: 0, y: 0) } }
                }
            }
            try t.waitForIdle()
            let handle = state.precompose("a") { Box(Modifier.size(10, 10).testTag("a")) }
            handle.dispose()
            try t.waitForIdle()
            try t.onNodeWithTag("a").assertIsDisplayed()
        }
    }

    func testACustomLayoutThatAsksWhereItIsIsPlacedAgainWhenItsRowMoves() throws {
        let state = LazyListState()
        var at: CGFloat = -1
        try run { t in
            try t.setContent {
                LazyColumn(Modifier.size(100, 200), state: state) { l in
                    l.items(count: 30) { i in
                        Box(Modifier.size(100, 50)) {
                            if i == 2 {
                                Layout(measurePolicy: { scope, _, _ in
                                    scope.layout(10, 10) { placement in at = placement.coordinates?.positionInRoot.y ?? -1 }
                                })
                            }
                        }
                    }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(at, 100)
            state.scrollBy(20); try t.waitForIdle()
            XCTAssertEqual(at, 80)
        }
    }

    // What a slot holds is measured on its own: the SubcomposeLayout only when that changes its size.
    func testAChangeInASlotStopsWhereTheSizeStays() throws {
        let inner = mutableStateOf(CGFloat(20))
        var runs = 0, measures = 0
        try run { t in
            try t.setContent {
                SubcomposeLayout { scope, c in
                    runs += 1
                    let ps = scope.subcompose("a") {
                        // The slot's own root: nothing between it and the SubcomposeLayout.
                        Box(Modifier.layout { m, _ in
                            measures += 1
                            let h = inner.value, p = m.measure(Constraints(minW: 10, maxW: 10, minH: h, maxH: h))
                            return layout(10, min(h, 40)) { _ in p.place(x: 0, y: 0) }
                        }.testTag("inner"))
                    }.map { $0.measure(Constraints(maxW: c.maxW, maxH: c.maxH)) }
                    return scope.layout(100, 100) { _ in for p in ps { p.place(x: 0, y: 0) } }
                }
            }
            try t.waitForIdle()
            var before = (runs, measures)
            inner.value = 40; try t.waitForIdle()
            XCTAssertEqual(runs, before.0 + 1, "the slot's root grew, so its layout measures again")
            before = (runs, measures)
            inner.value = 60; try t.waitForIdle()
            XCTAssertEqual(runs, before.0, "it kept its size")
            XCTAssertEqual(measures, before.1 + 1)
            XCTAssertEqual(try t.onNodeWithTag("inner").getBoundsInRoot().height, 60)
        }
    }

    func testAStateOnlySemanticsReadsInvalidatesThem() throws {
        let text = mutableStateOf("one")
        try run { t in
            try t.setContent { Box(Modifier.size(20, 20).testTag("s").semantics { $0.contentDescription = text.value }) }
            try t.waitForIdle()
            try t.onNodeWithTag("s").assertContentDescriptionEquals("one")
            LayoutNode.semanticsInvalidated = false
            text.value = "two"; Snapshot.sendApplyNotifications()
            XCTAssertTrue(LayoutNode.semanticsInvalidated, "before a frame, which tells an accessibility service and clears it")
        }
    }

    func testPaddingValuesWithStartAndEndMirror() throws {
        try run { t in
            try t.setContent {
                CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                    Box(Modifier.width(100).testTag("out").padding(PaddingValues(start: 10, end: 30))) { Box(Modifier.fillMaxWidth().height(10).testTag("in")) }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("in").getBoundsInRoot().width, 60)
            XCTAssertEqual(try t.onNodeWithTag("in").getBoundsInRoot().minX - t.onNodeWithTag("out").getBoundsInRoot().minX, 30, "start is on the right")
            XCTAssertEqual(PaddingValues(start: 10, end: 30).calculateLeftPadding(.rtl), 30)
            XCTAssertEqual(PaddingValues(left: 10, right: 30).calculateLeftPadding(.rtl), 10)
        }
    }

    func testAlignByInAFlowLine() throws {
        try run { t in
            try t.setContent {
                FlowRow {
                    Box(Modifier.size(20, 40).alignBy { _ in 30 }.testTag("a"))
                    Box(Modifier.size(20, 40).alignBy { $0.measuredHeight / 4 }.testTag("b"))
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("a").getBoundsInRoot().minY, 0)
            XCTAssertEqual(try t.onNodeWithTag("b").getBoundsInRoot().minY, 20)
        }
    }

    func testALazyListHandsOnTheAlignmentLinesOfItsItems() throws {
        try run { t in
            try t.setContent {
                Row {
                    Text("a", modifier: Modifier.alignByBaseline().testTag("a"))
                    LazyColumn(Modifier.size(50, 100).alignByBaseline()) { l in
                        l.items(count: 3) { _ in Box(Modifier.padding(top: 30)) { Text("b", modifier: Modifier.testTag("b")) } }
                    }
                }
            }
            try t.waitForIdle()
            let a = try t.onNodeWithTag("a").getBoundsInRoot().minY
            XCTAssertEqual(a, 30, accuracy: 1)
        }
    }

    func testRecalculatedInsetsCountOnlyWhatReaches() throws {
        try run { t in
            let insets = MutableWindowInsets(WindowInsets(top: 30))
            try t.setContent {
                Box(Modifier.fillMaxSize()) {
                    Box(Modifier.offset(x: 0, y: 20).size(50, 50).recalculateWindowInsets()) {
                        Box(Modifier.fillMaxSize().windowInsetsPadding(insets).testTag("in"))
                    }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("in").getBoundsInRoot().height, 40)
        }
    }
}

/// Arrangements of one's own, `alignBy` with a block and the sizes a flow layout answers.
@MainActor
final class CompareFoundationLayoutTests: XCTestCase {
    func testAnArrangementOfOnesOwnAndAlignByABlock() throws {
        let backwards = Arrangement { total, sizes, _ in
            var x = total
            return sizes.map { x -= $0; return x }
        }
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Row(Modifier.width(100), horizontalArrangement: backwards) {
                    Box(Modifier.size(20, 30).alignBy { $0.measuredHeight }.testTag("a"))
                    Box(Modifier.size(20, 20).alignBy { $0.measuredHeight / 2 }.testTag("b"))
                }
            }
            try t.waitForIdle()
            let a = try t.onNodeWithTag("a").getBoundsInRoot(), b = try t.onNodeWithTag("b").getBoundsInRoot()
            XCTAssertEqual([a.minX, b.minX], [80, 60])
            XCTAssertEqual([a.minY, b.minY], [0, 20])
        }
    }

    func testAFlowRowAnswersItsOwnIntrinsics() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Column {
                    FlowRow(Modifier.width(IntrinsicSize.Max).testTag("max"), horizontalArrangement: .spacedBy(10)) { for _ in 0..<3 { Box(Modifier.size(40, 10)) } }
                    FlowRow(Modifier.width(IntrinsicSize.Min).testTag("min"), maxLines: 1) { for _ in 0..<3 { Box(Modifier.size(40, 10)) } }
                    Row(Modifier.height(IntrinsicSize.Min)) {
                        FlowRow(Modifier.width(100).testTag("tall")) { for _ in 0..<3 { Box(Modifier.size(40, 10)) } }
                    }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("max").getBoundsInRoot().width, 140)
            XCTAssertEqual(try t.onNodeWithTag("min").getBoundsInRoot().width, 120)
            XCTAssertEqual(try t.onNodeWithTag("tall").getBoundsInRoot().height, 20)
        }
    }
}

/// Window insets as foundation-layout's.
@MainActor
final class CompareInsetsTests: XCTestCase {
    func testMutableInsetsSidesAndWhatIsConsumed() throws {
        let mine = MutableWindowInsets(WindowInsets(left: 10, right: 20))
        var consumed: [CGFloat] = []
        XCTAssertEqual(WindowInsets(left: 1, top: 2, right: 3, bottom: 4).only(.start + .top), WindowInsets(left: 1, top: 2))
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Box(Modifier.size(100, 50).windowInsetsPadding(mine)) {
                    Box(Modifier.fillMaxSize().testTag("in").onConsumedWindowInsetsChanged { consumed.append($0.left) })
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("in").getBoundsInRoot().width, 70)
            XCTAssertEqual(consumed.last, 10)
            mine.insets = WindowInsets(left: 30); try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("in").getBoundsInRoot().width, 70)
            XCTAssertEqual(try t.onNodeWithTag("in").getBoundsInRoot().minX, 30)
        }
    }
}

/// onSizeChanged as Compose's onRemeasured.
@MainActor
final class CompareRemeasuredTests: XCTestCase {
    func testSizeChangedIsHeardByWhatIsNotPlaced() throws {
        var sizes: [CGSize] = []
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Layout(content: { Box(Modifier.size(20, 10).onSizeChanged { sizes.append($0) }) }, measurePolicy: { scope, ms, c in
                    _ = ms[0].measure(Constraints(maxW: 100, maxH: 100))
                    return scope.layout(100, 100)
                })
            }
            try t.waitForIdle()
            XCTAssertEqual(sizes, [CGSize(width: 20, height: 10)])
        }
    }
}

/// placeWithLayer(GraphicsLayer).
@MainActor
final class CompareLayerPlacementTests: XCTestCase {
#if canImport(UIKit)
    func testPlacedWithAGraphicsLayerItDrawsThroughIt() throws {
        var layer: GraphicsLayer?
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                let l = rememberGraphicsLayer()
                layer = l
                l.alpha = 0.5
                l.translationX = 50
                Layout(Modifier.size(100, 100).testTag("host"), content: { Box(Modifier.size(50, 100).background(Color(0, 0, 1))) },
                       measurePolicy: { scope, ms, _ in
                    let p = ms[0].measure(Constraints(maxW: 100, maxH: 100))
                    return scope.layout(100, 100) { _ in p.placeWithLayer(x: 0, y: 0, layer: l) }
                })
            }
            let img = try t.onNodeWithTag("host").captureToImage()
            let left = try XCTUnwrap(layerPixel(img, 25, 50)), right = try XCTUnwrap(layerPixel(img, 75, 50))
            XCTAssertGreaterThan(left.r, 0.9)
            XCTAssertGreaterThan(right.r, 0.3); XCTAssertLessThan(right.r, 0.7)
            XCTAssertEqual(try XCTUnwrap(layer).size, CGSize(width: 50, height: 100))
        }
    }
#endif
}

#if canImport(UIKit)
private func layerPixel(_ img: UIImage, _ x: CGFloat, _ y: CGFloat) -> (r: CGFloat, g: CGFloat, b: CGFloat)? {
    guard let cg = img.cgImage else { return nil }
    var data = [UInt8](repeating: 0, count: 4)
    let ctx = CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let s = img.scale
    ctx.draw(cg, in: CGRect(x: -x * s, y: -(CGFloat(cg.height) - y * s), width: CGFloat(cg.width), height: CGFloat(cg.height)))
    return (CGFloat(data[0]) / 255, CGFloat(data[1]) / 255, CGFloat(data[2]) / 255)
}
#endif

/// MotionDurationScale per composition and per task.
@MainActor
final class CompareMotionScaleTests: XCTestCase {
    func testAScaleOfZeroInATaskOnlyEndsItsOwnAnimations() throws {
        let still = Animatable<CGFloat>(0, converter: .cgFloat), moving = Animatable<CGFloat>(0, converter: .cgFloat)
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                LaunchedEffect(true) { _ in
                    await MotionDurationScale.$override.withValue(0) { _ = await still.animateTo(100, animationSpec: .tween(durationMillis: 1000)) }
                }
                LaunchedEffect(true) { _ in _ = await moving.animateTo(100, animationSpec: .tween(durationMillis: 1000)) }
            }
            t.mainClock.advanceTimeBy(100)
            XCTAssertEqual(still.value, 100)
            XCTAssertLessThan(moving.value, 100)
        }
    }
}

/// Insets that are read while measuring.
@MainActor
final class CompareLazyInsetsTests: XCTestCase {
    func testAPaddingFollowsInsetsWithoutComposingAgain() throws {
        let state = mutableStateOf(CGFloat(10))
        var composed = 0
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                composed += 1
                let insets = WindowInsets.asking(["test"]) { WindowInsets(left: state.value) }.union(WindowInsets(top: 5))
                Box(Modifier.size(100, 100).windowInsetsPadding(insets)) { Box(Modifier.fillMaxSize().testTag("in")) }
            }
            try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("in").getBoundsInRoot().minX, 10)
            composed = 0
            state.value = 30
            try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("in").getBoundsInRoot().minX, 30)
            XCTAssertEqual(try t.onNodeWithTag("in").getBoundsInRoot().minY, 5)
            XCTAssertEqual(composed, 0)
        }
    }
}

/// onPlaced and isPlaced as MeasurePassDelegate has them.
@MainActor
final class ComparePlacedAgainTests: XCTestCase {
    func testOnPlacedIsToldAgainWhenTheParentPlacesAnUnmovedChild() throws {
        let again = mutableStateOf(0)
        var placed = 0
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Layout(content: { Box(Modifier.size(10, 10).onPlaced { _ in placed += 1 }) }, measurePolicy: { scope, ms, c in
                    let p = ms[0].measure(c)
                    return scope.layout(100, 100) { _ in _ = again.value; p.place(x: 0, y: 0) }
                })
            }
            try t.waitForIdle()
            let first = placed
            again.value = 1
            try t.waitForIdle()
            XCTAssertEqual(placed, first + 1)
        }
    }
}

/// The measure scope is a Density.
@MainActor
final class CompareScopeDensityTests: XCTestCase {
    func testTheMeasureScopeHasTheFontScaleOfTheNode() throws {
        var seen: [CGFloat] = []
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            try t.setContent {
                CompositionLocalProvider(LocalDensity.provides(Density(density: 2, fontScale: 1.5))) {
                    Layout(measurePolicy: { scope, _, _ in
                        seen = [scope.fontScale, scope.toDp(TextUnit.sp(10)), scope.toPx(CGFloat(10)) / scope.density]
                        return scope.layout(10, 10)
                    })
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(seen[0], 1.5)
            XCTAssertEqual(seen[1], 15, accuracy: 0.01)
            XCTAssertEqual(seen[2], 10, accuracy: 0.01)
        }
    }
}

extension CompareLayoutTests {
    // Placed again after being left out: what is inside hears onPlaced again.
    func testDescendantsAreToldOnPlacedAgain() throws {
        let shown = mutableStateOf(true)
        var told = 0
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                Layout(content: {
                    Box(Modifier.size(40, 40)) { Box(Modifier.size(10, 10).onPlaced { _ in told += 1 }) {} }
                }) { measurables, constraints in
                    let p = measurables[0].measure(constraints.copy(minWidth: 0, minHeight: 0))
                    return layout(100, 100) { _ in if shown.value { p.place(x: 0, y: 0) } }
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(told, 1)
            shown.value = false; try t.waitForIdle()
            shown.value = true; try t.waitForIdle()
            XCTAssertEqual(told, 2)
        }
    }

    // modifierLocalMapOf / providedValues.
    func testAModifierLocalNodeProvidesFromTheStart() {
        let local = modifierLocalOf { 1 }
        let provider = ProvidesSeven(local)
        XCTAssertEqual(provider.provided(ObjectIdentifier(local)) as? Int, 7)
        provider.provide(local, 9)
        XCTAssertEqual(provider.provided(ObjectIdentifier(local)) as? Int, 9)
    }
}

private final class ProvidesSeven: ModifierNode, ModifierLocalModifierNode {
    var providedLocals: [ObjectIdentifier: Any] = [:]
    let providedValues: ModifierLocalMap
    init(_ local: ProvidableModifierLocal<Int>) { providedValues = modifierLocalMapOf(local.to(7)); super.init() }
}
