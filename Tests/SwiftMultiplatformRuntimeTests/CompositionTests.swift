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
        var items = [0, 1, 2, 3, 4]
        var scope: RecomposeScope?
        compose {
            scope = currentRecomposeScope
            for item in items { key(item) { Composable([item]) {} } }
        }
        items[2] = 3
        items[3] = 2
        scope?.invalidate()
        // Nothing to see: the groups have no nodes. Kotlin counts the changes to the slot table.
        XCTAssertTrue(advance())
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
}

// Google's file has 131 tests; 62 are here. None is left out as impossible in Swift: the other 69 are not translated yet, from
// testRememberVarargParametersDropped and testRemember_RememberForgetOrder's relatives (RelativeOrder, keyChange,
// Abandon_Recompose_LinkTable) on: the subcomposition, derived state, early return, movable group and default argument tests.
// Those that test the Kotlin compiler plugin's code (non-local returns, function instances, `composableDelegates`) are to be
// judged one by one when they are reached.
