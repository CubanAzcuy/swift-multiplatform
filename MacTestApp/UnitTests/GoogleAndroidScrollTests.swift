/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: tests written for the Swift port.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Android and Linux: what a lazy list scrolls, the pointer handlers inside it go on getting, consumed (Compose's scrollable).
/// Apple's systems cancel them, so the test switches the dispatcher over.
@MainActor final class GoogleAndroidScrollTests: XCTestCase {
    final class Seen {
        var moves: [(main: Bool, final: Bool, dy: CGFloat)] = []
        var ups = 0, clicks = 0, liftConsumed = false
    }

    private func swipe(keeps: Bool) throws -> (Seen, Int) {
        let seen = Seen()
        var list: LazyListState?
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                let state = rememberLazyListState()
                list = state
                LazyColumn(Modifier.empty.fillMaxSize().testTag("list"), state: state) {
                    $0.items(count: 20) { i in
                        Box(Modifier.empty.fillMaxWidth().height(100).clickable { seen.clicks += 1 }.pointerInput(i) { scope in
                            try? await scope.awaitPointerEventScope { await_ in
                                var main = false
                                while true {
                                    for pass in [PointerEventPass.main, .final] {
                                        guard let e = try? await await_.awaitPointerEvent(pass), let c = e.changes.first else { return }
                                        if c.pressed && c.previousPressed {
                                            if pass == .main { main = c.isConsumed }
                                            else { seen.moves.append((main, c.isConsumed, c.position.y - c.previousPosition.y)) }
                                        } else if pass == .final && !c.pressed { seen.ups += 1; seen.liftConsumed = c.isConsumed }
                                    }
                                }
                            }
                        }) {}
                    }
                }
            }
            try t.waitForIdle()
            t.view!.pointerDispatcher.keepsScrolled = keeps
            try t.onNodeWithTag("list").performTouchInput {
                $0.down(CGPoint(x: 150, y: 250))
                for y in [245, 200, 180, 160, 140] { $0.moveTo(CGPoint(x: 150, y: CGFloat(y))) }
                $0.up()
            }
            try t.waitForIdle()
        }
        return (seen, list!.firstVisibleItemIndex * 100 + Int(list!.firstVisibleItemScrollOffset))
    }

    func testAHandlerInALazyColumnSeesTheWholeDragConsumed() throws {
        let (seen, scrolled) = try swipe(keeps: true)
        XCTAssertEqual(seen.moves.count, 5)
        XCTAssertFalse(seen.moves[0].final, "before the slop")
        XCTAssertTrue(seen.moves.dropFirst().allSatisfy { $0.final }, "\(seen.moves)")
        // The list takes it in the Main pass, after what is inside it.
        XCTAssertTrue(seen.moves.allSatisfy { !$0.main }, "\(seen.moves)")
        XCTAssertEqual(seen.ups, 1)
        XCTAssertEqual(seen.clicks, 0)
        XCTAssertGreaterThan(scrolled, 0)
    }

    func testOnApplesSystemsTheHandlerIsCancelled() throws {
        let (seen, scrolled) = try swipe(keeps: false)
        XCTAssertLessThan(seen.moves.count, 5)
        // Compose's onCancelPointerInput: the finger seems to lift, consumed, so that nothing clicks.
        XCTAssertEqual(seen.ups, 1)
        XCTAssertTrue(seen.liftConsumed)
        XCTAssertEqual(seen.clicks, 0)
        XCTAssertGreaterThan(scrolled, 0)
    }
}
