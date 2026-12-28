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
// Modified for SwiftMultiplatform: LayoutCoordinates through graphicsLayer, without a window, on Linux.
#if os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform

private typealias CGFloat = Double

private final class Seen {
    var coordinates: LayoutCoordinates?
    var count = 0
    var modifier: Modifier { Modifier.empty.onGloballyPositioned { [self] c in coordinates = c; count += 1 } }
    var c: LayoutCoordinates { coordinates! }
}

final class HeadlessLayoutCoordinatesTests: XCTestCase {
    private func host(_ content: @escaping () -> Void, _ body: @MainActor (HeadlessHost) -> Void) {
        MainActor.assumeIsolated {
            let h = HeadlessHost(width: 300, height: 400, density: 1, content: content)
            body(h)
            h.close()
        }
    }
    private func assertRect(_ r: CGRect, _ values: [Double], file: StaticString = #filePath, line: UInt = #line) {
        for (a, b) in zip([r.minX, r.minY, r.width, r.height], values) { XCTAssertEqual(Double(a), b, accuracy: 0.01, file: file, line: line) }
    }
    private func layer(_ configure: (inout GraphicsLayerScope) -> Void) -> Modifier {
        var s = GraphicsLayerScope()
        configure(&s)
        return Modifier.empty.graphicsLayer(s)
    }

    func testTranslationScaleAndRotation() {
        let moved = Seen(), scaled = Seen(), turned = Seen()
        host({
            Box(Modifier.empty.fillMaxSize()) {
                Box(self.layer { $0.translationX = 30 }.then(moved.modifier).size(10, 10)) {}
                Box(Modifier.empty.offset(x: 10, y: 200).then(self.layer { $0.scaleX = 2; $0.scaleY = 3; $0.transformOrigin = TransformOrigin(0, 0) })
                    .then(scaled.modifier).size(40, 20)) {}
                Box(Modifier.empty.offset(x: 100, y: 100).then(self.layer { $0.rotationZ = 90 }).then(turned.modifier).size(40, 20)) {}
            }
        }) { _ in
            self.assertRect(moved.c.boundsInRoot, [30, 0, 10, 10])
            self.assertRect(scaled.c.boundsInRoot, [10, 200, 80, 60])
            self.assertRect(turned.c.boundsInRoot, [110, 90, 20, 40])
            let back = turned.c.rootToLocal(turned.c.localToRoot(CGPoint(x: 7, y: 3)))
            XCTAssertEqual(Double(back.x), 7, accuracy: 0.01)
            XCTAssertEqual(Double(back.y), 3, accuracy: 0.01)
        }
    }

    /// Compose's clipBounds: what the containers around an element cut away does not count.
    func testBoundsAreCutToClippingContainers() {
        let half = Seen(), gone = Seen(), scaled = Seen(), box = Seen()
        let clip = layer { $0.clip = true }
        host({
            Box(Modifier.empty.fillMaxSize()) {
                Box(Modifier.empty.offset(x: 20, y: 30).then(clip).then(box.modifier).size(100, 50)) {
                    Box(Modifier.empty.offset(x: 80, y: 40).then(half.modifier).size(40, 40)) {}
                    Box(Modifier.empty.offset(x: 200, y: 0).then(gone.modifier).size(10, 10)) {}
                }
                Box(Modifier.empty.offset(x: 0, y: 100).then(self.layer { $0.clip = true; $0.scaleX = 2; $0.scaleY = 2; $0.transformOrigin = TransformOrigin(0, 0) }).size(50, 50)) {
                    Box(Modifier.empty.offset(x: 40, y: 0).then(scaled.modifier).size(40, 10)) {}
                }
            }
        }) { _ in
            self.assertRect(half.c.boundsInRoot, [100, 70, 20, 10])
            self.assertRect(half.c.boundsInRoot(clipBounds: false), [100, 70, 40, 40])
            self.assertRect(gone.c.boundsInRoot, [0, 0, 0, 0])
            self.assertRect(gone.c.boundsInRoot(clipBounds: false), [220, 30, 10, 10])
            self.assertRect(scaled.c.boundsInRoot, [80, 100, 20, 20])
            // The container is where both meet: it does not cut what is measured inside it.
            self.assertRect(half.c.localBoundingBoxOf(gone.c), [120, -40, 10, 10])
            // Its clip is outside of its own coordinates only if it comes later in the chain.
            self.assertRect(box.c.localBoundingBoxOf(half.c, clipBounds: false), [80, 40, 40, 40])
        }
    }

    func testBoundsInWindowAreCutToTheView() {
        let a = Seen()
        host({ Box(Modifier.empty.fillMaxSize()) { Box(Modifier.empty.offset(x: 290, y: 0).then(a.modifier).size(40, 40)) {} } }) { _ in
            self.assertRect(a.c.boundsInRoot, [290, 0, 40, 40])
            XCTAssertEqual(Double(a.c.boundsInWindow.width), 10, accuracy: 0.01)
            XCTAssertEqual(Double(a.c.boundsInWindow(clipBounds: false).width), 40, accuracy: 0.01)
        }
    }

    func testAChangedLayerBlockReportsAgainAndSettles() {
        let x = mutableStateOf(CGFloat(0)), a = Seen()
        host({ Box(Modifier.empty.graphicsLayer { $0.translationX = x.value }) { Box(a.modifier.size(10, 10)) {} } }) { h in
            let first = a.count
            x.value = 25
            h.settle()
            XCTAssertEqual(a.count, first + 1)
            self.assertRect(a.c.boundsInRoot, [25, 0, 10, 10])
            XCTAssertFalse(h.frame())
        }
    }

    func testPopupHangsFromWhereItsParentShows() {
        let a = Seen()
        host({
            Box(Modifier.empty.fillMaxSize()) {
                Box(Modifier.empty.offset(x: 50, y: 60).then(self.layer { $0.scaleX = 0.5; $0.scaleY = 0.5; $0.translationX = 20 }).size(100, 80)) {
                    Popup(alignment: .topStart) { Box(a.modifier.size(10, 10)) {} }
                }
            }
        }) { _ in self.assertRect(a.c.boundsInRoot, [95, 80, 10, 10]) }
    }
    /// Coordinates kept after their element left say so.
    func testAnElementThatLeftIsNotAttached() {
        let a = Seen(), there = mutableStateOf(true)
        host({ if there.value { Box(a.modifier.size(10, 10)) {} } }) { h in
            let kept = a.c
            XCTAssertTrue(kept.isAttached)
            there.value = false; h.settle()
            XCTAssertFalse(kept.isAttached)
        }
    }
    /// Only the parent moved: what is inside hears of its new place.
    func testAnElementMovedWithItsParentReports() {
        let a = Seen(), x = mutableStateOf(CGFloat(0))
        host({ Box(Modifier.empty.offset(x: x.value, y: 0).size(100, 100)) { Box(a.modifier.size(10, 10)) {} } }) { h in
            let before = a.count
            x.value = 40; h.settle()
            XCTAssertEqual(a.count, before + 1)
            self.assertRect(a.c.boundsInRoot, [40, 0, 10, 10])
        }
    }
    func testPlacesReadFromTheRight() {
        let first = Seen(), second = Seen()
        host({
            CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                Row(Modifier.empty.fillMaxWidth()) { Box(first.modifier.size(40, 10)) {}; Box(Modifier.empty.offset(x: 5, y: 0).then(second.modifier).size(20, 10)) {} }
            }
        }) { _ in
            self.assertRect(first.c.boundsInRoot, [260, 0, 40, 10])
            self.assertRect(second.c.boundsInRoot, [235, 0, 20, 10])
        }
    }
}
#endif
