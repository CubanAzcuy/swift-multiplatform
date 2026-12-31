@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3
import XCTest

final class TabCustomizationTests: XCTestCase {
    /// Random declarations and orders: every tab appears once, the user's order holds, what can't be moved keeps its place.
    func testOrder() {
        var rng = TreeTestRandom(5)
        for _ in 0..<2000 {
            let n = Int.random(in: 0...8, using: &rng)
            let declared: [String?] = (0..<n).map { Int.random(in: 0..<5, using: &rng) == 0 ? nil : "t\($0)" }
            let order = Array(((0..<10).map { "t\($0)" }).shuffled(using: &rng).prefix(Int.random(in: 0...10, using: &rng)))
            let out = TabViewCustomization.sorted(declared, by: order)
            XCTAssertEqual(out.sorted(), Array(0..<n))
            let named = out.compactMap { declared[$0] }.filter(order.contains)
            XCTAssertEqual(named, order.filter(named.contains))
            for i in 0..<n where declared[i] == nil { XCTAssertEqual(out[i], i, "\(declared) by \(order)") }
            XCTAssertEqual(TabViewCustomization.sorted(declared, by: []), Array(0..<n), "untouched")
        }
        // A tab that came with an update stands after the one it is declared after.
        XCTAssertEqual(TabViewCustomization.sorted(["a", "b", "new", "c"], by: ["c", "b", "a"]), [3, 1, 2, 0])
    }

    func testIsKeptAndReset() throws {
        var c = TabViewCustomization()
        XCTAssertEqual(c[tab: "a"].sidebarVisibility, .automatic)
        c[tab: "a"].sidebarVisibility = .hidden; c.bar["b"] = true; c.tabOrder["library"] = ["x", "y"]; c.sectionOrder = ["two", "one"]
        XCTAssertEqual(try JSONDecoder().decode(TabViewCustomization.self, from: JSONEncoder().encode(c)), c)
        XCTAssertEqual(c[tab: "b"].tabBarVisibility, .visible)
        XCTAssertEqual(c[section: "library"].tabOrder, ["x", "y"])
        c[section: "library"].resetTabOrder(); c.resetVisibility(); c.resetSectionOrder()
        XCTAssertEqual(c, TabViewCustomization())
    }

    private func entry(_ t: String, id: String? = nil, section: String? = nil, behavior: TabCustomizationBehavior = .automatic, hidden: Bool = false) -> TabRegistry.Entry {
        var e = TabRegistry.Entry(title: t, systemImage: "star", badge: nil, section: section) {}
        e.customizationID = id; e.sectionID = section; e.customizationBehavior = behavior; e.defaultTabBarVisibility = hidden ? .hidden : .automatic
        return e
    }

    func testBarAndSidebar() {
        let entries = [entry("Fixed", id: "f", behavior: .disabled), entry("A", id: "a"), entry("B", id: "b", hidden: true), entry("X", id: "x", section: "S"), entry("Y", id: "y", section: "S"), entry("No ID")]
        var c = TabViewCustomization()
        func bar() -> [String] { PadTab.bar(entries, c).map(\.title) }
        XCTAssertEqual(bar(), ["Fixed", "A", "S", "No ID"], "B starts hidden in the bar")
        XCTAssertEqual(PadTab.sidebar(entries, c).map(\.title), ["Fixed", "A", "B", "No ID", "S"])
        c.bar["b"] = true; c.barOrder = ["S", "b", "a"]
        XCTAssertEqual(bar(), ["Fixed", "S", "B", "A", "No ID"])
        c.bar["y"] = true; c.barOrder = ["y", "S", "b", "a"]
        XCTAssertEqual(bar(), ["Fixed", "Y", "S", "B", "A", "No ID"], "a section's tab in the bar by itself")
        c.tabOrder["S"] = ["y", "x"]; c.sidebar["a"] = false
        XCTAssertEqual(bar(), ["Fixed", "Y", "S", "B", "No ID"], "hidden in the sidebar, so not in the bar either")
        XCTAssertEqual(PadTab.sidebar(entries, c).last?.tabs, [4, 3])
        c.sidebar["x"] = false; c.sidebar["y"] = false
        XCTAssertFalse(bar().contains("S"), "an empty section goes")
        XCTAssertEqual(PadTab.sidebar(entries, c, hidden: true).last?.tabs, [4, 3], "editing shows what is hidden")
    }

    @MainActor func testEditing() throws {
        try runComposeUiTest(size: CGSize(width: 1180, height: 820)) { t in
            let custom = mutableStateOf(TabViewCustomization()), tab = mutableStateOf(1)
            try t.setContent {
                TabView(selection: tab, style: .sidebarAdaptable, defaultPlacement: .sidebar, customization: custom.binding) {
                    Tab("Watch", systemImage: "play", customizationID: "w", customizationBehavior: .disabled) { Text("Page 0") }
                    Tab("Listen", systemImage: "music.note", customizationID: "l") { Text("Page 1") }
                    Tab("Read", systemImage: "book", customizationID: "r") { Text("Page 2") }
                }
            }
            func settle() throws { for _ in 0..<8 { t.mainClock.advanceTimeBy(100) } }
            try t.waitForIdle()
            t.mainClock.autoAdvance = false          // the tabs shake without end
            try t.onNodeWithContentDescription("Edit").performClick(); try settle()
            try t.onNode(hasText("Listen").and(SemanticsMatcher("checkbox") { $0.config.role == .checkbox })).performClick(); try settle()
            XCTAssertEqual(custom.value, TabViewCustomization(), "nothing counts yet")
            try t.onNodeWithContentDescription("Done").performClick(); try settle()
            XCTAssertEqual(custom.value[tab: "l"].sidebarVisibility, .hidden)
            XCTAssertEqual(custom.value[tab: "l"].tabBarVisibility, .hidden)
            XCTAssertEqual(tab.value, 0, "the page of a hidden tab gives way")
        }
    }
}
