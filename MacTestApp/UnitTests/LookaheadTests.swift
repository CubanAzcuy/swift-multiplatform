import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// LookaheadScope: a real lookahead pass; animateBounds / approachLayout animate toward its targets.
@MainActor
final class LookaheadTests: XCTestCase {
    private func x(_ t: ComposeUiTest, _ tag: String) throws -> CGRect {
        try t.onNodeWithTag(tag).fetchSemanticsNode().boundsInRoot
    }

    /// Compose: B's target is its *lookahead* position (after A's final width). With a fast spring B gets
    /// there while A (slow spring) is still growing, so B sits past A's animated edge; a pass without
    /// lookahead can only chase A's current edge.
    func testSiblingAnimatesToLookaheadPosition() throws {
        let wide = mutableStateOf(false)
        try runComposeUiTest(size: CGSize(width: 400, height: 100)) { t in
            try t.setContent {
                LookaheadScope { scope in
                    Row {
                        Box(Modifier.animateBounds(scope, boundsTransform: BoundsTransform(stiffness: 50)).width(wide.value ? 140 : 40).height(20).testTag("a"))
                        Box(Modifier.animateBounds(scope, boundsTransform: BoundsTransform(stiffness: 4000)).size(20, 20).testTag("b"))
                    }
                }
            }
            XCTAssertEqual(try x(t, "b").minX, 40, accuracy: 0.5)
            t.mainClock.autoAdvance = false
            wide.value = true
            t.mainClock.advanceTimeBy(16)
            t.mainClock.advanceTimeBy(48)
            let a = try x(t, "a"), b = try x(t, "b")
            XCTAssertGreaterThan(a.width, 41); XCTAssertLessThan(a.width, 135, "A's width animates")
            XCTAssertGreaterThan(b.minX, a.width + 20, "B springs to the lookahead position (140), past A's animated edge")
            let node = try XCTUnwrap(t.onNodeWithTag("b").fetchSemanticsNode().node.layoutNode)
            XCTAssertEqual(node.lookaheadPosition?.x ?? -1, 140, accuracy: 0.5, "lookahead position is the final one")
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(try x(t, "a").width, 140, accuracy: 0.5)
            XCTAssertEqual(try x(t, "b").minX, 140, accuracy: 0.5)
        }
    }

    /// The scope is no layout of its own: a Column has what is in it as its own children, with their weight and alignment.
    func testAScopeInAColumnIsNoLayout() throws {
        let tall = mutableStateOf(false)
        try runComposeUiTest(size: CGSize(width: 100, height: 300)) { t in
            try t.setContent {
                Column(Modifier.size(100, 300)) {
                    Box(Modifier.size(10, tall.value ? 60 : 20).testTag("above"))
                    LookaheadScope { scope in
                        Box(Modifier.size(30, 40).testTag("a"))
                        Box(Modifier.size(30, 20).align(.topEnd).testTag("b"))
                        LookaheadScope { _ in Box(Modifier.animateBounds(scope).weight(1).width(10).testTag("c")) }
                    }
                    Box(Modifier.size(10, 50).testTag("below"))
                }
            }
            XCTAssertEqual(try x(t, "a"), CGRect(x: 0, y: 20, width: 30, height: 40))
            XCTAssertEqual(try x(t, "b"), CGRect(x: 70, y: 60, width: 30, height: 20))
            XCTAssertEqual(try x(t, "c"), CGRect(x: 0, y: 80, width: 10, height: 170))
            XCTAssertEqual(try x(t, "below").minY, 250, accuracy: 0.5)
            // The bounds of the one that animates go from one to the other; the others are there at once.
            t.mainClock.autoAdvance = false
            tall.value = true
            t.mainClock.advanceTimeBy(16)
            t.mainClock.advanceTimeBy(64)
            XCTAssertEqual(try x(t, "b").minY, 100, accuracy: 0.5)
            let c = try x(t, "c")
            XCTAssertGreaterThan(c.minY, 81); XCTAssertLessThan(c.minY, 119)
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(try x(t, "c"), CGRect(x: 0, y: 120, width: 10, height: 130))
        }
    }

    /// Google's nestedVirtualNodeFromLookaheadScope.
    func testNestedVirtualNodeFromLookaheadScope() throws {
        let small = mutableStateOf(true)
        try runComposeUiTest(size: CGSize(width: 400, height: 400)) { t in
            try t.setContent {
                Box {
                    LookaheadScope { _ in
                        LookaheadScope { _ in
                            Box(Modifier.offset(x: small.value ? 0 : 80, y: small.value ? 0 : 30).size(small.value ? 20 : 50).testTag("1"))
                        }
                        Box(Modifier.offset(x: small.value ? 50 : 60, y: small.value ? 100 : 170).size(small.value ? 60 : 120).testTag("2"))
                    }
                }
            }
            XCTAssertEqual(try x(t, "1"), CGRect(x: 0, y: 0, width: 20, height: 20))
            XCTAssertEqual(try x(t, "2"), CGRect(x: 50, y: 100, width: 60, height: 60))
            small.value = false
            try t.waitForIdle()
            XCTAssertEqual(try x(t, "1"), CGRect(x: 80, y: 30, width: 50, height: 50))
            XCTAssertEqual(try x(t, "2"), CGRect(x: 60, y: 170, width: 120, height: 120))
        }
    }

    func testApproachLayoutSeesLookaheadSize() throws {
        let big = mutableStateOf(false)
        var seen: [CGSize] = []
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                LookaheadScope { _ in
                    Box(Modifier.approachLayout(isMeasurementApproachInProgress: { $0.width != 10 && seen.count < 3 }) { scope, m, c in
                        seen.append(scope.lookaheadSize)
                        let p = m.measure(Constraints.fixed(width: 10, height: 10))
                        return scope.layout(p.width, p.height) { _ in p.place(x: 0, y: 0) }
                    }.size(big.value ? 120 : 60, 30).testTag("box"))
                }
            }
            seen.removeAll()
            t.mainClock.autoAdvance = false
            big.value = true
            t.mainClock.advanceTimeBy(16)
            XCTAssertEqual(seen.first, CGSize(width: 120, height: 30), "the approach measure sees the new lookahead size")
            XCTAssertEqual(try x(t, "box").width, 10, accuracy: 0.5, "while in progress, the approach size is used")
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(try x(t, "box").width, 120, accuracy: 0.5, "done: measured normally")
        }
    }

    /// Moving the whole scope doesn't animate (positions are in lookahead scope coordinates).
    func testMovingScopeDoesNotAnimate() throws {
        let down = mutableStateOf(false)
        try runComposeUiTest(size: CGSize(width: 200, height: 300)) { t in
            try t.setContent {
                Box(Modifier.offset(x: 0, y: down.value ? 100 : 0)) {
                    LookaheadScope { scope in
                        Box(Modifier.animateBounds(scope).size(20, 20).testTag("c"))
                    }
                }
            }
            t.mainClock.autoAdvance = false
            down.value = true
            t.mainClock.advanceTimeBy(16)
            XCTAssertEqual(try x(t, "c").minY, 100, accuracy: 0.5)
        }
    }

    /// A child moved by a parent change inside the scope animates from where it was.
    func testAlignmentChangeAnimatesPosition() throws {
        let flip = mutableStateOf(false)
        try runComposeUiTest(size: CGSize(width: 200, height: 300)) { t in
            try t.setContent {
                LookaheadScope { scope in
                    Column(Modifier.fillMaxWidth(), horizontalAlignment: flip.value ? .end : .start) {
                        Box(Modifier.animateBounds(scope).size(20, 20).testTag("d"))
                    }
                }
            }
            t.mainClock.autoAdvance = false
            flip.value = true
            t.mainClock.advanceTimeBy(48)
            let mid = try x(t, "d").minX
            XCTAssertGreaterThan(mid, 5); XCTAssertLessThan(mid, 175)
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(try x(t, "d").minX, 180, accuracy: 0.5)
        }
    }
}
