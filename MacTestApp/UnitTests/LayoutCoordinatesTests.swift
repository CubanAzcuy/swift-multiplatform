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
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// LayoutCoordinates through graphicsLayer: translation, scale and rotation, popups, and reports when only a layer moves.
@MainActor
final class LayoutCoordinatesTests: XCTestCase {
    /// What the last onGloballyPositioned said, and how often it spoke.
    private final class Seen {
        var coordinates: LayoutCoordinates?
        var count = 0
        var modifier: Modifier { Modifier.empty.onGloballyPositioned { [self] c in coordinates = c; count += 1 } }
        var c: LayoutCoordinates { coordinates! }
    }

    private func layer(_ configure: @escaping (inout GraphicsLayerScope) -> Void) -> Modifier {
        var s = GraphicsLayerScope()
        configure(&s)
        return Modifier.empty.graphicsLayer(s)
    }

    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { Box(Modifier.empty.fillMaxSize()) { content() } }
            try check(t)
        }
    }

    private func assertEqual(_ a: CGPoint, _ x: CGFloat, _ y: CGFloat, _ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a.x, x, accuracy: 0.01, "x " + message, file: file, line: line)
        XCTAssertEqual(a.y, y, accuracy: 0.01, "y " + message, file: file, line: line)
    }
    private func assertEqual(_ r: CGRect, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, file: StaticString = #filePath, line: UInt = #line) {
        assertEqual(r.origin, x, y, "origin", file: file, line: line)
        assertEqual(CGPoint(x: r.width, y: r.height), w, h, "size", file: file, line: line)
    }

    func testNoLayersIsThePlainLayout() throws {
        let a = Seen()
        try run({ Box(Modifier.empty.offset(x: 10, y: 20).padding(5)) { Box(a.modifier.size(40, 30)) {} } }) { _ in
            XCTAssertEqual(a.c.boundsInRoot, CGRect(x: 15, y: 25, width: 40, height: 30))
            XCTAssertEqual(a.c.positionInRoot, CGPoint(x: 15, y: 25))
            // Relative to the parent node's origin, which lies before the parent's own offset and padding.
            XCTAssertEqual(a.c.boundsInParent, CGRect(x: 0, y: 0, width: 40, height: 30))
            XCTAssertEqual(a.c.localToRoot(CGPoint(x: 1, y: 2)), CGPoint(x: 16, y: 27))
            XCTAssertEqual(a.c.rootToLocal(CGPoint(x: 16, y: 27)), CGPoint(x: 1, y: 2))
            XCTAssertEqual(a.c.boundsInWindow, a.c.boundsInRoot.offsetBy(dx: a.c.rootOffsetInWindow.x, dy: a.c.rootOffsetInWindow.y))
            XCTAssertTrue(a.c.isAttached)
        }
    }

    func testTranslation() throws {
        let a = Seen()
        try run({
            Box(Modifier.empty.offset(x: 10, y: 20).then(self.layer { $0.translationX = 30; $0.translationY = -5 })) {
                Box(a.modifier.size(40, 30)) {}
            }
        }) { _ in
            self.assertEqual(a.c.boundsInRoot, 40, 15, 40, 30)
            self.assertEqual(a.c.positionInRoot, 40, 15)
            XCTAssertEqual(a.c.size, CGSize(width: 40, height: 30))
            self.assertEqual(a.c.rootToLocal(CGPoint(x: 41, y: 17)), 1, 2)
            self.assertEqual(a.c.windowToLocal(a.c.localToWindow(CGPoint(x: 3, y: 4))), 3, 4)
        }
    }

    func testScaleAboutCentreAndCorner() throws {
        let centre = Seen(), corner = Seen()
        try run({
            Box(Modifier.empty.offset(x: 100, y: 100).then(self.layer { $0.scaleX = 2; $0.scaleY = 2 }).size(40, 20)) {
                Box(centre.modifier.fillMaxSize()) {}
            }
            Box(Modifier.empty.offset(x: 10, y: 200).then(self.layer { $0.scaleX = 2; $0.scaleY = 3; $0.transformOrigin = TransformOrigin(0, 0) }).size(40, 20)) {
                Box(corner.modifier.fillMaxSize()) {}
            }
        }) { _ in
            self.assertEqual(centre.c.boundsInRoot, 80, 90, 80, 40)
            self.assertEqual(corner.c.boundsInRoot, 10, 200, 80, 60)
            self.assertEqual(corner.c.localToRoot(CGPoint(x: 40, y: 20)), 90, 260)
        }
    }

    func testRotationByAQuarterTurn() throws {
        let a = Seen()
        try run({
            Box(Modifier.empty.offset(x: 100, y: 100).then(self.layer { $0.rotationZ = 90 }).size(40, 20)) {
                Box(a.modifier.fillMaxSize()) {}
            }
        }) { _ in
            // About (120, 110): the top left corner goes to the top right.
            self.assertEqual(a.c.boundsInRoot, 110, 90, 20, 40)
            self.assertEqual(a.c.localToRoot(.zero), 130, 90)
            self.assertEqual(a.c.positionInRoot, 130, 90)
            self.assertEqual(a.c.localToRoot(CGPoint(x: 40, y: 0)), 130, 130)
        }
    }

    func testNestedLayers() throws {
        let a = Seen()
        try run({
            Box(Modifier.empty.offset(x: 50, y: 50).then(self.layer { $0.scaleX = 2; $0.scaleY = 2; $0.transformOrigin = TransformOrigin(0, 0) }).size(100, 100)) {
                Box(Modifier.empty.offset(x: 10, y: 10).then(self.layer { $0.translationX = 5 }).size(20, 20)) {
                    Box(a.modifier.fillMaxSize()) {}
                }
            }
        }) { _ in
            self.assertEqual(a.c.boundsInRoot, 80, 70, 40, 40)     // (10 + 5) * 2 + 50
        }
    }

    func testALayerAfterTheCallbackIsInsideTheElement() throws {
        let before = Seen(), after = Seen()
        try run({
            Box(self.layer { $0.translationX = 30 }.then(before.modifier).size(10, 10)) {}
            Box(after.modifier.then(self.layer { $0.translationX = 30 }).size(10, 10)) {}
        }) { _ in
            self.assertEqual(before.c.positionInRoot, 30, 0)
            self.assertEqual(after.c.positionInRoot, 0, 0)
        }
    }

    func testPositionInParentCountsTheChildsOwnLayersOnly() throws {
        let a = Seen()
        try run({
            Box(Modifier.empty.offset(x: 20, y: 20).then(self.layer { $0.scaleX = 3; $0.translationY = 50 }).size(100, 100)) {
                Box(Modifier.empty.offset(x: 10, y: 15).then(self.layer { $0.translationX = 7 }).then(a.modifier).size(10, 10)) {}
            }
        }) { _ in
            // From the parent's content, inside its own offset (20, 20); its scale and translation don't count.
            self.assertEqual(a.c.positionInParent, 17, 15)
            self.assertEqual(a.c.boundsInParent, 17, 15, 10, 10)
        }
    }

    func testLocalPositionOfBetweenSiblingsInDifferentLayers() throws {
        let a = Seen(), b = Seen()
        try run({
            Box(Modifier.empty.offset(x: 10, y: 10).then(self.layer { $0.translationX = 20 })) { Box(a.modifier.size(10, 10)) {} }
            Box(Modifier.empty.offset(x: 100, y: 100).then(self.layer { $0.scaleX = 2; $0.scaleY = 2; $0.transformOrigin = TransformOrigin(0, 0) })) {
                Box(b.modifier.size(10, 10)) {}
            }
        }) { _ in
            self.assertEqual(b.c.localPositionOf(a.c, .zero), (30 - 100) / 2, (10 - 100) / 2)
            self.assertEqual(a.c.localPositionOf(b.c, CGPoint(x: 5, y: 5)), 110 - 30, 110 - 10)
            self.assertEqual(b.c.localBoundingBoxOf(a.c), -35, -45, 5, 5)
        }
    }

    /// Seeded: three nested boxes with random offsets, sizes and layers, against the same matrices worked out by hand.
    func testRoundTripAndAgainstPlainGeometry() throws {
        var seed: UInt64 = 0x5EED
        func random(_ lo: CGFloat, _ hi: CGFloat) -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return lo + (hi - lo) * CGFloat(seed >> 40) / CGFloat(1 << 24)
        }
        for trial in 0..<40 {
            var offsets: [CGPoint] = [], sizes: [CGSize] = [], layers: [GraphicsLayerScope] = []
            for i in 0..<3 {
                offsets.append(CGPoint(x: random(0, 30).rounded(), y: random(0, 30).rounded()))
                sizes.append(CGSize(width: CGFloat(150 - 40 * i), height: CGFloat(120 - 30 * i)))
                var s = GraphicsLayerScope()
                s.translationX = random(-20, 20); s.translationY = random(-20, 20)
                s.scaleX = random(0.5, 1.8); s.scaleY = random(0.5, 1.8)
                s.rotationZ = random(-180, 180)
                s.transformOrigin = TransformOrigin(random(0, 1), random(0, 1))
                layers.append(s)
            }
            let a = Seen()
            func box(_ i: Int) {
                let m = Modifier.empty.offset(x: offsets[i].x, y: offsets[i].y).graphicsLayer(layers[i]).requiredSize(sizes[i].width, sizes[i].height)
                Box(i == 2 ? m.then(a.modifier) : m) { if i < 2 { box(i + 1) } }
            }
            try run({ box(0) }) { _ in
                var origins: [CGPoint] = [], o = CGPoint.zero
                for i in 0..<3 { o.x += offsets[i].x; o.y += offsets[i].y; origins.append(o) }
                func byHand(_ p: CGPoint) -> CGPoint {
                    var q = CGPoint(x: p.x + o.x, y: p.y + o.y)
                    for i in stride(from: 2, through: 0, by: -1) {
                        let s = layers[i], r = CGRect(origin: origins[i], size: sizes[i])
                        let pivot = CGPoint(x: r.minX + r.width * s.transformOrigin.pivotFractionX, y: r.minY + r.height * s.transformOrigin.pivotFractionY)
                        let x = (q.x - pivot.x) * s.scaleX, y = (q.y - pivot.y) * s.scaleY, angle = s.rotationZ * .pi / 180
                        q = CGPoint(x: pivot.x + x * cos(angle) - y * sin(angle) + s.translationX, y: pivot.y + x * sin(angle) + y * cos(angle) + s.translationY)
                    }
                    return q
                }
                for _ in 0..<8 {
                    let p = CGPoint(x: random(-50, 120), y: random(-50, 120))
                    let shown = a.c.localToRoot(p), back = a.c.rootToLocal(shown), expected = byHand(p)
                    self.assertEqual(shown, expected.x, expected.y, "trial \(trial)")
                    self.assertEqual(back, p.x, p.y, "trial \(trial)")
                }
                let corners = CGRect(origin: .zero, size: a.c.size).corners.map(byHand), box = CGRect(boxing: corners)
                self.assertEqual(a.c.boundsInRoot, box.minX, box.minY, box.width, box.height)
            }
        }
    }

    func testCallbackAgainWhenOnlyALayerBlocksStateChanges() throws {
        let x = mutableStateOf(CGFloat(0)), a = Seen()
        try run({
            Box(Modifier.empty.graphicsLayer { $0.translationX = x.value }) { Box(a.modifier.size(10, 10)) {} }
        }) { t in
            let first = a.count
            for value in [CGFloat(25), 60, 0] {
                let before = a.count
                x.value = value
                try t.waitForIdle()
                XCTAssertEqual(a.count, before + 1, "one report for \(value)")
                self.assertEqual(a.c.positionInRoot, value, 0)
            }
            let settled = a.count
            t.mainClock.advanceTimeBy(160)
            try t.waitForIdle()
            XCTAssertEqual(a.count, settled)
            XCTAssertEqual(settled, first + 3)
        }
    }

    func testCallbackAgainWhenALayersValuesChange() throws {
        let scale = mutableStateOf(CGFloat(1)), a = Seen()
        try run({
            Box(self.layer { $0.scaleX = scale.value; $0.transformOrigin = TransformOrigin(0, 0) }.size(100, 100)) {
                Box(Modifier.empty.offset(x: 10).then(a.modifier).size(10, 10)) {}
            }
        }) { t in
            scale.value = 2
            try t.waitForIdle()
            self.assertEqual(a.c.boundsInRoot, 20, 0, 20, 10)
            scale.value = 1
            try t.waitForIdle()
            XCTAssertEqual(a.c.boundsInRoot, CGRect(x: 10, y: 0, width: 10, height: 10))
        }
    }

    func testCallbackAgainWhenAScaledParentGrows() throws {
        let width = mutableStateOf(CGFloat(100)), a = Seen()
        try run({
            Box(self.layer { $0.scaleX = 2 }.size(width.value, 20)) { Box(a.modifier.size(10, 10)) {} }
        }) { t in
            self.assertEqual(a.c.positionInRoot, -50, -0)
            width.value = 200
            try t.waitForIdle()
            self.assertEqual(a.c.positionInRoot, -100, 0)
        }
    }

    func testAStateWrittenByTheCallbackSettles() throws {
        let x = mutableStateOf(CGFloat(10)), heard = mutableStateOf(CGFloat(0))
        var reports = 0
        try run({
            Box(Modifier.empty.graphicsLayer { $0.translationX = x.value }) {
                Box(Modifier.empty.onGloballyPositioned { reports += 1; heard.value = $0.positionInRoot.x }.size(10, 10)) {}
            }
            Text("\(Int(heard.value))", modifier: Modifier.empty.offset(y: 50))
        }) { t in
            XCTAssertEqual(heard.value, 10)
            x.value = 40
            try t.waitForIdle()      // throws if the frames never end
            XCTAssertEqual(heard.value, 40)
            XCTAssertEqual(reports, 2)
        }
    }

    func testPopupHangsFromWhereItsParentShows() throws {
        let x = mutableStateOf(CGFloat(20)), popup = Seen()
        try run({
            Box(Modifier.empty.offset(x: 50, y: 60).graphicsLayer { $0.translationX = x.value; $0.scaleX = 0.5; $0.scaleY = 0.5 }.size(100, 80)) {
                Popup(alignment: .topStart) { Box(popup.modifier.size(10, 10)) {} }
            }
        }) { t in
            // Scaled about its centre (100, 100), then moved.
            self.assertEqual(popup.c.boundsInRoot, 95, 80, 10, 10)
            x.value = 100
            try t.waitForIdle()
            self.assertEqual(popup.c.positionInRoot, 175, 80)
        }
    }

    func testInsideAScrolledLazyColumn() throws {
        let state = LazyListState(), plain = Seen(), moved = Seen()
        try run({
            LazyColumn(Modifier.empty.fillMaxSize(), state: state) { list in
                list.items(count: 100) { i in
                    if i == 12 { Box(plain.modifier.size(100, 50)) {} }
                    else if i == 13 { Box(self.layer { $0.translationX = 5 }.then(moved.modifier).size(100, 50)) {} }
                    else { Box(Modifier.empty.size(100, 50)) {} }
                }
            }
        }) { t in
            state.scrollToItem(10, scrollOffset: 20)
            try t.waitForIdle()
            XCTAssertEqual(plain.c.boundsInRoot, CGRect(x: 0, y: 80, width: 100, height: 50))
            self.assertEqual(moved.c.boundsInRoot, 5, 130, 100, 50)
        }
    }

    func testDetachedCoordinatesKeepTheLastLayout() throws {
        let show = mutableStateOf(true), a = Seen()
        try run({
            if show.value { Box(self.layer { $0.translationX = 30 }.then(a.modifier).size(10, 10)) {} }
        }) { t in
            let c = a.c
            XCTAssertTrue(c.isAttached)
            show.value = false
            try t.waitForIdle()
            XCTAssertFalse(c.isAttached)
            XCTAssertEqual(c.boundsInRoot, CGRect(x: 0, y: 0, width: 10, height: 10))
        }
    }
}
