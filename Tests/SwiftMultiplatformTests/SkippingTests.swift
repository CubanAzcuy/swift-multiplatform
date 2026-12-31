// What Compose's strong skipping gives a library component: it doesn't run when nothing it was given changed, and does when anything was.
#if os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

private typealias CGFloat = Double

private let emptyIcon = ImageVector.Builder(name: "empty", defaultWidth: 24, defaultHeight: 24, viewportWidth: 24, viewportHeight: 24).build()

@MainActor private func host(_ content: @escaping () -> Void) -> HeadlessHost {
    let h = HeadlessHost(width: 800, height: 1600, density: 1, content: { Restartable(content: content) })
    h.settle()
    return h
}

/// Bodies that run when a state its caller reads changes, the component's parameters staying as they are. 1 is the caller alone.
@MainActor private func runsBeside(_ component: @escaping () -> Void) -> Int {
    let unrelated = mutableStateOf(0)
    let h = host { _ = unrelated.value; Column { component() } }
    defer { h.close() }
    let before = Composer.recomposedBodies
    unrelated.value += 1
    h.settle()
    return Composer.recomposedBodies - before
}

private final class Log { var taps: [Int] = []; var values: [Int] = [] }
/// A class, not a captured `var`: a closure that captures a `var` next to other things never compares equal.
private final class Counts { var n: [Int]; init(_ count: Int) { n = Array(repeating: 0, count: count) } }

final class SkippingTests: XCTestCase {
    @MainActor private func assertSkips(_ name: String, file: StaticString = #filePath, line: UInt = #line, _ component: @escaping () -> Void) {
        // (A plain Column around it is not restartable, so the count is the caller's one scope.)
        XCTAssertEqual(runsBeside(component), runsBeside {}, "\(name) ran though nothing it was given changed", file: file, line: line)
    }

    /// Changes what the content captured, then only what the callback captured: the first is shown, the second is what a tap calls.
    @MainActor private func assertFollows(_ name: String, file: StaticString = #filePath, line: UInt = #line,
                                          _ component: @escaping (_ text: String, _ action: @escaping () -> Void) -> Void) {
        let label = mutableStateOf(0), action = mutableStateOf(0), log = Log()
        let h = host {
            let l = label.value, a = action.value
            Column { component("\(name) \(l)") { log.taps.append(a) } }
        }
        defer { h.close() }
        XCTAssertTrue(h.shows("\(name) 0"), h.dump(), file: file, line: line)
        label.value = 1
        h.settle()
        XCTAssertTrue(h.shows("\(name) 1"), "stale content: \(h.dump())", file: file, line: line)
        action.value = 7
        h.settle()
        guard let at = h.find("\(name) 1") else { return XCTFail("gone: \(h.dump())", file: file, line: line) }
        h.tap(at.x, at.y)
        XCTAssertEqual(log.taps.last, 7, "old or no callback", file: file, line: line)
    }

    /// State read by the root content itself, outside any composable: the host's own locals must stay equal, or the whole tree runs.
    @MainActor func testAReadAtTheRootLeavesTheRestAlone() {
        let unrelated = mutableStateOf(0), counts = Counts(2)
        let h = HeadlessHost(width: 800, height: 1600, density: 1, content: {
            _ = unrelated.value
            MaterialTheme(colorScheme: darkColorScheme()) {
                Surface { counts.n[0] += 1; Text("a") }
            }
            Restartable { counts.n[1] += 1 }
        })
        defer { h.close() }
        h.settle()
        XCTAssertEqual(counts.n, [1, 1])
        unrelated.value += 1
        h.settle()
        XCTAssertEqual(counts.n[0], 1, "the themed content ran though nothing it was given changed")
    }

    /// A page changing beside it inside the theme, as in an app with a drawer.
    @MainActor func testAThemeThatRunsAgainLeavesItsContentAlone() {
        let page = mutableStateOf(0), counts = Counts(1)
        let h = host {
            let p = page.value
            MaterialTheme(colorScheme: darkColorScheme()) {
                Column { Surface { counts.n[0] += 1; Text("a") }; Text("page \(p)") }
            }
        }
        defer { h.close() }
        XCTAssertEqual(counts.n[0], 1)
        page.value = 1
        h.settle()
        XCTAssertTrue(h.shows("page 1"), h.dump())
        XCTAssertEqual(counts.n[0], 1, "the unchanged part ran again")
    }

    func testTransitionsAreComparedByWhatTheyDo() {
        XCTAssertEqual(fadeIn(), fadeIn())
        XCTAssertEqual(fadeIn() + scaleIn(initialScale: 0.8), fadeIn() + scaleIn(initialScale: 0.8))
        XCTAssertNotEqual(fadeIn(), fadeIn(initialAlpha: 0.5))
        XCTAssertNotEqual(fadeIn(), fadeIn(animationSpec: .tween(durationMillis: 90)))
        XCTAssertNotEqual(scaleIn(initialScale: 0.8), scaleIn(initialScale: 0.8, transformOrigin: TransformOrigin(0, 0)))
        XCTAssertNotEqual(EnterTransition.None, fadeIn())
        XCTAssertNotEqual(ExitTransition.None, .KeepUntilTransitionsFinished)
        XCTAssertNotEqual(slideIn { _ in .zero }, slideIn { _ in .zero }, "closures can't be compared")
        XCTAssertEqual(DecayAnimationSpec(), DecayAnimationSpec())
        XCTAssertNotEqual(DecayAnimationSpec(), DecayAnimationSpec(frictionMultiplier: 2))
    }

    @MainActor func testSurfacesAndButtons() {
        assertSkips("Surface") { Surface { Text("a") } }
        assertSkips("clickable Surface") { Surface(onClick: {}) { Text("a") } }
        assertSkips("selectable Surface") { Surface(selected: true, onClick: {}) { Text("a") } }
        assertSkips("Text") { Text("a") }
        assertSkips("Icon") { Icon(imageVector: emptyIcon, contentDescription: "x") }
        assertSkips("Button") { Button(onClick: {}) { Text("a") } }
        assertSkips("ElevatedButton") { ElevatedButton(onClick: {}) { Text("a") } }
        assertSkips("FilledTonalButton") { FilledTonalButton(onClick: {}) { Text("a") } }
        assertSkips("OutlinedButton") { OutlinedButton(onClick: {}) { Text("a") } }
        assertSkips("TextButton") { TextButton(onClick: {}) { Text("a") } }
        assertSkips("IconButton") { IconButton(onClick: {}) { Text("a") } }
        assertSkips("FloatingActionButton") { FloatingActionButton(onClick: {}) { Text("a") } }
        assertFollows("surface") { t, a in Surface(onClick: a) { Text(t) } }
        assertFollows("button") { t, a in Button(onClick: a) { Text(t) } }
        assertFollows("text button") { t, a in TextButton(onClick: a) { Text(t) } }
        assertFollows("fab") { t, a in ExtendedFloatingActionButton(onClick: a) { Text(t) } }
    }

    /// A new value and a new callback capture both arrive: the tap at the component's corner reports the new ones.
    @MainActor private func assertToggles(_ name: String, at: (Double, Double) = (24, 24), file: StaticString = #filePath, line: UInt = #line,
                                          _ component: @escaping (_ on: Bool, _ report: @escaping (Bool) -> Void) -> Void) {
        let on = mutableStateOf(false), action = mutableStateOf(0), log = Log()
        let h = host {
            let value = on.value, a = action.value
            Column { component(value) { log.values.append(a * 10 + ($0 ? 1 : 0)) } }
        }
        defer { h.close() }
        h.tap(at.0, at.1)
        XCTAssertEqual(log.values.last, 1, "\(name): no callback at \(at)", file: file, line: line)
        // One after the other: a value that changes takes a new callback along.
        action.value = 7
        h.settle()
        h.tap(at.0, at.1)
        XCTAssertEqual(log.values.last, 71, "\(name): old callback", file: file, line: line)
        on.value = true
        h.settle()
        h.tap(at.0, at.1)
        XCTAssertEqual(log.values.last, 70, "\(name): old value", file: file, line: line)
    }

    @MainActor func testSelectionControls() {
        assertSkips("Checkbox") { Checkbox(checked: true, onCheckedChange: { _ in }) }
        assertSkips("TriStateCheckbox") { TriStateCheckbox(state: .on, onClick: {}) }
        assertSkips("Switch") { Switch(checked: true, onCheckedChange: { _ in }) }
        assertSkips("RadioButton") { RadioButton(selected: true, onClick: {}) }
        assertSkips("Slider") { Slider(value: 0.5, onValueChange: { _ in }) }
        assertSkips("RangeSlider") { RangeSlider(value: 0.2...0.8, onValueChange: { _ in }) }
        assertSkips("IconToggleButton") { IconToggleButton(checked: true, onCheckedChange: { _ in }) { Text("a") } }
        assertSkips("ToggleButton") { ToggleButton(checked: true, onCheckedChange: { _ in }) { Text("a") } }
        assertToggles("checkbox") { on, report in Checkbox(checked: on, onCheckedChange: report) }
        assertToggles("switch") { on, report in Switch(checked: on, onCheckedChange: report) }
        assertToggles("radio") { on, report in RadioButton(selected: on) { report(!on) } }
        assertToggles("icon toggle") { on, report in IconToggleButton(checked: on, onCheckedChange: report) { Text("a") } }
        assertToggles("toggle button") { on, report in ToggleButton(checked: on, onCheckedChange: report) { Text("a") } }
    }

    @MainActor func testCardsAndChips() {
        assertSkips("Card") { Card { Text("a") } }
        assertSkips("clickable Card") { Card(onClick: {}) { Text("a") } }
        assertSkips("ElevatedCard") { ElevatedCard { Text("a") } }
        assertSkips("OutlinedCard") { OutlinedCard { Text("a") } }
        assertSkips("AssistChip") { AssistChip(onClick: {}, label: { Text("a") }) }
        assertSkips("FilterChip") { FilterChip(selected: true, onClick: {}, label: { Text("a") }) }
        assertSkips("InputChip") { InputChip(selected: true, onClick: {}, label: { Text("a") }) }
        assertSkips("SuggestionChip") { SuggestionChip(onClick: {}, label: { Text("a") }) }
        assertFollows("card") { t, a in Card(onClick: a) { Text(t) } }
        assertFollows("chip") { t, a in AssistChip(onClick: a, label: { Text(t) }) }
        assertFollows("filter") { t, a in FilterChip(selected: false, onClick: a, label: { Text(t) }) }
    }

    @MainActor func testListsAndNavigation() {
        assertSkips("ListItem") { ListItem(headlineContent: { Text("a") }) }
        assertSkips("clickable ListItem") { ListItem(onClick: {}) { Text("a") } }
        assertSkips("NavigationDrawerItem") { NavigationDrawerItem(label: { Text("a") }, selected: true, onClick: {}) }
        assertSkips("NavigationBar") { NavigationBar { NavigationBarItem(selected: true, onClick: {}, icon: { Text("a") }) } }
        assertSkips("NavigationRail") { NavigationRail { NavigationRailItem(selected: true, onClick: {}, icon: { Text("a") }) } }
        assertSkips("ShortNavigationBar") { ShortNavigationBar { ShortNavigationBarItem(selected: true, onClick: {}, icon: { Text("a") }, label: nil) } }
        assertSkips("WideNavigationRail") { WideNavigationRail { WideNavigationRailItem(selected: true, onClick: {}, icon: { Text("a") }, label: nil, railExpanded: false) } }
        assertSkips("PrimaryTabRow") { PrimaryTabRow(selectedTabIndex: 0) { Tab(selected: true, onClick: {}, text: { Text("a") }) } }
        assertSkips("SecondaryScrollableTabRow") { SecondaryScrollableTabRow(selectedTabIndex: 0) { Tab(selected: true, onClick: {}, text: { Text("a") }) } }
        assertFollows("row") { t, a in ListItem(onClick: a) { Text(t) } }
        assertFollows("drawer item") { t, a in NavigationDrawerItem(label: { Text(t) }, selected: false, onClick: a) }
        assertFollows("bar item") { t, a in NavigationBar { NavigationBarItem(selected: false, onClick: a, icon: { Text("i") }, label: { Text(t) }) } }
        assertFollows("tab") { t, a in PrimaryTabRow(selectedTabIndex: 0) { Tab(selected: false, onClick: a, text: { Text(t) }) } }
    }

    @MainActor func testBarsAndTheRest() {
        assertSkips("TopAppBar") { TopAppBar(title: { Text("a") }) }
        assertSkips("LargeTopAppBar") { LargeTopAppBar(title: { Text("a") }) }
        assertSkips("BottomAppBar") { BottomAppBar { Text("a") } }
        assertSkips("Badge") { BadgedBox(badge: { Badge { Text("1") } }) { Text("a") } }
        assertSkips("LinearProgressIndicator") { LinearProgressIndicator(progress: { 0.5 }) }
        assertSkips("CircularProgressIndicator") { CircularProgressIndicator(progress: { 0.5 }) }
        assertSkips("HorizontalDivider") { HorizontalDivider() }
        assertSkips("Snackbar") { Snackbar { Text("a") } }
        assertSkips("Scaffold") { Scaffold(topBar: { Text("top") }) { _ in Text("a") } }
        assertSkips("closed DropdownMenu") { DropdownMenu(expanded: false, onDismissRequest: {}) { DropdownMenuItem(text: { Text("a") }, onClick: {}) } }
        assertSkips("SegmentedButton") { SingleChoiceSegmentedButtonRow { $0.SegmentedButton(selected: true, onClick: {}, shape: .rectangle) { Text("a") } } }
        assertFollows("app bar") { t, a in TopAppBar(title: { Text("t") }, actions: { TextButton(onClick: a) { Text(t) } }) }
        assertFollows("scaffold") { t, a in Scaffold(topBar: { Text("top") }) { padding in Button(onClick: a, modifier: Modifier.empty.padding(padding)) { Text(t) } } }
        assertFollows("menu") { t, a in DropdownMenu(expanded: true, onDismissRequest: {}) { DropdownMenuItem(text: { Text(t) }, onClick: a) } }
        assertFollows("dialog") { t, a in AlertDialog(onDismissRequest: {}, confirmButton: { TextButton(onClick: a) { Text(t) } }) }
        assertFollows("snackbar") { t, a in Snackbar(action: { TextButton(onClick: a) { Text(t) } }) { Text("said") } }
    }

    /// Parameters that aren't content or a callback: a flag, a number, a closure that is asked for a value, a modifier's lambda.
    @MainActor func testOwnParametersArrive() {
        let n = mutableStateOf(0), log = Log()
        var drawn = -1, asked: Float = -1
        let h = host {
            let v = n.value
            Column {
                Button(onClick: { log.taps.append(v) }, enabled: v > 0) { Text("button") }
                Surface(Modifier.empty.size(40).drawBehind { _ in drawn = v }) {}
                LinearProgressIndicator(progress: { asked = Float(v) / 4; return asked })
                Text("plain", maxLines: v + 1)
                Text("string \(v)")
            }
        }
        defer { h.close() }
        func tapButton() { if let at = h.find("button") { h.tap(at.x, at.y) } }
        tapButton()
        XCTAssertEqual(log.taps, [], "a disabled button called back")
        n.value = 2
        h.settle()
        tapButton()
        XCTAssertEqual(log.taps, [2])
        XCTAssertEqual(drawn, 2, "the old draw lambda was kept")
        XCTAssertEqual(asked, 0.5)
        XCTAssertTrue(h.shows("string 2"), h.dump())
    }

    /// A change of theme reaches the content of a component that would otherwise skip.
    @MainActor func testTheme() {
        let dark = mutableStateOf(false), log = Log()
        var seen: [Color] = []
        let h = host {
            MaterialTheme(colorScheme: dark.value ? darkColorScheme() : lightColorScheme()) {
                Button(onClick: {}) { Text("a") }
                Card { seen.append(MaterialThemeValues.colorScheme.primary) }
                _ = log
            }
        }
        defer { h.close() }
        dark.value = true
        h.settle()
        XCTAssertEqual(seen.last, darkColorScheme().primary)
    }

    /// Fifteen rows and the selection moves: the two it moves between run, as their icons show.
    @MainActor func testOnlyTwoDrawerItemsRunWhenTheSelectionMoves() {
        let icon = emptyIcon
        func moved(_ count: Int) -> (bodies: Int, items: [Int]) {
            let selection = mutableStateOf(0)
            let icons = Counts(count)
            let h = host {
                let s = selection.value
                Column {
                    for i in 0..<count {
                        key(i) {
                            NavigationDrawerItem(label: { Text("item \(i)") }, selected: s == i, onClick: { selection.value = i },
                                                 icon: { icons.n[i] += 1; Icon(imageVector: icon, contentDescription: nil) })
                        }
                    }
                }
            }
            defer { h.close() }
            let first = icons.n, before = Composer.recomposedBodies
            selection.value = 1
            h.settle()
            return (Composer.recomposedBodies - before, zip(icons.n, first).map { $0 - $1 }.enumerated().filter { $0.element > 0 }.map { $0.offset })
        }
        let many = moved(15), two = moved(2)
        XCTAssertEqual(many.items, [0, 1])
        XCTAssertEqual(many.bodies, two.bodies, "the other thirteen items ran")
    }

    /// A forwarded content lambda of a `@Composable` function changes its captures: the library component must not keep the old one.
    @MainActor func testForwardedContentIsNotStale() {
        let n = mutableStateOf(0)
        let h = host { let v = n.value; Forwarding { Text("forwarded \(v)") } }
        defer { h.close() }
        n.value = 1
        h.settle()
        XCTAssertTrue(h.shows("forwarded 1"), h.dump())
    }
}

@Composable private func Forwarding(content: @escaping () -> Void) {
    Card { content() }
    Surface(content: content)
}
#endif
