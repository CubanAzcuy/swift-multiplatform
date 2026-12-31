import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

final class CompareMaterialLayoutTests: XCTestCase {
    func testSpacedByNeverStartsBeforeZeroWhenItemsOverflow() {
        XCTAssertEqual(Arrangement.spacedBy(10, alignment: HAlign.end).arrange(100, [60, 60]), [0, 40])
        XCTAssertEqual(Arrangement.spacedBy(10, alignment: HAlign.center).arrange(100, [60, 60]), [0, 40])
        XCTAssertEqual(Arrangement.spacedBy(10, alignment: HAlign.end).arrange(100, [20, 20]), [50, 80])
    }

    func testSpaceBetweenOverlapsWhatDoesNotFit() {
        XCTAssertEqual(Arrangement.spaceBetween.arrange(100, [60, 60]), [0, 40])
        XCTAssertEqual(Arrangement.spaceEvenly.arrange(100, [65, 65]), [-10, 45])
    }

    func testPaddingValuesSides() {
        let a = EdgeInsets(left: 4, top: 1, right: 2, bottom: 3)
        XCTAssertEqual(a.calculateStartPadding(.rtl), 2)
        XCTAssertEqual(a.calculateEndPadding(.rtl), 4)
        XCTAssertEqual(a + a, EdgeInsets(left: 8, top: 2, right: 4, bottom: 6))
        XCTAssertEqual(a - EdgeInsets(all: 2), EdgeInsets(left: 2, top: 0, right: 0, bottom: 1))
    }

    @MainActor func testAnInvisibleChildKeepsItsRoom() throws {
        let shown = mutableStateOf(true)
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                Column {
                    Box(Modifier.empty.visible(shown.value)) { Text("first") }
                    Text("second")
                }
            }
            try t.onNodeWithText("first").assertExists()
            let before = try t.onNodeWithText("second").getBoundsInRoot()
            XCTAssertGreaterThan(before.minY, 0)
            shown.value = false; try t.waitForIdle()
            try t.onNodeWithText("first").assertDoesNotExist()
            XCTAssertEqual(try t.onNodeWithText("second").getBoundsInRoot(), before, "the room is kept")
        }
    }
}

final class CompareMaterialShapeTests: XCTestCase {
    func testAGenericShapeIsClosed() {
        let shape = GenericShape { path, size, _ in path.moveTo(0, 0); path.lineTo(size.width, 0); path.lineTo(size.width, size.height) }
        guard case .generic(let path) = shape.createOutline(size: CGSize(width: 10, height: 10)) else { return XCTFail("generic") }
        var closed = false
        path.cgPath.applyWithBlock { if $0.pointee.type == .closeSubpath { closed = true } }
        XCTAssertTrue(closed)
    }
}

/// Where the node tagged "it" ends up in a 100x100 box, in the given direction.
@MainActor private func placed(_ direction: LayoutDirection = .ltr, _ content: @escaping () -> Void) throws -> CGRect {
    var bounds = CGRect.zero
    try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
        try t.setContent {
            CompositionLocalProvider(LocalLayoutDirection.provides(direction)) {
                Box(Modifier.empty.size(100)) { content() }
            }
        }
        try t.waitForIdle()
        let outer = try t.onNodeWithTag("it").getUnclippedBoundsInRoot()
        bounds = outer
    }
    return bounds
}

final class CompareMaterialOffsetTests: XCTestCase {
    @MainActor func testALambdaOffsetIsMirroredAndAnAbsoluteOneIsNot() throws {
        let still = try placed(.rtl) { Box(Modifier.empty.testTag("it").size(20)) }
        let relative = try placed(.rtl) { Box(Modifier.empty.offset { CGPoint(x: 10, y: 0) }.testTag("it").size(20)) }
        let absolute = try placed(.rtl) { Box(Modifier.empty.absoluteOffset { CGPoint(x: 10, y: 0) }.testTag("it").size(20)) }
        XCTAssertEqual(relative.minX, still.minX - 10)
        XCTAssertEqual(absolute.minX, still.minX + 10)
    }
}

final class CompareMaterialArrangementTests: XCTestCase {
    @MainActor func testAnAbsoluteArrangementIsNotMirrored() throws {
        let relative = try placed(.rtl) { Row(Modifier.empty.fillMaxWidth()) { Box(Modifier.empty.testTag("it").size(20)) } }
        let absolute = try placed(.rtl) { Row(Modifier.empty.fillMaxWidth(), horizontalArrangement: Arrangement.Absolute.left) { Box(Modifier.empty.testTag("it").size(20)) } }
        XCTAssertEqual(relative.minX - absolute.minX, 80)
    }
}

final class CompareMaterialCornerTests: XCTestCase {
    func testOnlyASideThatDoesNotFitIsScaledDown() {
        let size = CGSize(width: 100, height: 100)
        XCTAssertEqual(RoundedCornerShape(topStart: 80).radii(for: size), SIMD4<Float>(80, 0, 0, 0))
        XCTAssertEqual(RoundedCornerShape(topStart: 80, bottomStart: 80).radii(for: size), SIMD4<Float>(50, 0, 0, 50))
        XCTAssertEqual(CutCornerShape(topStart: 80).radii(for: size), SIMD4<Float>(-80, 0, 0, 0))
    }
}

final class CompareMaterialIntrinsicTests: XCTestCase {
    @MainActor func testAnAspectRatioAsksNothingOfItsContentOnceTheOtherSideIsKnown() throws {
        let r = try placed { Box(Modifier.empty.height(0).width(IntrinsicSize.Max).testTag("it").aspectRatio(2)) { Box(Modifier.empty.size(30)) } }
        XCTAssertEqual(r.width, 0)
    }
}

final class CompareMaterialAlignmentLineTests: XCTestCase {
    @MainActor func testContentWithoutTheLineIsPaddedFromItsTopAndKeptWithinTheParent() throws {
        let padded = try placed { Box(Modifier.empty.paddingFrom(FirstBaseline, before: 30)) { Box(Modifier.empty.testTag("it").size(20)) } }
        let outer = try placed { Box(Modifier.empty.testTag("it").size(20)) }
        XCTAssertEqual(padded.minY - outer.minY, 30)
        let clamped = try placed { Box(Modifier.empty.paddingFrom(FirstBaseline, before: 200)) { Box(Modifier.empty.testTag("it").size(20)) } }
        XCTAssertEqual(clamped.minY - outer.minY, 80)
    }

    @MainActor func testOnlyAfterPlacesTheContentAtTheEndOfAMinimumSize() throws {
        let it = try placed { Box(Modifier.empty.heightIn(min: 60).paddingFrom(LastBaseline, after: 30), propagateMinConstraints: true) { Box(Modifier.empty.testTag("it").size(20)) } }
        let outer = try placed { Box(Modifier.empty.testTag("it").size(20)) }
        XCTAssertEqual(it.minY - outer.minY, 30)
    }
}

final class CompareMaterialRequiredIntrinsicTests: XCTestCase {
    @MainActor func testARequiredIntrinsicWidthWiderThanTheParentIsCentred() throws {
        let outer = try placed { Box(Modifier.empty.testTag("it").size(20)) }
        let wide = try placed { Box(Modifier.empty.requiredWidth(IntrinsicSize.Max)) { Box(Modifier.empty.testTag("it").size(140, 20)) } }
        XCTAssertEqual(wide.minX - outer.minX, -20)
    }
}

final class CompareMaterialSizeTests: XCTestCase {
    @MainActor func testARequiredBoundCoercesTheSideThatIsNotGiven() throws {
        let atLeast = try placed { Box(Modifier.empty.requiredWidthIn(min: 140).testTag("it").height(10)) }
        XCTAssertEqual(atLeast.width, 140)
        let atMost = try placed { Box(Modifier.empty.size(100).requiredWidthIn(max: 50).testTag("it")) }
        XCTAssertEqual(atMost.width, 50)
        let crossed = try placed { Box(Modifier.empty.widthIn(min: 80, max: 40).testTag("it").height(10)) }
        XCTAssertEqual(crossed.width, 40)
    }

    @MainActor func testWrapContentStartIsOnTheRightInRightToLeft() throws {
        let it = try placed(.rtl) { Box(Modifier.empty.size(100).wrapContentSize(.topStart).testTag("it").size(20)) }
        let left = try placed(.rtl) { Box(Modifier.empty.absoluteOffset(x: 0, y: 0).testTag("it").size(100)) }
        XCTAssertEqual(it.minX - left.minX, 80)
    }
}

final class CompareMaterialColumnAlignByTests: XCTestCase {
    @MainActor func testAColumnLinesUpItsVerticalAlignmentLines() throws {
        let line = VerticalAlignmentLine(merger: { min($0, $1) })
        func at(_ x: CGFloat) -> Modifier {
            Modifier.empty.layout { m, c in
                let p = m.measure(c)
                return layout(p.width, p.height, alignmentLines: [line: x]) { _ in p.place(x: 0, y: 0) }
            }.alignBy(line)
        }
        let first = try placed { Column { Box(at(30).size(40, 10)); Box(Modifier.empty.testTag("it").then(at(10)).size(20, 10)) } }
        let outer = try placed { Box(Modifier.empty.testTag("it").size(20)) }
        XCTAssertEqual(first.minX - outer.minX, 20)
    }
}

final class CompareMaterialBoxWithConstraintsTests: XCTestCase {
    @MainActor func testChildrenAlignThemselves() throws {
        let it = try placed { BoxWithConstraints(Modifier.empty.size(100)) { _ in Box(Modifier.empty.align(.bottomEnd).testTag("it").size(20)) } }
        let outer = try placed { Box(Modifier.empty.testTag("it").size(20)) }
        XCTAssertEqual(it.minX - outer.minX, 80)
        XCTAssertEqual(it.minY - outer.minY, 80)
    }
}

final class CompareMaterialWeightTests: XCTestCase {
    @MainActor func testWithNoMaximumTheMinimumIsShared() throws {
        let it = try placed { Row(Modifier.empty.horizontalScroll(rememberScrollState()).widthIn(min: 90)) {
            Box(Modifier.empty.weight(1).height(10).testTag("it"))
            Box(Modifier.empty.size(30, 10))
        } }
        XCTAssertEqual(it.width, 60)
    }
}

final class CompareMaterialFlowTests: XCTestCase {
    @MainActor func testAFlowRowChildAlignsItself() throws {
        let it = try placed { FlowRow { Box(Modifier.empty.size(20, 60)); Box(Modifier.empty.size(20).align(.bottomStart).testTag("it")) } }
        let first = try placed { FlowRow { Box(Modifier.empty.size(20).testTag("it")) } }
        XCTAssertEqual(it.minY - first.minY, 40)
    }

    @MainActor func testEveryComposableOfAContextualIndexWrapsOnItsOwn() throws {
        let it = try placed { ContextualFlowRow(itemCount: 1) { _, _ in
            Box(Modifier.empty.size(60, 10))
            Box(Modifier.empty.size(60, 10).testTag("it"))
        } }
        let first = try placed { FlowRow { Box(Modifier.empty.size(60, 10).testTag("it")) } }
        XCTAssertEqual(it.minX, first.minX)
        XCTAssertEqual(it.minY - first.minY, 10)
    }
}

/// Where the nodes tagged "0", "1", ... are, from the corner of a 100x100 box.
@MainActor private func frames(_ count: Int, _ content: @escaping () -> Void) throws -> [CGRect] {
    var result: [CGRect] = []
    try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
        try t.setContent { Box(Modifier.empty.size(100).testTag("box")) { content() } }
        try t.waitForIdle()
        let origin = try t.onNodeWithTag("box").getUnclippedBoundsInRoot().origin
        for i in 0..<count {
            result.append(try t.onNodeWithTag("\(i)").getUnclippedBoundsInRoot().offsetBy(dx: -origin.x, dy: -origin.y))
        }
    }
    return result
}

@MainActor private func item(_ i: Int, _ width: CGFloat, _ height: CGFloat = 10, _ modifier: Modifier = .empty) {
    Box(modifier.size(width, height).testTag("\(i)"))
}

final class CompareFlexBoxTests: XCTestCase {
    @MainActor func testWrapsWithGaps() throws {
        let f = try frames(3) {
            FlexBox(config: FlexBoxConfig { $0.wrap(.wrap); $0.gap(row: 5, column: 10) }) { item(0, 45); item(1, 45); item(2, 45) }
        }
        XCTAssertEqual(f.map(\.origin), [CGPoint(x: 0, y: 0), CGPoint(x: 55, y: 0), CGPoint(x: 0, y: 15)])
    }

    @MainActor func testGrowSharesTheSpaceByItsFactors() throws {
        let f = try frames(2) {
            FlexBox {
                Box(Modifier.empty.flex { $0.grow(1); $0.basis(10) }.height(10).testTag("0"))
                Box(Modifier.empty.flex { $0.grow(3); $0.basis(10) }.height(10).testTag("1"))
            }
        }
        XCTAssertEqual(f.map(\.width), [30, 70])
        XCTAssertEqual(f[1].minX, 30)
    }

    @MainActor func testShrinkIsWeightedByBasis() throws {
        let f = try frames(2) {
            FlexBox {
                Box(Modifier.empty.flex { $0.basis(90) }.height(10).testTag("0"))
                Box(Modifier.empty.flex { $0.basis(fraction: 0.3) }.height(10).testTag("1"))
            }
        }
        XCTAssertEqual(f.map(\.width), [75, 25])
    }

    @MainActor func testJustifyAlignAndOrder() throws {
        let f = try frames(2) {
            FlexBox(Modifier.empty.size(100, 40),
                    config: FlexBoxConfig { $0.justifyContent(.spaceBetween); $0.alignItems(.center) }) {
                item(0, 20, 10, .flex { $0.order(1) })
                item(1, 30, 20, .flex { $0.alignSelf(.end) })
            }
        }
        XCTAssertEqual(f[1].origin, CGPoint(x: 0, y: 20))
        XCTAssertEqual(f[0].origin, CGPoint(x: 80, y: 15))
    }

    @MainActor func testAColumnReversedStartsAtTheBottom() throws {
        let f = try frames(2) {
            FlexBox(Modifier.empty.size(100), config: FlexBoxConfig { $0.direction(.columnReverse); $0.alignItems(.stretch) }) {
                item(0, 20)
                Box(Modifier.empty.height(30).testTag("1"))
            }
        }
        XCTAssertEqual(f[0].minY, 90)
        XCTAssertEqual(f[1], CGRect(x: 0, y: 60, width: 100, height: 30))
    }
}

@MainActor private func cell(_ i: Int, _ modifier: Modifier = .empty) { Box(modifier.fillMaxSize().testTag("\(i)")) }

final class CompareGridTests: XCTestCase {
    @MainActor func testFixedFractionAndFrTracksWithGaps() throws {
        let f = try frames(3) {
            Grid(config: { $0.columns(.Fixed(20), .Percentage(0.5), .Flex(1.fr)); $0.row(10); $0.columnGap(10) }) { cell(0); cell(1); cell(2) }
        }
        XCTAssertEqual(f.map(\.minX), [0, 30, 80])
        XCTAssertEqual(f.map(\.width), [20, 40, 20])
    }

    @MainActor func testFrRowsShareByWeight() throws {
        let f = try frames(2) { Grid(config: { $0.column(10); $0.row(1.fr); $0.row(3.fr) }) { cell(0); cell(1) } }
        XCTAssertEqual(f.map(\.height), [25, 75])
        XCTAssertEqual(f[1].minY, 25)
    }

    @MainActor func testAutoTracksTakeTheirContent() throws {
        let f = try frames(2) { Grid(config: { $0.column(.Auto); $0.column(.Auto) }) { item(0, 20); item(1, 30) } }
        XCTAssertEqual(f.map(\.minX), [0, 20])
        XCTAssertEqual(f.map(\.width), [20, 30])
    }

    @MainActor func testSpansWrapAndTheNextItemFollows() throws {
        let f = try frames(3) {
            Grid(config: { g in (0..<3).forEach { _ in g.column(20) }; g.row(10); g.row(10) }) {
                cell(0, .gridItem(columnSpan: 2))
                cell(1, .gridItem(columnSpan: 2))
                cell(2)
            }
        }
        XCTAssertEqual(f.map(\.origin), [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 10), CGPoint(x: 40, y: 10)])
        XCTAssertEqual(f[1].width, 40)
    }

    @MainActor func testNamedAreasNegativeIndexesAndColumnFlow() throws {
        let f = try frames(4) {
            Grid(config: { g in
                (0..<3).forEach { _ in g.column(20) }; g.row(10); g.row(10); g.flow = .column
                g.area("side", rows: 1...2, columns: 1...1)
            }) {
                cell(0, .gridItem(areaId: "side"))
                cell(1, .gridItem(row: -1, column: -1))
                cell(2)
                cell(3)
            }
        }
        XCTAssertEqual(f[0], CGRect(x: 0, y: 0, width: 20, height: 20))
        XCTAssertEqual(f[1].origin, CGPoint(x: 40, y: 10))
        XCTAssertEqual(f[2].origin, CGPoint(x: 20, y: 0))
        XCTAssertEqual(f[3].origin, CGPoint(x: 20, y: 10))
    }
}

#if os(Android) || os(Linux)
/// A page of two columns takes the room of the status bar once, around both; a bar inside a scaffold in it takes none again.
final class ScaffoldInsetsTests: XCTestCase {
    @MainActor private func titleTop(_ around: @escaping () -> Modifier, then change: (() -> Void)? = nil) throws -> CGFloat {
        var top: CGFloat = -1
        try runComposeUiTest(size: CGSize(width: 600, height: 400)) { t in
            try t.setContent {
                Box(Modifier.empty.fillMaxSize().then(around())) {
                    Row(Modifier.empty.fillMaxSize()) {
                        Box(Modifier.empty.width(320).fillMaxHeight()) {
                            Scaffold(topBar: {
                                TopAppBar(title: { Box(Modifier.empty.size(20).testTag("title")) }, windowInsets: WindowInsets(top: 40))
                            }) { _ in Box(Modifier.empty.fillMaxSize()) }
                        }
                    }
                }
            }
            try t.waitForIdle()
            change?()
            try t.waitForIdle()
            top = try t.onNodeWithTag("title").getUnclippedBoundsInRoot().minY
        }
        return top
    }

    @MainActor func testATopBarInAScaffoldLeavesOutWhatIsTakenAround() throws {
        let free = try titleTop { .empty }
        // Consumed only: the bar is 40 further up. Padded: the same, and the page starts 40 lower.
        XCTAssertEqual(try titleTop { Modifier.empty.consumeWindowInsets(WindowInsets(top: 40)) }, free - 40, accuracy: 1)
        XCTAssertEqual(try titleTop { Modifier.empty.windowInsetsPadding(WindowInsets(top: 40)) }, free, accuracy: 1)
    }

    /// The system tells its bars after the first frame.
    @MainActor func testATopBarInAScaffoldHearsOfItLater() throws {
        let free = try titleTop { .empty }, taken = MutableWindowInsets()
        XCTAssertEqual(try titleTop({ Modifier.empty.windowInsetsPadding(taken) }, then: { taken.insets = WindowInsets(top: 40) }), free, accuracy: 1)
    }
}
#endif
