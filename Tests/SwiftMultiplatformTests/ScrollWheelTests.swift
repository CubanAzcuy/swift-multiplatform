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
// Modified for SwiftMultiplatform: a Linux desktop's wheel, touchpad and touch scrolling in numbers.
#if os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform

final class ScrollWheelTests: XCTestCase {
    private func page(_ state: ScrollState, _ body: @MainActor (HeadlessHost) -> Void) {
        MainActor.assumeIsolated {
            let h = HeadlessHost(width: 400, height: 400) {
                Column(Modifier.empty.fillMaxSize().verticalScroll(state)) { for _ in 0..<40 { Box(Modifier.empty.size(400, 50)) {} } }
            }
            body(h)
            h.close()
        }
    }
    @MainActor private func wheel(_ h: HeadlessHost, _ notches: CGFloat, precise: Bool = false) {
        h.view.scrollWheel(xPx: 50, yPx: 200, notchesX: 0, notchesY: notches, precise: precise, shift: false)
    }

    /// GNOME's: the square root of the container's height, three times, for a notch.
    func testStepSizes() {
        XCTAssertEqual(LinuxGnomeConfig.calculateMouseWheelScroll(1, bounds: 400), 60)
        XCTAssertEqual(LinuxGnomeConfig.calculateMouseWheelScroll(-1, bounds: 900), -90)
        XCTAssertEqual(LinuxGnomeConfig.calculateMouseWheelScroll(0.25, bounds: 400), 15)
    }
    /// A notch: 6 at once, the rest within 100 ms, then no glide.
    func testNotchIsSmoothedAndStops() {
        let state = ScrollState()
        page(state) { h in
            self.wheel(h, 1)
            XCTAssertEqual(Double(state.value), 6, accuracy: 0.5)
            for _ in 0..<30 { h.frame() }
            XCTAssertEqual(Double(state.value), 60, accuracy: 0.5)
        }
    }
    /// A touchpad's parts of a notch go there at once.
    func testTouchpadIsImmediate() {
        let state = ScrollState()
        page(state) { h in
            self.wheel(h, 0.25, precise: true)
            XCTAssertEqual(Double(state.value), 15, accuracy: 0.5)
        }
    }
    /// A desktop shows nothing past an end.
    func testNoOverscroll() {
        XCTAssertNil(defaultOverscrollFactory())
        let state = ScrollState()
        page(state) { h in
            self.wheel(h, -2)
            for _ in 0..<30 { h.frame() }
            XCTAssertEqual(Double(state.value), 0)
            XCTAssertEqual(Double(state.overscrollDisplacement), 0)
        }
    }
    /// A finger's throw at 1000 dp/s: Android's spline, which Compose for desktop uses too.
    func testTouchDeceleration() {
        let spec = SplineBasedFloatDecayAnimationSpec(density: 1)
        XCTAssertEqual(Double(spec.getDurationNanos(initialValue: 0, initialVelocity: 1000)) / 1e6, 555, accuracy: 5)
        XCTAssertEqual(Double(spec.getValueFromNanos(1_000_000_000, initialValue: 0, initialVelocity: 1000)), 194.3, accuracy: 1)
    }
}
#endif
