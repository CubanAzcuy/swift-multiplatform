import XCTest
import SwiftMultiplatformNavigation
import SwiftMultiplatformNavigationUI
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

private struct Page: NavKey { let name: String }

/// Counts `onPop`.
private final class Popped: NavEntryDecorator {
    var keys: [String] = []
    func decorate(_ entry: NavEntry, content: @escaping () -> Void) { content() }
    func onPop(contentKey: String) { keys.append(contentKey) }
}

/// SwiftMultiplatformNavigationUI's NavDisplay on iOS moves as NavigationStack does.
@MainActor
final class NavDisplayTests: XCTestCase {
    private let size = CGSize(width: 400, height: 700)
    private let popped = Popped()
    private let stack = NavBackStack(initial: [AnyNavKey(Page(name: "Root"))])
    private var counts: [String: MutableState<Int>] = [:]

    private func run(_ body: @MainActor (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                NavDisplay(backStack: self.stack, entryDecorators: [rememberSaveableStateHolderNavEntryDecorator(), self.popped]) { key in
                    let name = key.as(Page.self)!.name
                    return NavEntry(key: key) {
                        let count = rememberSaveable { mutableStateOf(0) }
                        self.counts[name] = count
                        Box(Modifier.empty.fillMaxSize()) { Text("\(name) \(count.value)") }
                    }
                }
            }
            try body(t)
        }
    }
    private func settle(_ t: ComposeUiTest) throws { t.mainClock.advanceTimeBy(1500); try t.waitForIdle() }
    private func push(_ t: ComposeUiTest, _ name: String) throws { stack.push(Page(name: name)); try settle(t) }
    private func x(_ t: ComposeUiTest, _ text: String) throws -> CGFloat { try t.onNodeWithText(text).getUnclippedBoundsInRoot().minX }

    /// Where the incoming page is on each frame of a push, from the first frame it has left the edge.
    private func positions(_ t: ComposeUiTest, _ x: () -> CGFloat?, _ push: () -> Void) throws -> [CGFloat] {
        t.mainClock.autoAdvance = false
        push()
        var out: [CGFloat] = []
        for _ in 0..<40 {
            t.mainClock.advanceTimeByFrame()
            guard let p = x() else { continue }
            if out.isEmpty, p >= size.width - 0.5 { continue }
            out.append(p)
        }
        t.mainClock.autoAdvance = true
        try settle(t)
        return out
    }

    /// NavigationStack draws its pages moved, which semantics bounds do not show, so its place is read from the controller.
    func testPushSlidesAsNavigationStack() throws {
        try XCTSkipIf(CupertinoMotion.reduceMotion)
        var reference: [CGFloat] = [], shown: [CGFloat] = []
        let nav = NavigationController()
        try runComposeUiTest(size: size) { t in
            try t.setContent { NavigationStack(controller: nav) { Text("Root") } }
            try t.waitForIdle()
            reference = try self.positions(t, { self.size.width * (1 - CGFloat(nav.progress.value)) }) { nav.push { Text("A body") } }
        }
        try run { t in
            try t.waitForIdle()
            shown = try self.positions(t, { try? self.x(t, "A 0") }) { self.stack.push(Page(name: "A")) }
        }
        XCTAssertEqual(shown.last ?? -1, 0, accuracy: 0.5)
        XCTAssertEqual(reference.last ?? -1, 0, accuracy: 0.5)
        for frame in [1, 3, 6, 10, 15] {
            // The same spring, within a frame: the two do not begin at the same moment.
            let what = "frame \(frame): \(shown.prefix(18)) against \(reference.prefix(18))"
            XCTAssertLessThan(reference[frame], shown[frame - 1] + 3, what)
            XCTAssertGreaterThan(reference[frame], shown[frame + 1] - 3, what)
        }
    }

    func testSwipeFollowsTheFingerAndCanBeLetGo() throws {
        try run { t in
            try t.waitForIdle()
            counts["Root"]!.value = 3
            try push(t, "A")
            counts["A"]!.value = 5
            try t.waitForIdle()
            try t.onRoot().performTouchInput { s in
                s.down(CGPoint(x: 20, y: 350))
                for i in 1...10 { s.moveTo(CGPoint(x: 20 + CGFloat(i) * 12, y: 350), delayMillis: 40) }
            }
            t.mainClock.advanceTimeBy(100)
            let top = try x(t, "A 5"), under = try x(t, "Root 3")
            XCTAssertEqual(top, 120, accuracy: 20, "the page is where the finger took it (less the slop)")
            XCTAssertEqual(under, -0.3 * (size.width - top), accuracy: 3, "the page under it at 30 %")
            try t.onRoot().performTouchInput { s in s.advanceEventTime(300); s.moveTo(CGPoint(x: 140, y: 350)); s.up() }
            try settle(t)
            XCTAssertEqual(stack.count, 2, "let go early: it stays")
            XCTAssertEqual(try x(t, "A 5"), 0, accuracy: 0.5)
            try t.onNodeWithText("Root 3").assertDoesNotExist()
            XCTAssertEqual(popped.keys.count, 0)

            try t.onRoot().performTouchInput { s in s.swipe(start: CGPoint(x: 20, y: 350), end: CGPoint(x: 340, y: 350), durationMillis: 300) }
            try settle(t)
            XCTAssertEqual(stack.count, 1)
            XCTAssertEqual(try x(t, "Root 3"), 0, accuracy: 0.5, "state kept")
            try t.onNodeWithText("A 5").assertDoesNotExist()
            XCTAssertEqual(popped.keys.count, 1, "onPop once")
        }
    }

    func testPopKeepsStateAndPopsOnce() throws {
        try run { t in
            try t.waitForIdle()
            counts["Root"]!.value = 2
            try push(t, "A"); try push(t, "B")
            stack.pop(); try settle(t)
            XCTAssertEqual(popped.keys.count, 1)
            stack.pop(); try settle(t)
            XCTAssertEqual(popped.keys.count, 2)
            try t.onNodeWithText("Root 2").assertExists()
            try push(t, "A")
            try t.onNodeWithText("A 0").assertExists()
        }
    }

    /// Through the same registry as `ComposeView.saveState()` and `ComposeView(restoredState:)`.
    func testBackStackAndStateAreRestored() throws {
        var registry = SaveableStateRegistry(), saved: [String: Any] = [:]
        var stack: NavBackStack!, counts: [String: MutableState<Int>] = [:]
        let content: () -> Void = {
            CompositionLocalProvider(LocalSaveableStateRegistry.provides(registry)) {
                let s = rememberNavBackStack(Page(name: "Root"))
                stack = s
                NavDisplay(backStack: s) { key in
                    let name = key.as(Page.self)!.name
                    return NavEntry(key: key) {
                        let c = rememberSaveable { mutableStateOf(0) }
                        counts[name] = c
                        Text("\(name) \(c.value)")
                    }
                }
            }
        }
        try runComposeUiTest(size: size) { t in
            try t.setContent(content)
            try t.waitForIdle()
            stack.push(Page(name: "A")); try settle(t)
            counts["A"]!.value = 7; try t.waitForIdle()
            saved = registry.performSavePropertyList()
        }
        XCTAssertTrue(PropertyListSerialization.propertyList(saved, isValidFor: .binary))
        registry = SaveableStateRegistry(propertyList: saved)
        try runComposeUiTest(size: size) { t in
            try t.setContent(content)
            try t.waitForIdle()
            XCTAssertEqual(stack.count, 2)
            try t.onNodeWithText("A 7").assertExists()
        }
    }
}
