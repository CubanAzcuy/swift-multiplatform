import XCTest
import UIKit
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform

/// Compose's speed designs, which are off unless switched on: the same answers as what is used by default.
@MainActor
final class CompareSpeedStructuresTests: XCTestCase {
    private struct Random: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 { state &+= 0x9E3779B97F4A7C15; var z = state; z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9; z = (z ^ (z >> 27)) &* 0x94D049BB133111EB; return z ^ (z >> 31) }
    }

    // LazyGridSpanLayoutProvider: its lines are those of a walk over every item, asked in any order.
    func testSpanBucketsGiveTheSameLines() {
        var random = Random(state: 7)
        for round in 0..<60 {
            let count = [1, 2, 7, 40, 500][round % 5], lanes = 1 + round % 6
            let spans = (0..<count).map { _ in Int.random(in: 0..<4, using: &random) == 0 ? Int.random(in: 1...lanes, using: &random) : 1 }
            var starts: [Int] = [], used = lanes
            for (i, s) in spans.enumerated() {
                if used + s > lanes { starts.append(i); used = 0 }
                used += s
            }
            let provider = LazyGridSpanLayoutProvider(totalSize: count) { i, _, _ in spans[i] }
            provider.slotsPerLine = lanes
            for _ in 0..<80 {
                if Bool.random(using: &random) {
                    let l = Int.random(in: 0..<starts.count, using: &random)
                    let line = provider.getLineConfiguration(l), end = l + 1 < starts.count ? starts[l + 1] : count
                    XCTAssertEqual(line.firstItemIndex, starts[l], "line \(l) of \(spans), \(lanes) lanes")
                    XCTAssertEqual(line.spans, Array(spans[starts[l]..<end]), "line \(l) of \(spans), \(lanes) lanes")
                } else {
                    let i = Int.random(in: 0..<count, using: &random)
                    XCTAssertEqual(provider.getLineIndexOfItem(i), starts.lastIndex { $0 <= i }, "item \(i) of \(spans), \(lanes) lanes")
                }
            }
        }
    }

    // A grid with spans lays out the same with the buckets.
    func testAGridWithSpansIsTheSameWithBuckets() throws {
        let was = LazyGridSpanLayoutProvider.enabled
        defer { LazyGridSpanLayoutProvider.enabled = was }
        var frames: [[CGRect]] = []
        for on in [false, true] {
            LazyGridSpanLayoutProvider.enabled = on
            let s = LazyGridState()
            try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
                t.setContent {
                    LazyVerticalGrid(columns: .fixed(3), Modifier.fillMaxSize(), state: s) { g in
                        g.items(count: 90, span: { _, i in GridItemSpan(i % 7 == 0 ? 3 : i % 5 == 0 ? 2 : 1) }) { i in Box(Modifier.height(40).testTag("c\(i)")) {} }
                    }
                }
                try t.waitForIdle()
                var seen: [CGRect] = []
                for i in 0..<8 { seen.append(try t.onNodeWithTag("c\(i)").fetchSemanticsNode().boundsInRoot) }
                s.scrollBy(500); try t.waitForIdle()
                seen.append(try t.onNodeWithTag("c\(s.firstVisibleItemIndex)").fetchSemanticsNode().boundsInRoot)
                seen.append(CGRect(x: CGFloat(s.firstVisibleItemIndex), y: CGFloat(s.firstVisibleItemScrollOffset), width: 0, height: 0))
                frames.append(seen)
            }
        }
        XCTAssertEqual(frames[0], frames[1])
    }

    // ParagraphLayoutCache.newLayoutWillBeDifferent: another height that still fits keeps the layout, another width does not.
    func testThePlainTextCacheAnswersAsTheLayouter() {
        let t = TextPayload(text: AnnotatedString("one two three four five six seven"), style: TextStyle(), color: .black)
        let cache = ParagraphLayoutCache()
        XCTAssertTrue(ParagraphLayoutCache.takes(t))
        let first = cache.layoutWithConstraints(t, Constraints(maxW: 100), .ltr)
        for c in [Constraints(maxW: 100), Constraints(maxW: 100, maxH: 1000), Constraints(maxW: 100, maxH: 5), Constraints(maxW: 60), Constraints(minW: 90, maxW: 100), Constraints(minH: 500)] {
            let a = cache.layoutWithConstraints(t, c, .ltr), b = TextLayouter.shared.layout(t.input(c, .ltr))
            XCTAssertEqual(a.size, b.size, "\(c)")
            XCTAssertEqual(a.paragraphSize, b.paragraphSize, "\(c)")
        }
        XCTAssertTrue(cache.layoutWithConstraints(t, Constraints(maxW: 100), .ltr).size == first.size)
        let held = cache.layoutWithConstraints(t, Constraints(maxW: 100), .ltr)
        XCTAssertTrue(cache.layoutWithConstraints(t, Constraints(maxW: 100, maxH: 1000), .ltr) === held)
        cache.markDirty()
        XCTAssertEqual(cache.layoutWithConstraints(t, Constraints(maxW: 100), .ltr).size, first.size)
    }
}
