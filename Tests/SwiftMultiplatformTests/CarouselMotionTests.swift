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
// Modified for SwiftMultiplatform: carousel items move evenly while they are scrolled.
#if os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformMaterial3

final class CarouselMotionTests: XCTestCase {
    /// The layers of the dump that are moved or masked: where each shows on screen, left edge of its mask.
    private func edges(_ dump: String) -> [Double] {
        var out: [Double] = [], outer = 0.0
        for line in dump.split(separator: "\n") {
            let words = line.split(separator: " ")
            guard words.first == "layer" else { continue }
            let x = Double(words[1].split(separator: ",")[0])!
            if line.hasPrefix("    layer ") { outer = x }
            if line.hasPrefix("      layer "), let m = words.firstIndex(of: "mask") {
                let moved = words.firstIndex(of: "moved").map { Double(words[$0 + 1].split(separator: ",")[0])! } ?? 0
                out.append(outer + x + moved + Double(words[m + 1].split(separator: ",")[0])!)
            }
        }
        return out
    }

    func testHeroItemsNeverStepBack() {
        MainActor.assumeIsolated {
            var state: CarouselState!
            let h = HeadlessHost(width: 411, height: 400, density: 2.625) {
                let s = rememberCarouselState { 10 }
                state = s
                HorizontalCenteredHeroCarousel(state: s, Modifier.empty.fillMaxWidth().height(205), itemSpacing: 8,
                                               contentPadding: EdgeInsets(horizontal: 16)) { item, _ in
                    Box(Modifier.empty.fillMaxWidth().height(205).maskClip(item, .rounded(28)).background(Color(1, 0, 0))) {}
                }
            }
            var last = edges(h.dump())
            XCTAssertGreaterThan(last.count, 2)
            let start = last
            for step in 1...120 {
                _ = state.dispatchRawDelta(1.3)          // not a whole number of pixels
                h.frame()
                let shown = h.dump()
                h.frame()
                // What is worked out from the scroll position is on screen in the same frame as the pages.
                XCTAssertEqual(h.dump(), shown, "something lagged behind at step \(step)")
                let now = edges(shown)
                XCTAssertGreaterThanOrEqual(now.count, 3, "items gone at step \(step)")
                // The first items stay the same ones while less than a page is scrolled.
                for i in 0..<min(3, now.count, last.count) { XCTAssertLessThanOrEqual(now[i], last[i] + 0.01, "item \(i) stepped back at step \(step)") }
                last = now
            }
            XCTAssertNotEqual(last, start, "nothing moved")
            h.close()
        }
    }

    func testBothItemsOfATwoItemHeroAreDrawn() {
        MainActor.assumeIsolated {
            let h = HeadlessHost(width: 411, height: 400, density: 2.625) {
                let state = rememberCarouselState { 2 }
                HorizontalCenteredHeroCarousel(state: state, Modifier.empty.fillMaxWidth().height(160), itemSpacing: 8) { item, _ in
                    Box(Modifier.empty.fillMaxWidth().height(160).maskClip(item, .rounded(28)).background(Color(0, 1, 0))) {}
                }
            }
            XCTAssertEqual(h.dump().split(separator: "\n").filter { $0.contains("#ff00ff00") }.count, 2)
            h.close()
        }
    }

    func testParallaxMovesTheContentInTheFrameOfTheScroll() {
        MainActor.assumeIsolated {
            let list = LazyListState()
            let h = HeadlessHost(width: 400, height: 300) {
                let effect = remember { CarouselParallaxScrollEffectState(state: list) }
                LazyRow(Modifier.empty.fillMaxWidth().height(180), state: list) { scope in
                    scope.items(count: 8) { i in
                        Box(Modifier.empty.size(200, 180).carouselParallaxScrollEffect(index: i, state: effect, shape: .rounded(24)).background(Color(0, 0, 1))) {}
                    }
                }
            }
            /// Where the first item's content is drawn, inside the item.
            @MainActor func first() -> Double {
                let line = h.dump().split(separator: "\n").first { $0.contains("rect ") }!
                return Double(line.split(separator: " ")[1].split(separator: ",")[0])!
            }
            XCTAssertEqual(first(), 0)
            var last = 0.0
            for _ in 1...20 {
                list.scrollBy(5); h.frame()
                let now = first()
                XCTAssertGreaterThan(now, last)
                last = now
            }
            h.close()
        }
    }
    /// Read from the right the first item is the right one, and going on in the list moves the items to the right.
    func testACarouselReadFromTheRight() {
        MainActor.assumeIsolated {
            var places: [Int: Double] = [:]
            var state: CarouselState!
            let h = HeadlessHost(width: 411, height: 400, density: 2) {
                CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                    let s = rememberCarouselState { 6 }
                    state = s
                    HorizontalUncontainedCarousel(state: s, itemWidth: 150, Modifier.empty.fillMaxWidth().height(160), itemSpacing: 8) { scope, item in
                        Box(Modifier.empty.fillMaxWidth().height(160).maskClip(scope, .rounded(28)).onGloballyPositioned { places[item] = Double($0.boundsInRoot.midX) }) {}
                    }
                }
            }
            h.settle()
            guard let first = places[0], let second = places[1] else { XCTFail("two items show"); return }
            XCTAssertGreaterThan(first, second + 100)
            for _ in 0..<10 { _ = state.dispatchRawDelta(4); h.frame() }
            h.settle()
            XCTAssertGreaterThan(places[1]!, second + 10, "on in the list is to the right")
            h.close()
        }
    }
}
#endif
