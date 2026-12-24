import XCTest
@testable import SwiftMultiplatform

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
            shown.value = false; try t.waitForIdle()
            try t.onNodeWithText("first").assertDoesNotExist()
            try t.onNodeWithText("second").assertExists()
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
