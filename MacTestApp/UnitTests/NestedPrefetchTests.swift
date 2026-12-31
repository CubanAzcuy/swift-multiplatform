import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Nested prefetch: when a LazyColumn prefetches a row holding a LazyRow, the row is applied and premeasured,
/// so the inner row's items are composed before the row scrolls in.
@MainActor
final class NestedPrefetchTests: XCTestCase {
    private func composedAhead(nested: Int) throws -> (ahead: Bool, visibleRows: Set<Int>) {
        var composed = Set<String>()
        var state: LazyListState?
        var result = (false, Set<Int>())
        try runComposeUiTest(size: CGSize(width: 300, height: 290)) { t in
            try t.setContent {
                let s = rememberLazyListState()
                let _ = { state = s }()
                LazyColumn(Modifier.fillMaxSize(), state: s) { scope in
                    scope.items(Array(0..<20), key: { $0 }) { row in
                        // The count of the row's own strategy: more than the four that fit, which premeasuring composes anyway.
                        LazyRow(Modifier.fillMaxWidth().height(100), state: rememberLazyListState(prefetchStrategy: .default(nestedPrefetchItemCount: nested))) { inner in
                            inner.items(Array(0..<10), key: { $0 }) { i in
                                let _ = { composed.insert("\(row)-\(i)") }()
                                Box(Modifier.size(90, 90).background(Color(0.5, 0.5, 0.9)))
                            }
                        }
                    }
                }
            }
            XCTAssertTrue(composed.contains("2-0"))
            XCTAssertFalse(composed.contains("3-0"), "row 3 is below the viewport")
            state?.scrollBy(5)                       // direction down: row 3 (y 300..400, viewport 5..295) is prefetched
            try t.waitForIdle()
            for _ in 0..<5 { RunLoop.main.run(until: Date().addingTimeInterval(0.02)); try t.waitForIdle() }
            XCTAssertTrue(composed.contains("3-0"), "the row is premeasured")
            result = (composed.contains("3-5"), Set(composed.compactMap { Int($0.split(separator: "-")[0]) }))
            // Scrolling the row in works either way.
            state?.scrollBy(150)
            try t.waitForIdle()
            XCTAssertTrue(composed.contains("3-1"))
        }
        return result
    }

    func testNestedLazyRowIsPrefetched() throws {
        let (ahead, _) = try composedAhead(nested: 6)
        XCTAssertTrue(ahead, "the inner LazyRow of the prefetched row composed its items ahead")
        XCTAssertFalse(try composedAhead(nested: 0).ahead, "and only for nested prefetch")
    }
}
