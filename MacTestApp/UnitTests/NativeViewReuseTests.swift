#if canImport(UIKit)
import UIKit
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// `UIKitView(onReset:)`: the same rules as AndroidView's.
@MainActor
final class NativeViewReuseTests: XCTestCase {
    private final class Counts { var made = 0, reset = 0, released = 0 }

    private func labels(_ view: ComposeView) -> [String] {
        view.interopContainers.filter { !$0.isHidden }.compactMap { ($0.subviews.first as? UILabel)?.text }.sorted()
    }

    private func list(_ counts: Counts, _ state: LazyListState, reuses: Bool, shown: MutableState<Bool>) -> () -> Void {
        {
            guard shown.value else { return }
            LazyColumn(Modifier.size(200, 200), state: state) { scope in
                scope.items(count: 100) { i in
                    UIKitView(factory: { () -> UILabel in counts.made += 1; return UILabel() }, modifier: Modifier.size(200, 40),
                              update: { $0.text = "row \(100 + i)" },
                              onReset: reuses ? { XCTAssertNil($0.superview); counts.reset += 1; $0.text = nil } : nil,
                              onRelease: { _ in counts.released += 1 })
                }
            }
        }
    }

    private func scroll(reuses: Bool) throws -> Counts {
        let counts = Counts(), state = LazyListState(), shown = mutableStateOf(true)
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent(self.list(counts, state, reuses: reuses, shown: shown))
            for first in stride(from: 0, through: 95, by: 1) {
                state.scrollToItem(first); try t.waitForIdle()
                let view = try XCTUnwrap(t.view)
                XCTAssertEqual(self.labels(view), (first..<first + 5).map { "row \(100 + $0)" }, "each row shows its own text")
            }
            XCTAssertEqual(counts.released, reuses ? 0 : counts.released)
            shown.value = false; try t.waitForIdle()
            XCTAssertEqual(counts.released, counts.made, "the list left: nothing is kept")
            XCTAssertTrue(try XCTUnwrap(t.view).interopContainers.isEmpty)
        }
        return counts
    }

    func testRowsReuseTheirViews() throws {
        let c = try scroll(reuses: true)
        XCTAssertLessThan(c.made, 25)
        XCTAssertGreaterThan(c.reset, 60)
    }

    func testWithoutOnResetEveryRowMakesItsOwn() throws {
        let c = try scroll(reuses: false)
        XCTAssertGreaterThanOrEqual(c.made, 100)
        XCTAssertEqual(c.reset, 0)
    }

    /// Outside a lazy layout nothing is kept.
    func testAViewOutsideAListIsReleased() throws {
        let counts = Counts(), shown = mutableStateOf(true)
        try runComposeUiTest(size: CGSize(width: 200, height: 200)) { t in
            try t.setContent {
                if shown.value {
                    UIKitView(factory: { () -> UILabel in counts.made += 1; return UILabel() }, modifier: Modifier.size(50, 50),
                              onReset: { _ in counts.reset += 1 }, onRelease: { _ in counts.released += 1 })
                }
            }
            shown.value = false; try t.waitForIdle()
            XCTAssertEqual([counts.made, counts.reset, counts.released], [1, 0, 1])
        }
    }
}
#endif
