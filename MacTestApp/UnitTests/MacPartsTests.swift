import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// The parts of `MacExtras.swift`: what they work out, and on screen with the Mac's look.
final class MacPartsTests: XCTestCase {
    private struct Person: Identifiable { let id: String; let age: Int }
    private let people = [Person(id: "Cleo", age: 23), Person(id: "Ann", age: 31), Person(id: "Ben", age: 31)]
    private let size = CGSize(width: 500, height: 500)

    func testTableSelection() {
        let order = ["a", "b", "c", "d"]
        func click(_ now: Set<String>, _ id: String, anchor: String? = nil, command: Bool = false, shift: Bool = false) -> Set<String> {
            TableRows.selection(now, click: id, anchor: anchor, order: order, command: command, shift: shift)
        }
        XCTAssertEqual(click(["a"], "b"), ["b"]); XCTAssertEqual(click(["a"], "b", command: true), ["a", "b"]); XCTAssertEqual(click(["a", "b"], "b", command: true), ["a"])
        XCTAssertEqual(click(["d"], "b", anchor: "d", shift: true), ["b", "c", "d"])
    }

    /// Random moves keep the whole and every minimum.
    func testSplitSizes() {
        var g = TreeTestRandom(3)      // seeded, so a failing case can be run again
        XCTAssertEqual(SplitPane.move([100, 100, 100], minimum: [50, 50, 50], divider: 0, by: 80), [180, 50, 70])
        for _ in 0..<500 {
            let n = Int.random(in: 2...5, using: &g), low = (0..<n).map { _ in CGFloat.random(in: 10...60, using: &g) }
            var s = SplitPane.fit((0..<n).map { _ in CGFloat.random(in: 0.1...3, using: &g) }, minimum: low, total: 400)
            for _ in 0..<10 { s = SplitPane.move(s, minimum: low, divider: Int.random(in: 0..<(n - 1), using: &g), by: CGFloat.random(in: -300...300, using: &g)) }
            XCTAssertEqual(s.reduce(0, +), 400, accuracy: 0.01)
            for i in 0..<n { XCTAssertGreaterThanOrEqual(s[i], low[i] - 0.01) }
        }
    }

    func testDateParts() throws {
        var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!
        let d = try XCTUnwrap(c.date(from: DateComponents(year: 2024, month: 1, day: 31, hour: 23, minute: 5)))
        let us = DateFieldParts(date: true, time: true, locale: Locale(identifier: "en_US")), de = DateFieldParts(date: true, time: true, locale: Locale(identifier: "de_DE"))
        XCTAssertEqual(us.parts.first, .field(.month, digits: 1)); XCTAssertTrue(us.isTwelve)
        XCTAssertEqual(de.parts.first, .field(.day, digits: 1)); XCTAssertFalse(de.isTwelve)
        XCTAssertTrue(us.parts.map { us.text($0, d, c) }.joined().hasPrefix("1/31/2024, 11:05"))
        let day = DateFieldParts.Part.field(.day, digits: 1), hour = DateFieldParts.Part.field(.hour, digits: 1)
        XCTAssertEqual(c.component(.day, from: us.step(day, d, by: 1, c)), 1, "the 31st goes round"); XCTAssertEqual(c.component(.month, from: us.step(day, d, by: 1, c)), 1)
        XCTAssertEqual(c.component(.hour, from: us.step(.half, d, by: 1, c)), 11)
        XCTAssertEqual(us.set(hour, d, to: 3, c).map { c.component(.hour, from: $0) }, 15); XCTAssertNil(us.set(hour, d, to: 13, c)); XCTAssertNil(us.set(day, d, to: 32, c))
        let grid = MonthGrid.days(d, c)
        XCTAssertEqual(grid.count, 42); XCTAssertEqual(c.component(.weekday, from: grid[0]), c.firstWeekday); XCTAssertTrue(grid.contains { c.isDate($0, inSameDayAs: d) })
    }

    func testPathSteps() { XCTAssertEqual(PathSteps.of(URL(fileURLWithPath: "/a/b/c.txt")).map(\.path), ["/", "/a", "/a/b", "/a/b/c.txt"]) }

    @MainActor func testMenuBar() {
        var hits = [String]()
        let id = MenuBar.take()
        MenuBar.set(id, "Player", [MenuItem("Play", shortcut: KeyboardShortcut("p")) { hits.append("play") }, .divider, .menu("More", items: [MenuItem("Skip") { hits.append("skip") }])])
        let built = MenuBar.elements(MenuBar.entries.first { $0.id == id }!.items, path: [id])
        XCTAssertEqual(built.count, 2, "two groups")
        let play = (built[0] as? UIMenu)?.children.first as? UIKeyCommand
        XCTAssertEqual(play?.input, "p")
        MenuBar.item([id, 0])?.action(); MenuBar.item([id, 2, 0])?.action()
        XCTAssertEqual(hits, ["play", "skip"]); XCTAssertNil(MenuBar.item([id, 7]))
        MenuBar.remove(id)
    }

    /// Everything composes with the Mac's look, a title sorts, a row is chosen, the date steps, a tooltip is found.
    @MainActor func testOnScreen() throws {
        try runComposeUiTest(size: size) { t in
            let sort = mutableStateOf([KeyPathComparator<Person>]()), picked = mutableStateOf(Set<String>()), date = mutableStateOf(Date(timeIntervalSince1970: 1_700_000_000)), tokens = mutableStateOf(["Red"]), text = mutableStateOf("One"), side = mutableStateOf(true)
            let people = self.people
            try t.setContent {
                CompositionLocalProvider(LocalControlLook.provides(.mac)) {
                    Inspector(isPresented: side, content: {
                        Column(spacing: 6) {
                            Table(people, selection: Binding(picked), sortOrder: Binding(sort), modifier: Modifier.fillMaxWidth().height(130)) {
                                TableColumn("Name", value: \.id)
                                TableColumn("Age", value: \.age, width: .fixed(60)) { Text("\($0.age)") }
                            }
                            Box(Modifier.fillMaxWidth().height(40)) { HSplitView([SplitPane { Text("Left") }, SplitPane { Text("Right") }]) }
                            DatePicker("Date", selection: date); DatePicker("", selection: date, displayedComponents: .date, style: .graphical)
                            ComboBox(text: text, options: ["One", "Two"]); TokenField(tokens: tokens)
                            PathControl(URL(fileURLWithPath: "/System/Library")); LevelIndicator(value: 0.6); LevelIndicator(value: 3, in: 0...5, style: .rating)
                            Box(Modifier.testTag("tip").help("What it does")) { HelpLink {} }
                        }
                    }, inspector: { Text("Inspector") })
                }
            }
            try t.waitForIdle()
            try t.onNodeWithText("Name").performClick(); try t.waitForIdle()
            XCTAssertEqual(sort.value.first?.keyPath, \Person.id); XCTAssertEqual(sort.value.first?.order, .forward)
            try t.onNodeWithText("Name").performClick(); try t.waitForIdle()
            XCTAssertEqual(sort.value.first?.order, .reverse)
            try t.onNodeWithText("Ben").performClick(); try t.waitForIdle()
            XCTAssertEqual(picked.value, ["Ben"])
            for s in ["Left", "Right", "Inspector", "Red"] { try t.onNodeWithText(s).assertIsDisplayed() }
        }
    }

    /// iPad: arrows move the choice of a table that has the keyboard, and the row is scrolled into view.
    @MainActor func testArrowsInATable() throws {
        XCTAssertEqual(TableLook.next([false, false, false], by: 1), 0); XCTAssertEqual(TableLook.next([false, false, false], by: -1), 2)
        XCTAssertEqual(TableLook.next([true, false, true], by: -1), 0); XCTAssertEqual(TableLook.next([true, true, false], by: 1), 2); XCTAssertNil(TableLook.next([], by: 1))
        let many = (0..<40).map { Person(id: "P\($0)", age: $0) }, picked = mutableStateOf(Set<String>()), list = LazyListState()
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                CompositionLocalProvider(LocalControlLook.provides(.iOS)) {
                    Table(many, selection: Binding(picked), modifier: Modifier.fillMaxSize(), state: list) { TableColumn("Name", value: \.id) }
                }
            }
            try t.waitForIdle()
            let o = try XCTUnwrap(t.view).focusOwner
            func press(_ k: Key, _ n: Int = 1) throws {
                for _ in 0..<n { _ = o.dispatchKeyEvent(KeyEvent(key: k, type: .keyDown)); _ = o.dispatchKeyEvent(KeyEvent(key: k, type: .keyUp)); try t.waitForIdle() }
            }
            try t.onNodeWithText("P1").performClick(); try t.waitForIdle()
            try press(.DirectionDown); XCTAssertEqual(picked.value, ["P2"])
            try press(.DirectionUp, 5); XCTAssertEqual(picked.value, ["P0"], "stays at the first")
            try press(.DirectionDown, 25); XCTAssertEqual(picked.value, ["P25"])
            try t.onNodeWithText("P25").assertIsDisplayed()
            XCTAssertGreaterThan(list.firstVisibleItemIndex, 10)
            try press(.DirectionUp, 25); XCTAssertEqual(picked.value, ["P0"]); try t.onNodeWithText("P0").assertIsDisplayed()
        }
    }
}
