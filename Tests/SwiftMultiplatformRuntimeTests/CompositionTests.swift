/*
 * Copyright 2019 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's CompositionTests.kt.
import XCTest
#if canImport(Combine)
import Combine
#endif
@testable import SwiftMultiplatformRuntime

final class CompositionTests: CompositionTestCase {
    func testSimple() {
        compose { Text("Hello!") }
        validate { $0.Text("Hello!") }
    }

    func testSimpleChanges() {
        let name = mutableStateOf("Bob")
        compose { Text("Hello \(name.value)") }
        validate { $0.Text("Hello \(name.value)") }
        name.value = "Robert"
        expectChanges()
        validate { $0.Text("Hello \(name.value)") }
    }

    func testComposeAModel() {
        let model = testModel()
        compose { SelectContact(model) }
        validate { v in
            v.Linear { v in
                v.Linear { v in
                    v.Text("Filter:")
                    v.Edit("")
                }
                v.Linear { v in
                    v.Text("Contacts:")
                    v.Linear { v in
                        v.contact(bob)
                        v.contact(jon)
                        v.contact(steve)
                    }
                }
            }
        }
    }

    func testRecomposeWithoutChanges() {
        let model = testModel()
        compose { SelectContact(model) }
        expectNoChanges()
        validate { $0.SelectContact(model) }
    }

    private func validateContacts(_ list: [Contact]) {
        validate { v in
            v.Linear { v in
                v.skip()
                v.Linear { v in
                    v.skip()
                    v.Linear { v in list.forEach { v.contact($0) } }
                }
            }
        }
    }

    func testInsertAContact() {
        let model = testModel([bob, jon])
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            SelectContact(model)
        }
        validateContacts([bob, jon])
        model.add(steve, after: bob)
        scope?.invalidate()
        expectChanges()
        validateContacts([bob, steve, jon])
    }

    func testMoveAContact() {
        let model = testModel([bob, steve, jon])
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            SelectContact(model)
        }
        model.move(steve, after: jon)
        scope?.invalidate()
        expectChanges()
        validateContacts([bob, jon, steve])
    }

    /// MutableList.shuffle: each place is set in turn.
    private func shuffle(_ list: SnapshotStateList<Int>) {
        for (i, v) in Array(list).shuffled().enumerated() { list[i] = v }
    }

    func testSeveralArbitraryMoves() {
        let list = SnapshotStateList(Array(0..<10))
        let position = mutableIntStateOf(-1)
        compose {
            for item in list {
                key(item) { Text("Item \(item)") }
            }
        }
        func check() { validate { v in for item in list { v.Text("Item \(item)") } } }
        check()
        for it in 0..<10 {
            position.intValue = it
            shuffle(list)
            expectChanges()
            check()
        }
        position.intValue = -1
        shuffle(list)
        expectChanges()
        check()
    }

    func testChangeTheFilter() {
        let model = testModel([bob, steve, jon])
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            SelectContact(model)
        }
        model.filter = "Jon"
        scope?.invalidate()
        expectChanges()
        validateContacts([jon])
    }

    func testConditionalNode() {
        let condition = mutableStateOf(false)
        compose {
            Linear {
                Text("A")
                Composable {
                    if condition.value {
                        Linear { Text("B") }
                    }
                }
            }
        }
        validate { v in
            v.Linear { v in
                v.Text("A")
                if condition.value { v.Linear { $0.Text("B") } }
            }
        }
        for _ in 0..<10 {
            condition.value.toggle()
            advance()
            revalidate()
        }
    }

    func testComposeCompositionWithMultipleRoots() {
        let reports = [jim_reports_to_sally, rob_reports_to_alice, clark_reports_to_lois]
        compose { ReportsReport(reports) }
        validate { $0.ReportsReport(reports) }
    }

    func testMoveCompositionWithMultipleRoots() {
        var reports = [jim_reports_to_sally, rob_reports_to_alice, clark_reports_to_lois]
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            ReportsReport(reports)
        }
        reports = [jim_reports_to_sally, clark_reports_to_lois, rob_reports_to_alice]
        scope?.invalidate()
        expectChanges()
        validate { $0.ReportsReport(reports) }
    }

    func testReplace() {
        var includeA = true
        var scope: RecomposeScope?
        func Composition() {
            Composable {
                scope = currentRecomposeScope
                Text("Before")
                if includeA {
                    Linear { Text("A") }
                } else {
                    Edit("B")
                }
                Text("After")
            }
        }
        func check() {
            validate { v in
                v.Text("Before")
                if includeA { v.Linear { $0.Text("A") } } else { v.Edit("B") }
                v.Text("After")
            }
        }
        compose { Composition() }
        check()
        includeA = false
        scope?.invalidate()
        expectChanges()
        check()
        includeA = true
        scope?.invalidate()
        expectChanges()
        check()
        scope?.invalidate()
        expectNoChanges()
    }

    func testInsertWithMultipleRoots() {
        var chars = ["a", "b", "c"]
        var scope: RecomposeScope?
        func Chars(_ chars: [String], file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
            Composable([chars], file: file, line: line, column: column) { Repeated(of: chars) { c in Composable([c]) { Text(c) } } }
        }
        compose {
            scope = currentRecomposeScope
            Chars(chars)
            Chars(chars)
            Chars(chars)
        }
        func check() { validate { v in for _ in 0..<3 { chars.forEach { v.Text($0) } } } }
        check()
        chars = ["a", "b", "x", "c"]
        scope?.invalidate()
        expectChanges()
        check()
    }

    func testSimpleSkipping() {
        let points = [Point(1, 2), Point(2, 3)]
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            Points(points)
        }
        validate { $0.Points(points) }
        scope?.invalidate()
        expectNoChanges()
    }

    /// The tree is the same whether or not a row ran again, so count the runs.
    func testUnchangedRowsAreSkipped() {
        let points = [Point(1, 2), Point(2, 3)]
        let second = mutableStateOf(Point(2, 3))
        var runs: [Point: Int] = [:]
        var scope: RecomposeScope?
        func row(_ point: Point) { Composable([point]) { runs[point, default: 0] += 1; Text("\(point.x)") } }
        compose {
            scope = currentRecomposeScope
            row(points[0])
            row(second.value)
        }
        scope?.invalidate()
        advance()
        XCTAssertEqual([Point(1, 2): 1, Point(2, 3): 1], runs, "unchanged rows are skipped")
        second.value = Point(4, 5)
        advance()
        XCTAssertEqual([Point(1, 2): 1, Point(2, 3): 1, Point(4, 5): 1], runs, "only the changed one ran")
    }

    func testMovingMemoization() {
        var points = [Point(1, 2), Point(2, 3), Point(4, 5), Point(6, 7)]
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            Points(points)
        }
        validate { $0.Points(points) }
        points = [Point(1, 2), Point(4, 5), Point(2, 3), Point(6, 7)]
        scope?.invalidate()
        expectChanges()
        validate { $0.Points(points) }
    }

    private func Reporter(_ report: Report?, _ inside: @escaping (Report) -> Void = { _ in }) {
        Composable([report as Any]) {
            if let report {
                inside(report)
                Text(report.from)
                Text("reports to")
                Text(report.to)
            } else {
                Text("no report to report")
            }
        }
    }

    func testComponent() {
        let reports = [jim_reports_to_sally, rob_reports_to_alice, clark_reports_to_lois]
        compose { Linear { Repeated(of: reports) { self.Reporter($0) } } }
        validate { v in
            v.Linear { v in
                v.ReportsTo(jim_reports_to_sally)
                v.ReportsTo(rob_reports_to_alice)
                v.ReportsTo(clark_reports_to_lois)
            }
        }
        expectNoChanges()
    }

    private func attributes(_ values: Int...) {
        let text = values.map(String.init).joined(separator: " ")
        compose { Composable(values) { Linear { Text(text) } } }
        validate { v in v.Linear { $0.Text(text) } }
    }

    func testComposeTwoAttributeComponent() { attributes(41, 42) }
    func testComposeThreeAttributeComponent() { attributes(41, 42, 43) }
    func testComposeFourOrMoreAttributeComponent() { attributes(41, 42, 43, 44) }

    func testSkippingACall() {
        var showThree = false
        var scope: RecomposeScope?
        func Show(_ value: Int) {
            Composable([value]) {
                Linear { Text("\(value)") }
                Linear { Text("value") }
            }
        }
        func Test(_ showThree: Bool) {
            Composable([showThree]) {
                Show(1)
                Show(2)
                if showThree { Show(3) }
            }
        }
        compose {
            scope = currentRecomposeScope
            Test(showThree)
        }
        func check() {
            validate { v in
                for value in showThree ? [1, 2, 3] : [1, 2] {
                    v.Linear { $0.Text("\(value)") }
                    v.Linear { $0.Text("value") }
                }
            }
        }
        check()
        showThree = true
        scope?.invalidate()
        expectChanges()
        check()
    }

    private func constructorParameter(thenNoChanges: Bool) {
        func One(_ first: Int) { Composable([first]) { Text("\(first)") } }
        func CallOne(_ value: Int) { Composable([value]) { One(value) } }
        var value = 42
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            CallOne(value)
        }
        validate { $0.Text("42") }
        value = 43
        scope?.invalidate()
        expectChanges()
        validate { $0.Text("43") }
        if thenNoChanges {
            scope?.invalidate()
            expectNoChanges()
        }
    }

    func testComponentWithVarConstructorParameter() { constructorParameter(thenNoChanges: false) }
    func testComponentWithValConstructorParameter() { constructorParameter(thenNoChanges: true) }

    private func demotePerry(newKey: Bool) {
        var loisScope: RecomposeScope?
        var groupKey = 0
        func Reporter(_ report: Report) {
            Composable([report]) {
                if report.from == "Lois" || report.to == "Lois" { loisScope = currentRecomposeScope }
                key(groupKey) {
                    Text(report.from)
                    Text("reports to")
                    Text(report.to)
                }
            }
        }
        let r = Report("Lois", "Perry")
        let reports = [jim_reports_to_sally, rob_reports_to_alice, clark_reports_to_lois, r]
        compose { Linear { Repeated(of: reports) { Reporter($0) } } }
        validate { $0.ReportsReport(reports) }
        expectNoChanges()
        r.from = "Perry"
        r.to = "Lois"
        if newKey { groupKey = 2 }
        loisScope?.invalidate()
        expectChanges()
        validate { $0.ReportsReport(reports) }
    }

    func testComposePartOfTree() { demotePerry(newKey: false) }
    func testRecomposeWithReplace() { demotePerry(newKey: true) }

    func testInvalidationAfterRemoval() {
        var loisScope: RecomposeScope?
        func Reporter(_ report: Report) {
            Composable([report]) {
                let scope = currentRecomposeScope
                if report.from == "Lois" || report.to == "Lois" { loisScope = scope }
                key(0) {
                    Text(report.from)
                    Text("reports to")
                    Text(report.to)
                }
            }
        }
        let r = Report("Lois", "Perry")
        let reports = [jim_reports_to_sally, rob_reports_to_alice, clark_reports_to_lois, r]
        var filtering = false
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            Linear {
                Repeated(of: reports) { report in
                    if !filtering || report.from != "Lois" && report.to != "Lois" { Reporter(report) }
                }
            }
        }
        validate { $0.ReportsReport(reports) }
        filtering = true
        scope?.invalidate()
        expectChanges()
        validate { $0.ReportsReport([jim_reports_to_sally, rob_reports_to_alice]) }
        loisScope?.invalidate()
        expectNoChanges()
        validate { $0.ReportsReport([jim_reports_to_sally, rob_reports_to_alice]) }
    }

    // MARK: remember()

    private final class Wrapper {
        init(_ count: inout Int) { count += 1 }
    }

    func testSimpleRemember() {
        var count = 0
        var scope: RecomposeScope?
        func Test(_ value: Int) {
            Composable([value]) {
                scope = currentRecomposeScope
                _ = remember { Wrapper(&count) }
                Text("value = \(value)")
            }
        }
        compose { Test(1) }
        validate { $0.Text("value = 1") }
        XCTAssertEqual(1, count)
        scope?.invalidate()
        expectNoChanges()
        XCTAssertEqual(1, count)
    }

    func testRememberOneParameter() {
        var count = 0
        func Test(_ value: Int) {
            Composable([value]) {
                let w = remember(value) { () -> Int in count += 1; return value }
                Text("value = \(w)")
            }
        }
        var value = 1
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            Test(value)
        }
        validate { $0.Text("value = 1") }
        value = 2
        scope?.invalidate()
        expectChanges()
        validate { $0.Text("value = 2") }
        scope?.invalidate()
        expectNoChanges()
        validate { $0.Text("value = 2") }
        XCTAssertEqual(2, count)
    }

    /// Google's two to five parameters: the last one changes (both of the last two for four), once.
    private func rememberParameters(_ start: [Int], _ next: [Int]) {
        var count = 0
        var values = start
        var scope: RecomposeScope?
        func text(_ v: [Int]) -> String { v.map(String.init).joined(separator: " ") }
        func Test(_ v: [Int]) {
            Composable(v) {
                let w = remember(v[0], v[1...].map { $0 }) { () -> String in count += 1; return text(v) }
                Text(w)
            }
        }
        compose {
            scope = currentRecomposeScope
            Test(values)
        }
        validate { $0.Text(text(start)) }
        values = next
        scope?.invalidate()
        expectChanges()
        validate { $0.Text(text(next)) }
        scope?.invalidate()
        expectNoChanges()
        validate { $0.Text(text(next)) }
        XCTAssertEqual(2, count)
    }

    func testRememberTwoParameters() { rememberParameters([1, 2], [2, 3]) }
    func testRememberThreeParameters() { rememberParameters([1, 2, 3], [1, 2, 4]) }
    func testRememberFourParameters() { rememberParameters([1, 2, 3, 4], [1, 2, 4, 5]) }
    func testRememberFiveParameters() { rememberParameters([1, 2, 3, 4, 5], [1, 2, 3, 4, 6]) }

    func testInsertGroupInContainer() {
        let values = SnapshotStateList([0])
        func Composition() { Composable { Linear { for value in values { Composable([value]) { Text("\(value)") } } } } }
        // A loop's calls share a call site, as in Compose.
        compose { Composition() }
        func check() { validate { v in v.Linear { v in for value in values { v.Text("\(value)") } } } }
        check()
        for i in 1...10 {
            values.add(i)
            expectChanges()
            check()
        }
    }

    // b/148273328
    func testInsertInGroups() {
        let threeVisible = mutableStateOf(false)
        compose {
            Linear {
                Text("one")
                Text("two")
                if threeVisible.value {
                    Text("three")
                    Text("four")
                }
                Linear { Text("five") }
            }
        }
        func check() {
            validate { v in
                v.Linear { v in
                    v.Text("one")
                    v.Text("two")
                    if threeVisible.value {
                        v.Text("three")
                        v.Text("four")
                    }
                    v.Linear { $0.Text("five") }
                }
            }
        }
        check()
        threeVisible.value = true
        expectChanges()
        check()
    }

    func testStartJoin() {
        let text = mutableStateOf("Starting")
        compose { Composable { Linear { Text(text.value) } } }
        func check() { validate { v in v.Linear { $0.Text(text.value) } } }
        check()
        text.value = "Ending"
        expectChanges()
        check()
    }

    private func invalidateJoin(nestedFirst: Bool) {
        let text = mutableStateOf("Starting")
        let includeNested = mutableStateOf(true)
        compose {
            Composable {
                Linear {
                    if nestedFirst, includeNested.value { Text("Nested in \(text.value)") }
                    Text(text.value)
                    if !nestedFirst, includeNested.value { Text("Nested in \(text.value)") }
                }
            }
        }
        func check() {
            validate { v in
                v.Linear { v in
                    if nestedFirst, includeNested.value { v.Text("Nested in \(text.value)") }
                    v.Text(text.value)
                    if !nestedFirst, includeNested.value { v.Text("Nested in \(text.value)") }
                }
            }
        }
        check()
        text.value = "Ending"
        includeNested.value = false
        expectChanges()
        check()
        expectNoChanges()
        check()
    }

    func testInvalidateJoin_End() { invalidateJoin(nestedFirst: false) }
    func testInvalidateJoin_Start() { invalidateJoin(nestedFirst: true) }

    // b/132638679
    func testJoinInvalidate() {
        var texts = 5
        var outerScope: RecomposeScope?
        var innerScope: RecomposeScope?
        var forceInvalidate = false
        compose {
            Composable {
                Linear {
                    outerScope = currentRecomposeScope
                    for _ in 0..<texts { Text("Some text") }
                    // Container is an inline composable without a group of its own.
                    Text("Some text")
                    // Force the invalidation to survive the compose
                    let innerInvalidate = currentRecomposeScope
                    innerScope = innerInvalidate
                    if forceInvalidate {
                        innerInvalidate?.invalidate()
                        forceInvalidate = false
                    }
                }
            }
        }
        texts = 4
        outerScope?.invalidate()
        innerScope?.invalidate()
        forceInvalidate = true
        expectChanges()
        texts = 3
        outerScope?.invalidate()
        forceInvalidate = true
        expectChanges()
        expectNoChanges()
    }

    // MARK: RememberObserver

    private final class Entered: RememberObserver {
        var count = 0
        func onRemembered() { count += 1 }
        func onForgotten() { count -= 1 }
        func onAbandoned() { XCTAssertEqual(0, count, "onAbandoned called after onRemembered") }
    }

    func testRememberObserver_Remember_Simple() {
        let remembered = Entered()
        var scope: RecomposeScope?
        compose {
            Composable {
                Linear {
                    scope = currentRecomposeScope
                    _ = remember { remembered }
                    Text("Some text")
                }
            }
        }
        func check() { validate { v in v.Linear { $0.Text("Some text") } } }
        check()
        XCTAssertEqual(1, remembered.count, "object should have been notified of a remember")
        scope?.invalidate()
        expectNoChanges()
        check()
        XCTAssertEqual(1, remembered.count, "Object should have only been notified once")
    }

    func testRememberObserver_Remember_SingleNotification() {
        let remembered = Entered()
        let value = mutableIntStateOf(0)
        compose {
            Composable {
                Linear {
                    XCTAssertTrue(remember { remembered } === remembered)
                    Text("Some text \(value.value)")
                }
                Linear {
                    XCTAssertTrue(remember { remembered } === remembered)
                    Text("Some other text \(value.value)")
                }
            }
        }
        func check() {
            validate { v in
                v.Linear { $0.Text("Some text \(value.value)") }
                v.Linear { $0.Text("Some other text \(value.value)") }
            }
        }
        check()
        XCTAssertEqual(2, remembered.count, "object should have been notified remembered twice")
        value.value += 1
        expectChanges()
        check()
        XCTAssertEqual(2, remembered.count, "Object should have only been notified twice")
    }

    func testRememberObserver_Forget_Simple() {
        let remembered = Entered()
        var scope: RecomposeScope?
        var value = true
        compose {
            scope = currentRecomposeScope
            let include = value
            Composable([include]) {
                Linear {
                    if include {
                        Linear {
                            _ = remember { remembered }
                            Text("Some text")
                        }
                    }
                }
            }
        }
        func check(_ include: Bool) { validate { v in v.Linear { v in if include { v.Linear { $0.Text("Some text") } } } } }
        check(true)
        XCTAssertEqual(1, remembered.count)
        scope?.invalidate()
        expectNoChanges()
        check(true)
        XCTAssertEqual(1, remembered.count)
        value = false
        scope?.invalidate()
        expectChanges()
        check(false)
        XCTAssertEqual(0, remembered.count, "Object should have been notified of a forget")
    }

    func testRemember_Forget_ForgetOnRemember() {
        var expectedRemember = true, expectedForget = true
        final class Strict: RememberObserver {
            var count = 0
            var expectedRemember: () -> Bool = { true }, expectedForget: () -> Bool = { true }
            func onRemembered() {
                let first = count == 0
                count += 1
                XCTAssertTrue(first && expectedRemember(), "No remember expected")
            }
            func onForgotten() {
                count -= 1
                XCTAssertTrue(count == 0 && expectedForget(), "No forget expected")
            }
            func onAbandoned() { XCTAssertEqual(0, count, "onAbandon called after onRemember") }
        }
        let remembered = Strict()
        remembered.expectedRemember = { expectedRemember }
        remembered.expectedForget = { expectedForget }
        func Branch(_ text: String) {
            Linear {
                XCTAssertTrue(remember { remembered } === remembered)
                Text(text)
            }
        }
        expectedForget = false
        var a = true, b = false, c = false
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            let values = (a, b, c)
            Composable([values.0, values.1, values.2]) {
                Linear {
                    if values.0 { key(1) { Branch("a") } }
                    if values.1 { key(2) { Branch("b") } }
                    if values.2 { key(3) { Branch("c") } }
                }
            }
        }
        func check(_ text: String?) { validate { v in v.Linear { v in if let text { v.Linear { $0.Text(text) } } } } }
        check("a")
        XCTAssertEqual(1, remembered.count, "object should have been notified of an enter")
        expectedRemember = false
        scope?.invalidate()
        expectNoChanges()
        check("a")
        XCTAssertEqual(1, remembered.count, "Object should have only been notified once")
        expectedRemember = true
        expectedForget = true
        (a, b, c) = (false, true, false)
        scope?.invalidate()
        expectChanges()
        check("b")
        XCTAssertEqual(1, remembered.count, "No enter or leaves")
        (a, b, c) = (false, false, true)
        scope?.invalidate()
        expectChanges()
        check("c")
        XCTAssertEqual(1, remembered.count, "No enter or leaves")
        (a, b, c) = (true, false, false)
        scope?.invalidate()
        expectChanges()
        check("a")
        XCTAssertEqual(1, remembered.count, "No enter or leaves")
        expectedRemember = false
        (a, b, c) = (false, false, false)
        scope?.invalidate()
        expectChanges()
        check(nil)
        XCTAssertEqual(0, remembered.count, "A leave")
    }

    func testRemember_Forget_ForgetOnReplace() {
        let first = Entered(), second = Entered()
        var object: AnyObject = first
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            let obj = object
            Composable([obj]) {
                Linear {
                    key(1) {
                        Linear {
                            _ = remember(ObjectIdentifier(obj)) { obj }
                            Text("Some value")
                        }
                    }
                }
            }
        }
        func check() { validate { v in v.Linear { v in v.Linear { $0.Text("Some value") } } } }
        check()
        XCTAssertEqual(1, first.count, "first object should enter")
        XCTAssertEqual(0, second.count, "second object should not have entered")
        object = second
        scope?.invalidate()
        expectChanges()
        check()
        XCTAssertEqual(0, first.count, "first object should have left")
        XCTAssertEqual(1, second.count, "second object should have entered")
        object = NSObject()
        scope?.invalidate()
        expectChanges()
        check()
        XCTAssertEqual(0, first.count, "first object should have left")
        XCTAssertEqual(0, second.count, "second object should have left")
    }

    func testRemember_forget_forgetAfterPredecessorReplaced() {
        let remembered = Entered()
        var keyValue = 0
        var include = true
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            if include {
                Linear {
                    key(keyValue) { Linear { Text("Some value") } }
                    _ = remember { remembered }
                }
            }
        }
        func check() { validate { v in if include { v.Linear { v in v.Linear { $0.Text("Some value") } } } } }
        check()
        XCTAssertEqual(1, remembered.count, "object should enter")
        keyValue += 1
        scope?.invalidate()
        expectChanges()
        check()
        XCTAssertEqual(1, remembered.count, "object should still be remembered")
        include = false
        scope?.invalidate()
        expectChanges()
        check()
        XCTAssertEqual(0, remembered.count, "object should have left")
    }

    // MARK: order of RememberObserver

    private final class Order {
        var next = 0
        var objects: [Ordered] = []
        func make(_ name: String) -> Ordered {
            let o = Ordered(name, self)
            objects.append(o)
            return o
        }
        var entered: [String] { objects.sorted { $0.rememberOrder < $1.rememberOrder }.map(\.name) }
        var left: [String] { objects.sorted { $0.forgetOrder < $1.forgetOrder }.map(\.name) }
    }

    private final class Ordered: RememberObserver {
        let name: String
        unowned let order: Order
        var count = 0, rememberOrder = -1, forgetOrder = -1
        init(_ name: String, _ order: Order) { self.name = name; self.order = order }
        func onRemembered() {
            XCTAssertEqual(-1, rememberOrder, "Only one call to onRemembered expected")
            rememberOrder = order.next
            order.next += 1
            count += 1
        }
        func onForgotten() {
            XCTAssertEqual(-1, forgetOrder, "Only one call to onForgotten expected")
            forgetOrder = order.next
            order.next += 1
            count -= 1
        }
        func onAbandoned() { XCTAssertEqual(0, count, "onAbandoned called after onRemembered") }
    }

    private let inOrder = ["L0B", "L1B", "L2B", "L3B", "Leaf", "L3A", "L2A", "L1A", "L0A"]

    private func nestedOrder() {
        let order = Order()
        func used(_: Any) {}
        func Tree() {
            Composable {
                used(remember { order.make("L0B") })
                Linear {
                    used(remember { order.make("L1B") })
                    Linear {
                        used(remember { order.make("L2B") })
                        Linear {
                            used(remember { order.make("L3B") })
                            Linear { used(remember { order.make("Leaf") }) }
                            used(remember { order.make("L3A") })
                        }
                        used(remember { order.make("L2A") })
                    }
                    used(remember { order.make("L1A") })
                }
                used(remember { order.make("L0A") })
            }
        }
        let includeTree = mutableStateOf(true)
        compose { if includeTree.value { Tree() } }
        XCTAssertTrue(order.objects.allSatisfy { $0.count == 1 }, "All object should have entered")
        includeTree.value = false
        expectChanges()
        XCTAssertTrue(order.objects.allSatisfy { $0.count == 0 }, "All object should have left")
        XCTAssertEqual(inOrder, order.entered, "Expected enter order")
        XCTAssertEqual(["L0A", "L1A", "L2A", "L3A", "Leaf", "L3B", "L2B", "L1B", "L0B"], order.left, "Expected exit order")
    }

    func testRemember_RememberForgetNestedOrder() { nestedOrder() }
    /// Google's `InlineLinear` is the same call here.
    func testRemember_RememberForgetNestedOrder_Inline() { nestedOrder() }

    func testRemember_RememberForgetNestedOrder_Incremental() {
        let order = Order()
        func used(_: Any) {}
        let level = mutableIntStateOf(0)
        func Tree() {
            Composable {
                used(remember { order.make("L0B") })
                Linear {
                    if level.value >= 1 {
                        used(remember { order.make("L1B") })
                        if level.value >= 2 {
                            Linear {
                                used(remember { order.make("L2B") })
                                if level.value >= 3 {
                                    Linear {
                                        used(remember { order.make("L3B") })
                                        if level.value >= 4 {
                                            Linear { used(remember { order.make("Leaf") }) }
                                        }
                                        used(remember { order.make("L3A") })
                                    }
                                }
                                used(remember { order.make("L2A") })
                            }
                        }
                        used(remember { order.make("L1A") })
                    }
                }
                used(remember { order.make("L0A") })
            }
        }
        let includeTree = mutableStateOf(true)
        compose { if includeTree.value { Tree() } }
        while level.value < 4 {
            level.value += 1
            expectChanges()
        }
        XCTAssertTrue(order.objects.allSatisfy { $0.count == 1 }, "All object should have entered")
        includeTree.value = false
        expectChanges()
        XCTAssertTrue(order.objects.allSatisfy { $0.count == 0 }, "All object should have left")
        XCTAssertEqual(["L0B", "L0A", "L1B", "L1A", "L2B", "L2A", "L3B", "L3A", "Leaf"], order.entered, "Expected enter order")
        // Even though the enter order is incremental, onForgotten is called in the same order as if it all came in at once.
        XCTAssertEqual(["L0A", "L1A", "L2A", "L3A", "Leaf", "L3B", "L2B", "L1B", "L0B"], order.left, "Expected exit order")
    }

    func testRemember_RememberForgetOrder() {
        let order = Order()
        func RememberUser(_ name: String) {
            Composable([name]) {
                Linear {
                    _ = remember(name) { order.make(name) }
                    Text(name)
                }
            }
        }
        func Tree() {
            Composable {
                Linear {
                    RememberUser("A")
                    Linear {
                        RememberUser("B")
                        Linear {
                            RememberUser("C")
                            RememberUser("D")
                        }
                        RememberUser("E")
                        RememberUser("F")
                        Linear {
                            RememberUser("G")
                            RememberUser("H")
                            Linear { RememberUser("I") }
                        }
                        RememberUser("J")
                    }
                }
            }
        }
        let value = mutableStateOf(true)
        compose { let include = value.value; Composable([include]) { Linear { if include { Tree() } } } }
        XCTAssertTrue(order.objects.allSatisfy { $0.count == 1 }, "All object should have entered")
        value.value = false
        expectChanges()
        XCTAssertTrue(order.objects.allSatisfy { $0.count == 0 }, "All object should have left")
        XCTAssertEqual(["A", "B", "C", "D", "E", "F", "G", "H", "I", "J"], order.entered, "Expected enter order")
        XCTAssertEqual(["J", "I", "H", "G", "F", "E", "D", "C", "B", "A"], order.left, "Expected leave order")
    }

    func testRemember_RememberForgetOrder_NonRestartable() {
        let order = Order()
        func RememberUser(_ name: String, line: UInt = #line, column: UInt = #column) {
            _ = remember(name, line: line, column: column) { order.make(name) }
        }
        func Tree() {
            Composable {
                Linear {
                    RememberUser("A")
                    Linear {
                        RememberUser("B")
                        Linear {
                            RememberUser("C")
                            RememberUser("D")
                        }
                        RememberUser("E")
                        RememberUser("F")
                        Linear {
                            RememberUser("G")
                            RememberUser("H")
                            Linear { RememberUser("I") }
                            RememberUser("J")
                        }
                        RememberUser("K")
                    }
                }
            }
        }
        let value = mutableStateOf(true)
        compose { let include = value.value; Composable([include]) { Linear { if include { Tree() } } } }
        XCTAssertTrue(order.objects.allSatisfy { $0.count == 1 }, "All object should have entered")
        value.value = false
        expectChanges()
        XCTAssertTrue(order.objects.allSatisfy { $0.count == 0 }, "All object should have left")
        XCTAssertEqual(["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K"], order.entered, "Expected enter order")
        XCTAssertEqual(["K", "J", "I", "H", "G", "F", "E", "D", "C", "B", "A"], order.left, "Expected leave order")
    }

    // MARK: order, abandoning, keys

    func testRememberObserver_RememberForgetOrder_ReplaceOnRecompose() {
        final class Data: RememberObserver {
            let name: String, data: Int
            var forgotten: (Data) -> Void = { _ in }
            init(_ name: String, _ data: Int) { self.name = name; self.data = data }
            func onRemembered() {}
            func onForgotten() { forgotten(self) }
            func onAbandoned() {}
        }
        var order: [String] = []
        func RememberUser(_ name: String, _ data: Int, line: UInt = #line, column: UInt = #column) {
            _ = remember(name, data, line: line, column: column) { () -> Data in
                let d = Data(name, data)
                d.forgotten = { order.append("\($0.name):\($0.data)") }
                return d
            }
        }
        let changing = mutableIntStateOf(0)
        func Tree() {
            Composable {
                Linear {
                    RememberUser("A", changing.value)
                    RememberUser("B", 10)
                }
            }
        }
        let includeTree = mutableStateOf(true)
        compose { let include = includeTree.value; Composable([include]) { Linear { if include { Tree() } } } }
        changing.value += 1
        advance()
        includeTree.value = false
        advance()
        XCTAssertEqual("A:0, B:10, A:1", order.joined(separator: ", "))
    }

    private final class MustAbandon: RememberObserver {
        var abandoned = 0
        func onRemembered() { XCTFail("Unexpected call to onRemembered") }
        func onForgotten() { XCTFail("Unexpected call to onForgotten") }
        func onAbandoned() { abandoned += 1 }
    }
    private struct Thrown: Error {}

    /// Where Kotlin's content throws, a Swift composable reports the error: the pass is abandoned.
    func testRememberObserver_Abandon_Simple() {
        let observed = MustAbandon()
        compose {
            _ = remember { observed }
            reportCompositionError(Thrown())
        }
        XCTAssertTrue(composition.lastError is Thrown)
        XCTAssertEqual(1, observed.abandoned)
    }

    func testRememberObserver_Abandon_Recompose_GapBuffer() {
        let observed = MustAbandon()
        let rememberObject = mutableStateOf(false)
        compose {
            if rememberObject.value {
                _ = remember { observed }
                reportCompositionError(Thrown())
            }
        }
        XCTAssertEqual(0, observed.abandoned)
        rememberObject.value = true
        advance(ignorePendingWork: true)
        XCTAssertTrue(composition.lastError is Thrown)
        XCTAssertEqual(1, observed.abandoned)
    }

    func testRemember_OrderingWithAlternatingEffects() {
        final class Named: RememberObserver {
            let name: String
            let log: (String) -> Void
            init(_ name: String, _ log: @escaping (String) -> Void) { self.name = name; self.log = log }
            func onRemembered() { log("R[\(name)]") }
            func onForgotten() { log("F[\(name)]") }
            func onAbandoned() { log("A[\(name)]") }
        }
        var order: [String] = []
        let log = { (s: String) in order.append(s) }
        let showContent = mutableStateOf(true)
        let runEffects = mutableStateOf(false)
        compose {
            if showContent.value {
                _ = remember { Named("1", log) }
                if runEffects.value { SideEffect {} }
                _ = remember { Named("2", log) }
                if runEffects.value { SideEffect {} }
                _ = remember { Named("3", log) }
                if runEffects.value { SideEffect {} }
                _ = remember { Named("4", log) }
                if runEffects.value { SideEffect {} }
            }
        }
        showContent.value = false
        advance()
        XCTAssertEqual("R[1], R[2], R[3], R[4], F[4], F[3], F[2], F[1]", order.joined(separator: ", "))
    }

    func testSwappingGroups() {
        final class Kept {}
        var items = [0, 1, 2, 3, 4], made: [Int: Kept] = [:], order: [Int] = []
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            for item in items {
                key(item) {
                    let kept = remember { Kept() }
                    XCTAssertTrue((made[item] ?? kept) === kept, "group \(item) came along")
                    made[item] = kept
                    order.append(item)
                }
            }
        }
        order = []
        items[2] = 3
        items[3] = 2
        scope?.invalidate()
        // The groups have no nodes. Kotlin counts the changes to the slot table; what a group remembers shows the same.
        XCTAssertTrue(advance())
        XCTAssertEqual(order, [0, 1, 3, 2, 4])
    }

    func testMovingSlotsButNotNodes() {
        let order = SnapshotStateList([1, 2, 3, 4, 5])
        let includeText = mutableStateMapOf((4, 4))
        compose {
            for i in order {
                key(i) {
                    if includeText.containsKey(i) { Text("Text for \(i)") }
                }
            }
            Text("End")
        }
        validate { v in
            for i in order where includeText.containsKey(i) { v.Text("Text for \(i)") }
            v.Text("End")
        }
        let third = order[2], fifth = order[4]
        order[2] = fifth
        order[4] = third
        includeText.removeValue(forKey: 4)
        includeText[3] = 3
        expectChanges()
        revalidate()
    }

    func testObservationScopes() {
        var states: [MutableState<Int>] = []
        var iterations = 0
        compose {
            Composable {
                let s1 = mutableIntStateOf(iterations)
                iterations += 1
                Text("s1 \(s1.intValue)")
                states.append(s1)
                let s2 = mutableIntStateOf(iterations)
                iterations += 1
                Text("s2 \(s2.intValue)")
                states.append(s2)
            }
        }
        for _ in 0..<10 {
            states.last!.value += 1
            expectChanges()
        }
        states.first!.value += 1
        expectNoChanges()
    }

    func testApplierBeginEndCallbacks() {
        final class Checking: Applier {
            var began = 0, ended = 0
            func onBeginChanges() { began += 1 }
            func onEndChanges() { ended += 1 }
            func insert(parent: AnyObject, index: Int, node: AnyObject) {}
            func remove(parent: AnyObject, index: Int, count: Int) {}
            func move(parent: AnyObject, from: Int, to: Int, count: Int) {}
            func clear() {}
        }
        final class Once: RememberObserver {
            let run: () -> Void
            init(_ run: @escaping () -> Void) { self.run = run }
            func onRemembered() { run() }
            func onForgotten() {}
            func onAbandoned() {}
        }
        let applier = Checking()
        let own = Composition(rootNode: View("root"), applier: applier, recomposer: recomposer)
        defer { own.dispose() }
        var checks: [String] = []
        func check(_ name: String) {
            XCTAssertEqual(1, applier.began, "onBeginChanges during \(name)")
            XCTAssertEqual(1, applier.ended, "onEndChanges during \(name)")
            checks.append(name)
        }
        own.setContent {
            XCTAssertEqual(0, applier.began, "onBeginChanges during composition")
            XCTAssertEqual(0, applier.ended, "onEndChanges during composition")
            checks.append("composition")
            SideEffect { check("SideEffect") }
            _ = remember { Once { check("RememberObserver") } }
        }
        XCTAssertEqual(["composition", "RememberObserver", "SideEffect"], checks, "expected order of calls")
    }

    func testInvalidationOfRemovedContent() {
        var s1Scope: RecomposeScope?
        let viewS1 = mutableStateOf(true)
        var performBackwardsWrite = true
        func S1() {
            Composable {
                s1Scope = currentRecomposeScope
                Text("In s1")
            }
        }
        func S2() { Composable { Text("In s2") } }
        compose {
            Composable {
                Text("\(viewS1.value)")
                Composable {
                    if viewS1.value { S1() }
                    S2()
                }
                if performBackwardsWrite {
                    // This forces the equivalent of a backwards write.
                    s1Scope?.invalidate()
                    performBackwardsWrite = false
                }
            }
        }
        func check() {
            validate { v in
                v.Text("\(viewS1.value)")
                if viewS1.value { v.Text("In s1") }
                v.Text("In s2")
            }
        }
        check()
        s1Scope?.invalidate()
        performBackwardsWrite = true
        expectNoChanges()
        check()
        viewS1.value = false
        performBackwardsWrite = true
        expectChanges()
        check()
    }

    func testReadingDerivedState_invalidatesWhenValueNotChanged() {
        let state = mutableIntStateOf(0)
        let condition = mutableStateOf(false)
        let derived = derivedStateOf { !condition.value ? 0 : state.value }
        compose { Text("\(derived.value)") }
        validate { $0.Text("\(derived.value)") }
        condition.value = true
        expectNoChanges()
        revalidate()
        state.value += 1
        expectChanges()
        revalidate()
    }

    func testRememberAfterLoop() {
        let count = mutableIntStateOf(1)
        compose {
            for _ in 0..<count.value { Text("Some text") }
            let someRemember = remember(count.value) { count.value + 1 }
            Text("\(someRemember)")
        }
        count.value += 1
        advance()
        validate { v in
            v.Text("Some text")
            v.Text("Some text")
            v.Text("3")
        }
    }

    func testSetContentDeactivated() {
        var text = "test"
        let content = { Text(text) }
        compose(content)
        composition.deactivate()
        text = "test2"
        composition.setContent { Composable([], content) }
        validate { $0.Text("test2") }
    }

    func testImminentInvalidationForCurrentGroup() {
        let newShowChild = mutableStateOf(true)
        var compositions = 0
        compose {
            let showChild = remember { mutableStateOf(newShowChild.value) }
            showChild.value = newShowChild.value
            Composable([ObjectIdentifier(showChild)]) { if showChild.value { Text("Child") } }
            compositions += 1
            Text("compositions = \(compositions)")
        }
        validate { v in
            v.Text("Child")
            v.Text("compositions = 1")
        }
        newShowChild.value = false
        XCTAssertEqual(1, advanceCount(), "Content should settle in one composition")
        validate { $0.Text("compositions = 2") }
    }

    func testForgottenValue_isFreedFromSlotTable() {
        final class Value {}
        let value = Value()
        let rememberValue = mutableStateOf(false)
        compose { if rememberValue.value { _ = remember { value } } }
        func held() -> Bool { (0..<composition.table.slots.count).contains { (composition.table.slots[$0] as AnyObject) === value } }
        XCTAssertFalse(held())
        rememberValue.value = true
        expectChanges()
        XCTAssertTrue(held())
        rememberValue.value = false
        expectChanges()
        XCTAssertFalse(held())
    }

    // MARK: skipping, remember, order

    func testSkippingNestedLambda() {
        itemRendererCalls = 0
        scrollingListCalls = 0
        let data = mutableIntStateOf(0)
        compose { TestSkippingContent(data) }
        for _ in 0..<3 {
            data.value += 1
            advance()
        }
        XCTAssertLessThan(itemRendererCalls, scrollingListCalls)
    }

    func testRememberVarargParametersDropped() {
        let keys = mutableStateOf([1, 2, 3, 4, 5])
        var remembered: Set<ObjectIdentifier> = []
        var objects: [Marker] = []
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            // Swift cannot spread an array into a variadic parameter: what `remember(*keys)` compiles to.
            let value = Composer.current!.rememberImpl(siteKey(#fileID, #line, #column), keys: keys.value) { Marker() }
            objects.append(value)
            remembered.insert(ObjectIdentifier(value))
        }
        let baseline = composition.table.slots.count
        XCTAssertEqual(1, remembered.count, "Unexpected number of unique remembered values")
        scope?.invalidate()
        expectNoChanges()
        XCTAssertEqual(1, remembered.count)
        keys.value = Array(keys.value.dropFirst())
        expectChanges()
        XCTAssertEqual(2, remembered.count)
        XCTAssertEqual(baseline - 1, composition.table.slots.count, "a dropped key's slot goes away")
    }

    private final class Logged: RememberObserver {
        let name: String, data: Int
        let log: OrderLog
        var rememberOrder = -1, forgetOrder = -1, count = 0
        init(_ name: String, _ data: Int, _ log: OrderLog) { self.name = name; self.data = data; self.log = log; log.objects.append(self) }
        func onRemembered() {
            XCTAssertEqual(-1, rememberOrder, "Only one call to onRemembered expected")
            rememberOrder = log.next(); count += 1
        }
        func onForgotten() {
            XCTAssertEqual(-1, forgetOrder, "Only one call to onForgotten expected")
            forgetOrder = log.next(); count -= 1
        }
        func onAbandoned() { XCTAssertEqual(0, count, "onAbandoned called after onRemembered") }
    }

    private final class OrderLog {
        var order = 0
        var objects: [Logged] = []
        func next() -> Int { defer { order += 1 }; return order }
        var forgotten: [Logged] { objects.filter { $0.forgetOrder >= 0 }.sorted { $0.forgetOrder < $1.forgetOrder } }
        var entered: [Logged] { objects.sorted { $0.rememberOrder < $1.rememberOrder } }
    }

    func testRememberObserver_RememberForgetOrder_RelativeOrder() {
        let log = OrderLog()
        let changing = mutableIntStateOf(0)
        let includeChildren = mutableStateOf(true)
        func RememberUser(_ name: String, _ data: Int, line: UInt = #line, column: UInt = #column) {
            _ = remember(name, data, line: line, column: column) { Logged(name, data, log) }
        }
        func Children() {
            RememberUser("A2", 10)
            RememberUser("B2", 10)
        }
        func Composition() {
            Composable {
                Linear {
                    RememberUser("A1", changing.value)
                    if includeChildren.value { Children() }
                    RememberUser("B1", changing.value)
                }
            }
        }
        compose { Composition() }
        changing.value += 1
        includeChildren.value = false
        advance()
        XCTAssertEqual("B1:0, B2:10, A2:10, A1:0", log.forgotten.map { "\($0.name):\($0.data)" }.joined(separator: ", "))
    }

    func testRemember_RememberForgetOrder_keyChange() {
        let log = OrderLog()
        let a = mutableIntStateOf(0), b = mutableIntStateOf(0)
        func Test() {
            Composable {
                _ = remember(a.value) { Logged("A\(a.value)", 0, log) }
                _ = remember(b.value) { Logged("B\(b.value)", 0, log) }
            }
        }
        let include = mutableStateOf(true)
        compose { if include.value { Test() } }
        a.value += 1
        advance()
        b.value += 1
        advance()
        a.value += 1
        advance()
        include.value = false
        advance()
        XCTAssertTrue(log.objects.allSatisfy { $0.count == 0 }, "All object should have left")
        XCTAssertEqual(["A0", "B0", "A1", "B1", "A2"], log.entered.map(\.name), "Expected enter order")
        XCTAssertEqual(["A0", "B0", "A1", "B1", "A2"], log.forgotten.map(\.name), "Expected exit order")
    }

    /// Google runs the abandon test with each of its two slot tables; here there is the one.
    func testRememberObserver_Abandon_Recompose_LinkTable() { testRememberObserver_Abandon_Recompose_GapBuffer() }

    func testRememberedObserver_Controlled_Dispose() {
        let observed = MustAbandon()
        _ = composition.precompose({ _ = remember { observed } }, reuse: false)
        XCTAssertEqual(0, observed.abandoned)
        composition.dispose()
        XCTAssertEqual(1, observed.abandoned)
    }

    // MARK: keys and recomposition

    func testCompoundKeyHashCodeStaysTheSameAfterRecompositions() {
        var outerKeys: [Int] = [], innerKeys: [Int] = []
        var outerScope: RecomposeScope?, innerScope: RecomposeScope?
        func Test() {
            Composable {
                outerScope = currentRecomposeScope
                outerKeys.append(Composer.current!.currentCompositeKeyHash)
                Linear {
                    Composable {
                        innerScope = currentRecomposeScope
                        innerKeys.append(Composer.current!.currentCompositeKeyHash)
                    }
                }
                XCTAssertEqual(outerKeys.last, Composer.current!.currentCompositeKeyHash)
            }
        }
        compose { Test() }
        XCTAssertNotEqual(0, outerKeys.count)
        XCTAssertNotEqual(0, innerKeys.count)
        var previous = outerKeys.count
        outerScope?.invalidate()
        expectNoChanges()
        XCTAssertNotEqual(previous, outerKeys.count)
        previous = innerKeys.count
        innerScope?.invalidate()
        expectNoChanges()
        XCTAssertNotEqual(previous, innerKeys.count)
        XCTAssertNotEqual(innerKeys[0], outerKeys[0])
        innerKeys.forEach { XCTAssertEqual(innerKeys[0], $0) }
        outerKeys.forEach { XCTAssertEqual(outerKeys[0], $0) }
    }

    private final class Numbers { var values: [Int]; init(_ v: [Int]) { values = v } }

    func testInsertOnMultipleLevels() {
        var items: [(Int, Numbers)] = [(1, Numbers([0, 1, 2, 3, 4])), (3, Numbers([0, 1, 2, 3, 4]))]
        var invalidates: [RecomposeScope?] = []
        func NumbersList(_ numbers: Numbers) {
            Composable([ObjectIdentifier(numbers)]) {
                Linear {
                    Linear {
                        Composable {
                            invalidates.append(currentRecomposeScope)
                            for number in numbers.values { Text("\(number)") }
                        }
                    }
                }
            }
        }
        func Item(_ number: Int, _ numbers: Numbers) {
            Composable([number, ObjectIdentifier(numbers)]) {
                Linear {
                    Composable {
                        invalidates.append(currentRecomposeScope)
                        Text("\(number)")
                        NumbersList(numbers)
                    }
                }
            }
        }
        func Test() {
            Composable {
                invalidates.append(currentRecomposeScope)
                Linear {
                    Composable {
                        invalidates.append(currentRecomposeScope)
                        for (number, numbers) in items { Item(number, numbers) }
                    }
                }
            }
        }
        compose { Test() }
        func check() {
            validate { v in
                v.Linear { v in
                    for (number, numbers) in items {
                        v.Linear { v in
                            v.Text("\(number)")
                            v.Linear { v in v.Linear { v in for n in numbers.values { v.Text("\(n)") } } }
                        }
                    }
                }
            }
        }
        check()
        items[0].1.values.insert(100, at: 2)
        items[1].1.values.insert(200, at: 3)
        items.insert((2, Numbers([0, 1, 2])), at: 1)
        invalidates.forEach { $0?.invalidate() }
        invalidates.removeAll()
        expectChanges()
        check()
    }

    func testInsertingAfterSkipping() {
        var items: [(Int, [Int])] = [(1, [0, 1, 2, 3, 4])]
        var invalidates: [RecomposeScope?] = []
        compose {
            Composable {
                invalidates.append(currentRecomposeScope)
                Linear {
                    for (item, numbers) in items {
                        Text("\(item)")
                        Linear {
                            Composable([numbers]) {
                                invalidates.append(currentRecomposeScope)
                                for number in numbers { Text("\(number)") }
                            }
                        }
                    }
                }
            }
        }
        func check() {
            validate { v in
                v.Linear { v in
                    for (item, numbers) in items {
                        v.Text("\(item)")
                        v.Linear { v in numbers.forEach { v.Text("\($0)") } }
                    }
                }
            }
        }
        check()
        items.append((2, [3, 4, 5, 6]))
        invalidates.forEach { $0?.invalidate() }
        invalidates.removeAll()
        expectChanges()
        check()
    }

    func testEvenOddRecomposeGroup() {
        var includeEven = true, includeOdd = true
        var invalidates: [RecomposeScope?] = []
        func EmitText() {
            Composable {
                invalidates.append(currentRecomposeScope)
                if includeOdd { key(1) { Text("odd 1") } }
                if includeEven { key(2) { Text("even 2") } }
                if includeOdd { key(3) { Text("odd 3") } }
                if includeEven { key(4) { Text("even 4") } }
            }
        }
        compose {
            Composable {
                Linear {
                    Wrap { EmitText() }
                    EmitText()
                    Wrap { EmitText() }
                    EmitText()
                }
            }
        }
        func check() {
            validate { v in
                v.Linear { v in
                    for _ in 0..<4 {
                        if includeOdd { v.Text("odd 1") }
                        if includeEven { v.Text("even 2") }
                        if includeOdd { v.Text("odd 3") }
                        if includeEven { v.Text("even 4") }
                    }
                }
            }
        }
        check()
        for (even, odd) in [(false, true), (true, false), (false, false), (true, false), (true, true)] {
            (includeEven, includeOdd) = (even, odd)
            invalidates.forEach { $0?.invalidate() }
            invalidates.removeAll()
            expectChanges()
            check()
        }
    }

    func testEvenOddWithMovement() {
        var includeEven = true, includeOdd = true
        var order = [1, 2, 3, 4]
        var invalidates: [RecomposeScope?] = []
        func EmitText(_ all: Bool) {
            Composable([all]) {
                invalidates.append(currentRecomposeScope)
                for i in order {
                    if i % 2 == 1, all || includeOdd { key(i) { Text("odd \(i)") } }
                    if i % 2 == 0, all || includeEven { key(i) { Text("even \(i)") } }
                }
            }
        }
        compose {
            Composable {
                Linear {
                    Composable {
                        invalidates.append(currentRecomposeScope)
                        for i in order {
                            key(i) {
                                Text("group \(i)")
                                if i == 2 || (includeEven && includeOdd) {
                                    Text("including everything")
                                } else {
                                    if includeEven { Text("including evens") }
                                    if includeOdd { Text("including odds") }
                                }
                                EmitText(i == 2)
                            }
                        }
                        EmitText(false)
                    }
                }
            }
        }
        func check() {
            validate { v in
                func emit(_ all: Bool) {
                    for i in order {
                        if i % 2 == 1, includeOdd || all { v.Text("odd \(i)") }
                        if i % 2 == 0, includeEven || all { v.Text("even \(i)") }
                    }
                }
                v.Linear { inner in
                    for i in order {
                        inner.Text("group \(i)")
                        if i == 2 || (includeEven && includeOdd) {
                            inner.Text("including everything")
                        } else {
                            if includeEven { inner.Text("including evens") }
                            if includeOdd { inner.Text("including odds") }
                        }
                        for j in order {
                            if j % 2 == 1, includeOdd || i == 2 { inner.Text("odd \(j)") }
                            if j % 2 == 0, includeEven || i == 2 { inner.Text("even \(j)") }
                        }
                    }
                    for i in order {
                        if i % 2 == 1, includeOdd { inner.Text("odd \(i)") }
                        if i % 2 == 0, includeEven { inner.Text("even \(i)") }
                    }
                }
            }
        }
        check()
        let steps: [([Int], Bool, Bool)] = [([1, 2, 4, 3], false, true), ([1, 4, 2, 3], true, false), ([3, 4, 2, 1], false, false),
                                            ([4, 3, 2, 1], true, false), ([1, 2, 3, 4], true, true)]
        for step in steps {
            (order, includeEven, includeOdd) = step
            invalidates.forEach { $0?.invalidate() }
            invalidates.removeAll()
            expectChanges()
            check()
        }
    }

    func testObservationScopes_IndirectInvalidate() {
        var states: [MutableState<Int>] = []
        let iteration = mutableIntStateOf(0)
        func Indirect(_ i: Int) {
            Composable([i]) {
                let state = mutableIntStateOf(Int.random(in: 0..<1_000_000))
                states.append(state)
                Text("\(i) state = \(state.value)")
            }
        }
        compose {
            Composable {
                Text("Iteration \(iteration.value)")
                Indirect(iteration.value)
            }
        }
        for _ in 0..<10 {
            iteration.value += 1
            expectChanges()
        }
        states.first!.value += 1
        expectNoChanges()
    }

    func testObservationScopes_ReadInRemember() {
        let state = mutableStateOf("state")
        let mainState = mutableStateOf("main state")
        let doForwardWrite = mutableStateOf(false)
        var forwardWrite = false
        compose {
            Text(mainState.value)
            let forward = doForwardWrite.value
            Composable([forward]) {
                Composable { _ = remember { state.value } }
                forwardWrite = forward
            }
            if forward { Composable { state.value += ", forward write" } }
        }
        mainState.value += ", changed"
        advance()
        doForwardWrite.value = true
        advance(ignorePendingWork: true)
        XCTAssertTrue(forwardWrite)
    }

    // MARK: subcomposition

    func testModificationsPropagateToSubcomposition() {
        let value = mutableIntStateOf(0)
        let content = mutableStateOf({})
        var occurred = false
        compose {
            let parentValue = value.value
            content.value = {
                occurred = true
                XCTAssertEqual(parentValue, value.value)
            }
            TestSubcomposition { Composable { content.value() } }
        }
        occurred = false
        value.value = 10
        expectChanges()
        XCTAssertTrue(occurred)
    }

    func testComposableLambdaSubcompositionInvalidation() {
        let rootState = mutableStateOf(false)
        var results: [Bool] = []
        compose {
            let captured = rootState.value
            TestSubcomposition { results.append(captured) }
        }
        XCTAssertEqual([false], results)
        rootState.value = true
        advance()
        XCTAssertEqual([false, true], results)
    }

    func testCompositionContextIsRemembered() {
        var scope: RecomposeScope?
        var parents: [CompositionContext] = []
        compose {
            scope = currentRecomposeScope
            parents.append(rememberCompositionContext())
        }
        scope?.invalidate()
        advance()
        XCTAssertGreaterThan(parents.count, 1, "expected to be composed more than once")
        // The context is a value here; what is remembered in it, and so says it is the same one, is `live`.
        XCTAssertTrue(parents.allSatisfy { $0.live === parents[0].live && $0.recomposer === parents[0].recomposer })
    }

    func testParentCompositionRecomposesFirst() {
        let first = mutableStateOf("firstInitial"), second = mutableStateOf("secondInitial")
        var results: [String] = []
        compose {
            results.append(first.value)
            TestSubcomposition { results.append(second.value) }
        }
        second.value = "secondSet"
        Snapshot.sendApplyNotifications()
        first.value = "firstSet"
        advance()
        XCTAssertEqual(["firstInitial", "secondInitial", "firstSet", "secondSet"], results,
                       "Expected call ordering during recomposition of subcompositions")
    }

    func testStateWriteInApplier() {
        final class MutateOnRemove: Applier {
            let counter: MutableState<Int>
            var inserts = 0
            init(_ counter: MutableState<Int>) { self.counter = counter }
            func insert(parent: AnyObject, index: Int, node: AnyObject) {}
            func insertTopDown(parent: AnyObject, index: Int, node: AnyObject) { inserts += 1 }
            func insertBottomUp(parent: AnyObject, index: Int, node: AnyObject) {}
            func remove(parent: AnyObject, index: Int, count: Int) { counter.value += count }
            func move(parent: AnyObject, from: Int, to: Int, count: Int) {}
            func clear() {}
        }
        let mutatedOnRemove = mutableIntStateOf(0)
        let emit = mutableStateOf(true)
        var compositions = 0
        let applier = MutateOnRemove(mutatedOnRemove)
        let own = Composition(rootNode: NSObject(), applier: applier, recomposer: recomposer)
        defer { own.dispose() }
        own.setContent {
            compositions += 1
            _ = mutatedOnRemove.value
            if emit.value { ComposeNode(factory: { NSObject() }, update: { _ in }) }
        }
        XCTAssertEqual(1, applier.inserts, "expected setup node not inserted")
        emit.value = false
        Snapshot.sendApplyNotifications()
        // One pass, which is Compose's frame: what the applier wrote is not picked up by it. A frame of ours on Apple goes on to
        // further passes for such a write (up to 8), so that it shows in the same frame; on Android and Linux it waits.
        recomposer.performRecompose(maxPasses: 1)
        XCTAssertEqual(1, mutatedOnRemove.value, "observable removals performed")
        XCTAssertEqual(2, compositions, "expected number of (re)compositions performed")
        advance()
        XCTAssertEqual(3, compositions, "expected number of (re)compositions performed")
    }

    /// The app's own pass count (8 on Apple): a write made by the applier shows in the same frame there, and waits on Android and Linux.
    func testAWriteInTheApplierShowsInTheDefaultFrameAsThePlatformDoes() {
        final class WriteOnRemove: Applier {
            let counter: MutableState<Int>
            init(_ counter: MutableState<Int>) { self.counter = counter }
            func insert(parent: AnyObject, index: Int, node: AnyObject) {}
            func insertTopDown(parent: AnyObject, index: Int, node: AnyObject) {}
            func insertBottomUp(parent: AnyObject, index: Int, node: AnyObject) {}
            func remove(parent: AnyObject, index: Int, count: Int) { counter.value += count }
            func move(parent: AnyObject, from: Int, to: Int, count: Int) {}
            func clear() {}
        }
        let index = mutableStateOf(0), removed = mutableStateOf(0)
        var seen: [Int] = []
        let own = Recomposer()
        let composition = Composition(rootNode: NSObject(), applier: WriteOnRemove(removed), recomposer: own)
        composition.setContent {
            seen.append(removed.value)
            key(index.value) { ComposeNode(factory: { NSObject() }, update: { _ in }) }
        }
        index.value = 1
        Snapshot.sendApplyNotifications()
        own.performRecompose()
        #if os(Android) || os(Linux) || os(WASI)
        XCTAssertEqual(seen, [0, 0])
        #else
        XCTAssertEqual(seen, [0, 0, 1])
        #endif
        composition.dispose()
    }

    func testDisposedCompositionShouldReportAsDisposed() {
        XCTAssertFalse(composition.isDisposed)
        composition.dispose()
        XCTAssertTrue(composition.isDisposed)
    }

    func testSubcomposeSingleComposition() {
        let flag = mutableStateOf(true), flagCopy = mutableStateOf(true)
        var copyValue = true, rememberedValue = true
        compose {
            Text("Parent \(flag.value)")
            flagCopy.value = flag.value
            TestSubcomposition {
                copyValue = flagCopy.value
                rememberedValue = remember(flagCopy.value) { copyValue }
            }
        }
        flag.value = false
        // Google: one frame. A whole frame of ours, which composes what the parent's composition invalidated as well.
        Snapshot.sendApplyNotifications()
        XCTAssertTrue(recomposer.performRecompose())
        XCTAssertFalse(copyValue)
        XCTAssertFalse(rememberedValue)
        XCTAssertEqual(0, advanceCount())
    }

    private enum MyEnum { case first, second }

    /// Google's expected numbers are those of its hash (rotate by 3 and xor). Ours multiplies by 31, and `rememberSaveable`
    /// keys what it saved by it: changing it would lose every app's saved values at its next update.
    private func compositeKeys(_ ids: [AnyHashable]) -> (parent: Int, child: Int) {
        var parent = 0, child = 0
        compose {
            parent = Composer.current!.currentCompositeKeyHash
            if ids.count == 1 {
                key(ids[0]) { child = Composer.current!.currentCompositeKeyHash }
            } else {
                key(ids[0], ids[1]) { child = Composer.current!.currentCompositeKeyHash }
            }
        }
        return (parent, child)
    }
    private func rol(_ v: Int, _ n: Int) -> Int { Int(bitPattern: (UInt(bitPattern: v) << n) | (UInt(bitPattern: v) >> (Int.bitWidth - n))) }

    func testEnumCompositeKeyShouldBeStable() {
        let keys = compositeKeys([MyEnum.first])
        XCTExpectFailure("another hash than Google's; see compositeKeys") {
            XCTAssertEqual(0, keys.child ^ rol(keys.parent, 6))
        }
    }

    func testEnumCompositeKeysShouldBeStable() {
        let keys = compositeKeys([MyEnum.first, MyEnum.second])
        XCTExpectFailure("another hash than Google's; see compositeKeys") {
            XCTAssertEqual(8, keys.child ^ rol(keys.parent, 6))
        }
    }

    /// What ours promises in place of Google's numbers: a key's part of the hash is its `stableHash`, which is made of its names and
    /// not of Swift's per-launch seed, so a fresh composition files saved values under the same keys.
    func testEnumCompositeKeysAreMadeOfTheirNames() {
        let one: AnyHashable = MyEnum.first, two: AnyHashable = MyEnum.second
        XCTAssertNotNil(stableKeyString(one))
        for (a, b) in [([one], [two]), ([one, one], [one, two])] {
            let first = compositeKeys(a).child
            setUp()
            XCTAssertEqual(first, compositeKeys(a).child)
            setUp()
            let ka = a.count == 1 ? a[0] : AnyHashable(a), kb = b.count == 1 ? b[0] : AnyHashable(b)
            XCTAssertNotNil(stableKeyString(ka))
            XCTAssertEqual(first &- compositeKeys(b).child, stableHash(ka) &- stableHash(kb))
            setUp()
        }
    }

    // MARK: defaults and elided groups

    func testRestartOfDefaultFunctions() {
        let stateA = mutableIntStateOf(1000), stateB = mutableIntStateOf(2000)
        var runs = 0
        func Defaults(a: Int = 1, b: Int = 2, c: Int = 3, d: Int = 4) {
            Composable([a, b, c, d]) {
                runs += 1
                XCTAssertEqual([1, 2, 3, 4], [a, b, c, d])
                _ = stateA.value
            }
        }
        compose {
            Composable {
                Defaults()
                _ = stateB.value
            }
        }
        stateB.value += 1
        advance()
        XCTAssertEqual(1, runs, "nothing it takes or reads changed")
        stateA.value += 1
        advance()
        XCTAssertEqual(2, runs)
    }

    private func rememberAfterKeys(nested: Bool) {
        let baseKey = mutableIntStateOf(0)
        var invocations = 0
        compose {
            key(baseKey.value) { _ = remember { "\(baseKey.value)" } }
            key(0) { if nested { key(0) {} } }
            _ = remember { () -> Int in
                invocations += 1
                XCTAssertEqual(1, invocations, "Remember block should be invoked exactly once")
                return 1
            }
        }
        baseKey.value += 1
        advance()
        XCTAssertEqual(1, invocations, "Remember block should be invoked exactly once")
    }
    func testRememberNotRecomputedInElidedGroupAfterMovableGroup() { rememberAfterKeys(nested: false) }
    func testRememberNotRecomputedInElidedGroupAfterNestedMovableGroup() { rememberAfterKeys(nested: true) }

    private func captureAfterKeys(nested: Bool) {
        let baseKey = mutableIntStateOf(0)
        var lastOuter = "", lastInner = ""
        compose {
            var captor = ""
            key(baseKey.value) { captor = remember { "\(baseKey.value)" } }
            key(0) { if nested { key(0) {} } }
            lastOuter = captor
            let seen = captor
            Composable([seen]) { lastInner = seen }
        }
        XCTAssertEqual("0", lastOuter, "Outer scope did not compose")
        XCTAssertEqual("0", lastInner, "Inner scope did not compose")
        baseKey.value += 1
        advance()
        XCTAssertEqual("1", lastOuter, "Outer scope did not recompose")
        XCTAssertEqual("1", lastInner, "Inner scope did not recompose")
    }
    func testInvalidateCapturingLambdaInElidedGroupAfterMovableGroup() { captureAfterKeys(nested: false) }
    func testInvalidateCapturingLambdaInElidedGroupAfterNestedMovableGroup() { captureAfterKeys(nested: true) }

    func testInvalidateDoesNotRecomputeDefaultValues() {
        var scope: RecomposeScope?
        var defaults: Set<ObjectIdentifier> = []
        var held: [AnyObject] = []
        func WithDefault(_ value: AnyObject = Marker(), _ block: @escaping (RecomposeScope?, AnyObject) -> Void) {
            Composable([value, block]) { block(currentRecomposeScope, value) }
        }
        compose {
            WithDefault { parent, value in
                scope = parent
                held.append(value)
                defaults.insert(ObjectIdentifier(value))
            }
        }
        scope?.invalidate()
        expectNoChanges()
        XCTAssertEqual(1, defaults.count, "the default argument should not be recalculated")
    }

    /// `set` sets the value every time, `update` only after the initial composition.
    func testComposeNodeSetVsUpdate() {
        final class SetUpdateNode {
            var changes = 0
            var property: String { didSet { changes += 1 } }
            init(_ property: String) { self.property = property }
        }
        var nodes: [SetUpdateNode] = []
        func make(_ p: String) -> SetUpdateNode { let n = SetUpdateNode(p); nodes.append(n); return n }
        let value = mutableStateOf("initial")
        let own = Composition(rootNode: NSObject(), applier: NoOpApplier(), recomposer: recomposer)
        defer { own.dispose() }
        own.setContent {
            let v = value.value
            ComposeNode(factory: { make(v) }, update: { $0.set(v) { $0.property = $1 } })
            ComposeNode(factory: { make(v) }, update: { $0.update(v) { $0.property = $1 } })
        }
        XCTAssertEqual("initial", nodes[0].property)
        XCTAssertEqual("initial", nodes[1].property)
        XCTAssertEqual(1, nodes[0].changes, "node 0 initial composition changeCount")
        XCTAssertEqual(0, nodes[1].changes, "node 1 initial composition changeCount")
        value.value = "changed"
        advance()
        XCTAssertEqual("changed", nodes[0].property)
        XCTAssertEqual("changed", nodes[1].property)
        XCTAssertEqual(2, nodes[0].changes, "node 0 recomposition changeCount")
        XCTAssertEqual(1, nodes[1].changes, "node 1 recomposition changeCount")
    }

    // MARK: early returns and control flow

    func testTextWithElvis() {
        compose {
            let value: String? = nil
            if value != nil { Text("Bye!") } else { Text("Hello!") }
        }
        validate { $0.Text("Hello!") }
    }

    func testTextWithIfNotNull() {
        let condition = false
        compose {
            let result: Void? = condition ? Text("Bye!") : nil
            if result == nil { Text("Hello!") }
        }
        validate { $0.Text("Hello!") }
    }

    func testFunctionInstances() {
        let state = mutableIntStateOf(0)
        var instance: () -> Int = { -1 }
        compose {
            let copy = state.value
            func reader() -> Int { copy }
            let read = reader
            Composable([read]) { instance = read }
        }
        XCTAssertEqual(state.value, instance())
        state.value = 10
        advance()
        XCTAssertEqual(state.value, instance())
    }

    func test_returnConditionally_fromInlineLambda() {
        let condition = mutableStateOf(true)
        func InlineWrapper(_ content: () -> Void) { content() }
        compose {
            InlineWrapper {
                if condition.value { return }
                Text("Test")
            }
        }
        validate { v in if !condition.value { v.Text("Test") } }
        condition.value = false
        expectChanges()
        revalidate()
    }

    private func returnFromOwnNode(initially: Bool) {
        let condition = mutableStateOf(initially)
        compose {
            Text("Before outer")
            Linear {
                Text("Before inner")
                Linear {
                    Text("Before return")
                    if condition.value { return }
                    Text("After return")
                }
                Text("After inner")
            }
            Text("Before outer")
        }
        validate { v in
            v.Text("Before outer")
            v.Linear { v in
                v.Text("Before inner")
                v.Linear { v in
                    v.Text("Before return")
                    if condition.value { return }
                    v.Text("After return")
                }
                v.Text("After inner")
            }
            v.Text("Before outer")
        }
        for _ in 0..<4 {
            condition.value.toggle()
            expectChanges()
            revalidate()
        }
    }
    func test_returnConditionally_fromNodeLambda_local_initial_return() { returnFromOwnNode(initially: true) }
    func test_returnConditionally_fromNodeLambda_local_initial_no_return() { returnFromOwnNode(initially: false) }

    func testRemember_in_a_loop() {
        var i1 = 0, i2 = 0, i3 = 0, counter = 0
        var scope: RecomposeScope?
        let content = { (receiver: Marker) in
            Composable([receiver]) {
                for index in 0..<counter { _ = remember(ObjectIdentifier(receiver)) { index } }
                scope = currentRecomposeScope
                i1 = remember(ObjectIdentifier(receiver)) { 1 }
                i2 = remember(ObjectIdentifier(receiver)) { 2 }
                i3 = remember(ObjectIdentifier(receiver)) { 3 }
                counter += 1
            }
        }
        compose { content(Marker()) }
        advance()
        XCTAssertEqual([1, 2, 3, 1], [i1, i2, i3, counter])
        for n in 2...3 {
            scope?.invalidate()
            advance()
            XCTAssertEqual([1, 2, 3, n], [i1, i2, i3, counter])
        }
    }

    func testRememberAddedAndRemovedInALoop() {
        let counter = mutableIntStateOf(0)
        var seen: [ObjectIdentifier] = []
        compose {
            var list: [Marker] = []
            for _ in 0..<counter.value { list.append(remember { Marker() }) }
            // As Google's means to: what stays, stays the same.
            for (old, new) in zip(seen, list) { XCTAssertEqual(old, ObjectIdentifier(new)) }
            seen = list.map(ObjectIdentifier.init)
        }
        while counter.value < 100 {
            counter.value += 1
            advance()
        }
        while counter.value > 0 {
            counter.value -= 1
            advance()
        }
        XCTAssertEqual([], seen)
    }

    func test_crossinline_differentComposition() {
        let branch = mutableStateOf(false)
        let never = false
        compose {
            if branch.value { Text("Content") }
            TestSubcomposition { if never { _ = remember { "Something" } } }
        }
        validate { v in if branch.value { v.Text("Content") } }
        branch.value = true
        expectChanges()
        revalidate()
    }

    #if !os(WASI)   // wasm: waits on a DispatchGroup for a second thread
    func testCompositionAndRecomposerDeadlock() {
        for _ in 0..<100 {
            let own = Recomposer()
            let composition = Composition(rootNode: NSObject(), applier: NoOpApplier(), recomposer: own)
            composition.setContent {
                let inner = SwiftMultiplatformRuntime.Composition(rootNode: NSObject(), applier: NoOpApplier(), parent: rememberCompositionContext())
                DisposableEffect(ObjectIdentifier(composition)) { { inner.dispose() } }
            }
            let value = mutableIntStateOf(1)
            let writing = DispatchGroup()
            DispatchQueue.global().async(group: writing) { for _ in 0..<20 { value.value += 1 } }
            composition.dispose()
            own.close()
            own.cancel()
            XCTAssertEqual(.success, writing.wait(timeout: .now() + 10))
        }
    }
    #endif

    func testEarlyComposableUnitReturn() {
        let state = mutableStateOf(true)
        compose {
            if state.value { return Text("true") }
            Text("false")
            Text("after")
        }
        validate { $0.Text("true") }
        state.value = false
        expectChanges()
        validate { v in
            v.Text("false")
            v.Text("after")
        }
    }

    func testComposableVarargs_skipped() {
        var invocations = 0
        func Varargs(_ ints: Int...) { Composable([ints]) { invocations += 1 } }
        let trigger = mutableIntStateOf(0)
        compose {
            Linear {
                _ = trigger.value
                Varargs(0, 1, 2, 3)
            }
        }
        XCTAssertEqual(1, invocations)
        trigger.value = 1
        advance()
        XCTAssertEqual(1, invocations)
    }

    func testContinueInALoop() {
        let iterations = mutableIntStateOf(5)
        compose {
            for i in 1...iterations.value {
                if i == 4 { continue }
                Text("\(i)")
            }
        }
        validate { v in for i in [1, 2, 3, 5] { v.Text("\(i)") } }
        iterations.value += 1
        expectChanges()
        validate { v in for i in [1, 2, 3, 5, 6] { v.Text("\(i)") } }
    }

    func testComposableWithUnstableParameters_skipped() {
        final class Foo { var i = 0 }
        var invocations = 0
        func Unstable(_ foo: Foo) { Composable([foo]) { invocations += 1 } }
        let trigger = mutableIntStateOf(0)
        let data = Foo()
        compose {
            Linear {
                _ = trigger.value
                Unstable(data)
            }
        }
        XCTAssertEqual(1, invocations)
        trigger.value = 1
        data.i += 1
        advance()
        XCTAssertEqual(1, invocations)
    }

    #if canImport(Combine)
    func testSlotsAreUsedCorrectly_forEach() {
        struct Car { let model: String }
        struct Person { let name: String; let car: CurrentValueSubject<Car, Never> }
        let people: [CurrentValueSubject<Person?, Never>] = [
            CurrentValueSubject(Person(name: "Ford", car: CurrentValueSubject(Car(model: "Model T")))),
            CurrentValueSubject(Person(name: "Musk", car: CurrentValueSubject(Car(model: "Model 3")))),
        ]
        compose {
            for (index, it) in people.enumerated() {
                key(index) {
                    let person = collectAsState(it)
                    Text(person?.name ?? "No person")
                    if let person {
                        let car = collectAsState(person.car)
                        Text("    \(car.model)")
                    }
                }
            }
        }
        func check() {
            validate { v in
                for it in people {
                    v.Text(it.value?.name ?? "No person")
                    if let person = it.value { v.Text("    \(person.car.value.model)") }
                }
            }
        }
        check()
        drain()
        people[0].value = nil
        drain()
        expectChanges()
        check()
    }
    #endif

    func testEarlyReturnFromInlined() {
        let always = true
        compose {
            let run = {
                if always { return }
                Text("")
            }
            run()
        }
        validate { _ in }
    }

    func testRemember_withComposableParam() {
        func composableKey() -> String { "key" }
        compose {
            let text = remember(composableKey()) { "" }
            Text(text)
        }
        validate { $0.Text("") }
    }

    func testRemember_defaultParamInRestartableFunction() {
        let number = compositionLocalOf { 0 }
        let state = mutableIntStateOf(0)
        var seen: [Int] = []
        func Test(_ n: Int) {
            Composable([n]) {
                let remembered = remember(n) { n + 1 }
                seen.append(n)
                XCTAssertEqual(remembered, n + 1)
            }
        }
        compose { CompositionLocalProvider(number.provides(state.value)) { Test(number.current) } }
        validate { _ in }
        state.value += 1
        advance()
        revalidate()
        XCTAssertEqual([0, 1], seen)
    }

    func testAppendingRememberAfterLoop() {
        let count = mutableIntStateOf(1)
        compose {
            for _ in 0..<count.value { Text("Some text") }
            for i in 0..<count.value { _ = remember { i } }
        }
        func check() { validate { v in for _ in 0..<count.value { v.Text("Some text") } } }
        check()
        for n in [2, 3, 1] {
            count.value = n
            advance()
            check()
        }
    }

    func testComposerCleanup() {
        let state = mutableIntStateOf(0)
        compose { Text("State = \(state.value)") }
        let sizes = composition.composer.stackSizes
        for _ in 0..<100 {
            state.value += 1
            advance()
        }
        XCTAssertEqual(sizes, composition.composer.stackSizes)
    }

    func testMovableContentNoopInDeactivatedComposition() {
        let state = mutableStateOf(false)
        let movable = movableContentOf { Text("Test") }
        var other: Composition?
        var context: CompositionContext?
        compose {
            context = rememberCompositionContext()
            let value = state.value
            SideEffect { if value { other?.deactivate() } }
        }
        let view = View("other")
        other = Composition(rootNode: view, applier: ViewApplier(view), parent: context!)
        defer { other?.dispose() }
        other?.setContent { if state.value { movable() } }
        state.value = true
        advance()
    }

    /// Google counts the observations its apply pass had processed, which we do not keep: what could pile up here is the
    /// derived state's registrations.
    func testDerivedStateOfLeak() {
        let state = mutableIntStateOf(10)
        compose {
            let derived = remember { derivedStateOf { state.value > 100 } }
            state.value += 1
            Text("\(derived.value)")
            Wrap { Text("\(derived.value)") }
        }
        for _ in 0..<100 {
            state.value += 1
            advance(ignorePendingWork: true)
        }
        XCTAssertEqual(SnapshotEngine.derivedByDependency[ObjectIdentifier(state)]?.filter { $0.value != nil }.count, 1)
    }

    func testRemoveGroupAtEndOfGroup() {
        let state = mutableStateOf(true)
        func Explicit(_ key: Int, insertGroup: Bool = true, _ content: () -> Void) {
            let c = Composer.current!
            if insertGroup { c.startGroup(key) }
            content()
            if insertGroup { c.endGroup() }
        }
        compose {
            Linear {
                Linear {
                    Explicit(-0x7e52e5de) { Text("Before") }
                    Explicit(0x9222f9c, insertGroup: state.value) {}
                    Explicit(0x22d2581c) { Text("After") }
                }
                Linear { Text("State is \(state.value)") }
                if state.value { Text("State is on") }
                if !state.value { Text("State is off") }
            }
        }
        validate { v in
            v.Linear { v in
                v.Linear { v in
                    v.Text("Before")
                    v.Text("After")
                }
                v.Linear { $0.Text("State is \(state.value)") }
                if state.value { v.Text("State is on") }
                if !state.value { v.Text("State is off") }
            }
        }
        state.value = false
        advance()
        revalidate()
        state.value = true
        advance()
        revalidate()
    }

    func testAvoidsThrashingTheSlotTable() {
        let data = mutableIntStateOf(0)
        compose { for i in 0..<100 { Linear { Text("Value: \(i), data: \(data.value)") } } }
        func check() { validate { v in for i in 0..<100 { v.Linear { $0.Text("Value: \(i), data: \(data.value)") } } } }
        check()
        data.value += 1
        advance()
        check()
    }

    func testRecomposeToGroupEnd_withNodeGroupSibling() {
        let showA = mutableStateOf(false), showB = mutableStateOf(false)
        compose {
            Linear {
                Composable {
                    if showA.value { Text("A") }
                    for i in 0..<10 { Text("C\(i)") }
                }
            }
            Composable {
                if showB.value { Text("B") }
                Text("Static")
            }
        }
        validate { v in
            v.Linear { v in for i in 0..<10 { v.Text("C\(i)") } }
            v.Text("Static")
        }
        showA.value = true
        showB.value = true
        expectChanges()
        validate { v in
            v.Linear { v in
                v.Text("A")
                for i in 0..<10 { v.Text("C\(i)") }
            }
            v.Text("B")
            v.Text("Static")
        }
    }

    func testRecompositionClearsObservationsWhenDefaultParametersSkip() {
        var events: [String] = []
        var readA = true
        let a = mutableIntStateOf(0)
        compose {
            Composable([a]) {
                events.append("*")
                let stateB = remember { mutableIntStateOf(0) }
                let b = stateB.value
                let seen = readA ? a.value : -1
                LaunchedEffect(b) { _ in
                    events.append("L(\(seen),\(b))")
                    readA = b != 0
                }
                SideEffect {
                    events.append("S(\(seen),\(b))")
                    if stateB.value == 0 { stateB.value = 1 }
                }
                Text("a=\(seen), b=\(b)")
            }
        }
        drain()
        advance()
        drain()
        validate { $0.Text("a=-1, b=1") }
        XCTAssertEqual("*, S(0,0), L(0,0), *, S(-1,1), L(-1,1)", events.joined(separator: ", "))
        a.value = 10
        drain()
        advance()
        validate { $0.Text("a=-1, b=1") }
        XCTAssertEqual("*, S(0,0), L(0,0), *, S(-1,1), L(-1,1)", events.joined(separator: ", "))
    }

    private func drain() { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
}

private final class Marker {}

/// Google's `Wrap`: a restartable composable that only calls its content.
func Wrap(_ content: @escaping () -> Void) { Composable([content], content) }

/// Google's `TestSubcomposition`.
func TestSubcomposition(_ content: @escaping () -> Void) {
    let parent = rememberCompositionContext()
    let current = rememberUpdatedState(content)
    DisposableEffect(ObjectIdentifier(parent.live!)) {
        let sub = Composition(rootNode: NSObject(), applier: NoOpApplier(), parent: parent)
        sub.setContent { Composable { current.value() } }
        return { sub.dispose() }
    }
}

private var itemRendererCalls = 0
private var scrollingListCalls = 0

private struct ListViewItem: Hashable { let id: Int }

private func TestSkippingContent(_ data: MutableState<Int>) {
    Composable([data]) {
        ScrollingList { item in
            Text("\(data.value)")
            scrollingListCalls += 1
            ItemRenderer(item)
        }
    }
}

private func ItemRenderer(_ item: ListViewItem) {
    Composable([item]) {
        itemRendererCalls += 1
        Text("\(item.id)")
    }
}

private func ScrollingList(_ itemRenderer: @escaping (ListViewItem) -> Void) {
    Composable([itemRenderer]) {
        let items = remember { [ListViewItem(id: 0), ListViewItem(id: 1)] }
        for item in items { Composable([item, itemRenderer]) { itemRenderer(item) } }
    }
}

// Google's file has 130 tests (`composableDelegates` is commented out in it). Left out, as Swift cannot express them:
//
// Non-local returns (a closure cannot return from the function or closure around it):
// testNonLocalReturn_CM1_RetFunc_FalseTrue, testNonLocalReturn_CM1_RetFunc_TrueFalse, test_CM1_CCM1_RetFun_FalseTrue,
// test_CM1_CCM1_RetFun_TrueFalse, test_returnConditionally_fromInlineLambda_nonLocal,
// test_returnConditionally_fromLambda_nonLocal, test_returnConditionally_fromNodeLambda_nonLocal_initial_return,
// test_returnConditionally_fromNodeLambda_nonLocal_initial_no_return,
// test_returnConditionally_fromConditionalNodeLambda_nonLocal_initial_no_return, test_returnConditionally_fromFunction_nonLocal,
// test_returnConditionally_simulatedIf.
//
// funInterface_isMemoized: there are no `fun interface`s; a closure cannot become a protocol value.
// internalErrorsAreReportedAsInternal: it provokes `createNode` out of place, which is a trap here, and Swift cannot catch one.
