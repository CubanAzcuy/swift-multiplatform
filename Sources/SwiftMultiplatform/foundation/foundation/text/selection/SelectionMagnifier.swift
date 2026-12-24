/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. The spring (SpringSpec: critically damped, stiffness 1500) is stepped with the frames that ask for the position; Kotlin shows Android's Magnifier.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// It follows the finger sideways at once, and springs from line to line.
struct SelectionMagnifierSpring {
    private var spring: (at: CGPoint, v: CGPoint, nanos: Int64)?
    var running = false
    mutating func follow(_ target: CGPoint?, _ nanos: Int64) -> CGPoint? {
        running = false
        guard let target else { spring = nil; return nil }
        guard var s = spring, s.at.y != target.y else { spring = (target, .zero, nanos); return target }
        let w = CGFloat(1500).squareRoot(), t = min(CGFloat(nanos - s.nanos) / 1e9, 0.1), e = exp(-w * t)
        func step(_ x: CGFloat, _ v: CGFloat, _ to: CGFloat) -> (CGFloat, CGFloat) {
            let d = x - to, b = v + w * d
            return (to + (d + b * t) * e, (b - w * (d + b * t)) * e)
        }
        let a = step(s.at.x, s.v.x, target.x), b = step(s.at.y, s.v.y, target.y)
        s = (CGPoint(x: a.0, y: b.0), CGPoint(x: a.1, y: b.1), nanos)
        if abs(s.at.x - target.x) < 0.01, abs(s.at.y - target.y) < 0.01 { s = (target, .zero, nanos) } else { running = true }
        spring = s
        return s.at
    }
}

/// Where the magnifier looks, in the container's coordinates; nil for none.
func calculateSelectionMagnifierCenterAndroid(_ manager: SelectionManager, magnifierWidth: CGFloat) -> CGPoint? {
    guard let selection = manager.selection, let handle = manager.draggingHandle else { return nil }
    let anchor = handle == .start ? selection.start : selection.end
    guard let selectable = manager.getAnchorSelectable(anchor), let container = manager.containerLayoutCoordinates,
          let coordinates = selectable.getLayoutCoordinates(), let drag = manager.currentDragPosition else { return nil }
    let offset = anchor.offset
    if offset > selectable.getLastVisibleOffset() { return nil }
    let dragX = coordinates.localPositionOf(container, drag).x
    let line = selectable.getRangeOfLineContaining(offset)
    let x: CGFloat
    if line.collapsed { x = selectable.getLineLeft(offset) } else {
        let start = selectable.getLineLeft(line.start), end = selectable.getLineRight(line.end - 1)
        x = min(max(dragX, min(start, end)), max(start, end))
    }
    if x == -1 { return nil }
    // Hidden when the finger is past the end of the line by more than half the magnifier.
    if magnifierWidth > 0 && abs(dragX - x) > magnifierWidth / 2 { return nil }
    let y = selectable.getCenterYForOffset(offset)
    if y == -1 { return nil }
    return container.localPositionOf(coordinates, CGPoint(x: x, y: y))
}
#endif
