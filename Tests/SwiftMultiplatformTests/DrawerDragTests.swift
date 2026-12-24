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
// Modified for SwiftMultiplatform: a drawer dragged past its end, and thrown open.
#if os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform

final class DrawerDragTests: XCTestCase {
    /// The furthest right the drawer gets while it is dragged, let go and at rest again.
    private func furthest(_ first: DrawerValue, from: Double, to: Double, steps: Int) -> (furthest: CGFloat, state: DrawerState) {
        let state = DrawerState(initialValue: first)
        var most = -CGFloat.infinity
        MainActor.assumeIsolated {
            let h = HeadlessHost(width: 400, height: 400) {
                ModalNavigationDrawer(drawerContent: { ModalDrawerSheet(state) { SwiftMultiplatform.Text("Menu") } }, drawerState: state) { Box(Modifier.empty.fillMaxSize()) {} }
            }
            h.settle()
            h.touch(.down, from, 200); h.frame()
            for i in 1...steps { h.touch(.move, from + (to - from) * Double(i) / Double(steps), 200); h.frame(); most = max(most, state.currentOffset) }
            h.touch(.up, to, 200)
            for _ in 0..<90 { h.frame(); most = max(most, state.currentOffset) }
            h.close()
        }
        return (most, state)
    }

    func testAnOpenDrawerStaysWhenItIsThrownFurther() {
        for steps in [3, 6, 12] {
            let r = furthest(.open, from: 60, to: 330, steps: steps)
            XCTAssertEqual(r.furthest, 0, accuracy: 0.01, "\(steps) steps"); XCTAssertEqual(r.state.currentValue, .open); XCTAssertFalse(r.state.isAnimationRunning)
        }
    }
    func testAThrowOpensItAndStopsAtItsPlace() {
        let r = furthest(.closed, from: 40, to: 250, steps: 5)
        XCTAssertEqual(r.furthest, 0, accuracy: 0.01); XCTAssertEqual(r.state.currentValue, .open); XCTAssertEqual(r.state.currentOffset, 0, accuracy: 0.01)
    }
    func testAThrowClosesIt() {
        let r = furthest(.open, from: 300, to: 60, steps: 5)
        XCTAssertEqual(r.state.currentValue, .closed); XCTAssertFalse(r.state.isAnimationRunning)
    }
}
#endif
