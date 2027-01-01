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
@testable import SwiftMultiplatformMaterial3

final class DrawerDragTests: XCTestCase {
    /// The furthest right the drawer gets while it is dragged, let go and at rest again.
    private func furthest(_ first: DrawerValue, from: Double, to: Double, steps: Int) -> (furthest: CGFloat, state: DrawerState) {
        let state = DrawerState(initialValue: first)
        var most = -CGFloat.infinity
        MainActor.assumeIsolated {
            let h = HeadlessHost(width: 400, height: 400) {
                ModalNavigationDrawer(drawerContent: { ModalDrawerSheet(state) { SwiftMultiplatformMaterial3.Text("Menu") } }, drawerState: state) { Box(Modifier.empty.fillMaxSize()) {} }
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
    /// Closing never goes past the closed place, thrown or let go by the system half way.
    func testItClosesNoFurtherThanShut() {
        for cancelled in [false, true] {
            let state = DrawerState(initialValue: .open)
            MainActor.assumeIsolated {
                let h = HeadlessHost(width: 400, height: 400) {
                    ModalNavigationDrawer(drawerContent: { ModalDrawerSheet(state) { SwiftMultiplatformMaterial3.Text("Menu") } }, drawerState: state) { Box(Modifier.empty.fillMaxSize()) {} }
                }
                h.settle()
                var least = CGFloat.infinity
                h.touch(.down, 300, 200); h.frame()
                for i in 1...5 { h.touch(.move, 300 - Double(i) * 48, 200); h.frame(); least = min(least, state.currentOffset) }
                h.touch(cancelled ? .cancel : .up, 60, 200)
                for _ in 0..<90 { h.frame(); least = min(least, state.currentOffset) }
                let shut = -240.0           // the width of a sheet with little in it
                XCTAssertGreaterThanOrEqual(least, shut - 0.01, "cancelled: \(cancelled)")
                XCTAssertTrue(state.currentOffset == 0 || abs(state.currentOffset - shut) < 0.01, "stays half open at \(state.currentOffset), cancelled: \(cancelled)")
                XCTAssertFalse(state.isAnimationRunning)
                h.close()
            }
        }
    }
    /// Read from the right the drawer hangs at the right edge and a finger going left opens it.
    func testADrawerReadFromTheRight() {
        let state = DrawerState(initialValue: .closed)
        MainActor.assumeIsolated {
            let h = HeadlessHost(width: 400, height: 400) {
                CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                    ModalNavigationDrawer(drawerContent: { ModalDrawerSheet(state) { SwiftMultiplatformMaterial3.Text("Menu") } }, drawerState: state) { Box(Modifier.empty.fillMaxSize()) {} }
                }
            }
            h.settle()
            h.drag(from: (360, 200), to: (60, 200))
            XCTAssertEqual(state.currentValue, .open)
            XCTAssertGreaterThan(h.find("Menu")?.x ?? 0, 200)
            h.drag(from: (100, 200), to: (390, 200))
            XCTAssertEqual(state.currentValue, .closed)
            h.close()
        }
    }
    func testAThrowClosesIt() {
        let r = furthest(.open, from: 300, to: 60, steps: 5)
        XCTAssertEqual(r.state.currentValue, .closed); XCTAssertFalse(r.state.isAnimationRunning)
    }
}
#endif
