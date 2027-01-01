// SPDX-License-Identifier: Apache-2.0
// A changed composition local reaches what is composed apart from its parent: lazy lists, SubcomposeLayout,
// BoxWithConstraints. Compose's Composer.startRoot does that, by comparing the parent's locals.
#if os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformMaterial3

private typealias CGFloat = Double

private let LocalFixed = staticCompositionLocalOf { "none" }
private let LocalTracked = compositionLocalOf { "none" }

/// Skipped when nothing tells it to run again: its parameters never change.
@Composable
private func Reader(_ place: String) {
    SwiftMultiplatformMaterial3.Text("\(place) \(LocalFixed.current) \(LocalTracked.current)")
}

@Composable
private func FixedReader(_ place: String) { SwiftMultiplatformMaterial3.Text("\(place) \(LocalFixed.current)") }

@Composable
private func ListOfReaders(_ place: String) {
    LazyColumn(Modifier.empty.size(300, 100)) { list in
        list.items(count: 1) { _ in Reader(place) }
    }
}

final class SubcompositionLocalsTests: XCTestCase {
    private func themed(_ second: MutableState<Bool>, _ content: @escaping () -> Void) -> () -> Void {
        return {
            let v = second.value ? "second" : "first"
            CompositionLocalProvider(LocalFixed.provides(v), LocalTracked.provides(v)) { content() }
        }
    }

    private func toggles(_ place: String, _ content: @escaping () -> Void, file: StaticString = #filePath, line: UInt = #line) {
        MainActor.assumeIsolated {
            let second = mutableStateOf(false)
            let h = HeadlessHost(width: 400, height: 600, content: themed(second, content))
            XCTAssertTrue(h.shows("\(place) first first"), h.dump(), file: file, line: line)
            second.value = true; h.settle()
            XCTAssertTrue(h.shows("\(place) second second"), h.dump(), file: file, line: line)
            second.value = false; h.settle()
            XCTAssertTrue(h.shows("\(place) first first"), h.dump(), file: file, line: line)
            h.close()
        }
    }

    func testLazyList() { toggles("list") { ListOfReaders("list") } }

    func testSubcomposeLayout() {
        toggles("sub") {
            SubcomposeLayout { scope, c in
                let placeables = scope.subcompose(0) { Reader("sub") }.map { $0.measure(c.loosened) }
                return scope.layout(c.maxWidth, 100) { _ in for p in placeables { p.place(x: 0, y: 0) } }
            }
        }
    }

    /// Reads the static local alone, set from a value no one but the provider reads.
    func testAStaticLocalAloneReachesThem() {
        MainActor.assumeIsolated {
            let second = mutableStateOf(false)
            let h = HeadlessHost(width: 400, height: 600) {
                CompositionLocalProvider(LocalFixed.provides(second.value ? "second" : "first")) {
                    Column {
                        LazyColumn(Modifier.empty.size(300, 100)) { list in list.items(count: 1) { _ in FixedReader("lazy") } }
                        BoxWithConstraints { _ in FixedReader("box") }
                        SubcomposeLayout { scope, c in
                            let placeables = scope.subcompose(0) { FixedReader("sub") }.map { $0.measure(c.loosened) }
                            return scope.layout(c.maxWidth, 100) { _ in for p in placeables { p.place(x: 0, y: 0) } }
                        }
                    }
                }
            }
            for (value, name) in [(false, "first"), (true, "second"), (false, "first")] {
                second.value = value; h.settle()
                for place in ["lazy", "box", "sub"] { XCTAssertTrue(h.shows("\(place) \(name)"), "\(place) \(name)\n" + h.dump()) }
            }
            h.close()
        }
    }

    func testBoxWithConstraints() { toggles("box") { BoxWithConstraints { _ in Reader("box") } } }

    func testListInsideAList() {
        toggles("inner") {
            LazyColumn(Modifier.empty.size(300, 300)) { list in
                list.items(count: 1) { _ in ListOfReaders("inner") }
            }
        }
    }

    /// The test app's case: the theme changes while the drawer is closed, then the drawer opens.
    func testListInAClosedDrawer() {
        MainActor.assumeIsolated {
            let second = mutableStateOf(false)
            var drawer: DrawerState?
            let h = HeadlessHost(width: 400, height: 600, content: themed(second) {
                let state = rememberDrawerState(.closed)
                drawer = state
                ModalNavigationDrawer(drawerContent: { ModalDrawerSheet(state) { ListOfReaders("drawer") } }, drawerState: state) {
                    SwiftMultiplatformMaterial3.Text("page")
                }
            })
            second.value = true; h.settle()
            Task { @MainActor in await drawer?.open() }
            h.advance(1000); h.settle()
            XCTAssertTrue(h.shows("drawer second second"), h.dump())
            h.close()
        }
    }
}
#endif
