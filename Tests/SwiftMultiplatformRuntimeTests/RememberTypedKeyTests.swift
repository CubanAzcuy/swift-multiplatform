/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
import XCTest
@testable import SwiftMultiplatformRuntime

/// The typed `remember` and `changed` answer as the `[AnyHashable]` and `Any` ones do.
final class RememberTypedKeyTests: XCTestCase {
    private final class Ref: Hashable {
        static func == (a: Ref, b: Ref) -> Bool { a === b }
        func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
    }
    private class Base: Hashable {
        static func == (a: Base, b: Base) -> Bool { a === b }
        func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
    }
    private final class Derived: Base {}
    private struct FirstOnly: Hashable {
        let a: Int, b: Int
        static func == (x: FirstOnly, y: FirstOnly) -> Bool { x.a == y.a }
        func hash(into h: inout Hasher) { h.combine(a) }
    }
    private struct Point: Hashable { let x: Double }
    private enum Choice: Hashable { case empty, value(Double), name(String) }

    private struct Step {
        let typed: () -> Void
        let variadic: () -> Void
    }

    private final class Log { var ran: [Bool] = []; var now = false }

    private func step<K: Hashable>(_ k: K, _ log: Log) -> Step {
        Step(typed: {
            _ = remember(k, file: "site", line: 1, column: 1) { log.now = true; return 0 }
        }, variadic: {
            _ = composer().rememberImpl(siteKey("site", 1, 1), keys: [AnyHashable(k)]) { log.now = true; return 0 }
        })
    }

    /// Runs one pass per block in one composition; returns the slots of the last pass.
    @discardableResult
    private func run(_ passes: [() -> Void], after: @escaping () -> Void = {}) -> [Int] {
        let root = TNode("root"), recomposer = Recomposer()
        let composition = Composition(rootNode: root, applier: TApplier(root), recomposer: recomposer)
        let pass = mutableStateOf(0)
        composition.setContent { passes[pass.value](); after() }
        for i in passes.indices.dropFirst() {
            pass.value = i
            Snapshot.sendApplyNotifications()
            recomposer.performRecompose()
        }
        func counts(_ g: [CompositionGroup]) -> [Int] { g.flatMap { [$0.data.count] + counts(Array($0.compositionGroups)) } }
        let result = counts(Array(composition.compositionGroups))
        composition.dispose()
        return result
    }

    private func check(_ name: String, expect: [Bool]? = nil, _ make: (Log) -> [Step],
                       file: StaticString = #filePath, line: UInt = #line) {
        var answers: [[Bool]] = [], slots: [[Int]] = []
        for typed in [true, false] {
            let log = Log()
            let steps = make(log)
            slots.append(run(steps.map { s in typed ? s.typed : s.variadic }, after: { log.ran.append(log.now); log.now = false }))
            answers.append(log.ran)
        }
        XCTAssertEqual(answers[0], answers[1], name, file: file, line: line)
        XCTAssertEqual(slots[0], slots[1], name, file: file, line: line)
        if let expect { XCTAssertEqual(answers[0], expect, name, file: file, line: line) }
    }

    func testPlainKeys() {
        check("int", expect: [true, false, true, false]) { l in [1, 1, 2, 2].map { self.step($0, l) } }
        check("string", expect: [true, false, true]) { l in ["a", "a", "b"].map { self.step($0, l) } }
        check("bool", expect: [true, false, true]) { l in [true, true, false].map { self.step($0, l) } }
    }

    func testFloatingPointKeys() {
        check("nan", expect: [true, false, false, true]) { l in [Double.nan, .nan, .nan, 1].map { self.step($0, l) } }
        check("float nan", expect: [true, false, true]) { l in [Float.nan, .nan, 1].map { self.step($0, l) } }
        check("cgfloat nan") { l in [CGFloat.nan, .nan, 1].map { self.step($0, l) } }
        check("signed zero", expect: [true, false, false]) { l in [0.0, -0.0, 0.0].map { self.step($0, l) } }
        check("optional nan") { l in [Double?.some(.nan), .some(.nan), nil].map { self.step($0, l) } }
        check("struct with nan") { l in [Point(x: .nan), Point(x: .nan), Point(x: 1), Point(x: 1)].map { self.step($0, l) } }
        check("enum with nan") { l in [Choice.value(.nan), .value(.nan), .empty, .empty, .name("a"), .name("a")].map { self.step($0, l) } }
    }

    func testOptionalKeys() {
        check("nil", expect: [true, false, true, false, true]) { l in [Int?.none, nil, 3, 3, nil].map { self.step($0, l) } }
        check("nil of another type") { l in [self.step(Int?.none, l), self.step(String?.none, l), self.step(String?.none, l)] }
        check("optional then plain") { l in [self.step(Int?.some(1), l), self.step(1, l), self.step(Int?.some(1), l)] }
        check("nil then plain") { l in [self.step(Int?.none, l), self.step(1, l), self.step(Int?.none, l)] }
    }

    func testAnotherStoredType() {
        check("numbers") { l in
            [self.step(1, l), self.step(Int8(1), l), self.step(1.0, l), self.step(Float(1), l), self.step(true, l), self.step("1", l),
             self.step(1, l), self.step(2, l)]
        }
        check("erased and not") { l in
            [self.step(1, l), self.step(AnyHashable(1), l), self.step(1, l), self.step(AnyHashable("a"), l), self.step("a", l)]
        }
        check("nan erased") { l in [self.step(Double.nan, l), self.step(AnyHashable(Double.nan), l), self.step(Double.nan, l)] }
    }

    func testObjectsAndCustomEquality() {
        let a = Ref(), b = Ref()
        check("identity", expect: [true, false, true]) { l in [a, a, b].map { self.step($0, l) } }
        let d = Derived(), e = Derived()
        check("subclass", expect: [true, false, false, true]) { l in
            [self.step(d as Base, l), self.step(d as Base, l), self.step(d, l), self.step(e as Base, l)]
        }
        check("own ==", expect: [true, false, true]) { l in
            [FirstOnly(a: 1, b: 1), FirstOnly(a: 1, b: 2), FirstOnly(a: 2, b: 2)].map { self.step($0, l) }
        }
        check("arrays", expect: [true, false, true]) { l in [[1, 2], [1, 2], [2]].map { self.step($0, l) } }
    }

    func testTwoAndThreeKeys() {
        let keys: [(Int, String, Double)] = [(1, "a", .nan), (1, "a", .nan), (1, "b", .nan), (2, "b", .nan), (2, "b", 0), (2, "b", -0.0)]
        for count in [2, 3] {
            var answers: [[Bool]] = []
            var slots: [[Int]] = []
            for typed in [true, false] {
                var ran: [Bool] = [], now = false
                let passes = keys.map { k in { () -> Void in
                    if !typed {
                        let all: [AnyHashable] = count == 2 ? [k.0, k.1] : [k.0, k.1, k.2]
                        _ = composer().rememberImpl(siteKey("site", 2, 1), keys: all) { now = true; return 0 }
                    } else if count == 2 {
                        _ = remember(k.0, k.1, file: "site", line: 2, column: 1) { now = true; return 0 }
                    } else {
                        _ = remember(k.0, k.1, k.2, file: "site", line: 2, column: 1) { now = true; return 0 }
                    }
                } }
                slots.append(run(passes, after: { ran.append(now); now = false }))
                answers.append(ran)
            }
            XCTAssertEqual(answers[0], answers[1])
            XCTAssertEqual(slots[0], slots[1])
            XCTAssertEqual(answers[0], count == 2 ? [true, false, true, true, false, false] : [true, false, true, true, true, false])
        }
    }

    func testTypedChanged() {
        func compare<V>(_ values: [V], _ typed: @escaping (Composer, V) -> Bool, file: StaticString = #filePath, line: UInt = #line) {
            var answers: [[Bool]] = []
            for useTyped in [true, false] {
                var got: [Bool] = []
                run(values.map { v in { () -> Void in
                    let c = composer()
                    c.startGroup(7)
                    got.append(useTyped ? typed(c, v) : c.changed(v as Any))
                    c.endGroup()
                } })
                answers.append(got)
            }
            XCTAssertEqual(answers[0], answers[1], file: file, line: line)
        }
        compare([1, 1, 2]) { $0.changed($1) }
        compare([true, true, false]) { $0.changed($1) }
        compare(["a", "a", "b", ""]) { $0.changed($1) }
        compare([Float.nan, .nan, 0, -0.0, 1]) { $0.changed($1) }
        compare([Double.nan, .nan, 0, -0.0, 1]) { $0.changed($1) }
    }

    func testAreEqualShortcuts() {
        XCTAssertTrue(areEqual("a", "a"))
        XCTAssertFalse(areEqual("a", "b"))
        XCTAssertTrue(areEqual(Float.nan, Float.nan))
        XCTAssertTrue(areEqual(Float(0), Float(-0.0)))
        XCTAssertFalse(areEqual(Float(1), Float(2)))
        XCTAssertTrue(areEqual(CGFloat.nan, CGFloat.nan))
        XCTAssertTrue(areEqual(CGFloat(0), CGFloat(-0.0)))
        XCTAssertFalse(areEqual(CGFloat(1), CGFloat(2)))
    }
}
