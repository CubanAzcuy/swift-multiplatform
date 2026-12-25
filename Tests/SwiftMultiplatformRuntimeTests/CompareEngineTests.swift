/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
import XCTest
@testable import SwiftMultiplatformRuntime

/// What the file by file comparison with Compose 1.13.1 found in the runtime.
final class CompareEngineTests: XCTestCase {
    private enum Side: Int { case left, right }

    func testEnumsWithRawValuesAndOtherIntegersHaveALaunchStableKey() {
        XCTAssertNotNil(stableKeyString(AnyHashable(Side.left)))
        XCTAssertNotEqual(stableKeyString(AnyHashable(Side.left)), stableKeyString(AnyHashable(Side.right)))
        XCTAssertEqual(stableKeyString(AnyHashable(Int64(5))), stableKeyString(AnyHashable(5)))
    }

    func testMovableContentWithTwoAndThreeParameters() {
        let root = TNode("root"), recomposer = Recomposer()
        let comp = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        var seen: [String] = []
        let two = movableContentOf { (a: Int, b: String) in seen.append("\(a)\(b)") }
        let three = movableContentWithReceiverOf { (r: Int, a: Int, b: Int) in seen.append("\(r)\(a)\(b)") }
        comp.setContent {
            two(1, "x")
            three(1, 2, 3)
        }
        XCTAssertEqual(seen, ["1x", "123"])
        comp.dispose()
    }

    func testStateCollectionsShowTheirValue() {
        XCTAssertTrue(mutableStateListOf(1, 2).description.hasPrefix("SnapshotStateList(value=[1, 2])@"))
        XCTAssertTrue(mutableStateSetOf(1).description.hasPrefix("SnapshotStateSet(value=[1])@"))
    }

    func testNumberStates() {
        let i = mutableIntStateOf(1), f = mutableFloatStateOf(0.5)
        i.intValue += 2
        XCTAssertEqual(i.intValue, 3)
        XCTAssertEqual(i.asIntState().intValue, 3)
        XCTAssertEqual(f.floatValue, 0.5)
        XCTAssertEqual(mutableLongStateOf(7).longValue, 7)
        XCTAssertEqual(mutableDoubleStateOf(2).doubleValue, 2)
    }

    func testAMapAndASetThatDoNotChangeStayAsTheyAre() {
        let map = mutableStateMapOf(("a", 1)), set = mutableStateSetOf(1, 2)
        XCTAssertEqual(map.put("a", 1), 1)
        XCTAssertTrue(map.containsKey("a"))
        XCTAssertTrue(map.containsValue(1))
        XCTAssertFalse(set.addAll([1]))
        var writes = 0
        let snapshot = takeMutableSnapshot(writeObserver: { _ in writes += 1 })
        snapshot.enter { _ = map.put("a", 1); _ = set.addAll([1]) }
        snapshot.dispose()
        XCTAssertEqual(writes, 0, "nothing was written")
        XCTAssertTrue(set.retainAll([2, 3]))
        XCTAssertEqual(set.toSet(), [2])
    }

    func testMovingChildrenEitherWay() {
        let applier = TApplier(TNode("root")), helper = AbstractApplier<TNode>(root: applier.root)
        var list = [0, 1, 2, 3, 4]
        helper.move(&list, from: 0, to: 3, count: 2)
        XCTAssertEqual(list, [2, 0, 1, 3, 4])
        helper.move(&list, from: 3, to: 0, count: 2)
        XCTAssertEqual(list, [3, 4, 2, 0, 1])
    }
}
