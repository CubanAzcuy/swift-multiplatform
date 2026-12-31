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
// Modified for SwiftMultiplatform: translated to Swift from androidx compose's LayoutTest.kt, what the layout tests here use of it.
// The density is 1, so that dp and pixels are the same numbers.
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

#if canImport(UIKit) || os(Android) || os(Linux)
/// Compose's `Ref` (ours of that name takes a first value).
final class LayoutRef<T> { var value: T? }

extension Modifier {
    func saveLayoutInfo(_ size: LayoutRef<CGSize>, _ position: LayoutRef<CGPoint>) -> Modifier {
        onGloballyPositioned { coordinates in
            size.value = coordinates.size
            position.value = coordinates.localToRoot(.zero)
        }
    }
}

extension XCTestCase {
    /// Google's `show`, then what the test asks once the frame is complete.
    func show(_ content: @escaping () -> Void, then check: () throws -> Void = {}) throws {
        try runComposeUiTest { t in
            try t.setContent { CompositionLocalProvider(LocalDensity.provides(Density(density: 1))) { content() } }
            try t.waitForIdle()
            try check()
        }
    }

    /// Google's `testIntrinsics`: the four intrinsic measurements of `layout`'s first child.
    func testIntrinsics(_ layout: @escaping () -> Void,
                        _ test: @escaping (@escaping (CGFloat) -> CGFloat, @escaping (CGFloat) -> CGFloat,
                                           @escaping (CGFloat) -> CGFloat, @escaping (CGFloat) -> CGFloat) -> Void) throws {
        var measured = false
        try show({
            Layout(content: layout) { (scope: MeasureScope, measurables: [Measurable], _: Constraints) in
                let m = measurables[0]
                test({ m.minIntrinsicWidth($0) }, { m.minIntrinsicHeight($0) }, { m.maxIntrinsicWidth($0) }, { m.maxIntrinsicHeight($0) })
                measured = true
                return scope.layout(0, 0)
            }
        }, then: { XCTAssertTrue(measured) })
    }
}

/// Google's test `ConstrainedBox` with `DpConstraints.fixed`.
func ConstrainedBox(width: CGFloat, height: CGFloat, modifier: Modifier = .empty) {
    Layout(modifier) { (scope: MeasureScope, measurables: [Measurable], incoming: Constraints) in
        let c = incoming.constrain(Constraints.fixed(width: width, height: height))
        let placeables = measurables.map { $0.measure(c) }
        return scope.layout(c.minW, c.minH) { _ in placeables.forEach { $0.place(x: 0, y: 0) } }
    }
}

/// Google's test `Container`.
func Container(_ modifier: Modifier = .empty, alignment: Alignment = .center, expanded: Bool = false,
               width: CGFloat? = nil, height: CGFloat? = nil, content: () -> Void = {}) {
    Layout(modifier, content: content) { (scope: MeasureScope, measurables: [Measurable], incoming: Constraints) in
        let container = incoming.constrain(Constraints(minW: width ?? 0, maxW: width ?? .infinity,
                                                       minH: height ?? 0, maxH: height ?? .infinity))
        let child = Constraints(maxW: container.maxW, maxH: container.maxH)
        var placeable: Placeable?
        let containerWidth: CGFloat
        if (container.hasFixedWidth || expanded) && container.hasBoundedWidth {
            containerWidth = container.maxW
        } else {
            placeable = measurables.first?.measure(child)
            containerWidth = max(placeable?.width ?? 0, container.minW)
        }
        let containerHeight: CGFloat
        if (container.hasFixedHeight || expanded) && container.hasBoundedHeight {
            containerHeight = container.maxH
        } else {
            if placeable == nil { placeable = measurables.first?.measure(child) }
            containerHeight = max(placeable?.height ?? 0, container.minH)
        }
        let p = placeable ?? measurables.first?.measure(child)
        return scope.layout(containerWidth, containerHeight) { _ in
            guard let p else { return }
            let position = alignment.align(CGSize(width: p.width, height: p.height),
                                           CGSize(width: containerWidth, height: containerHeight), scope.layoutDirection)
            p.place(x: position.x, y: position.y)
        }
    }
}
#endif
