/*
 * Copyright 2020 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
import SwiftMultiplatformRuntime
import XCTest

/// Compose for desktop's ScrollbarTest.kt, the parts we have: `VerticalScrollbar` and `HorizontalScrollbar` on Linux and Android, tried here.
@MainActor
final class ScrollbarTests: XCTestCase {
    private var state: ScrollState!, list: LazyListState!

    private func thumb(_ t: ComposeUiTest) throws -> CGRect {
        let bar = try XCTUnwrap(t.onNodeWithTag("bar").fetchSemanticsNode().node.layoutNode)
        return try XCTUnwrap(bar.children.first).coordinates.boundsInRoot
    }

    /// 200 points of a page of 1000, the bar at its right side.
    private func page(_ t: ComposeUiTest, reverse: Bool = false) throws {
        try t.setContent {
            self.state = rememberScrollState()
            Box(Modifier.size(200)) {
                Column(Modifier.fillMaxSize().verticalScroll(self.state)) { Spacer(Modifier.width(100).height(1000)) }
                VerticalScrollbar(rememberScrollbarAdapter(self.state), Modifier.align(.centerEnd).fillMaxHeight().testTag("bar"), reverseLayout: reverse)
            }
        }
        try t.waitForIdle()
    }

    private func drag(_ t: ComposeUiTest, from: CGPoint, _ steps: [CGPoint]) throws {
        try t.onRoot().performTouchInput { s in
            s.down(from)
            for p in steps { s.moveBy(p) }
            s.up()
        }
        try t.waitForIdle()
    }

    func testThumbShowsWhereThePageIs() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try page(t)
            XCTAssertEqual(try thumb(t), CGRect(x: 192, y: 0, width: 8, height: 40))
            state.scrollTo(400); try t.waitForIdle()
            XCTAssertEqual(try thumb(t).minY, 80, accuracy: 0.01)
            state.scrollTo(800); try t.waitForIdle()
            XCTAssertEqual(try thumb(t).maxY, 200, accuracy: 0.01)
        }
    }

    /// In many small steps: the thumb moves below the finger, which must not count twice.
    func testDrag() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try page(t)
            try drag(t, from: CGPoint(x: 196, y: 20), Array(repeating: CGPoint(x: 0, y: 4), count: 10))
            XCTAssertEqual(state.value, 200, accuracy: 0.5)
            XCTAssertEqual(try thumb(t).minY, 40, accuracy: 0.1)
        }
    }

    /// Past the end and back: the thumb waits until the finger is over it again.
    func testDragPastTheEnd() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try page(t)
            try drag(t, from: CGPoint(x: 196, y: 20), [CGPoint(x: 0, y: 100), CGPoint(x: 0, y: 100), CGPoint(x: 0, y: -30)])
            XCTAssertEqual(state.value, 800, accuracy: 0.5)
            try drag(t, from: CGPoint(x: 196, y: 180), [CGPoint(x: 0, y: 50), CGPoint(x: 0, y: -90)])
            XCTAssertEqual(state.value, 600, accuracy: 0.5)
        }
    }

    /// A thin thumb in a wide track is dragged by all of the track's width.
    func testWideTrack() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            var style = defaultScrollbarStyle()
            style.trackThickness = 24
            try t.setContent {
                self.state = rememberScrollState()
                Box(Modifier.size(200)) {
                    Column(Modifier.fillMaxSize().verticalScroll(self.state)) { Spacer(Modifier.width(100).height(1000)) }
                    VerticalScrollbar(rememberScrollbarAdapter(self.state), Modifier.align(.centerEnd).fillMaxHeight().testTag("bar"), style: style)
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(try thumb(t), CGRect(x: 176, y: 0, width: 24, height: 40))
            try drag(t, from: CGPoint(x: 178, y: 20), [CGPoint(x: 0, y: 20), CGPoint(x: 0, y: 20)])
            XCTAssertEqual(state.value, 200, accuracy: 0.5)
        }
    }

    func testReversed() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try page(t, reverse: true)
            XCTAssertEqual(try thumb(t).maxY, 200, accuracy: 0.01)
            try drag(t, from: CGPoint(x: 196, y: 180), [CGPoint(x: 0, y: -20), CGPoint(x: 0, y: -20)])
            XCTAssertEqual(state.value, 200, accuracy: 0.5)
        }
    }

    /// A press beside the thumb scrolls a page, another after 300 ms, then every 100, until the thumb is there.
    func testPressOnTheTrack() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try page(t)
            try t.onRoot().performTouchInput { $0.click(CGPoint(x: 196, y: 190)) }
            try t.waitForIdle()
            XCTAssertEqual(state.value, 200)
            t.mainClock.autoAdvance = false
            try t.onRoot().performTouchInput { $0.down(CGPoint(x: 196, y: 150)) }
            XCTAssertEqual(state.value, 400)
            t.mainClock.advanceTimeBy(200)
            XCTAssertEqual(state.value, 400)
            t.mainClock.advanceTimeBy(1500)
            XCTAssertEqual(state.value, 600, "the thumb, 120 to 160, is under the finger")
            try t.onRoot().performTouchInput { $0.up() }
            t.mainClock.autoAdvance = true
            try t.onRoot().performTouchInput { $0.click(CGPoint(x: 196, y: 5)) }
            try t.waitForIdle()
            XCTAssertEqual(state.value, 400)
        }
    }

    /// Nothing to scroll: the thumb is as long as the track and not drawn.
    func testNothingToScroll() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                self.state = rememberScrollState()
                Box(Modifier.size(200)) {
                    Column(Modifier.fillMaxSize().verticalScroll(self.state)) { Spacer(Modifier.width(100).height(50)) }
                    VerticalScrollbar(rememberScrollbarAdapter(self.state), Modifier.align(.centerEnd).fillMaxHeight().testTag("bar"))
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(try thumb(t).height, 200)
            try drag(t, from: CGPoint(x: 196, y: 20), [CGPoint(x: 0, y: 40)])
            XCTAssertEqual(state.value, 0)
        }
    }

    private func rows(_ t: ComposeUiTest, count: Int, reverse: Bool = false, height: @escaping (Int) -> CGFloat) throws {
        try t.setContent {
            self.list = rememberLazyListState()
            Box(Modifier.size(200)) {
                LazyColumn(Modifier.fillMaxSize(), state: self.list, reverseLayout: reverse) { scope in
                    scope.items(count: count) { i in Spacer(Modifier.width(100).height(height(i))) }
                }
                VerticalScrollbar(rememberScrollbarAdapter(self.list), Modifier.align(.centerEnd).fillMaxHeight().testTag("bar"), reverseLayout: reverse)
            }
        }
        try t.waitForIdle()
    }

    /// A long list: the shortest thumb, and to the last row in one drag.
    func testLongList() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try rows(t, count: 1000) { _ in 50 }
            XCTAssertEqual(try thumb(t).height, 16)
            try drag(t, from: CGPoint(x: 196, y: 8), [CGPoint(x: 0, y: 92)])
            XCTAssertEqual(CGFloat(list.firstVisibleItemIndex), 498, accuracy: 1)
            try drag(t, from: CGPoint(x: 196, y: 100), [CGPoint(x: 0, y: 200)])
            XCTAssertEqual(list.layoutInfo.visibleItemsInfo.last?.index, 999)
            XCTAssertEqual(try thumb(t).maxY, 200, accuracy: 0.1)
        }
    }

    /// Rows of different heights: down in small steps the list never goes back.
    func testRowsOfDifferentHeights() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try rows(t, count: 60) { CGFloat(20 + $0 * 37 % 90) }
            var places: [CGFloat] = []
            try t.onRoot().performTouchInput { s in
                s.down(CGPoint(x: 196, y: 5))
                for _ in 0..<60 {
                    s.moveBy(CGPoint(x: 0, y: 3))
                    try t.waitForIdle()
                    places.append(CGFloat(list.firstVisibleItemIndex) * 1000 + list.firstVisibleItemScrollOffset)
                }
                s.moveBy(CGPoint(x: 0, y: 60)); s.up()
            }
            try t.waitForIdle()
            XCTAssertEqual(places, places.sorted())
            XCTAssertEqual(list.layoutInfo.visibleItemsInfo.last?.index, 59)
        }
    }

    func testReversedList() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try rows(t, count: 20, reverse: true) { _ in 50 }
            XCTAssertEqual(try thumb(t).maxY, 200, accuracy: 0.01)
            try drag(t, from: CGPoint(x: 196, y: 180), [CGPoint(x: 0, y: -10), CGPoint(x: 0, y: -10)])
            XCTAssertEqual(CGFloat(list.firstVisibleItemIndex) * 50 + list.firstVisibleItemScrollOffset, 100, accuracy: 0.5)
        }
    }

    /// A horizontal thumb follows the finger, towards the left when right to left.
    func testHorizontalDrag() throws {
        for direction in [LayoutDirection.ltr, .rtl] {
            try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
                try t.setContent {
                    self.state = rememberScrollState()
                    CompositionLocalProvider(LocalLayoutDirection.provides(direction)) {
                        Column(Modifier.width(200)) {
                            Row(Modifier.width(200).horizontalScroll(self.state)) { Spacer(Modifier.width(1000).height(20)) }
                            HorizontalScrollbar(rememberScrollbarAdapter(self.state), Modifier.width(200).testTag("bar"))
                        }
                    }
                }
                try t.waitForIdle()
                let at = try thumb(t), sign: CGFloat = direction == .rtl ? -1 : 1
                try drag(t, from: CGPoint(x: at.midX, y: at.midY), Array(repeating: CGPoint(x: 4 * sign, y: 0), count: 10))
                XCTAssertEqual(state.value, 200, accuracy: 0.5, "\(direction)")
                XCTAssertEqual(try thumb(t).minX - at.minX, 40 * sign, accuracy: 0.1, "\(direction)")
            }
        }
    }

    /// Right to left a horizontal bar starts at the right.
    func testHorizontalRightToLeft() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                self.state = rememberScrollState()
                CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                    HorizontalScrollbar(rememberScrollbarAdapter(self.state), Modifier.width(200).testTag("bar"))
                    Row(Modifier.width(200).horizontalScroll(self.state)) { Spacer(Modifier.width(1000).height(20)) }
                }
            }
            try t.waitForIdle()
            let r = try thumb(t), bar = try t.onNodeWithTag("bar").fetchSemanticsNode().boundsInRoot
            XCTAssertEqual([r.width, r.height, bar.maxX - r.maxX], [40, 8, 0])
        }
    }

    /// Scrolling moves the thumb by layout alone.
    func testScrollingDoesNotRecompose() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            var runs = 0
            try t.setContent {
                self.state = rememberScrollState()
                Box(Modifier.size(200)) {
                    Column(Modifier.fillMaxSize().verticalScroll(self.state)) { Spacer(Modifier.width(100).height(1000)) }
                    VerticalScrollbar(rememberScrollbarAdapter(self.state), Modifier.align(.centerEnd).fillMaxHeight().testTag("bar"))
                    SideEffect { runs += 1 }
                }
            }
            try t.waitForIdle()
            let before = runs
            for i in 1...5 { state.scrollTo(CGFloat(i) * 50); try t.waitForIdle() }
            XCTAssertEqual(runs, before)
            XCTAssertEqual(try thumb(t).minY, 50, accuracy: 0.01)
        }
    }
}
