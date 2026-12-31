import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// The approach pass and lookahead coordinates as in Compose 1.13.1 (LookaheadScopeTest).
@MainActor
final class CompareLookaheadTests: XCTestCase {
    private struct Halfway: ModifierNodeElement {
        let moving: MutableState<Bool>
        static func == (a: Self, b: Self) -> Bool { a.moving === b.moving }
        func create() -> Node { Node(moving) }
        func update(_ n: Node) {}
        final class Node: ModifierNode, ApproachLayoutModifierNode {
            let moving: MutableState<Bool>; var seen: CGSize = .zero
            init(_ m: MutableState<Bool>) { moving = m }
            func isMeasurementApproachInProgress(_ s: CGSize) -> Bool { moving.value }
            func approachMeasure(_ scope: ApproachMeasureScope, _ m: Measurable, _ c: Constraints) -> MeasureResult {
                seen = scope.lookaheadSize
                let p = m.measure(.fixed(width: scope.lookaheadSize.width / 2, height: scope.lookaheadSize.height / 2))
                return scope.layout(p.width, p.height) { _ in p.place(x: 0, y: 0) }
            }
        }
    }

    func testANodeApproachesAndArrives() throws {
        let moving = mutableStateOf(true)
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            t.mainClock.autoAdvance = false
            var size = CGSize.zero
            try t.setContent { LookaheadScope { _ in Box(Modifier.empty.then(Halfway(moving: moving)).size(80, 40).onSizeChanged { size = $0 }) {} } }
            t.mainClock.advanceTimeBy(32)
            XCTAssertEqual(size, CGSize(width: 40, height: 20))
            moving.value = false; t.mainClock.advanceTimeBy(32)
            XCTAssertEqual(size, CGSize(width: 80, height: 40), "measured as the lookahead did, whatever approachMeasure asks for")
        }
    }

    func testLookaheadCoordinatesTellTheEnd() throws {
        let right = mutableStateOf(false)
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            var now: CGFloat = -1, end: CGFloat = -1
            try t.setContent { LookaheadScope { scope in
                Box(Modifier.empty.fillMaxSize()) {
                    Box(Modifier.empty.offset(x: right.value ? 200 : 0, y: 0).animateBounds(scope).size(20, 20).onGloballyPositioned { c in
                        now = c.positionInRoot.x; end = scope.toLookaheadCoordinates(c).positionInRoot.x
                    }) {}
                }
            } }
            XCTAssertEqual(now, 0); XCTAssertEqual(end, 0)
            t.mainClock.autoAdvance = false
            right.value = true; t.mainClock.advanceTimeBy(80)
            XCTAssertGreaterThan(now, 0); XCTAssertLessThan(now, 190); XCTAssertEqual(end, 200)
            t.mainClock.autoAdvance = true; try t.waitForIdle()
            XCTAssertEqual(now, 200, accuracy: 0.5)
        }
    }

    func testALayoutKnowsItLooksAhead() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            var seen: Set<Bool> = []
            try t.setContent { LookaheadScope { scope in
                Box(Modifier.empty.animateBounds(scope)) { Layout(content: {}) { s, _, _ in seen.insert(s.isLookingAhead); return s.layout(10, 10) } }
            } }
            XCTAssertEqual(seen, [true, false])
        }
    }

    func testPlacementApproachIsAskedWithTheEnd() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            var asked: CGFloat?
            try t.setContent { LookaheadScope { scope in
                Box(Modifier.empty.offset(x: 30, y: 0).approachLayout(isMeasurementApproachInProgress: { _ in false }, isPlacementApproachInProgress: { s, c in
                    asked = scope.lookaheadScopeCoordinates(s).localPositionOf(c, .zero).x; return false
                }) { s, m, c in let p = m.measure(c); return s.layout(p.width, p.height) { _ in p.place(x: 5, y: 0) } }.size(20, 20)) {}
            } }
            XCTAssertEqual(asked, 30)
        }
    }

    /// Each pass keeps its own results: a lookahead run for something else measures neither pass again.
    func testACleanNodeOnTheWayToAnApproachIsNotMeasuredAgain() throws {
        let width = mutableStateOf(CGFloat(10))
        var looked = 0, approached = 0
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent { LookaheadScope { scope in
                Column {
                    Layout(content: { Box(Modifier.empty.animateBounds(scope).size(20, 20)) }) { s, ms, c in
                        if s.isLookingAhead { looked += 1 } else { approached += 1 }
                        let p = ms[0].measure(c)
                        return s.layout(p.width, p.height) { _ in p.place(x: 0, y: 0) }
                    }
                    Layout(content: {}) { s, _, _ in s.layout(width.value, 10) }
                }
            } }
            try t.waitForIdle()
            looked = 0; approached = 0
            width.value = 30; try t.waitForIdle()
            XCTAssertEqual(looked, 0); XCTAssertEqual(approached, 0)
        }
    }

    /// A state only the approach pass reads doesn't run the lookahead again.
    func testAReadOfTheApproachPassAsksForTheApproachPassOnly() throws {
        let gap = mutableStateOf(CGFloat(0))
        var looked = 0, size = CGSize.zero
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            t.mainClock.autoAdvance = false
            try t.setContent { LookaheadScope { _ in
                Box(Modifier.empty.onSizeChanged { size = $0 }.approachLayout(isMeasurementApproachInProgress: { _ in true }) { s, m, c in
                    let p = m.measure(c)
                    return s.layout(p.width + gap.value, p.height) { _ in p.place(x: 0, y: 0) }
                }.size(20, 20)) {
                    Layout(content: {}) { s, _, _ in if s.isLookingAhead { looked += 1 }; return s.layout(10, 10) }
                }
            } }
            t.mainClock.advanceTimeBy(32)
            looked = 0
            gap.value = 5; t.mainClock.advanceTimeBy(32)
            XCTAssertEqual(size.width, 25)
            XCTAssertEqual(looked, 0)
        }
    }

    /// A scope inside another is part of it: what approaches by the outer one is recorded there.
    func testAScopeInsideAScopeIsPartOfTheOuterOne() throws {
        let right = mutableStateOf(false)
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            var now: CGFloat = -1, end: CGFloat = -1
            try t.setContent { LookaheadScope { outer in
                Box(Modifier.empty.fillMaxSize()) {
                    LookaheadScope { _ in
                        Box(Modifier.empty.offset(x: right.value ? 200 : 0, y: 0).animateBounds(outer).size(20, 20).onGloballyPositioned { c in
                            now = c.positionInRoot.x; end = outer.toLookaheadCoordinates(c).positionInRoot.x
                        }) {}
                    }
                }
            } }
            t.mainClock.autoAdvance = false
            right.value = true; t.mainClock.advanceTimeBy(80)
            XCTAssertGreaterThan(now, 0); XCTAssertLessThan(now, 190); XCTAssertEqual(end, 200)
            t.mainClock.autoAdvance = true; try t.waitForIdle()
            XCTAssertEqual(now, 200, accuracy: 0.5)
        }
    }

    func testANodeOutsideAScopeKeepsNothingOfTheLookahead() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent { Box(Modifier.empty.size(20, 20).testTag("plain")) }
            try t.waitForIdle()
            let node = try XCTUnwrap(t.onNodeWithTag("plain").fetchSemanticsNode().node.layoutNode)
            XCTAssertNil(node.look)
        }
    }
}
