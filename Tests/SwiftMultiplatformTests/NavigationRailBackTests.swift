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
// Modified for SwiftMultiplatform: the back gesture on the open modal navigation rail.
#if os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformMaterial3

final class NavigationRailBackTests: XCTestCase {
    func testRailThatHidesFollowsTheBackGesture() { run(hideOnCollapse: true) }
    func testRailThatStaysFollowsTheBackGesture() { run(hideOnCollapse: false) }
    // From the edge the rail doesn't stand at it gets narrower; in right-to-left the rail stands at the right.
    func testRailFollowsTheBackGestureFromTheOtherEdge() { run(hideOnCollapse: true, edge: BackEventCompat.EDGE_RIGHT, grows: false) }
    func testRailInRightToLeftFollowsTheBackGestureFromTheRight() { run(hideOnCollapse: true, direction: .rtl, edge: BackEventCompat.EDGE_RIGHT) }
    func testRailInRightToLeftFollowsTheBackGestureFromTheLeft() { run(hideOnCollapse: true, direction: .rtl, edge: BackEventCompat.EDGE_LEFT, grows: false) }

    private func run(hideOnCollapse: Bool, direction: LayoutDirection = .ltr, edge: Int = BackEventCompat.EDGE_LEFT, grows: Bool = true) {
        MainActor.assumeIsolated {
            var state: WideNavigationRailState!
            let h = HeadlessHost(width: 411, height: 800, density: 2) {
                let s = rememberWideNavigationRailState()
                state = s
                CompositionLocalProvider(LocalLayoutDirection.provides(direction)) {
                    ModalWideNavigationRail(state: s, hideOnCollapse: hideOnCollapse) {
                        WideNavigationRailItem(selected: true, onClick: {}, icon: {}, label: { SwiftMultiplatformMaterial3.Text("Place") }, railExpanded: true)
                    }
                }
            }
            @MainActor func frames() { for _ in 0..<4 { h.frame() } }
            /// The width scale of the open rail; 1 when it isn't scaled.
            @MainActor func scale() -> Double {
                for line in h.dump().split(separator: "\n") {
                    let words = line.split(separator: " ")
                    if words.contains("440x1600"), let i = words.firstIndex(of: "scaled") { return Double(words[i + 1].split(separator: ",")[0])! }
                }
                return 1
            }
            func event(_ p: Float) -> BackEventCompat { BackEventCompat(touchX: 0, touchY: 300, progress: p, swipeEdge: edge) }
            let opened = state!
            Task { await opened.expand() }
            frames(); h.advance(900); h.settle()
            XCTAssertEqual(state.targetValue, .expanded)

            XCTAssertTrue(h.view.canGoBack)
            h.view.startBack(event(0))
            var last = 1.0
            for p in [Float(0.2), 0.5, 1] {
                h.view.progressBack(event(p)); frames()
                if grows { XCTAssertGreaterThan(scale(), last) } else { XCTAssertLessThan(scale(), last) }
                last = scale()
            }
            h.view.cancelBack(); h.advance(900)
            XCTAssertEqual(scale(), 1)
            XCTAssertEqual(state.targetValue, .expanded)

            h.view.startBack(event(0)); h.view.progressBack(event(1)); frames()
            XCTAssertTrue(h.view.goBack())
            h.advance(1500); h.settle()
            XCTAssertEqual(state.targetValue, .collapsed)
            XCTAssertFalse(h.view.canGoBack)
            h.close()
        }
    }
}
#endif
