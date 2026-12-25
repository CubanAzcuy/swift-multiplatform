/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose runtime's mock package (CompositionTest.kt, MockViewValidator.kt, View.kt, ViewApplier.kt, Views.kt, Contact.kt, ContactModel.kt, ComposeContact.kt, Report.kt, ComposeReport.kt, Point.kt, ComposePoints.kt).
import XCTest
@testable import SwiftMultiplatformRuntime

// MARK: View

final class View: ComposeNodeLifecycleCallback {
    var name: String
    var children: [View] = []
    var attributes: [String: String] = [:]
    private weak var parent: View?
    var active = true
    var released = false
    var onReuseBlock: (() -> Void)?
    var onDeactivateBlock: (() -> Void)?
    var onReleaseBlock: (() -> Void)?

    init(_ name: String = "") { self.name = name }

    func addAt(_ index: Int, _ view: View) {
        if let p = view.parent { XCTFail("Inserting a view named \(view.name) into a view named \(name) which already has a parent named \(p.name)") }
        view.parent = self
        children.insert(view, at: index)
    }
    func removeAt(_ index: Int, _ count: Int) {
        for child in children[index..<index + count] { child.parent = nil }
        children.removeSubrange(index..<index + count)
    }
    func moveAt(_ from: Int, _ to: Int, _ count: Int) {
        let items = Array(children[from..<from + count])
        children.removeSubrange(from..<from + count)
        children.insert(contentsOf: items, at: from > to ? to : to - count)
    }
    func removeAllChildren() {
        for child in children { child.parent = nil }
        children = []
    }

    var value: String? {
        get { attributes["value"] }
        set {
            XCTAssertTrue(active && !released, "Node modified when it wasn't active")
            attributes["value"] = newValue
        }
    }
    var text: String? {
        get { attributes["text"] }
        set {
            XCTAssertTrue(active && !released, "Node modified when it wasn't active")
            attributes["text"] = newValue
        }
    }

    func onReuse() { active = true; onReuseBlock?() }
    func onDeactivate() { XCTAssertTrue(active, "Node deactivated when it was already inactive"); active = false; onDeactivateBlock?() }
    func onRelease() { released = true; onReleaseBlock?() }

    /// Itself and everything under it, in the order of the tree.
    func flatten() -> [View] { [self] + children.flatMap { $0.flatten() } }

    func find(_ predicate: (View) -> Bool) -> View? {
        if predicate(self) { return self }
        for child in children { if let found = child.find(predicate) { return found } }
        return nil
    }

    /// Everything a change of the tree would change: which views, in which order, with which attributes.
    var dump: String {
        "<\(name) \(ObjectIdentifier(self).hashValue) \(attributes.sorted { $0.key < $1.key })" + children.map(\.dump).joined() + ">"
    }
}

final class ViewApplier: Applier {
    let root: View
    /// Inserts, removals and moves.
    private(set) var operations = 0
    init(_ root: View) { self.root = root }
    func insert(parent: AnyObject, index: Int, node: AnyObject) {}
    func insertTopDown(parent: AnyObject, index: Int, node: AnyObject) {}
    func insertBottomUp(parent: AnyObject, index: Int, node: AnyObject) { (parent as! View).addAt(index, node as! View); operations += 1 }
    func remove(parent: AnyObject, index: Int, count: Int) { (parent as! View).removeAt(index, count); operations += 1 }
    func move(parent: AnyObject, from: Int, to: Int, count: Int) { (parent as! View).moveAt(from, to, count); operations += 1 }
    func clear() { root.removeAllChildren(); operations += 1 }
}

// MARK: Views (composables)

/// A restartable composable, as the Compose compiler makes one: skipped when `params` are the ones it ran with.
func Composable(_ params: [Any] = [], file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                _ content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), params, content)
}

func Linear(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ content: () -> Void) {
    ReusableComposeNode(factory: { View("linear") }, update: { _ in }, file: file, line: line, column: column, content: content)
}

/// Google's Linear with the calls of the node's life. `onSet` runs when the node is given its values.
func Linear(onReuse: (() -> Void)? = nil, onDeactivate: (() -> Void)? = nil, onRelease: (() -> Void)? = nil,
            onSet: (() -> Void)? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
            content: () -> Void = {}) {
    ReusableComposeNode(factory: { View("linear") }, update: {
        $0.set(onReuse != nil) { node, _ in node.onReuseBlock = onReuse }
        $0.set(onDeactivate != nil) { node, _ in node.onDeactivateBlock = onDeactivate }
        $0.set(onRelease != nil) { node, _ in node.onReleaseBlock = onRelease }
        $0.set(onSet != nil) { _, _ in onSet?() }
    }, file: file, line: line, column: column, content: content)
}

func NonReusableLinear(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ content: () -> Void) {
    ComposeNode(factory: { View("linear") }, update: { _ in }, file: file, line: line, column: column, content: content)
}

func NonReusableText(_ value: String, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    ComposeNode(factory: { View("text") }, update: { $0.set(value) { $0.text = $1 } }, file: file, line: line, column: column)
}

func Text(_ value: String, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    ReusableComposeNode(factory: { View("text") }, update: { $0.set(value) { $0.text = $1 } }, file: file, line: line, column: column)
}

func Edit(_ value: String, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    ReusableComposeNode(factory: { View("edit") }, update: { $0.set(value) { $0.value = $1 } }, file: file, line: line, column: column)
}

func Repeated<S: Sequence>(of items: S, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                           _ block: (S.Element) -> Void) where S.Element: Hashable {
    for value in items { key(value, file: file, line: line, column: column) { block(value) } }
}

func SelectBox(_ selected: Bool, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ content: () -> Void) {
    if selected {
        ReusableComposeNode(factory: { View("box") }, update: { _ in }, file: file, line: line, column: column, content: content)
    } else {
        content()
    }
}

// MARK: Models and their composables

final class Contact: Hashable {
    var name: String
    var email: String
    init(_ name: String, _ email: String) { self.name = name; self.email = email }
    static func == (a: Contact, b: Contact) -> Bool { a === b }
    func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
}

let bob = Contact("Bob Smith", "bob@smith.com")
let jon = Contact("Jon Alberton", "jon@alberton.com")
let steve = Contact("Steve Roberson", "steverob@gmail.com")

final class ContactModel {
    var filter = ""
    var contacts: [Contact]
    var selected: Contact?
    init(_ contacts: [Contact]) { self.contacts = contacts }
    var filtered: [Contact] { contacts.filter { filter.isEmpty || $0.name.contains(filter) } }
    func add(_ contact: Contact, after: Contact? = nil) {
        if let after { contacts.insert(contact, at: contacts.firstIndex(of: after)! + 1) } else { contacts.append(contact) }
    }
    func move(_ contact: Contact, after: Contact?) {
        contacts.remove(at: contacts.firstIndex(of: contact)!)
        if let after { contacts.insert(contact, at: contacts.firstIndex(of: after)! + 1) } else { contacts.insert(contact, at: 0) }
    }
}

func testModel(_ contacts: [Contact] = [bob, jon, steve]) -> ContactModel { ContactModel(contacts) }

func contact(_ contact: Contact) {
    Composable([contact]) {
        Linear {
            Text("Name: \(contact.name)")
            Text("email: \(contact.email)")
        }
    }
}

func contacts(_ list: [Contact], selected: Contact?) {
    Composable([list, selected as Any]) {
        Linear { Repeated(of: list) { it in SelectBox(it == selected) { contact(it) } } }
    }
}

func SelectContact(_ model: ContactModel) {
    Linear {
        Linear {
            Text("Filter:")
            Edit(model.filter)
        }
        Linear {
            Text("Contacts:")
            contacts(model.filtered, selected: model.selected)
        }
    }
}

/// Mutable as Kotlin's data class with vars is, so compared by instance when a composable is skipped.
final class Report: Hashable {
    var from: String
    var to: String
    init(_ from: String, _ to: String) { self.from = from; self.to = to }
    static func == (a: Report, b: Report) -> Bool { a === b }
    func hash(into h: inout Hasher) { h.combine(ObjectIdentifier(self)) }
}

let jim_reports_to_sally = Report("Jim", "Sally")
let rob_reports_to_alice = Report("Rob", "Alice")
let clark_reports_to_lois = Report("Clark", "Lois")

func ReportsTo(_ report: Report) {
    Composable([report]) {
        Text(report.from)
        Text("reports to")
        Text(report.to)
    }
}

func ReportsReport(_ reports: [Report]) {
    Composable([reports]) {
        Linear { Repeated(of: reports) { ReportsTo($0) } }
    }
}

struct Point: Hashable {
    let x: Int, y: Int
    init(_ x: Int, _ y: Int) { self.x = x; self.y = y }
}

func PointView(_ point: Point) {
    Composable([point]) { Text("X: \(point.x) Y: \(point.y)") }
}

func Points(_ points: [Point]) {
    Composable([points]) { Repeated(of: points) { PointView($0) } }
}

// MARK: Validator

final class MockViewValidator {
    private let views: [View]
    private var index = 0
    private(set) var view = View()
    fileprivate let file: StaticString
    fileprivate let line: UInt

    init(_ views: [View], file: StaticString, line: UInt) {
        self.views = views
        self.file = file
        self.line = line
    }

    private func next() -> Bool {
        guard index < views.count else { return false }
        view = views[index]
        index += 1
        return true
    }

    fileprivate func validate(_ block: ((MockViewValidator) -> Void)?) {
        if let block {
            block(self)
            XCTAssertFalse(next(), "Expected children but none found", file: file, line: line)
        } else {
            XCTAssertEqual(0, views.count, "Not expecting children but some found", file: file, line: line)
        }
    }

    func view(_ name: String, _ block: ((MockViewValidator) -> Void)? = nil) {
        guard next() else { XCTFail("Expected a \(name), but none found", file: file, line: line); return }
        XCTAssertEqual(name, view.name, file: file, line: line)
        MockViewValidator(view.children, file: file, line: line).validate(block)
    }

    func Linear(_ block: ((MockViewValidator) -> Void)? = nil) { view("linear", block) }
    func box(_ block: @escaping (MockViewValidator) -> Void) { view("box", block) }
    func Text(_ value: String) {
        view("text")
        XCTAssertEqual(value, view.attributes["text"], file: file, line: line)
    }
    func Edit(_ value: String) {
        view("edit")
        XCTAssertEqual(value, view.attributes["value"], file: file, line: line)
    }
    func SelectBox(_ selected: Bool, _ block: @escaping (MockViewValidator) -> Void) {
        if selected { box(block) } else { block(self) }
    }
    func skip(_ times: Int = 1) {
        for _ in 0..<times { XCTAssertTrue(next(), file: file, line: line) }
    }

    func contact(_ contact: Contact) {
        Linear { v in
            v.Text("Name: \(contact.name)")
            v.Text("email: \(contact.email)")
        }
    }
    func contacts(_ list: [Contact], selected: Contact?) {
        Linear { v in for it in list { v.SelectBox(it == selected) { $0.contact(it) } } }
    }
    func SelectContact(_ model: ContactModel) {
        Linear { v in
            v.Linear { v in
                v.Text("Filter:")
                v.Edit(model.filter)
            }
            v.Linear { v in
                v.Text("Contacts:")
                v.contacts(model.filtered, selected: model.selected)
            }
        }
    }
    func ReportsTo(_ report: Report) {
        Text(report.from)
        Text("reports to")
        Text(report.to)
    }
    func ReportsReport(_ reports: [Report]) {
        Linear { v in for r in reports { v.ReportsTo(r) } }
    }
    func Points(_ points: [Point]) {
        for p in points { Text("X: \(p.x) Y: \(p.y)") }
    }
}

// MARK: compositionTest

/// Google's `compositionTest { }` and its scope: a composition of mock views, advanced frame by frame.
class CompositionTestCase: XCTestCase {
    private(set) var root: View!
    private(set) var recomposer: Recomposer!
    private(set) var composition: Composition!
    private(set) var applier: ViewApplier!
    private var validator: ((MockViewValidator) -> Void)?

    override func setUp() {
        root = View("root")
        recomposer = Recomposer()
        applier = ViewApplier(root)
        composition = Composition(rootNode: root, applier: applier, recomposer: recomposer)
        validator = nil
    }

    override func tearDown() {
        composition.dispose()
        composition = nil
        recomposer.cancel()
        recomposer = nil
    }

    func compose(_ content: @escaping () -> Void) {
        composition.setContent { Composable([], content) }
    }

    /// Frames run until nothing waits; the number that recomposed something.
    @discardableResult
    func advanceCount(ignorePendingWork: Bool = false) -> Int {
        var count = 0
        for _ in 0..<20 {
            Snapshot.sendApplyNotifications()
            if !recomposer.hasPendingWork { return count }
            if recomposer.performRecompose(maxPasses: 1) { count += 1 }
        }
        XCTAssertTrue(ignorePendingWork, "Potentially infinite recomposition, still recomposing after advancing")
        return count
    }

    @discardableResult
    func advance(ignorePendingWork: Bool = false) -> Bool { advanceCount(ignorePendingWork: ignorePendingWork) != 0 }

    func validate(file: StaticString = #filePath, line: UInt = #line, _ block: @escaping (MockViewValidator) -> Void) {
        validator = block
        MockViewValidator(root.children, file: file, line: line).validate(block)
    }

    func revalidate(file: StaticString = #filePath, line: UInt = #line) {
        guard let validator else { return XCTFail("validate was not called") }
        validate(file: file, line: line, validator)
    }

    func expectChanges(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(advance(), "Expected changes but none were found", file: file, line: line)
    }

    /// A frame may recompose; the tree must come out as it was, with nothing inserted, removed or moved.
    func expectNoChanges(file: StaticString = #filePath, line: UInt = #line) {
        let tree = root.dump, operations = applier.operations
        advance()
        XCTAssertEqual(tree, root.dump, "Expected no changes but changes occurred", file: file, line: line)
        XCTAssertEqual(operations, applier.operations, "Expected no changes but nodes were touched", file: file, line: line)
    }
}

// MARK: virtual time

extension CompositionTestCase {
    /// Lets the tasks on the main actor run as far as they can.
    @MainActor
    func runTasks() async { for _ in 0..<50 { await Task.yield() } }

    /// Google's `advanceTimeBy`: the frame clock is the test's time.
    @MainActor
    func advanceTime(by milliseconds: Int) async {
        recomposer.frameClock.isVirtual = true
        await runTasks()
        recomposer.frameClock.sendFrame(recomposer.frameClock.lastFrameNanos + Int64(milliseconds) * 1_000_000)
        await runTasks()
    }
}
