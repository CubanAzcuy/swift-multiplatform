import XCTest
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform

/// Compose's plain-string text cache: the same answers as the cache all texts share.
@MainActor
final class CompareSpeedStructuresTests: XCTestCase {
    // ParagraphLayoutCache.newLayoutWillBeDifferent: another height that still fits keeps the layout, another width does not.
    func testThePlainTextCacheAnswersAsTheLayouter() {
        let used = FontLoads.used
        FontLoads.used = false        // set for good by any earlier test that loads a font, and then no text is plain
        defer { FontLoads.used = used }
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
        // Another direction, or fonts that changed since, lay out again.
        let left = cache.layoutWithConstraints(t, Constraints(maxW: 100), .ltr)
        XCTAssertFalse(cache.layoutWithConstraints(t, Constraints(maxW: 100), .rtl) === left)
        let right = cache.layoutWithConstraints(t, Constraints(maxW: 100), .rtl)
        let epoch = ParagraphLayoutCache.epoch
        ParagraphLayoutCache.epoch = epoch + 1
        defer { ParagraphLayoutCache.epoch = epoch }
        XCTAssertFalse(cache.layoutWithConstraints(t, Constraints(maxW: 100), .rtl) === right)
    }
}
