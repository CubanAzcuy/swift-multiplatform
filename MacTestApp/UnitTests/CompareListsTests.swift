import XCTest
@testable import SwiftMultiplatform

/// The second pass over lazy lists and gestures against Compose 1.13.1.
@MainActor
final class CompareListsTests: XCTestCase {
    private func wait(_ block: @escaping @MainActor () async -> Void) {
        let done = expectation(description: "done")
        Task { @MainActor in await block(); done.fulfill() }
        self.wait(for: [done], timeout: 10)
    }

    // UpdatableAnimationState: to zero, and a value set in afterFrame is gone to as well.
    func testAnUpdatableAnimationFollowsItsValue() {
        wait {
            let a = UpdatableAnimationState(.spring())
            a.value = 100
            var t: Int64 = 0, moved: Float = 0, frames = 0
            await a.animateToZero({ t += 16_000_000; return t }, beforeFrame: { moved += $0 }, afterFrame: {
                frames += 1
                if frames == 5 { a.value += 50 }
            })
            XCTAssertEqual(moved, 150, accuracy: 0.5)
            XCTAssertEqual(a.value, 0)
        }
    }

    // BringIntoViewRequestPriorityQueue: the smallest last; one apart from the newest gives it up.
    func testBringIntoViewRequestsAreOrderedByContainment() {
        let q = BringIntoViewRequestPriorityQueue()
        var given: [String] = [], done: [String] = []
        func add(_ name: String, _ r: CGRect) {
            _ = q.enqueue(.init({ r }) { if $0 { done.append(name) } else { given.append(name) } })
        }
        add("mid", CGRect(x: 0, y: 0, width: 10, height: 50))
        add("small", CGRect(x: 0, y: 10, width: 10, height: 10))
        add("big", CGRect(x: 0, y: 0, width: 10, height: 100))
        var order: [CGFloat] = []
        q.forEachFromSmallest { order.append($0!.height); return true }
        XCTAssertEqual(order, [10, 50, 100])
        add("apart", CGRect(x: 0, y: 500, width: 10, height: 10))
        XCTAssertEqual(given, ["small", "mid", "big"])
        q.resumeAndRemoveAll()
        XCTAssertEqual(done, ["apart"])
    }

    // ContentInViewNode: a target that moves while it is scrolled to is followed.
    func testContentInViewFollowsAMovingTarget() {
        wait {
            let node = ContentInViewNode(vertical: true, spec: DefaultBringIntoViewSpec()) { CGSize(width: 100, height: 200) }
            var scrolled: CGFloat = 0, top: CGFloat = 300, t: Int64 = 0, frames = 0
            var animation: Task<Void, Never>?
            let shown = await node.bringChildIntoView({ CGRect(x: 0, y: top - scrolled, width: 100, height: 50) }) {
                animation = Task { @MainActor in
                    await node.animate({ t += 16_000_000; frames += 1; if frames == 4 { top = 400 }; return t },
                                       scroll: { scrolled += $0; return $0 })
                }
            }
            await animation?.value
            XCTAssertTrue(shown)
            XCTAssertEqual(scrolled, 250, accuracy: 1)      // 400 + 50 - 200
        }
    }
}

private final class TypedProvider: LazyLayoutItemProvider {
    var made: [Int] = []
    var itemCount: Int { 100 }
    func getContentType(_ index: Int) -> AnyHashable? { index % 2 }
    func Item(_ index: Int, key: AnyHashable) {
        _ = remember { made.append(index) }
        Box(Modifier.size(100, 10).testTag("i\(index)")) {}
    }
}
extension CompareListsTests {
    // LazyLayoutItemReusePolicy: slots are kept per content type, and go to items of that type.
    func testACustomLazyLayoutReusesSlotsByContentType() throws {
        let provider = TypedProvider(), first = mutableStateOf(0)
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let at = first.value
                LazyLayout(itemProvider: { provider }, Modifier.fillMaxSize()) { scope, c in
                    let placeables = (at..<at + 20).flatMap { scope.measure($0, Constraints()) }
                    return scope.layout(c.maxW, c.maxH) { p in for (i, x) in placeables.enumerated() { x.place(x: 0, y: CGFloat(i) * 10) } }
                }
            }
            for next in [20, 40, 1] {
                first.value = next; try t.waitForIdle()
                try t.onNodeWithTag("i\(next)").assertExists()
                try t.onNodeWithTag("i\(next + 19)").assertExists()
            }
        }
    }
}

extension CompareListsTests {
    private func row(_ i: Int, _ height: CGFloat = 50) { Box(Modifier.animateItem().size(100, height).testTag("i\(i)")) {} }

    // LazyLayoutItemAnimator: what data moves out of the viewport, or into it, slides; what it removes fades where it was.
    func testItemsMovedByDataAreThereAtTheEnd() throws {
        let order = mutableStateOf(Array(0..<30)), height = mutableStateOf(CGFloat(50))
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent {
                let items = order.value, h = height.value
                LazyColumn(Modifier.fillMaxSize()) { l in l.items(items, key: { $0 }) { i in self.row(i, i == 1 ? h : 50) } }
            }
            order.value = [20] + Array(1..<20) + [0] + Array(21..<30)       // 20 comes in from the end, 0 leaves past it
            try t.waitForIdle()
            try t.onNodeWithTag("i20").assertExists()
            try t.onNodeWithTag("i0").assertDoesNotExist()
            height.value = 100
            try t.waitForIdle()
            XCTAssertEqual(try t.onNodeWithTag("i2").fetchSemanticsNode().unclippedBoundsInRoot.minY, 150)
        }
    }
}
