/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: layout, input and drawing without a window, on Linux.
#if os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

private typealias CGFloat = Double

/// Where an element ended up, in dp.
private final class Frame {
    var x = 0.0, y = 0.0, w = 0.0, h = 0.0
    var modifier: Modifier {
        Modifier.empty.onGloballyPositioned { [self] c in
            x = Double(c.boundsInRoot.minX); y = Double(c.boundsInRoot.minY); w = Double(c.boundsInRoot.width); h = Double(c.boundsInRoot.height)
        }
    }
    var list: [Double] { [x, y, w, h] }
}

final class HeadlessLayoutTests: XCTestCase {
    /// Runs the body with a host, from a synchronous test on the main thread. The content stands in a Box: what is at the top of a
    /// page fills the window.
    private func host(width: Double = 400, height: Double = 800, density: Double = 1, _ content: @escaping () -> Void,
                      _ body: @MainActor (HeadlessHost) -> Void) {
        MainActor.assumeIsolated {
            let h = HeadlessHost(width: width, height: height, density: density) { Box(Modifier.empty) { content() } }
            body(h)
            h.close()
        }
    }
    private func box(_ f: Frame, _ w: Double, _ h: Double) { Box(f.modifier.then(Modifier.empty.size(w, h))) {} }

    func testRowPlacesSideBySide() {
        let a = Frame(), b = Frame(), row = Frame()
        host({ Row(row.modifier, spacing: 8) { self.box(a, 50, 20); self.box(b, 30, 40) } }) { _ in
            XCTAssertEqual(a.list, [0, 0, 50, 20]); XCTAssertEqual(b.list, [58, 0, 30, 40]); XCTAssertEqual(row.list, [0, 0, 88, 40])
        }
    }
    func testColumnCentresAndSpreads() {
        let a = Frame(), b = Frame()
        host({ Column(Modifier.empty.size(200, 300), verticalArrangement: .spaceBetween, horizontalAlignment: .center) { self.box(a, 50, 20); self.box(b, 100, 40) } }) { _ in
            XCTAssertEqual(a.list, [75, 0, 50, 20]); XCTAssertEqual(b.list, [50, 260, 100, 40])
        }
    }
    func testBoxAlignment() {
        let a = Frame()
        host({ Box(Modifier.empty.size(100, 80), contentAlignment: .center) { self.box(a, 20, 10) } }) { _ in XCTAssertEqual(a.list, [40, 35, 20, 10]) }
    }
    func testWeightsShareWhatIsLeft() {
        let a = Frame(), b = Frame(), c = Frame()
        host({
            Row(Modifier.empty.width(310)) {
                self.box(a, 10, 10)
                Box(b.modifier.then(Modifier.empty.weight(1).height(10))) {}
                Box(c.modifier.then(Modifier.empty.weight(2).height(10))) {}
            }
        }) { _ in XCTAssertEqual([b.x, b.w, c.x, c.w], [10, 100, 110, 200]) }
    }
    func testIntrinsicHeightMatchesTallest() {
        let row = Frame(), divider = Frame()
        host({
            Row(row.modifier.then(Modifier.empty.height(.min))) {
                self.box(Frame(), 20, 70)
                Box(divider.modifier.then(Modifier.empty.width(2).fillMaxHeight())) {}
            }
        }) { _ in XCTAssertEqual(row.h, 70); XCTAssertEqual(divider.h, 70) }
    }
    func testDensityScalesPixelsNotDp() {
        let a = Frame()
        host(density: 3, { Box(Modifier.empty.padding(10)) { self.box(a, 20, 10) } }) { h in
            XCTAssertEqual(a.list, [10, 10, 20, 10]); XCTAssertTrue(h.dump().contains("1200x2400"))
        }
    }
    func testTextIsMeasuredAndWraps() {
        let one = Frame(), two = Frame()
        host({
            Column {
                SwiftMultiplatformMaterial3.Text("abcde", modifier: one.modifier, style: TextStyle(size: 20))
                SwiftMultiplatformMaterial3.Text("aaaa bbbb", modifier: two.modifier.then(Modifier.empty.width(60)), style: TextStyle(size: 20))
            }
        }) { _ in XCTAssertEqual(one.w, 50); XCTAssertEqual(two.h, 2 * one.h) }
    }

    func testFillAndPadding() {
        let a = Frame()
        host({ Box(Modifier.empty.fillMaxWidth().height(100).padding(horizontal: 16, vertical: 4)) { Box(a.modifier.then(Modifier.empty.fillMaxSize())) {} } }) { _ in
            XCTAssertEqual(a.list, [16, 4, 368, 92])
        }
    }
    func testScrollingColumnStopsAtItsEnd() {
        let state = ScrollState()
        host(height: 300, {
            Column(Modifier.empty.fillMaxSize().verticalScroll(state)) { for _ in 0..<10 { Box(Modifier.empty.size(100, 50)) {} } }
        }) { h in
            h.drag(from: (50, 250), to: (50, 50))
            XCTAssertGreaterThan(state.value, 150)
            h.drag(from: (50, 290), to: (50, 10))
            XCTAssertEqual(state.value, 200)
        }
    }
    func testBackClosesADialog() {
        let asking = mutableStateOf(true)
        host({
            if asking.value {
                AlertDialog(onDismissRequest: { asking.value = false }, confirmButton: { SwiftMultiplatformMaterial3.Text("OK") }, title: { SwiftMultiplatformMaterial3.Text("Sure?") })
            }
        }) { h in
            XCTAssertTrue(h.shows("Sure?"))
            XCTAssertTrue(h.back())
            XCTAssertFalse(asking.value); XCTAssertFalse(h.shows("Sure?"))
        }
    }

    func testLazyListScrollsByDrag() {
        let state = LazyListState()
        host(height: 500, { self.rows(state) }) { h in
            XCTAssertTrue(h.shows("Item 0")); XCTAssertTrue(h.shows("Item 9")); XCTAssertFalse(h.shows("Item 30"))
            h.drag(from: (50, 400), to: (50, 100))
            XCTAssertGreaterThanOrEqual(state.firstVisibleItemIndex, 5)
            XCTAssertLessThanOrEqual(state.firstVisibleItemIndex, 6)
        }
    }
    func testLazyListJumpsAndReuses() {
        let state = LazyListState()
        var live = 0, most = 0
        host(height: 500, {
            LazyColumn(Modifier.empty.fillMaxSize(), state: state) { list in
                list.items(count: 1000) { i in
                    DisposableEffect(i) { live += 1; most = max(most, live); return { live -= 1 } }
                    SwiftMultiplatformMaterial3.Text("Item \(i)", modifier: Modifier.empty.height(50))
                }
            }
        }) { h in
            for i in [100, 500, 900] { state.scrollToItem(i); h.settle(); XCTAssertEqual(state.firstVisibleItemIndex, i); XCTAssertTrue(h.shows("Item \(i)")) }
            XCTAssertFalse(h.shows("Item 0"))
            XCTAssertLessThan(most, 30, "what scrolled away is disposed")
            XCTAssertLessThan(live, 20, "only what shows, and what is kept for reuse")
        }
    }
    private func rows(_ state: LazyListState) {
        LazyColumn(Modifier.empty.fillMaxSize(), state: state) { list in
            list.items(count: 100) { i in SwiftMultiplatformMaterial3.Text("Item \(i)", modifier: Modifier.empty.height(50)) }
        }
    }

    func testClickRunsAndRecomposes() {
        let count = mutableStateOf(0)
        host({ Box(Modifier.empty.size(100, 60).clickable { count.value += 1 }) { SwiftMultiplatformMaterial3.Text("Count \(count.value)") } }) { h in
            h.tap(50, 30); h.tap(50, 30)
            XCTAssertEqual(count.value, 2); XCTAssertTrue(h.shows("Count 2"))
        }
    }
    func testReleaseOutsideDoesNotClick() {
        var clicks = 0
        host({ Box(Modifier.empty.size(200, 200).clickable { clicks += 1 }) {} }) { h in
            h.drag(from: (100, 20), to: (300, 100))
            XCTAssertEqual(clicks, 0)
        }
    }
    func testMaterialButtonClicksByItsText() {
        var clicks = 0
        host({ SwiftMultiplatformMaterial3.Button(onClick: { clicks += 1 }) { SwiftMultiplatformMaterial3.Text("Save") } }) { h in
            guard let at = h.find("Save") else { return XCTFail(h.dump()) }
            h.tap(at.x, at.y)
            XCTAssertEqual(clicks, 1)
        }
    }

    func testTypingIntoAFieldGoesToItsState() {
        let state = TextFieldState()
        host({ BasicTextField(state: state, modifier: Modifier.empty.size(200, 40)) }) { h in
            h.tap(20, 20)
            h.type("hello")
            XCTAssertEqual(state.text, "hello"); XCTAssertTrue(h.shows("hello"))
            h.press(67)
            XCTAssertEqual(state.text, "hell")
        }
    }
    func testEditingTheStateShows() {
        let state = TextFieldState(initialText: "one")
        host({ BasicTextField(state: state, modifier: Modifier.empty.size(200, 40)) }) { h in
            state.setTextAndPlaceCursorAtEnd("two"); h.settle()
            XCTAssertTrue(h.shows("two")); XCTAssertFalse(h.shows("one"))
        }
    }
    func testLongPressSelectsAWordAndCopies() {
        host({ SelectionContainer { SwiftMultiplatformMaterial3.Text("alpha beta", style: TextStyle(size: 20)) } }) { h in
            h.touch(.down, 75, 10); h.advance(800); h.touch(.up, 75, 10); h.settle()
            XCTAssertEqual(h.view.selectedInContainer, "beta")
            h.view.menu(TextMenuItem.copy.rawValue); h.settle()
            XCTAssertEqual(h.clipboard, "beta")
        }
    }

    func testBackGoesToTheHandlerAndReturns() {
        let detail = mutableStateOf(false)
        host({
            if detail.value {
                BackHandler { detail.value = false }
                SwiftMultiplatformMaterial3.Text("Detail")
            } else {
                SwiftMultiplatformMaterial3.Text("List", modifier: Modifier.empty.size(100, 40).clickable { detail.value = true })
            }
        }) { h in
            XCTAssertFalse(h.view.canGoBack)
            h.tap(20, 10)
            XCTAssertTrue(h.shows("Detail")); XCTAssertTrue(h.view.canGoBack)
            XCTAssertTrue(h.back())
            XCTAssertTrue(h.shows("List")); XCTAssertFalse(h.shows("Detail"))
        }
    }

    func testAnimationReachesItsEndByTheHandClock() {
        let wide = mutableStateOf(false)
        var seen: [Double] = []
        host({
            let w = animateDpAsState(wide.value ? 200 : 50, animationSpec: .tween(durationMillis: 300))
            Box(Modifier.empty.size(w, 10).onSizeChanged { seen.append(Double($0.width)) }) {}
        }) { h in
            XCTAssertEqual(seen.last, 50)
            wide.value = true
            h.advance(150)
            XCTAssertGreaterThan(seen.last!, 50); XCTAssertLessThan(seen.last!, 200)
            h.advance(250)
            XCTAssertEqual(seen.last, 200)
            XCTAssertFalse(h.frame())
        }
    }

    func testMaterialSizes() {
        let button = Frame(), toggle = Frame(), slider = Frame()
        host({
            Column {
                SwiftMultiplatformMaterial3.Button(onClick: {}, modifier: button.modifier) { SwiftMultiplatformMaterial3.Text("Go") }
                Switch(checked: true, onCheckedChange: { _ in }, modifier: toggle.modifier)
                Slider(value: 0.5, onValueChange: { _ in }, modifier: slider.modifier)
            }
        }) { _ in
            // Each takes the 48 dp of a touch target. The button is its 14 dp text with 24 dp on each side.
            XCTAssertEqual([button.w, button.h], [62, 48])
            XCTAssertEqual([toggle.w, toggle.h], [52, 48])
            XCTAssertEqual([slider.w, slider.h], [400, 48])
        }
    }
    func testSwitchAndSliderTakeTouches() {
        let on = mutableStateOf(false), value = mutableStateOf(Float(0))
        let toggle = Frame(), slider = Frame()
        host({
            Column {
                Switch(checked: on.value, onCheckedChange: { on.value = $0 }, modifier: toggle.modifier)
                Slider(value: value.value, onValueChange: { value.value = $0 }, modifier: slider.modifier)
            }
        }) { h in
            h.tap(toggle.x + toggle.w / 2, toggle.y + toggle.h / 2)
            XCTAssertTrue(on.value)
            h.tap(slider.x + slider.w * 0.75, slider.y + slider.h / 2)
            XCTAssertEqual(value.value, 0.75, accuracy: 0.03)
        }
    }

    func testDrawingOfAColouredBox() {
        host(width: 100, height: 100, { Box(Modifier.empty.size(40, 20).background(Color(1, 0, 0))) {} }) { h in
            XCTAssertEqual(h.dump(), """
            layer 0,0 100x100
              rect 0,0 40,20 #ffff0000

            """)
        }
    }
    func testDrawingOfTextInPaddedColumn() {
        host(width: 100, height: 100, {
            Column(Modifier.empty.padding(8), spacing: 4) {
                SwiftMultiplatformMaterial3.Text("Hi", style: TextStyle(size: 10), color: Color(0, 0, 1))
                SwiftMultiplatformMaterial3.Text("there", style: TextStyle(size: 10), color: Color(0, 0, 0))
            }
        }) { h in
            XCTAssertEqual(h.dump(), """
            layer 0,0 100x100
              text "Hi" at 8,8 #ff0000ff
              text "there" at 8,24 #ff000000

            """)
        }
    }
    func testDrawingOfALayer() {
        host(width: 100, height: 100, {
            Box(Modifier.empty.padding(10).graphicsLayer { $0.alpha = 0.5 }.size(30).background(Color(0, 1, 0), in: .rounded(6))) {}
        }) { h in
            XCTAssertEqual(h.dump(), """
            layer 0,0 100x100
              layer 10,10 30x30 alpha 0.5
                rect 0,0 30,30 radius 6 #ff00ff00

            """)
        }
    }
}
#endif
