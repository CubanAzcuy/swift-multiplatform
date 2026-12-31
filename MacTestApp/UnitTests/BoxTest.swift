/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's BoxTest.kt. Not translated:
// testAlignInspectableValue and testMatchParentSizeInspectableValue (our modifier elements are not InspectableValue).
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
final class BoxTest: XCTestCase {
    func testTestBox() throws {
        let stackSize = LayoutRef<CGSize>()
        let alignedChildSize = LayoutRef<CGSize>(), alignedChildPosition = LayoutRef<CGPoint>()
        let positionedChildSize = LayoutRef<CGSize>(), positionedChildPosition = LayoutRef<CGPoint>()
        try show({
            Container(alignment: .topStart) {
                Box {
                    Container(Modifier.empty.align(.bottomEnd).saveLayoutInfo(alignedChildSize, alignedChildPosition)
                        .onGloballyPositioned { stackSize.value = $0.size }, width: 50, height: 50)
                    Container(Modifier.empty.matchParentSize().padding(10).saveLayoutInfo(positionedChildSize, positionedChildPosition))
                }
            }
        }, then: {
            XCTAssertEqual(CGSize(width: 50, height: 50), stackSize.value)
            XCTAssertEqual(CGSize(width: 50, height: 50), alignedChildSize.value)
            XCTAssertEqual(CGPoint.zero, alignedChildPosition.value)
            XCTAssertEqual(CGSize(width: 30, height: 30), positionedChildSize.value)
            XCTAssertEqual(CGPoint(x: 10, y: 10), positionedChildPosition.value)
        })
    }

    func testTestBox_withMultipleAlignedChildren() throws {
        let stackSize = LayoutRef<CGSize>()
        let childSize = [LayoutRef<CGSize>(), LayoutRef<CGSize>()], childPosition = [LayoutRef<CGPoint>(), LayoutRef<CGPoint>()]
        try show({
            Container(alignment: .topStart) {
                Box(Modifier.empty.onGloballyPositioned { stackSize.value = $0.size }) {
                    Container(Modifier.empty.align(.bottomEnd).saveLayoutInfo(childSize[0], childPosition[0]), width: 100, height: 100)
                    Container(Modifier.empty.align(.bottomEnd).saveLayoutInfo(childSize[1], childPosition[1]), width: 200, height: 200)
                }
            }
        }, then: {
            XCTAssertEqual(CGSize(width: 200, height: 200), stackSize.value)
            XCTAssertEqual(CGSize(width: 100, height: 100), childSize[0].value)
            XCTAssertEqual(CGPoint(x: 100, y: 100), childPosition[0].value)
            XCTAssertEqual(CGSize(width: 200, height: 200), childSize[1].value)
            XCTAssertEqual(CGPoint.zero, childPosition[1].value)
        })
    }

    func testTestBox_withStretchChildren() throws {
        let size: CGFloat = 250, half: CGFloat = 125, inset: CGFloat = 50
        let stackSize = LayoutRef<CGSize>()
        let childSize = (0..<5).map { _ in LayoutRef<CGSize>() }, childPosition = (0..<5).map { _ in LayoutRef<CGPoint>() }
        try show({
            Container(alignment: .topStart) {
                Box(Modifier.empty.onGloballyPositioned { stackSize.value = $0.size }) {
                    Container(Modifier.empty.align(.center).saveLayoutInfo(childSize[0], childPosition[0]), width: size, height: size)
                    Container(Modifier.empty.matchParentSize().padding(start: inset, top: inset)
                        .saveLayoutInfo(childSize[1], childPosition[1]), width: half, height: half)
                    Container(Modifier.empty.matchParentSize().padding(end: inset, bottom: inset)
                        .saveLayoutInfo(childSize[2], childPosition[2]), width: half, height: half)
                    Container(Modifier.empty.matchParentSize().padding(start: inset, end: inset)
                        .saveLayoutInfo(childSize[3], childPosition[3]), width: half, height: half)
                    Container(Modifier.empty.matchParentSize().padding(top: inset, bottom: inset)
                        .saveLayoutInfo(childSize[4], childPosition[4]), width: half, height: half)
                }
            }
        }, then: {
            XCTAssertEqual(CGSize(width: size, height: size), stackSize.value)
            let expected: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [(size, size, 0, 0), (size - inset, size - inset, inset, inset),
                (size - inset, size - inset, 0, 0), (size - inset * 2, size, inset, 0), (size, size - inset * 2, 0, inset)]
            for (i, e) in expected.enumerated() {
                XCTAssertEqual(CGSize(width: e.0, height: e.1), childSize[i].value, "child \(i)")
                XCTAssertEqual(CGPoint(x: e.2, y: e.3), childPosition[i].value, "child \(i)")
            }
        })
    }

    func testTestBox_Rtl() throws {
        let size: CGFloat = 48, triple: CGFloat = 144
        let stackSize = LayoutRef<CGSize>()
        let childSize = (0..<9).map { _ in LayoutRef<CGSize>() }, childPosition = (0..<9).map { _ in LayoutRef<CGPoint>() }
        let alignments: [Alignment] = [.topStart, .topCenter, .topEnd, .centerStart, .center, .centerEnd, .bottomStart, .bottomCenter, .bottomEnd]
        try show({
            Box(Modifier.wrapContentSize(.topStart)) {
                CompositionLocalProvider(LocalLayoutDirection.provides(.rtl)) {
                    Box(Modifier.size(triple, triple).onGloballyPositioned { stackSize.value = $0.size }) {
                        for (i, alignment) in alignments.enumerated() {
                            key(i) { Box(Modifier.empty.align(alignment).size(size, size).saveLayoutInfo(childSize[i], childPosition[i])) {} }
                        }
                    }
                }
            }
        }, then: {
            XCTAssertEqual(CGSize(width: triple, height: triple), stackSize.value)
            for i in 0..<9 {
                XCTAssertEqual(CGPoint(x: size * CGFloat(2 - i % 3), y: size * CGFloat(i / 3)), childPosition[i].value, "child \(i)")
            }
        })
    }

    func testTestBox_expanded() throws {
        let size: CGFloat = 250, half: CGFloat = 125
        let stackSize = LayoutRef<CGSize>()
        let childSize = [LayoutRef<CGSize>(), LayoutRef<CGSize>()], childPosition = [LayoutRef<CGPoint>(), LayoutRef<CGPoint>()]
        try show({
            Container(alignment: .topStart) {
                Container(Modifier.size(size, size).then(Modifier.empty.onGloballyPositioned { stackSize.value = $0.size })) {
                    Box {
                        Container(Modifier.fillMaxSize().saveLayoutInfo(childSize[0], childPosition[0]))
                        Container(Modifier.empty.align(.bottomEnd).saveLayoutInfo(childSize[1], childPosition[1]), width: half, height: half)
                    }
                }
            }
        }, then: {
            XCTAssertEqual(CGSize(width: size, height: size), stackSize.value)
            XCTAssertEqual(CGSize(width: size, height: size), childSize[0].value)
            XCTAssertEqual(CGPoint.zero, childPosition[0].value)
            XCTAssertEqual(CGSize(width: half, height: half), childSize[1].value)
            XCTAssertEqual(CGPoint(x: size - half, y: size - half), childPosition[1].value)
        })
    }

    func testTestBox_alignmentParameter() throws {
        var seen: CGPoint?
        try show({
            Box(Modifier.requiredSize(50, 50), contentAlignment: .bottomEnd) {
                Box(Modifier.requiredSize(10, 10).onGloballyPositioned { seen = $0.positionInParent }) {}
            }
        }, then: { XCTAssertEqual(CGPoint(x: 40, y: 40), seen) })
    }

    func testTestBox_outermostGravityWins() throws {
        var seen: CGPoint?
        try show({
            Box(Modifier.requiredSize(10, 10)) {
                Box(Modifier.empty.align(.bottomEnd).align(.topStart).onGloballyPositioned { seen = $0.positionInParent }) {}
            }
        }, then: { XCTAssertEqual(CGPoint(x: 10, y: 10), seen) })
    }

    func testTestBox_childAffectsBoxSize() throws {
        let size = mutableStateOf(CGFloat(10))
        var measure = 0, layoutCount = 0
        try runComposeUiTest { t in
            try t.setContent {
                Box {
                    let policy = remember { { (scope: MeasureScope, measurables: [Measurable], constraints: Constraints) -> MeasureResult in
                        let placeable = measurables[0].measure(constraints)
                        measure += 1
                        return scope.layout(placeable.width, placeable.height) { _ in
                            placeable.place(x: 0, y: 0)
                            layoutCount += 1
                        }
                    } }
                    Layout(content: {
                        Box {
                            Box(Modifier.requiredSize(size.value, 10)) {}
                        }
                    }, measurePolicy: policy)
                }
            }
            try t.waitForIdle()
            XCTAssertEqual(1, measure)
            XCTAssertEqual(1, layoutCount)
            t.runOnUiThread { size.value = 20 }
            try t.waitForIdle()
            XCTAssertEqual(2, measure)
            XCTAssertEqual(2, layoutCount)
        }
    }

    func testTestBox_canPropagateMinConstraints() throws {
        var width: CGFloat?
        try show({
            Box(Modifier.requiredWidthIn(min: 20, max: 40), propagateMinConstraints: true) {
                Box(Modifier.width(10).onSizeChanged { width = CGFloat($0.width) }) {}
            }
        }, then: { XCTAssertEqual(20, width) })
    }

    func testTestBox_tracksPropagateMinConstraintsChanges() throws {
        let pmc = mutableStateOf(true)
        var widths: [CGFloat] = []
        try show({
            Box(Modifier.requiredWidthIn(min: 20, max: 40), contentAlignment: .center, propagateMinConstraints: pmc.value) {
                Box(Modifier.width(10).onSizeChanged {
                    widths.append(CGFloat($0.width))
                    pmc.value = false
                }) {}
            }
        }, then: { XCTAssertEqual([20, 10], widths) })
    }

    func testTestBox_hasCorrectIntrinsicMeasurements() throws {
        let testWidth: CGFloat = 90, testHeight: CGFloat = 80, testDimension: CGFloat = 200
        try testIntrinsics({
            Box {
                Container(Modifier.empty.align(.topStart).aspectRatio(2))
                ConstrainedBox(width: testWidth, height: testHeight, modifier: Modifier.empty.align(.bottomCenter))
                ConstrainedBox(width: 200, height: 200, modifier: Modifier.empty.matchParentSize().padding(10))
            }
        }) { minIntrinsicWidth, minIntrinsicHeight, maxIntrinsicWidth, maxIntrinsicHeight in
            for width in [minIntrinsicWidth, maxIntrinsicWidth] {
                XCTAssertEqual(testWidth, width(0))
                XCTAssertEqual(testDimension * 2, width(testDimension))
                XCTAssertEqual(testWidth, width(.infinity))
            }
            for height in [minIntrinsicHeight, maxIntrinsicHeight] {
                XCTAssertEqual(testHeight, height(0))
                XCTAssertEqual(testDimension / 2, height(testDimension))
                XCTAssertEqual(testHeight, height(.infinity))
            }
        }
    }

    func testTestBox_hasCorrectIntrinsicMeasurements_withNoAlignedChildren() throws {
        try testIntrinsics({
            Box {
                ConstrainedBox(width: 200, height: 200, modifier: Modifier.empty.matchParentSize().padding(10))
            }
        }) { minIntrinsicWidth, minIntrinsicHeight, maxIntrinsicWidth, maxIntrinsicHeight in
            for measure in [minIntrinsicWidth, minIntrinsicHeight, maxIntrinsicWidth, maxIntrinsicHeight] {
                XCTAssertEqual(0, measure(50))
                XCTAssertEqual(0, measure(.infinity))
            }
        }
    }
}
#endif
