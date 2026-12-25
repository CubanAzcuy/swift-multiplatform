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
// Modified for SwiftMultiplatform: translated to Swift. Android and Linux draw through one shared picture for each look of an ImageVector, as Compose does; Apple platforms and a vector made of composables draw the paths.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public let RootGroupName = "VectorRootGroup"

/// A painter for the vector that `content` builds from `Group` and `Path`. What `content` reads as state moves the vector: only
/// it is composed again, and the painter draws again. `viewportWidth` and `viewportHeight` are the size in points unless given.
public func rememberVectorPainter(defaultWidth: Dp, defaultHeight: Dp, viewportWidth: CGFloat = .nan, viewportHeight: CGFloat = .nan, name: String = RootGroupName,
                                  tintColor: Color = .unspecified, tintBlendMode: BlendMode = .srcIn, autoMirror: Bool = false, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                  content: @escaping (_ viewportWidth: CGFloat, _ viewportHeight: CGFloat) -> Void) -> VectorPainter {
    let painter = remember(file: file, line: line, column: column) { VectorPainter(root: GroupComponent()) }
    painter.configure(size: CGSize(width: defaultWidth, height: defaultHeight), viewport: CGSize(width: viewportWidth.isNaN ? defaultWidth : viewportWidth, height: viewportHeight.isNaN ? defaultHeight : viewportHeight),
                      name: name, filter: tintColor.r.isNaN ? nil : .tint(tintColor, blendMode: tintBlendMode), autoMirror: autoMirror)
    let context = rememberCompositionContext(), viewport = painter.viewportSize
    let composition: Composition
    if let c = painter.composition, !c.isDisposed { composition = c } else { composition = Composition(rootNode: painter.root, applier: VectorApplier(root: painter.root), parent: context) }
    painter.composition = composition
    composition.parentLocals = context.locals
    composition.setContent { content(viewport.width, viewport.height) }
    DisposableEffect(ObjectIdentifier(painter), file: file, line: line, column: column &+ 1) { { composition.dispose() } }
    return painter
}

public func rememberVectorPainter(_ image: ImageVector, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> VectorPainter {
    remember(image, file: file, line: line, column: column) { VectorPainter(image) }
}

/// Draws a vector, scaled from its viewport to the size asked for.
public final class VectorPainter: Painter {
    let root: GroupComponent
    /// What it was made from; nil for a vector made of composables.
    public let imageVector: ImageVector?
    private let size = mutableStateOf(CGSize.zero), viewport = mutableStateOf(CGSize.zero), autoMirror = mutableStateOf(false), intrinsicColorFilter = mutableStateOf(ColorFilter?.none), drawInvalidation = mutableStateOf(0)
    private(set) var name = RootGroupName
    var composition: Composition?
    private var alpha: CGFloat = 1, colorFilter: ColorFilter?, layoutDirection: LayoutDirection = .ltr
    var viewportSize: CGSize { viewport.value }

    init(root: GroupComponent) {
        self.root = root; imageVector = nil
        super.init()
        root.invalidateListener = { [drawInvalidation] in drawInvalidation.value = drawInvalidation.untrackedValue &+ 1 }
    }
    public init(_ image: ImageVector) {
        root = GroupComponent(); imageVector = image
        super.init()
        root.createGroupComponent(image.root)
        configure(size: CGSize(width: image.defaultWidth, height: image.defaultHeight), viewport: CGSize(width: image.viewportWidth, height: image.viewportHeight), name: image.name, filter: image.tintFilter, autoMirror: image.autoMirror)
    }
    func configure(size: CGSize, viewport: CGSize, name: String, filter: ColorFilter?, autoMirror: Bool) {
        self.name = name
        if self.size.untrackedValue != size { self.size.value = size }
        if self.viewport.untrackedValue != viewport { self.viewport.value = viewport }
        if self.autoMirror.untrackedValue != autoMirror { self.autoMirror.value = autoMirror }
        if intrinsicColorFilter.untrackedValue != filter { intrinsicColorFilter.value = filter }
    }

    public override var intrinsicSize: CGSize { size.value }
    public override func applyAlpha(_ alpha: CGFloat) -> Bool { self.alpha = alpha; return true }
    public override func applyColorFilter(_ colorFilter: ColorFilter?) -> Bool { self.colorFilter = colorFilter; return false }
    public override func applyLayoutDirection(_ d: LayoutDirection) -> Bool { layoutDirection = d; return true }

    public override func onDraw(_ scope: DrawScope) {
        _ = drawInvalidation.value
        #if os(Android) || os(Linux)
        // As Compose's VectorComponent: through a picture of its size, of transparency only when everything has one colour. Icons
        // that look the same share theirs.
        let r = scope.recorder, w = (scope.size.width * r.scale).rounded(.up), h = (scope.size.height * r.scale).rounded(.up)
        let filter = r.colorFilter ?? colorFilter ?? intrinsicColorFilter.value, tint = filter.map { $0.tintColor }
        if let image = imageVector, tint != .some(nil), 1...2048 ~= w, 1...2048 ~= h {
            let one = image.onlyColor(root), key = ImageVector.PictureKey(size: CGSize(width: w, height: h), alphaOnly: one != nil, mirror: isMirrored)
            if image.pictures.count > 8 { image.pictures.removeAll() }     // its size is being animated
            let p = image.pictures[key] ?? Picture(alphaOnly: key.alphaOnly)
            image.pictures[key] = p
            r.addPicture(p, at: scope.origin, SIMD2(Int32(w), Int32(h)), alpha: alpha, tint: (tint ?? nil) ?? one) { drawPaths(scope, alpha: 1) }
            return
        }
        #endif
        let saved = scope.recorder.colorFilter
        if saved == nil, let f = colorFilter ?? intrinsicColorFilter.value { scope.recorder.colorFilter = f }
        // Faded as a whole: what lies under another part doesn't show through.
        if alpha < 1, root.drawCount > 1, let end = scope.beginLayer(alpha: alpha, colorFilter: nil) { drawPaths(scope, alpha: 1); end() } else { drawPaths(scope, alpha: alpha) }
        scope.recorder.colorFilter = saved
    }
    private var isMirrored: Bool { autoMirror.value && layoutDirection == .rtl }

    private func drawPaths(_ scope: DrawScope, alpha: CGFloat) {
        let v = viewport.value, o = scope.origin, mirrored = isMirrored
        guard v.width > 0, v.height > 0 else { return }
        scope.withTransform({ t in
            t = t.translatedBy(x: o.x, y: o.y)
            if mirrored { t = t.translatedBy(x: scope.size.width, y: 0).scaledBy(x: -1, y: 1) }
            t = t.scaledBy(x: scope.size.width / v.width, y: scope.size.height / v.height).translatedBy(x: -o.x, y: -o.y)
        }) { root.draw(scope, alpha: alpha) }
    }
}

/// What a `VectorConfig` can change: of a group the place and the clip (`PathData`), of a path the rest.
public struct VectorProperty<T>: Hashable {
    let name: String
}
public extension VectorProperty where T == CGFloat {
    static var Rotation: Self { Self(name: "rotation") }
    static var PivotX: Self { Self(name: "pivotX") }
    static var PivotY: Self { Self(name: "pivotY") }
    static var ScaleX: Self { Self(name: "scaleX") }
    static var ScaleY: Self { Self(name: "scaleY") }
    static var TranslateX: Self { Self(name: "translateX") }
    static var TranslateY: Self { Self(name: "translateY") }
    static var FillAlpha: Self { Self(name: "fillAlpha") }
    static var StrokeLineWidth: Self { Self(name: "strokeWidth") }
    static var StrokeAlpha: Self { Self(name: "strokeAlpha") }
    static var TrimPathStart: Self { Self(name: "trimPathStart") }
    static var TrimPathEnd: Self { Self(name: "trimPathEnd") }
    static var TrimPathOffset: Self { Self(name: "trimPathOffset") }
}
public extension VectorProperty where T == [PathNode] {
    static var PathData: Self { Self(name: "pathData") }
}
public extension VectorProperty where T == Brush? {
    static var Fill: Self { Self(name: "fillColor") }
    static var Stroke: Self { Self(name: "strokeColor") }
}

/// Values in place of the ones in an ImageVector, by the name of its group or path (`RenderVectorGroup`).
public protocol VectorConfig {
    func getOrDefault<T>(_ property: VectorProperty<T>, _ defaultValue: T) -> T
}
public extension VectorConfig {
    func getOrDefault<T>(_ property: VectorProperty<T>, _ defaultValue: T) -> T { defaultValue }
}
private struct NoVectorConfig: VectorConfig {}

extension GroupComponent {
    func createGroupComponent(_ group: VectorGroup) {
        for (i, node) in group.enumerated() {
            switch node {
            case .path(let v):
                let p = PathComponent()
                p.pathData = v.pathData; p.pathFillType = v.pathFillType; p.name = v.name
                p.fill = v.fill; p.fillAlpha = v.fillAlpha; p.stroke = v.stroke; p.strokeAlpha = v.strokeAlpha
                p.strokeLineWidth = v.strokeLineWidth; p.strokeLineCap = v.strokeLineCap; p.strokeLineJoin = v.strokeLineJoin; p.strokeLineMiter = v.strokeLineMiter
                p.trimPathStart = v.trimPathStart; p.trimPathEnd = v.trimPathEnd; p.trimPathOffset = v.trimPathOffset
                insertAt(i, p)
            case .group(let v):
                let g = GroupComponent()
                g.name = v.name; g.rotation = v.rotation; g.scaleX = v.scaleX; g.scaleY = v.scaleY
                g.translationX = v.translationX; g.translationY = v.translationY; g.pivotX = v.pivotX; g.pivotY = v.pivotY; g.clipPathData = v.clipPathData
                g.createGroupComponent(v)
                insertAt(i, g)
            }
        }
    }
}

/// Composes the group's paths and groups, with the values of `configs` for those it has names of.
public func RenderVectorGroup(_ group: VectorGroup, configs: [String: VectorConfig] = [:], file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    for (i, node) in group.enumerated() {
        key(i, file: file, line: line, column: column) {
            switch node {
            case .path(let v):
                let c = configs[v.name] ?? NoVectorConfig()
                Path(pathData: c.getOrDefault(.PathData, v.pathData), pathFillType: v.pathFillType, name: v.name, fill: c.getOrDefault(.Fill, v.fill), fillAlpha: c.getOrDefault(.FillAlpha, v.fillAlpha),
                     stroke: c.getOrDefault(.Stroke, v.stroke), strokeAlpha: c.getOrDefault(.StrokeAlpha, v.strokeAlpha), strokeLineWidth: c.getOrDefault(.StrokeLineWidth, v.strokeLineWidth),
                     strokeLineCap: v.strokeLineCap, strokeLineJoin: v.strokeLineJoin, strokeLineMiter: v.strokeLineMiter, trimPathStart: c.getOrDefault(.TrimPathStart, v.trimPathStart),
                     trimPathEnd: c.getOrDefault(.TrimPathEnd, v.trimPathEnd), trimPathOffset: c.getOrDefault(.TrimPathOffset, v.trimPathOffset))
            case .group(let v):
                let c = configs[v.name] ?? NoVectorConfig()
                Group(name: v.name, rotation: c.getOrDefault(.Rotation, v.rotation), pivotX: c.getOrDefault(.PivotX, v.pivotX), pivotY: c.getOrDefault(.PivotY, v.pivotY),
                      scaleX: c.getOrDefault(.ScaleX, v.scaleX), scaleY: c.getOrDefault(.ScaleY, v.scaleY), translationX: c.getOrDefault(.TranslateX, v.translationX),
                      translationY: c.getOrDefault(.TranslateY, v.translationY), clipPathData: c.getOrDefault(.PathData, v.clipPathData)) { RenderVectorGroup(v, configs: configs) }
            }
        }
    }
}
#endif
