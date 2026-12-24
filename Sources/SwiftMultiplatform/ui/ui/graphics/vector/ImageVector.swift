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
// Modified for SwiftMultiplatform: translated to Swift. A node is an enum over two structs; `Image(imageVector:)` stands here too.
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's ImageVector: an immutable tree of groups and paths in a viewport.
public final class ImageVector: Hashable {
    public let name: String
    /// Intrinsic size in points (Compose: dp).
    public let defaultWidth: CGFloat
    public let defaultHeight: CGFloat
    public let viewportWidth: CGFloat
    public let viewportHeight: CGFloat
    public let tintColor: Color?
    public let tintBlendMode: BlendMode
    public let root: VectorGroup
    public let autoMirror: Bool

    #if os(Android) || os(Linux)
    struct PictureKey: Hashable { let size: CGSize, alphaOnly: Bool, mirror: Bool }
    var pictures: [PictureKey: Picture] = [:]
    /// The colour, when every path has the same one.
    private var only: Color??
    func onlyColor(_ root: GroupComponent) -> Color? {
        if let only { return only }
        let c = root.tintColor
        only = .some(c)
        return c
    }
    #endif

    init(name: String, defaultWidth: CGFloat, defaultHeight: CGFloat, viewportWidth: CGFloat, viewportHeight: CGFloat,
         tintColor: Color?, tintBlendMode: BlendMode, root: VectorGroup, autoMirror: Bool) {
        self.name = name; self.defaultWidth = defaultWidth; self.defaultHeight = defaultHeight
        self.viewportWidth = viewportWidth; self.viewportHeight = viewportHeight
        self.tintColor = tintColor.flatMap { $0.r.isNaN ? nil : $0 }; self.tintBlendMode = tintBlendMode; self.root = root; self.autoMirror = autoMirror
    }

    var tintFilter: ColorFilter? { tintColor.map { .tint($0, blendMode: tintBlendMode) } }

    public static func == (a: ImageVector, b: ImageVector) -> Bool {
        a === b || a.name == b.name && a.defaultWidth == b.defaultWidth && a.defaultHeight == b.defaultHeight && a.viewportWidth == b.viewportWidth && a.viewportHeight == b.viewportHeight
            && a.tintColor == b.tintColor && a.tintBlendMode == b.tintBlendMode && a.autoMirror == b.autoMirror && a.root == b.root
    }
    public func hash(into h: inout Hasher) { h.combine(name); h.combine(defaultWidth); h.combine(defaultHeight); h.combine(viewportWidth); h.combine(viewportHeight); h.combine(root.count) }

    /// Compose's `ImageVector.Builder`.
    public final class Builder {
        let name: String
        let defaultWidth, defaultHeight, viewportWidth, viewportHeight: CGFloat
        let tintColor: Color?
        let tintBlendMode: BlendMode
        let autoMirror: Bool
        private var stack: [VectorGroup]

        public init(name: String = "", defaultWidth: CGFloat, defaultHeight: CGFloat,
                    viewportWidth: CGFloat, viewportHeight: CGFloat, tintColor: Color? = nil, tintBlendMode: BlendMode = .srcIn, autoMirror: Bool = false) {
            self.name = name; self.defaultWidth = defaultWidth; self.defaultHeight = defaultHeight
            self.viewportWidth = viewportWidth; self.viewportHeight = viewportHeight
            self.tintColor = tintColor; self.tintBlendMode = tintBlendMode; self.autoMirror = autoMirror
            stack = [VectorGroup(name: "root")]
        }

        @discardableResult
        public func addGroup(name: String = "", rotate: CGFloat = 0, pivotX: CGFloat = 0, pivotY: CGFloat = 0,
                             scaleX: CGFloat = 1, scaleY: CGFloat = 1, translationX: CGFloat = 0, translationY: CGFloat = 0,
                             clipPathData: [PathNode] = []) -> Builder {
            stack.append(VectorGroup(name: name, rotation: rotate, pivotX: pivotX, pivotY: pivotY, scaleX: scaleX,
                                     scaleY: scaleY, translationX: translationX, translationY: translationY,
                                     clipPathData: clipPathData))
            return self
        }

        @discardableResult
        public func clearGroup() -> Builder {
            guard stack.count > 1 else { return self }
            let g = stack.removeLast()
            stack[stack.count - 1].children.append(.group(g))
            return self
        }

        @discardableResult
        public func addPath(_ pathData: [PathNode], pathFillType: PathFillType = .nonZero, name: String = "",
                            fill: Brush? = nil, fillAlpha: CGFloat = 1, stroke: Brush? = nil, strokeAlpha: CGFloat = 1,
                            strokeLineWidth: CGFloat = 0, strokeLineCap: StrokeCap = .butt,
                            strokeLineJoin: StrokeJoin = .miter, strokeLineMiter: CGFloat = 4,
                            trimPathStart: CGFloat = 0, trimPathEnd: CGFloat = 1, trimPathOffset: CGFloat = 0) -> Builder {
            stack[stack.count - 1].children.append(.path(VectorPath(
                name: name, pathData: pathData, pathFillType: pathFillType, fill: fill, fillAlpha: fillAlpha,
                stroke: stroke, strokeAlpha: strokeAlpha, strokeLineWidth: strokeLineWidth, strokeLineCap: strokeLineCap,
                strokeLineJoin: strokeLineJoin, strokeLineMiter: strokeLineMiter,
                trimPathStart: trimPathStart, trimPathEnd: trimPathEnd, trimPathOffset: trimPathOffset)))
            return self
        }

        /// Kotlin's `path(fill = SolidColor(...)) { moveTo(...); lineTo(...) }` DSL.
        @discardableResult
        public func path(name: String = "", fill: Brush? = nil, fillAlpha: CGFloat = 1, stroke: Brush? = nil,
                         strokeAlpha: CGFloat = 1, strokeLineWidth: CGFloat = 0, strokeLineCap: StrokeCap = .butt,
                         strokeLineJoin: StrokeJoin = .miter, strokeLineMiter: CGFloat = 4,
                         pathFillType: PathFillType = .nonZero, _ build: (PathBuilder) -> Void) -> Builder {
            let b = PathBuilder(); build(b)
            return addPath(b.nodes, pathFillType: pathFillType, name: name, fill: fill, fillAlpha: fillAlpha, stroke: stroke,
                           strokeAlpha: strokeAlpha, strokeLineWidth: strokeLineWidth, strokeLineCap: strokeLineCap,
                           strokeLineJoin: strokeLineJoin, strokeLineMiter: strokeLineMiter)
        }

        @discardableResult
        public func group(name: String = "", rotate: CGFloat = 0, pivotX: CGFloat = 0, pivotY: CGFloat = 0,
                          scaleX: CGFloat = 1, scaleY: CGFloat = 1, translationX: CGFloat = 0, translationY: CGFloat = 0,
                          clipPathData: [PathNode] = [], _ build: (Builder) -> Void) -> Builder {
            addGroup(name: name, rotate: rotate, pivotX: pivotX, pivotY: pivotY, scaleX: scaleX, scaleY: scaleY,
                     translationX: translationX, translationY: translationY, clipPathData: clipPathData)
            build(self)
            return clearGroup()
        }

        public func build() -> ImageVector {
            while stack.count > 1 { clearGroup() }
            return ImageVector(name: name, defaultWidth: defaultWidth, defaultHeight: defaultHeight,
                               viewportWidth: viewportWidth, viewportHeight: viewportHeight, tintColor: tintColor, tintBlendMode: tintBlendMode,
                               root: stack[0], autoMirror: autoMirror)
        }
    }
}

public enum VectorNode: Equatable {
    case group(VectorGroup)
    case path(VectorPath)
}

/// A group of an ImageVector. Goes through its children.
public struct VectorGroup: Equatable, RandomAccessCollection {
    public var name: String
    public var rotation: CGFloat = 0
    public var pivotX: CGFloat = 0, pivotY: CGFloat = 0
    public var scaleX: CGFloat = 1, scaleY: CGFloat = 1
    public var translationX: CGFloat = 0, translationY: CGFloat = 0
    public var clipPathData: [PathNode] = []
    public var children: [VectorNode] = []
    public var size: Int { children.count }
    public var startIndex: Int { 0 }
    public var endIndex: Int { children.count }
    public subscript(_ i: Int) -> VectorNode { children[i] }
}

public struct VectorPath: Equatable {
    public var name: String
    public var pathData: [PathNode]
    public var pathFillType: PathFillType
    public var fill: Brush?
    public var fillAlpha: CGFloat
    public var stroke: Brush?
    public var strokeAlpha: CGFloat
    public var strokeLineWidth: CGFloat
    public var strokeLineCap: StrokeCap
    public var strokeLineJoin: StrokeJoin
    public var strokeLineMiter: CGFloat
    public var trimPathStart: CGFloat
    public var trimPathEnd: CGFloat
    public var trimPathOffset: CGFloat
}

/// Compose's `Image(imageVector, contentDescription, ...)`.
public func Image(imageVector: ImageVector, contentDescription: String?, modifier: Modifier = .empty,
                  alignment: Alignment = .center, contentScale: ContentScale = .fit, alpha: CGFloat = 1,
                  colorFilter: ColorFilter? = nil,
                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let painter = rememberVectorPainter(imageVector, file: file, line: line, column: column)
    Image(painter: painter, contentDescription: contentDescription, modifier: modifier, alignment: alignment,
          contentScale: contentScale, alpha: alpha, colorFilter: colorFilter, file: file, line: line, column: column)
}
#endif
