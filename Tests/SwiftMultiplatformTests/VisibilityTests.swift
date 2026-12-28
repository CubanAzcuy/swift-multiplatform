// onVisibilityChanged and onLayoutRectChanged (compose.ui 1.13.1), without a window.
#if os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform

private typealias CGFloat = Double
private final class Seen { var log: [String] = []; var rects: [RelativeLayoutBounds] = [] }

final class VisibilityTests: XCTestCase {
    @MainActor private func host(_ content: @escaping () -> Void) -> HeadlessHost {
        let h = HeadlessHost(width: 100, height: 200, density: 1, content: content); h.settle(); return h
    }

    @MainActor func testItemsOfAListComeAndGo() {
        let seen = Seen(), state = LazyListState()
        let h = host {
            LazyColumn(Modifier.fillMaxSize(), state: state) { s in
                s.items(count: 30, key: { $0 }) { i in Box(Modifier.size(100, 50).onVisibilityChanged { seen.log.append("\(i)\($0 ? "+" : "-")") }) {} }
            }
        }
        defer { h.close() }
        XCTAssertEqual(seen.log.sorted(), ["0+", "1+", "2+", "3+"], "only what is in view, not what the list prepares")
        seen.log = []
        h.drag(from: (50, 180), to: (50, 60)); h.settle()
        XCTAssertTrue(seen.log.contains("0-"), "\(seen.log)")
        XCTAssertTrue(seen.log.contains("4+"), "\(seen.log)")
        XCTAssertEqual(Set(seen.log).count, seen.log.count, "told twice: \(seen.log)")
    }

    @MainActor func testFractionAndLeaving() {
        let seen = Seen(), y = mutableStateOf(CGFloat(190)), on = mutableStateOf(true)
        let h = host {
            Box(Modifier.fillMaxSize()) {
                if on.value { Box(Modifier.offset(x: 0, y: y.value).size(40, 40).onVisibilityChanged(minFractionVisible: 0.5) { seen.log.append("\($0)") }) {} }
            }
        }
        defer { h.close() }
        XCTAssertEqual(seen.log, [], "a quarter is in view")
        y.value = 170; h.settle(); XCTAssertEqual(seen.log, ["true"])
        y.value = 100; h.settle(); XCTAssertEqual(seen.log, ["true"])
        y.value = 195; h.settle(); XCTAssertEqual(seen.log, ["true", "false"])
        y.value = 0; h.settle(); on.value = false; h.settle()
        XCTAssertEqual(seen.log, ["true", "false", "true", "false"], "gone from the page")
    }

    @MainActor func testAMovedLayerAndAViewport() {
        let seen = Seen(), dx = mutableStateOf(CGFloat(0)), port = LayoutBoundsHolder()
        let h = host {
            Box(Modifier.fillMaxSize()) {
                Box(Modifier.size(50, 50).layoutBounds(port)) {}
                Box(Modifier.graphicsLayer { $0.translationX = dx.value }.size(20, 20).onVisibilityChanged(viewportBounds: port) { seen.log.append("\($0)") }) {}
            }
        }
        defer { h.close() }
        XCTAssertEqual(seen.log, ["true"])
        dx.value = 60; h.settle()
        XCTAssertEqual(seen.log, ["true", "false"], "in the window, but not in the viewport")
    }

    @MainActor func testRectAtEveryChangeOrAtRest() {
        let every = Seen(), rest = Seen(), y = mutableStateOf(CGFloat(0))
        let h = host {
            Box(Modifier.offset(x: 5, y: y.value).size(10, 10).onLayoutRectChanged(debounceMillis: 0) { every.rects.append($0) }
                .onLayoutRectChanged(debounceMillis: 80) { rest.rects.append($0) }) {}
        }
        defer { h.close() }
        h.advance(200)
        for v in [10, 20, 30] { y.value = CGFloat(v); h.frame() }
        XCTAssertEqual(every.rects.map { Double($0.positionInRoot.y) }, [0, 10, 20, 30])
        XCTAssertEqual(rest.rects.map { Double($0.positionInRoot.y) }, [0], "the first place, told while it settled")
        h.advance(64)
        XCTAssertEqual(rest.rects.count, 1, "not at rest for 80 ms yet")
        h.advance(48)
        XCTAssertEqual(rest.rects.map { Double($0.positionInRoot.y) }, [0, 30], "only where it came to rest")
    }

    /// Told only after it was in view for the whole time, and never when it left before.
    @MainActor func testInViewForAWhile() {
        let seen = Seen(), y = mutableStateOf(CGFloat(300)), on = mutableStateOf(true)
        let h = host {
            Box(Modifier.fillMaxSize()) {
                if on.value {
                    Box(Modifier.offset(x: 0, y: y.value).size(40, 40).onVisibilityChanged(minDurationMs: 200) { seen.log.append("\($0)") }
                        .onFirstVisible(minDurationMs: 200) { seen.log.append("first") }) {}
                }
            }
        }
        defer { h.close() }
        y.value = 0; h.advance(100)
        XCTAssertEqual(seen.log, [], "not long enough")
        y.value = 300; h.advance(400)
        XCTAssertEqual(seen.log, [], "it left before the time was up")
        y.value = 0; h.advance(400)
        XCTAssertEqual(seen.log.sorted(), ["first", "true"])
        y.value = 300; h.advance(50); y.value = 0; h.advance(400)
        XCTAssertEqual(seen.log.filter { $0 == "first" }.count, 1, "the first time only: \(seen.log)")
        XCTAssertEqual(seen.log.filter { $0 != "first" }, ["true", "false", "true"])
    }

    /// Removed while the time runs: nothing is told afterwards.
    @MainActor func testRemovedWhileTheTimeRuns() {
        let seen = Seen(), on = mutableStateOf(true)
        let h = host {
            if on.value { Box(Modifier.size(40, 40).onVisibilityChanged(minDurationMs: 2000) { seen.log.append("\($0)") }.onFirstVisible(minDurationMs: 2000) { seen.log.append("first") }) {} }
        }
        defer { h.close() }
        h.advance(100); on.value = false; h.advance(3000)
        XCTAssertEqual(seen.log, [])
    }
}
#endif
