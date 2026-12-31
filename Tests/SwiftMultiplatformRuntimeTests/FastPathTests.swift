import XCTest
@testable import SwiftMultiplatformRuntime

/// The shortcuts for the commonest values answer as the long way does.
final class FastPathTests: XCTestCase {
    private enum Named: String { case a, b }
    private final class Thing {}

    /// Saved values are found again by these hashes: they may not change from one version to the next.
    func testANumberKeyHashesAsItsText() {
        for i in [0, 1, 9, 10, -1, -10, 12345, Int.max, Int.min] {
            var h: UInt64 = 0xcbf2_9ce4_8422_2325
            for b in stableKeyString(i)!.utf8 { h ^= UInt64(b); h = h &* 0x100_0000_01b3 }
            XCTAssertEqual(stableHash(i), Int(truncatingIfNeeded: h), "\(i)")
        }
        XCTAssertNotEqual(stableHash(1), stableHash("1"))
    }

    func testEqualValues() {
        XCTAssertTrue(areEqual(1, 1)); XCTAssertFalse(areEqual(1, 2)); XCTAssertFalse(areEqual(1, 1.0))
        XCTAssertTrue(areEqual(true, true)); XCTAssertFalse(areEqual(true, false))
        XCTAssertTrue(areEqual(0.0, -0.0)); XCTAssertTrue(areEqual(Double.nan, Double.nan)); XCTAssertFalse(areEqual(Double.nan, 1.0))
        XCTAssertTrue(areEqual(Named.a, Named.a)); XCTAssertFalse(areEqual(Named.a, Named.b))
        let a = Thing(), b = Thing()
        XCTAssertTrue(areEqual(a, a)); XCTAssertFalse(areEqual(a, b))
        XCTAssertTrue(areEqual(Optional(a) as Any, a)); XCTAssertFalse(areEqual(Optional<Thing>.none as Any, a))
    }

    /// Two boxes of one number are equal: with 32-bit pointers an `Any` keeps a `Double` in a box, not in itself.
    func testEqualDoublesInTwoBoxes() {
        let parsed = Double("12345.5")!
        XCTAssertTrue(areEqual(12345.5 as Any, parsed as Any)); XCTAssertFalse(areEqual(12345.5 as Any, 12346.5 as Any))
        #if !os(WASI)      // there CGFloat is Double, and XCTest's Foundation has another of the name
        XCTAssertTrue(areEqual(CGFloat(12345.5) as Any, CGFloat(parsed) as Any))
        XCTAssertFalse(areEqual(CGFloat(1.5) as Any, CGFloat(2.5) as Any))
        #endif
    }

    func testTheObjectOfASlot() {
        weak var gone: Thing?
        do {
            let a = Thing(), slot: Any = a
            gone = a
            XCTAssertTrue(slotObject(slot) === a)
        }
        XCTAssertNil(gone, "taking it out of the slot keeps nothing")
        XCTAssertTrue(isEmptySlot(EmptySlot.value)); XCTAssertFalse(isEmptySlot(0))
    }
}
