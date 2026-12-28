import XCTest
@testable import SwiftMultiplatform

/// What a touch asks of the page on its way to what is under it.
@MainActor
final class TouchWalkTests: XCTestCase {
    #if os(Android) || os(Linux)
    /// A touch goes by the layers as they were drawn: it doesn't run the app's `graphicsLayer` blocks, of which a grid has many.
    func testATouchRunsNoLayerBlocks() throws {
        var runs = 0
        let list = LazyListState(), row = ScrollState()
        try runComposeUiTest(size: CGSize(width: 300, height: 600)) { t in
            try t.setContent {
                LazyColumn(Modifier.fillMaxSize(), state: list) { s in
                    s.items(count: 30) { i in
                        Row(i == 1 ? Modifier.horizontalScroll(row) : Modifier()) {
                            for n in 0..<(i == 1 ? 9 : 3) {
                                key(n) { Box(Modifier.size(100).graphicsLayer { $0.scaleX = 0.9; runs += 1 }.clickable {}) { Box(Modifier.size(20)) {} } }
                            }
                        }
                    }
                }
            }
            let view = try XCTUnwrap(t.view)
            XCTAssertGreaterThan(runs, 0)
            func finger(_ x: CGFloat, _ y: CGFloat) -> [AndroidFinger] { [AndroidFinger(id: 1, x: Float(x * view.scale), y: Float(y * view.scale), pressure: 1, type: .touch)] }
            runs = 0
            view.touch(.down, changed: 1, finger(150, 450), uptimeMs: 1000)
            view.touch(.move, changed: 1, finger(150, 380), uptimeMs: 1016)
            XCTAssertEqual(runs, 0)
            view.touch(.up, changed: 1, finger(150, 380), uptimeMs: 1100)
            try t.waitForIdle()
            XCTAssertGreaterThan(list.firstVisibleItemScrollOffset, 0, "the list went along")
        }
    }

    /// Both directions come out of one walk, each with the node it belongs to.
    func testBothDirectionsAreFoundAtOnce() throws {
        let page = ScrollState(), row = ScrollState()
        try runComposeUiTest(size: CGSize(width: 300, height: 600)) { t in
            try t.setContent {
                Column(Modifier.fillMaxSize().verticalScroll(page)) {
                    Row(Modifier.horizontalScroll(row)) { for n in 0..<9 { key(n) { Box(Modifier.size(100)) {} } } }
                    Box(Modifier.size(300, 900)) {}
                }
            }
            let root = try XCTUnwrap(t.view).rootNode
            let onRow = root.scrollHit(at: CGPoint(x: 50, y: 50)), below = root.scrollHit(at: CGPoint(x: 50, y: 300))
            XCTAssertTrue(onRow.vertical?.target === page && onRow.horizontal?.target === row)
            XCTAssertTrue(onRow.horizontal?.owner !== onRow.vertical?.owner)
            XCTAssertTrue(below.vertical?.target === page && below.horizontal == nil)
        }
    }

    /// The state of a layer block counts at once: a card that has moved is touched where it shows.
    func testATouchFollowsALayerThatMoved() throws {
        let moved = mutableStateOf(false)
        var clicks = 0
        try runComposeUiTest(size: CGSize(width: 300, height: 300)) { t in
            try t.setContent { Box(Modifier.graphicsLayer { $0.translationY = moved.value ? 200 : 0 }.size(50).clickable { clicks += 1 }) {} }
            let view = try XCTUnwrap(t.view)
            XCTAssertFalse(view.rootNode.pointerHitPath(CGPoint(x: 20, y: 20)).isEmpty)
            moved.value = true; try t.waitForIdle()
            XCTAssertTrue(view.rootNode.pointerHitPath(CGPoint(x: 20, y: 20)).isEmpty)
        }
    }
    #endif
}
