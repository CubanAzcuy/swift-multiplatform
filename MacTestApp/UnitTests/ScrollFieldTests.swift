import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

#if os(Android) || os(Linux)
/// Material's number wheel: where its numbers rest, and that a slow finger leaves it on one of them.
final class ScrollFieldTests: XCTestCase {
    private var places: [Int: CGRect] = [:]

    @MainActor private func onWheel(rolls: Bool = true, _ body: (ComposeUiTest, ScrollFieldState) throws -> Void) throws {
        var state: ScrollFieldState?
        places = [:]
        try runComposeUiTest(size: CGSize(width: 300, height: 600)) { t in
            try t.setContent {
                let s = rememberScrollFieldState(itemCount: 100, index: 7)
                let _ = { state = s }()
                Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(20)) {
                    ScrollField(state: s, contentDescription: "wheel", modifier: Modifier.empty.size(100, 120), flingBehavior: rolls ? nil : ScrollFieldDefaults.steppingFlingBehavior(s)) { index, _, _ in
                        Box(Modifier.empty.size(30, 20).onGloballyPositioned { self.places[index] = $0.boundsInRoot(clipBounds: false) })
                    }
                    Box(Modifier.empty.size(100, 900))
                }
            }
            try body(t, try XCTUnwrap(state))
        }
    }

    @MainActor func testTheChosenNumberRestsInTheMiddle() throws {
        try onWheel { _, s in
            XCTAssertEqual(s.selectedOption, 7)
            let r = try XCTUnwrap(places[7])
            XCTAssertEqual(r.midX, 70, accuracy: 0.6); XCTAssertEqual(r.midY, 80, accuracy: 0.6)
        }
    }

    /// The finger goes on far below the wheel, rests, and lets go: the wheel follows it, the page doesn't, and a number is in the middle.
    @MainActor func testASlowDragLeavesANumberInTheMiddle() throws {
        for (distance, rest) in [(70.0, 0), (70, 500), (200, 500), (-100, 500)] as [(CGFloat, Int64)] {
            try onWheel { t, s in
                try t.onNodeWithContentDescription("wheel").performTouchInput { f in
                    let from = CGPoint(x: 50, y: 60)
                    f.down(from)
                    for i in 1...20 { f.moveTo(CGPoint(x: 50, y: 60 + distance * CGFloat(i) / 20), delayMillis: 50) }
                    f.advanceEventTime(rest)
                    f.up()
                }
                try t.waitForIdle()
                XCTAssertNotEqual(s.selectedOption, 7, "\(distance)")
                XCTAssertEqual(s.pagerState.currentPageOffsetFraction, 0, accuracy: 0.01, "\(distance), rest \(rest)")
                let r = try XCTUnwrap(places[s.selectedOption])
                XCTAssertEqual(r.midY, 80, accuracy: 0.6, "\(distance), rest \(rest)")
                XCTAssertEqual(try t.onNodeWithContentDescription("wheel").getBoundsInRoot().minY, 20, accuracy: 0.6, "the page stays")
            }
        }
    }

    /// A flick goes one number further, as in Compose; with the rolling fling it goes on for many, slows down and rests on one.
    @MainActor func testAFlickRollsOnlyWhereAsked() throws {
        for rolls in [false, true] {
            try onWheel(rolls: rolls) { t, s in
                let start = s.pagerState.currentPage
                try t.onNodeWithContentDescription("wheel").performTouchInput { $0.swipe(start: CGPoint(x: 50, y: 100), end: CGPoint(x: 50, y: 20), durationMillis: 50) }
                try t.waitForIdle()
                let moved = s.pagerState.currentPage - start
                if rolls { XCTAssertGreaterThan(moved, 1) } else { XCTAssertTrue((1...3).contains(moved), "\(moved)") }
                XCTAssertEqual(s.pagerState.currentPageOffsetFraction, 0, accuracy: 0.01)
                XCTAssertEqual(try XCTUnwrap(places[s.selectedOption]).midY, 80, accuracy: 0.6)
            }
        }
    }

    /// The hours roll on too, though every hour they pass is written to the state; they do so without being asked to.
    @MainActor func testTheHoursAndMinutesRoll() throws {
        var state: TimePickerState?
        try runComposeUiTest(size: CGSize(width: 400, height: 600)) { t in
            try t.setContent {
                let s = rememberTimePickerState(initialHour: 2, initialMinute: 10, is24Hour: true)
                let _ = { state = s }()
                TimeScroll(state: s, shapes: TimePickerDefaults.shapes())
            }
            let s = try XCTUnwrap(state)
            for wheel in ["Select hour", "Select minutes"] {
                try t.onNodeWithContentDescription(wheel).performTouchInput { $0.swipe(start: CGPoint(x: 50, y: 100), end: CGPoint(x: 50, y: 20), durationMillis: 50) }
                try t.waitForIdle()
            }
            XCTAssertGreaterThan(s.hour, 3); XCTAssertGreaterThan(s.minute, 11)
            // Set from outside, the wheel follows.
            s.hour = 3; try t.waitForIdle()
            XCTAssertEqual(s.hour, 3)
            try t.onNodeWithContentDescription("Select hour").assert(hasStateDescription("3 hours"))
        }
    }

    /// A pager that snaps to the middle starts with its first page there (Compose's PagerState has the page, not a distance).
    @MainActor func testAPagerThatSnapsToTheMiddleStartsThere() throws {
        var state: PagerState?, at = CGRect.zero
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let s = rememberPagerState(initialPage: 5, pageCount: { 10 })
                let _ = { state = s }()
                HorizontalPager(state: s, Modifier.empty.fillMaxSize(), pageSize: .fixed(60), snapPosition: .center) { i in
                    Box(Modifier.empty.size(60, 60).onGloballyPositioned { if i == 5 { at = $0.boundsInRoot(clipBounds: false) } })
                }
            }
            XCTAssertEqual(try XCTUnwrap(state).currentPage, 5); XCTAssertEqual(at.midX, 150, accuracy: 0.6)
        }
    }

    #if os(Android) || os(Linux)
    /// A word longer than the field, held with a finger near its end: the field goes to its start, which moved, and stays there, so that
    /// one handle can be reached.
    @MainActor func testALongSelectedWordHasAHandle() throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            let state = TextFieldState(initialText: "")
            try t.setContent {
                Box(Modifier.empty.padding(20)) {
                    BasicTextField(state: state, modifier: Modifier.empty.fillMaxWidth().testTag("field"), textStyle: TextStyle(fontSize: 17.sp), lineLimits: .singleLine)
                }
            }
            let node = t.onNodeWithTag("field")
            try node.performClick()
            state.setTextAndPlaceCursorAtEnd("abcdefghijklmnopqrstuvwxyzabcdefghijklmnopqrstuvwxyz"); try t.waitForIdle()
            var field: AndroidTextField?
            try node.performTouchInput { $0.down(CGPoint(x: 200, y: 10)); $0.advanceEventTime(700) }
            field = t.view?.selecting
            let f = try XCTUnwrap(field)
            let before = f.scroll
            try node.performTouchInput { $0.up() }; try t.waitForIdle()
            XCTAssertEqual(state.selection, TextRange(0, 52))
            let shown = f.ui.overlays(nanos: 0).handles
            XCTAssertEqual(before, 0); XCTAssertEqual(f.scroll, 0)
            XCTAssertNotNil(shown[Int(TextHandleKind.start.rawValue)], "\(f.visibleText) \(shown)")
            // By hand: the end moves, the field follows it, and only the end has a handle.
            state.edit { $0.selection = TextRange(0, 51) }; try t.waitForIdle()
            t.mainClock.advanceTimeBy(1000 as Int64); try t.waitForIdle()
            XCTAssertGreaterThan(f.scroll, 100)
            XCTAssertNotNil(f.ui.overlays(nanos: 0).handles[Int(TextHandleKind.end.rawValue)])
            // The start moves next: back to it, all the way.
            state.edit { $0.selection = TextRange(1, 51) }; try t.waitForIdle()
            t.mainClock.advanceTimeBy(1000 as Int64); try t.waitForIdle()
            XCTAssertLessThan(f.scroll, 12)
            XCTAssertNotNil(f.ui.overlays(nanos: 0).handles[Int(TextHandleKind.start.rawValue)])
        }
    }
    #endif
}
#endif
