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
}
