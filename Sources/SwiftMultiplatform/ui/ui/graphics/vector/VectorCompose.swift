/*
 * Copyright 2020 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. `Path(pathData:)` is an initializer of Path, for Swift has no function with the name of a type.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A group inside `rememberVectorPainter(…) { }`: what is in it is turned, scaled, moved and clipped together.
public func Group(name: String = DefaultGroupName, rotation: CGFloat = DefaultRotation, pivotX: CGFloat = DefaultPivotX, pivotY: CGFloat = DefaultPivotY,
                  scaleX: CGFloat = DefaultScaleX, scaleY: CGFloat = DefaultScaleY, translationX: CGFloat = DefaultTranslationX, translationY: CGFloat = DefaultTranslationY,
                  clipPathData: [PathNode] = EmptyPath, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: () -> Void) {
    ComposeNode(factory: { GroupComponent() }, update: { u in
        u.set(name) { $0.name = $1 }
        u.set(rotation) { $0.rotation = $1 }
        u.set(pivotX) { $0.pivotX = $1 }
        u.set(pivotY) { $0.pivotY = $1 }
        u.set(scaleX) { $0.scaleX = $1 }
        u.set(scaleY) { $0.scaleY = $1 }
        u.set(translationX) { $0.translationX = $1 }
        u.set(translationY) { $0.translationY = $1 }
        u.set(clipPathData) { $0.clipPathData = $1 }
    }, file: file, line: line, column: column, content: content)
}

public extension Path {
    /// A path inside `rememberVectorPainter(…) { }`. Written as in Compose; the Path it returns is empty and has no use.
    @discardableResult
    convenience init(pathData: [PathNode], pathFillType: PathFillType = DefaultFillType, name: String = DefaultPathName, fill: Brush? = nil, fillAlpha: CGFloat = 1,
                     stroke: Brush? = nil, strokeAlpha: CGFloat = 1, strokeLineWidth: CGFloat = DefaultStrokeLineWidth, strokeLineCap: StrokeCap = DefaultStrokeLineCap,
                     strokeLineJoin: StrokeJoin = DefaultStrokeLineJoin, strokeLineMiter: CGFloat = DefaultStrokeLineMiter, trimPathStart: CGFloat = DefaultTrimPathStart,
                     trimPathEnd: CGFloat = DefaultTrimPathEnd, trimPathOffset: CGFloat = DefaultTrimPathOffset, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        self.init()
        ComposeNode(factory: { PathComponent() }, update: { u in
            u.set(name) { $0.name = $1 }
            u.set(pathData) { $0.pathData = $1 }
            u.set(pathFillType) { $0.pathFillType = $1 }
            u.set(fill) { $0.fill = $1 }
            u.set(fillAlpha) { $0.fillAlpha = $1 }
            u.set(stroke) { $0.stroke = $1 }
            u.set(strokeAlpha) { $0.strokeAlpha = $1 }
            u.set(strokeLineWidth) { $0.strokeLineWidth = $1 }
            u.set(strokeLineJoin) { $0.strokeLineJoin = $1 }
            u.set(strokeLineCap) { $0.strokeLineCap = $1 }
            u.set(strokeLineMiter) { $0.strokeLineMiter = $1 }
            u.set(trimPathStart) { $0.trimPathStart = $1 }
            u.set(trimPathEnd) { $0.trimPathEnd = $1 }
            u.set(trimPathOffset) { $0.trimPathOffset = $1 }
        }, file: file, line: line, column: column)
    }
}

public final class VectorApplier: AbstractApplier<VNode> {
    public override func insertBottomUp(index: Int, instance: VNode) { group(current).insertAt(index, instance) }
    public override func remove(index: Int, count: Int) { group(current).remove(index, count) }
    public override func move(from: Int, to: Int, count: Int) { group(current).move(from, to, count) }
    public override func onClear() { let g = group(root); g.remove(0, g.numChildren) }
    private func group(_ n: VNode) -> GroupComponent {
        guard let g = n as? GroupComponent else { fatalError("Cannot only insert VNode into Group") }
        return g
    }
}
#endif
