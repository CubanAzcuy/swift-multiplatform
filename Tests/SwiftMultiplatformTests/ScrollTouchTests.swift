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
// Modified for SwiftMultiplatform: what scrolls is what is touched.
#if os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
import SwiftMultiplatformMaterial3

final class ScrollTouchTests: XCTestCase {
    private func host(_ content: @escaping () -> Void, _ body: @MainActor (HeadlessHost) -> Void) {
        MainActor.assumeIsolated { let h = HeadlessHost(width: 400, height: 400, content: content); body(h); h.close() }
    }
    private func rows() { for i in 0..<40 { Box(Modifier.empty.size(400, 50)) { SwiftMultiplatformMaterial3.Text("Row \(i)") } } }

    /// More sideways than down, with nothing that scrolls sideways: the list still takes it.
    func testSlantedDragScrollsTheList() {
        let state = ScrollState()
        host({ Column(Modifier.empty.fillMaxSize().verticalScroll(state)) { self.rows() } }) { h in
            h.drag(from: (50, 300), to: (250, 180))
            XCTAssertGreaterThan(state.value, 60)
        }
    }
    /// The same drag on a row that does scroll sideways moves the row alone.
    func testSlantedDragGoesToTheRowFirst() {
        let list = ScrollState(), row = ScrollState()
        host({
            Column(Modifier.empty.fillMaxSize().verticalScroll(list)) {
                Row(Modifier.empty.fillMaxWidth().horizontalScroll(row)) { for _ in 0..<20 { Box(Modifier.empty.size(100, 300)) {} } }
                self.rows()
            }
        }) { h in
            h.drag(from: (300, 200), to: (100, 120))
            XCTAssertGreaterThan(row.value, 100); XCTAssertEqual(list.value, 0)
        }
    }
    /// A button drawn over a list takes the touch, so the list below stays; beside the button it scrolls.
    func testListUnderAButtonStays() {
        let state = ScrollState(); var clicks = 0
        host({
            Box(Modifier.empty.fillMaxSize()) {
                Column(Modifier.empty.fillMaxSize().verticalScroll(state)) { self.rows() }
                Box(Modifier.empty.align(.bottomEnd).size(100, 100).clickable { clicks += 1 }) {}
            }
        }) { h in
            h.drag(from: (350, 380), to: (350, 200))
            XCTAssertEqual(state.value, 0)
            h.tap(350, 350); XCTAssertEqual(clicks, 1)
            h.drag(from: (50, 380), to: (50, 200))
            XCTAssertGreaterThan(state.value, 100)
        }
    }
    /// A finger that rests before it is lifted doesn't fling; one lifted while moving does.
    func testRestingFingerDoesNotFling() {
        let state = ScrollState()
        host({ Column(Modifier.empty.fillMaxSize().verticalScroll(state)) { self.rows() } }) { h in
            @MainActor func swipe(rest: Int64) -> (Double, Double) {
                h.touch(.down, 50, 350); h.frame()
                for i in 1...6 { h.touch(.move, 50, 350 - Double(i) * 25); h.frame() }
                h.advance(rest); let at = Double(state.value)
                h.touch(.up, 50, 200); h.settle()
                return (at, Double(state.value))
            }
            let still = swipe(rest: 100); XCTAssertEqual(still.0, still.1, accuracy: 0.5)
            let flung = swipe(rest: 0); XCTAssertGreaterThan(flung.1, flung.0 + 50)
        }
    }
    /// A touch on a moving list stops it and clicks nothing.
    func testTouchOnAMovingListOnlyStopsIt() {
        let state = ScrollState(); var clicks = 0
        host({
            Column(Modifier.empty.fillMaxSize().verticalScroll(state)) { for _ in 0..<200 { Box(Modifier.empty.size(400, 50).clickable { clicks += 1 }) {} } }
        }) { h in
            h.touch(.down, 50, 350); h.frame()
            for i in 1...6 { h.touch(.move, 50, 350 - Double(i) * 25); h.frame() }
            h.touch(.up, 50, 200); h.advance(64)
            h.touch(.down, 50, 200); h.frame(); let at = Double(state.value)
            h.touch(.up, 50, 200); h.settle()
            XCTAssertEqual(Double(state.value), at, accuracy: 0.5); XCTAssertEqual(clicks, 0)
            h.tap(50, 200); XCTAssertEqual(clicks, 1)
        }
    }
    /// Read from the right, a row begins at its right end and a finger going right moves on in it.
    func testARowReadFromTheRight() {
        let row = ScrollState()
        host({
            CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                Row(Modifier.empty.fillMaxWidth().horizontalScroll(row)) { for _ in 0..<20 { Box(Modifier.empty.size(100, 300)) {} } }
            }
        }) { h in
            h.drag(from: (300, 100), to: (100, 100))
            XCTAssertEqual(row.value, 0, "at its beginning already")
            h.drag(from: (100, 100), to: (300, 100))
            XCTAssertGreaterThan(row.value, 100)
        }
    }
    /// A finger taken away by the system leaves the list where it is, however fast it went.
    func testACancelledFingerDoesNotFling() {
        let state = ScrollState()
        host({ Column(Modifier.empty.fillMaxSize().verticalScroll(state)) { self.rows() } }) { h in
            h.touch(.down, 50, 350); h.frame()
            for i in 1...6 { h.touch(.move, 50, 350 - Double(i) * 25); h.frame() }
            let at = Double(state.value)
            XCTAssertGreaterThan(at, 60)
            h.touch(.cancel, 50, 200); h.settle()
            XCTAssertEqual(Double(state.value), at, accuracy: 0.5)
        }
    }
}
#endif
