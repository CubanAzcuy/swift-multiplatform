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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's AnimationModifierTest.kt.
// Sizes are in dp here, where Google's are in pixels. Not translated: testInspectorValue - our modifier elements are not
// InspectableValue (they have no name or parts a tool could read).
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

#if canImport(UIKit) || os(Android) || os(Linux)
/// Google's TestModifier: the size it is laid out with.
final class TestModifier {
    var width: CGFloat = 0, height: CGFloat = 0
    var modifier: Modifier {
        Modifier.layout { measurable, constraints in
            let placeable = measurable.measure(constraints)
            self.width = placeable.width
            self.height = placeable.height
            return layout(placeable.width, placeable.height) { _ in placeable.place(x: 0, y: 0) }
        }
    }
}

final class AnimationModifierTest: XCTestCase {
    func testAnimateContentSizeTest() throws {
        let startWidth: CGFloat = 100, endWidth: CGFloat = 150, startHeight: CGFloat = 400, endHeight: CGFloat = 200
        let width = mutableStateOf(startWidth), height = mutableStateOf(startHeight)
        let measured = TestModifier()
        var animationStartSize: CGSize?, animationEndSize: CGSize?
        let frameDuration = 16
        let animDuration = 10 * frameDuration
        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                Box(measured.modifier
                    .animateContentSize(animationSpec: tween(durationMillis: animDuration, easing: LinearOutSlowInEasing)) { startSize, endSize in
                        animationStartSize = startSize
                        animationEndSize = endSize
                    }
                    .requiredSize(width.value, height.value)) {}
            }
            t.runOnUiThread {
                width.value = endWidth
                height.value = endHeight
            }
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            try t.waitForIdle()

            for i in stride(from: 0, through: animDuration, by: frameDuration) {
                let fraction = CGFloat(LinearOutSlowInEasing.transform(Float(i) / Float(animDuration)))
                XCTAssertEqual(startWidth * (1 - fraction) + endWidth * fraction, measured.width, accuracy: 1)
                XCTAssertEqual(startHeight * (1 - fraction) + endHeight * fraction, measured.height, accuracy: 1)
                if i == animDuration {
                    XCTAssertNotNil(animationStartSize)
                    XCTAssertEqual(animationStartSize?.width ?? 0, startWidth, accuracy: 1)
                    XCTAssertEqual(animationStartSize?.height ?? 0, startHeight, accuracy: 1)
                } else {
                    XCTAssertNil(animationEndSize)
                }
                t.mainClock.advanceTimeBy(Int64(frameDuration))
                try t.waitForIdle()
            }
        }
    }

    func testTestAlignmentInAnimateContentSize_underLtr() throws {
        try assertAlignmentInAnimateContentSize(.ltr)
    }

    func testTestAlignmentInAnimateContentSize_underRtl() throws {
        try assertAlignmentInAnimateContentSize(.rtl)
    }

    func testTestAnimatedContentSizeInLookahead() throws {
        var lookaheadSizes: [CGSize] = []
        let size = mutableStateOf(CGSize(width: 400, height: 600))
        try runComposeUiTest(size: CGSize(width: 800, height: 1000)) { t in
            try t.setContent {
                CompositionLocalProvider(LocalDensity.provides(Density(density: 1))) {
                    LookaheadScope { _ in
                        // Google records in a layout modifier in front of animateContentSize; a Layout around it sees the same size.
                        Layout(content: {
                            Box(Modifier.animateContentSize().size(size.value.width, size.value.height)) {
                                Box(Modifier.size(20, 20)) {}
                            }
                        }) { (scope: MeasureScope, measurables: [Measurable], constraints: Constraints) in
                            let placeable = measurables[0].measure(constraints)
                            if scope.isLookingAhead { lookaheadSizes.append(CGSize(width: placeable.width, height: placeable.height)) }
                            return scope.layout(placeable.width, placeable.height) { _ in placeable.place(x: 0, y: 0) }
                        }
                    }
                }
            }
            for _ in 0..<8 {
                size.value = CGSize(width: CGFloat(Int.random(in: 200..<600)), height: CGFloat(Int.random(in: 100..<800)))
                lookaheadSizes.removeAll()
                try t.runOnIdle {
                    XCTAssertFalse(lookaheadSizes.isEmpty)
                    for seen in lookaheadSizes { XCTAssertEqual(size.value, seen) }
                }
            }
        }
    }

    func testProperFinalStateAfterReAttach() throws {
        // animateContentSize ends at its target after being interrupted by movableContent
        let totalSize: CGFloat = 300, smallSize: CGFloat = 100, largeSize: CGFloat = 200
        let isExpanded = mutableStateOf(false)
        let containerAOffset = CGPoint.zero, containerBOffset = CGPoint(x: 100, y: 100)
        let isAtContainerA = mutableStateOf(true)
        let animDuration = 10 * 16
        let measured = TestModifier()
        try runComposeUiTest { t in
            try t.setContent {
                let animatedBox = remember {
                    movableContentOf {
                        Box(Modifier.wrapContentSize()
                            .then(measured.modifier)
                            .animateContentSize(animationSpec: tween(durationMillis: animDuration, easing: LinearEasing))) {
                            let size = isExpanded.value ? largeSize : smallSize
                            Box(Modifier.requiredSize(size, size)) {}
                        }
                    }
                }
                Box(Modifier.size(totalSize, totalSize)) {
                    Box(Modifier.offset { containerAOffset }) {
                        if isAtContainerA.value { animatedBox() }
                    }
                    Box(Modifier.offset { containerBOffset }) {
                        if !isAtContainerA.value { animatedBox() }
                    }
                }
            }
            try t.waitForIdle()
            t.mainClock.autoAdvance = false

            isExpanded.value = true
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            try t.waitForIdle()

            // Animate towards halfway the animation
            t.mainClock.advanceTimeBy(Int64(animDuration / 2))
            try t.waitForIdle()
            XCTAssertEqual(150, measured.width)
            XCTAssertEqual(150, measured.height)

            // Moving the container re-attaches the animateContentSize node; run to the end, it has the right size.
            isAtContainerA.value.toggle()
            t.mainClock.autoAdvance = true
            try t.waitForIdle()
            XCTAssertEqual(largeSize, measured.width)
            XCTAssertEqual(largeSize, measured.height)
        }
    }

    private func assertAlignmentInAnimateContentSize(_ layoutDirection: LayoutDirection) throws {
        let alignmentList: [Alignment] = [.topStart, .center, .bottomEnd]
        let startWidth: CGFloat = 100, endWidth: CGFloat = 150, startHeight: CGFloat = 400, endHeight: CGFloat = 200
        let width = mutableStateOf(startWidth), height = mutableStateOf(startHeight)
        let frameDuration = 16
        let animDuration = 10 * frameDuration
        var positionInRootByBoxIndex: [Int: CGPoint] = [:]

        func animateBoxSizeWithAlignment(_ alignment: Alignment, _ index: Int) {
            Box(Modifier
                .animateContentSize(animationSpec: tween(durationMillis: animDuration, easing: LinearOutSlowInEasing), alignment: alignment)
                .onPlaced { positionInRootByBoxIndex[index] = $0.positionInRoot }
                .requiredSize(width.value, height.value)) {}
        }

        try runComposeUiTest { t in
            t.mainClock.autoAdvance = false
            try t.setContent {
                CompositionLocalProvider(LocalLayoutDirection.provides(layoutDirection)) {
                    for (index, alignment) in alignmentList.enumerated() {
                        key(index) { animateBoxSizeWithAlignment(alignment, index) }
                    }
                }
            }
            t.runOnUiThread {
                width.value = endWidth
                height.value = endHeight
            }
            t.mainClock.advanceTimeByFrame()
            t.mainClock.advanceTimeByFrame()
            try t.waitForIdle()

            let size = CGSize(width: endWidth, height: endHeight)
            for i in stride(from: 0, through: animDuration, by: frameDuration) {
                let fraction = CGFloat(LinearOutSlowInEasing.transform(Float(i) / Float(animDuration)))
                let space = CGSize(width: (startWidth * (1 - fraction) + endWidth * fraction).rounded(),
                                   height: (startHeight * (1 - fraction) + endHeight * fraction).rounded())
                // Test all boxes at the current frame
                for alignIndex in alignmentList.indices {
                    let expected = alignmentList[alignIndex].align(size, space, layoutDirection)
                    let positionInRoot = try XCTUnwrap(positionInRootByBoxIndex[alignIndex])
                    XCTAssertEqual(expected.x, positionInRoot.x, accuracy: 1, "box \(alignIndex) at \(i)")
                    XCTAssertEqual(expected.y, positionInRoot.y, accuracy: 1, "box \(alignIndex) at \(i)")
                }
                t.mainClock.advanceTimeBy(Int64(frameDuration))
                try t.waitForIdle()
            }
        }
    }
}
#endif
