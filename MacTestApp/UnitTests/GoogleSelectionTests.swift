import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3
@testable import SwiftMultiplatformRuntime

/// Apple's SelectionContainer selects as Compose 1.13.1's SelectionManager does.
@MainActor
final class GoogleSelectionTests: XCTestCase {
    private final class Held { var manager: SelectionManager? }

    private func run(_ held: Held, _ content: @escaping () -> Void, _ body: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent {
                SelectionContainer(Modifier.testTag("sel")) {
                    held.manager = LocalSelectionRegistrar.current
                    content()
                }
            }
            try body(t)
        }
    }

    func testTextsInARowAreReadAcrossAndThenDown() throws {
        let held = Held()
        try run(held, {
            Column(spacing: 0) {
                Row { Text("one", size: 17); Text("two", size: 30) }       // different heights, one row
                Text("three", size: 17)
            }
        }) { t in
            let m = try XCTUnwrap(held.manager)
            m.selectAll()
            try t.waitForIdle()
            XCTAssertEqual(m.selectedText(), "one\ntwo\nthree")
        }
    }

    func testSelectionStaysWhenItsItemLeavesALazyList() throws {
        let held = Held(), list = LazyListState()
        try run(held, {
            LazyColumn(Modifier.size(200, 100), state: list) { s in s.items(count: 60) { i in Text("Item \(i)", modifier: Modifier.height(40)) } }
        }) { t in
            let m = try XCTUnwrap(held.manager)
            m.setSelection(TextRange(0, 4))
            try t.waitForIdle()
            XCTAssertEqual(m.selectedText(), "Item")
            list.requestScrollToItem(40)
            try t.waitForIdle()
            XCTAssertEqual(m.selectedText(), "Item")
        }
    }

    func testDraggingFromAWordBackwardsKeepsTheWord() throws {
        let held = Held()
        try run(held, { Text("alpha beta gamma", modifier: Modifier.testTag("a"), size: 20) }) { t in
            let m = try XCTUnwrap(held.manager)
            let a = try t.onNodeWithTag("a").fetchSemanticsNode().boundsInRoot
            try t.onNodeWithTag("sel").performTouchInput { s in
                s.down(CGPoint(x: a.midX, y: a.midY))
                s.advanceEventTime(700)
                s.moveTo(CGPoint(x: a.minX + 30, y: a.midY))
                s.moveTo(CGPoint(x: a.minX + 1, y: a.midY))
                s.up()
            }
            try t.waitForIdle()
            XCTAssertEqual(m.selectedText(), "alpha beta")
        }
    }

    func testAPressBetweenTheTextsTakesTheNearestAndATapElsewhereClears() throws {
        let held = Held()
        try run(held, {
            Column(spacing: 0) {
                Text("first", modifier: Modifier.testTag("a"), size: 20)
                Spacer(Modifier.height(80))
                Text("last", size: 20)
            }
        }) { t in
            let m = try XCTUnwrap(held.manager)
            let a = try t.onNodeWithTag("a").fetchSemanticsNode().boundsInRoot
            try t.onNodeWithTag("sel").performTouchInput { $0.longClick(CGPoint(x: a.minX + 10, y: a.maxY + 10)) }
            try t.waitForIdle()
            XCTAssertEqual(m.selectedText(), "first")
            t.mainClock.advanceTimeBy(600)
            try t.onNodeWithTag("sel").performTouchInput { $0.click(CGPoint(x: a.minX + 10, y: a.maxY + 40)) }
            try t.waitForIdle()
            XCTAssertEqual(m.selectedText(), "")
        }
    }
}
