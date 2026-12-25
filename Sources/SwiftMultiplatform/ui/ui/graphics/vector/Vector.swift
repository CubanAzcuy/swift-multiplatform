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
// Modified for SwiftMultiplatform: translated to Swift. Android and Linux draw an ImageVector through a picture that all icons of its size share (VectorPainter); the others draw the paths themselves.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public let DefaultGroupName = ""
public let DefaultRotation: CGFloat = 0, DefaultPivotX: CGFloat = 0, DefaultPivotY: CGFloat = 0
public let DefaultScaleX: CGFloat = 1, DefaultScaleY: CGFloat = 1
public let DefaultTranslationX: CGFloat = 0, DefaultTranslationY: CGFloat = 0
public let EmptyPath: [PathNode] = []
public let DefaultPathName = ""
public let DefaultStrokeLineWidth: CGFloat = 0, DefaultStrokeLineMiter: CGFloat = 4
public let DefaultTrimPathStart: CGFloat = 0, DefaultTrimPathEnd: CGFloat = 1, DefaultTrimPathOffset: CGFloat = 0
public let DefaultStrokeLineCap = StrokeCap.butt, DefaultStrokeLineJoin = StrokeJoin.miter
public let DefaultTintBlendMode = BlendMode.srcIn, DefaultTintColor = Color.clear, DefaultFillType = PathFillType.nonZero

public func PathData(_ block: (PathBuilder) -> Void) -> [PathNode] { let b = PathBuilder(); block(b); return b.nodes }

/// A node of a vector's tree: a group or a path.
public class VNode {
    var invalidateListener: (() -> Void)?
    public final func invalidate() { invalidateListener?() }
    func draw(_ scope: DrawScope, alpha: CGFloat) {}
    /// How many things it draws, for a vector that is faded as a whole.
    var drawCount: Int { 0 }
}

final class PathComponent: VNode {
    var name = DefaultPathName
    var fill: Brush? { didSet { invalidate() } }
    var fillAlpha: CGFloat = 1 { didSet { invalidate() } }
    var pathData = EmptyPath { didSet { isPathDirty = true; invalidate() } }
    var pathFillType = DefaultFillType { didSet { renderPath.fillType = pathFillType; path.fillType = pathFillType; invalidate() } }
    var strokeAlpha: CGFloat = 1 { didSet { invalidate() } }
    var strokeLineWidth = DefaultStrokeLineWidth { didSet { invalidate() } }
    var stroke: Brush? { didSet { invalidate() } }
    var strokeLineCap = DefaultStrokeLineCap { didSet { invalidate() } }
    var strokeLineJoin = DefaultStrokeLineJoin { didSet { invalidate() } }
    var strokeLineMiter = DefaultStrokeLineMiter { didSet { invalidate() } }
    var trimPathStart = DefaultTrimPathStart { didSet { isTrimPathDirty = true; invalidate() } }
    var trimPathEnd = DefaultTrimPathEnd { didSet { isTrimPathDirty = true; invalidate() } }
    var trimPathOffset = DefaultTrimPathOffset { didSet { isTrimPathDirty = true; invalidate() } }
    private var isPathDirty = true, isTrimPathDirty = false
    private let path = Path()
    private(set) lazy var renderPath = path
    private var trimmed: Path?
    private lazy var measure = PathMeasure()

    /// The path as it is drawn, with only the part `trimPath…` leaves.
    func updatePath() {
        if isPathDirty { path.fillType = pathFillType; _ = pathData.toPath(path) } else if !isTrimPathDirty { return }
        isPathDirty = false; isTrimPathDirty = false
        if trimPathStart == DefaultTrimPathStart && trimPathEnd == DefaultTrimPathEnd { renderPath = path; return }
        // Kept, as Kotlin's: an animated trim makes no new objects at each frame.
        let out = trimmed ?? Path()
        trimmed = out
        out.reset()
        out.fillType = pathFillType
        measure.setPath(path, forceClosed: false)
        let length = measure.length
        let start = (trimPathStart + trimPathOffset).truncatingRemainder(dividingBy: 1) * length, end = (trimPathEnd + trimPathOffset).truncatingRemainder(dividingBy: 1) * length
        // A part that goes past the end starts over.
        if start > end { measure.getSegment(start, length, out); measure.getSegment(0, end, out) } else { measure.getSegment(start, end, out) }
        renderPath = out
    }
    override var drawCount: Int { (fill == nil ? 0 : 1) + (stroke == nil ? 0 : 1) }
    override func draw(_ scope: DrawScope, alpha: CGFloat) {
        updatePath()
        if let fill { scope.drawPath(renderPath, brush: fill, alpha: fillAlpha * alpha) }
        if let stroke { scope.drawPath(renderPath, brush: stroke, alpha: strokeAlpha * alpha, style: Stroke(width: strokeLineWidth, miter: strokeLineMiter, cap: strokeLineCap, join: strokeLineJoin)) }
    }
}

final class GroupComponent: VNode {
    var name = DefaultGroupName
    var rotation = DefaultRotation { didSet { matrix = nil; invalidate() } }
    var pivotX = DefaultPivotX { didSet { matrix = nil; invalidate() } }
    var pivotY = DefaultPivotY { didSet { matrix = nil; invalidate() } }
    var scaleX = DefaultScaleX { didSet { matrix = nil; invalidate() } }
    var scaleY = DefaultScaleY { didSet { matrix = nil; invalidate() } }
    var translationX = DefaultTranslationX { didSet { matrix = nil; invalidate() } }
    var translationY = DefaultTranslationY { didSet { matrix = nil; invalidate() } }
    var clipPathData = EmptyPath { didSet { clipPath = nil; invalidate() } }
    private(set) var children: [VNode] = []
    private var matrix: CGAffineTransform?, clipPath: Path?
    var numChildren: Int { children.count }

    func insertAt(_ index: Int, _ instance: VNode) {
        children.insert(instance, at: min(index, children.count))
        instance.invalidateListener = { [weak self] in self?.invalidate() }
        invalidate()
    }
    func move(_ from: Int, _ to: Int, _ count: Int) {
        // Google's loop as it is: `from` stays the same each time round, so several nodes don't move as one block.
        for i in 0..<count {
            let node = children.remove(at: from)
            children.insert(node, at: from > to ? to + i : to - 1)
        }
        invalidate()
    }
    func remove(_ index: Int, _ count: Int) {
        guard index < children.count else { return }
        let gone = index..<min(index + count, children.count)
        for c in children[gone] { c.invalidateListener = nil }
        children.removeSubrange(gone)
        invalidate()
    }
    /// The colour, when every path has the same one: such a vector needs no colours of its own to be tinted.
    var tintColor: Color? {
        var found: Color?, same = true
        func walk(_ g: GroupComponent) {
            for c in g.children {
                if let g = c as? GroupComponent { walk(g) } else if let p = c as? PathComponent {
                    for case let b? in [p.fill, p.stroke] {
                        guard b.kind == .solid else { same = false; continue }
                        let o = b.start.copy(alpha: 1)
                        if let f = found, f != o { same = false }
                        found = o
                    }
                }
            }
        }
        walk(self)
        return same ? found : nil
    }
    override var drawCount: Int { children.reduce(0) { $0 + $1.drawCount } }
    override func draw(_ scope: DrawScope, alpha: CGFloat) {
        let m = matrix ?? CGAffineTransform(translationX: translationX + pivotX, y: translationY + pivotY).rotated(by: rotation * .pi / 180).scaledBy(x: scaleX, y: scaleY).translatedBy(x: -pivotX, y: -pivotY)
        matrix = m
        if !clipPathData.isEmpty && clipPath == nil { clipPath = clipPathData.toPath() }
        let content = {
            if let clip = self.clipPath { scope.clipPath(clip) { for c in self.children { c.draw(scope, alpha: alpha) } } } else { for c in self.children { c.draw(scope, alpha: alpha) } }
        }
        if m.isIdentity { content(); return }
        scope.withTransform({ $0 = m.concatenating($0.translatedBy(x: scope.origin.x, y: scope.origin.y)).translatedBy(x: -scope.origin.x, y: -scope.origin.y) }, content)
    }
}
#endif
