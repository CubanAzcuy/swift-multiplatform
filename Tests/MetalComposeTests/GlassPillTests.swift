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
// Modified for MetalCompose: the glass tab tray's pill follows the finger.
#if os(Linux)
import XCTest
import MetalComposeRuntime
@testable import MetalCompose

final class GlassPillTests: XCTestCase {
    func testPillFollowsTheFingerAndChoosesOnRelease() {
        MainActor.assumeIsolated {
            var chosen: [Int] = []
            let selected = mutableStateOf(0)
            let h = HeadlessHost(width: 411, height: 300, density: 2) {
                let haze = remember { HazeState() }
                GlassTabTray(["Home", "Films", "Series"], selected: selected.value, onSelect: { chosen.append($0); selected.value = $0 }, hazeState: haze)
            }
            /// The pill's middle and width: the first filled rounded box of the dump.
            @MainActor func pill() -> (x: Double, width: Double) {
                let line = h.dump().split(separator: "\n").first { $0.contains("rect ") && $0.contains("radius") && !$0.contains("stroke") }
                XCTAssertNotNil(line, h.dump())
                let words = (line ?? "rect 0,0 0,0").split(separator: " ").drop { $0 != "rect" }.map { $0 }
                let a = words[1].split(separator: ",").map { Double($0)! }, b = words[2].split(separator: ",").map { Double($0)! }
                return ((a[0] + b[0]) / 2, b[0] - a[0])
            }
            h.settle()
            let home = h.find("Home")!, series = h.find("Series")!
            let start = pill()

            h.touch(.down, home.x, home.y); h.frame()
            var last = start.x
            for k in 1...10 {
                h.touch(.move, home.x + (series.x - home.x) * Double(k) / 10, home.y); h.advance(100)
                let now = pill().x
                XCTAssertGreaterThanOrEqual(now + 1, last, "the pill follows at step \(k)")
                last = now
            }
            XCTAssertGreaterThan(last, start.x + 100)
            XCTAssertEqual(chosen, [], "nothing is chosen while the finger is down")
            h.touch(.up, series.x, series.y); h.advance(1500); h.settle()
            XCTAssertEqual(chosen, [2])

            // A plain tap still works, and the pill travels back.
            h.tap(home.x, home.y); h.advance(1500); h.settle()
            XCTAssertEqual(chosen, [2, 0])
            XCTAssertEqual(pill().x, start.x, accuracy: 2)

            // A drag that starts beside the pill takes it along too.
            let films = h.find("Films")!
            h.drag(from: (series.x, series.y), to: (films.x, films.y)); h.advance(1500); h.settle()
            XCTAssertEqual(chosen, [2, 0, 1])
            h.close()
        }
    }

    func testSearchIconSitsInTheMiddle() {
        MainActor.assumeIsolated {
            for size in [14.0, 20, 24] {
                var box = (x: 0.0, y: 0.0)
                let h = HeadlessHost(width: 411, height: 300, density: 2) {
                    let haze = remember { HazeState() }
                    GlassSearchField(query: "", onQueryChange: { _ in }, hazeState: haze) {
                        Box(Modifier.empty.size(size).onGloballyPositioned { box = ($0.boundsInRoot.midX, $0.boundsInRoot.midY) }) {}
                    }
                }
                h.settle()
                XCTAssertEqual(box.x, 20, accuracy: 0.5, "closed, across, \(size)")
                XCTAssertEqual(box.y, 20, accuracy: 0.5, "closed, down, \(size)")
                h.tap(20, 20); h.advance(800); h.settle()
                XCTAssertEqual(box.y, 20, accuracy: 0.5, "open, down, \(size)")
                h.close()
            }
        }
    }
}
#endif
