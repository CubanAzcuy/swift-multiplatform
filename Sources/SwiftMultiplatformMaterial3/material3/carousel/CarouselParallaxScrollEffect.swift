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
// Modified for SwiftMultiplatform: translated to Swift. The state is a class; one initializer covers lazy lists and grids.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Where an item of a scrollable container is masked and how far its content is shifted.
public struct CarouselParallaxScrollEffectItemInfo: Equatable, CustomStringConvertible {
    /// Start of the mask in the item's main axis.
    public let maskStart: CGFloat
    /// End of the mask in the item's main axis.
    public let maskEnd: CGFloat
    /// How far the content is shifted.
    public let parallax: CGFloat
    /// 0 fully in view, 1 fully masked.
    public let maskProgress: CGFloat
    public var size: CGFloat { max(0, maskEnd - maskStart) }

    public init(maskStart: CGFloat, maskEnd: CGFloat, parallax: CGFloat, maskProgress: CGFloat) {
        self.maskStart = maskStart; self.maskEnd = maskEnd; self.parallax = parallax; self.maskProgress = maskProgress
    }
    public var description: String {
        "CarouselParallaxScrollEffectItemInfo(maskStart=\(maskStart), maskEnd=\(maskEnd), parallax=\(parallax), maskProgress=\(maskProgress), size=\(size))"
    }
}

/// Item values for `carouselParallaxScrollEffect`, over a lazy list or lazy grid. (Kotlin has an interface
/// with a factory function of the same name; here it is one class.)
public final class CarouselParallaxScrollEffectState {
    private let state: LazyListState
    private var cachedIndex = -1
    private var cachedLayoutInfo: LazyListLayoutInfo?
    private var cachedItemInfo = CarouselParallaxScrollEffectItemInfo(maskStart: 0, maskEnd: 0, parallax: 0, maskProgress: 0)

    public init(state: LazyListState) { self.state = state }

    public var orientation: Orientation { state.layoutInfo.orientation }

    /// Observable: reads the layout info.
    public func calculateItemInfo(_ index: Int) -> CarouselParallaxScrollEffectItemInfo {
        let layoutInfo = state.layoutInfo
        if index == cachedIndex && layoutInfo == cachedLayoutInfo { return cachedItemInfo }
        let item = layoutInfo.visibleItemsInfo.first { $0.index == index }
        let horizontal = layoutInfo.orientation == .horizontal
        // A grid of one column has lane 0 only: `maxSpan` marks it. A staggered grid is told by its lanes.
        let isGrid = layoutInfo.maxSpan > 0 || layoutInfo.visibleItemsInfo.contains { $0.lane > 0 }
        let crossAxisSize = isGrid ? (item?.crossSize ?? 0) : horizontal ? layoutInfo.viewportSize.height : layoutInfo.viewportSize.width
        cachedItemInfo = Self.itemInfo(mainAxisSize: item?.size ?? 0, crossAxisSize: crossAxisSize, offset: PixelGrid.round(item?.offset ?? 0),
                                       viewportStart: layoutInfo.viewportStartOffset, viewportEnd: layoutInfo.viewportEndOffset)
        cachedIndex = index
        cachedLayoutInfo = layoutInfo
        return cachedItemInfo
    }

    private static func itemInfo(mainAxisSize: CGFloat, crossAxisSize: CGFloat, offset: CGFloat,
                                 viewportStart: CGFloat, viewportEnd: CGFloat) -> CarouselParallaxScrollEffectItemInfo {
        if mainAxisSize == 0 { return CarouselParallaxScrollEffectItemInfo(maskStart: 0, maskEnd: 0, parallax: 0, maskProgress: 0) }
        let intensity = maskIntensity(mainAxisSize, crossAxisSize)
        let parallaxDistance = mainAxisSize * intensity
        if offset < viewportStart {
            let progress = min(max((viewportStart - offset) / mainAxisSize, 0), 1)
            return CarouselParallaxScrollEffectItemInfo(maskStart: lerpFloat(0, mainAxisSize * (1 - intensity), progress),
                maskEnd: mainAxisSize, parallax: lerpFloat(0, parallaxDistance, progress), maskProgress: progress)
        }
        if offset > viewportEnd - mainAxisSize {
            let progress = min(max(-(viewportEnd - offset - mainAxisSize) / mainAxisSize, 0), 1)
            return CarouselParallaxScrollEffectItemInfo(maskStart: 0,
                maskEnd: lerpFloat(mainAxisSize, mainAxisSize * intensity, progress),
                parallax: -lerpFloat(0, parallaxDistance, progress), maskProgress: progress)
        }
        return CarouselParallaxScrollEffectItemInfo(maskStart: 0, maskEnd: mainAxisSize, parallax: 0, maskProgress: 0)
    }

    private static func maskIntensity(_ mainAxisSize: CGFloat, _ crossAxisSize: CGFloat) -> CGFloat {
        let ar = mainAxisSize / crossAxisSize
        let wide: CGFloat = 16 / 9, tall: CGFloat = 9 / 16
        if ar > wide { return 1 / 2 }
        if ar < wide && ar > 1 { return lerpRange(1 / 3, 1 / 2, 1, wide, ar) }
        if ar < 1 && ar > tall { return lerpRange(1 / 4, 1 / 3, tall, 1, ar) }
        return 1 / 4
    }
}

private func maskShape(_ index: Int, _ state: CarouselParallaxScrollEffectState, _ shape: Shape) -> Shape {
    GenericShape { path, size, direction in
        let info = state.calculateItemInfo(index)
        let all = CGRect(origin: .zero, size: size)
        let rect = info.size == 0 ? all
            : state.orientation == .horizontal ? CGRect(x: info.maskStart, y: 0, width: info.maskEnd - info.maskStart, height: size.height)
            : CGRect(x: 0, y: info.maskStart, width: size.width, height: info.maskEnd - info.maskStart)
        path.addPath(shape.createOutline(size: rect.size, layoutDirection: direction).path)
        path.translate(rect.origin)
        path.close()
    }
}

private final class MaskShapeHolder {
    var shape: Shape
    var mask: Shape?
    init(_ shape: Shape) { self.shape = shape }
}

public extension Modifier {
    /// Masks and shifts an item of a scrollable container as it enters and leaves, with an optional border.
    __consuming func carouselParallaxScrollEffect(index: Int, state: CarouselParallaxScrollEffectState, shape: Shape, border: BorderStroke? = nil,
                                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        // The shape itself is compared: two generic shapes print the same.
        let holder = remember(index, ObjectIdentifier(state), file: file, line: line, column: column) { MaskShapeHolder(shape) }
        if holder.mask == nil || holder.shape != shape {
            holder.shape = shape
            holder.mask = maskShape(index, state, shape)
        }
        let mask = holder.mask!
        var result = self
        if let border { result = result.border(border.width, border.brush, shape: mask) }
        return result
            .graphicsLayer(file: file, line: line, column: column) { g in g.clip = true; g.shape = mask }
            .drawWithContent(file: file, line: line, column: column) { scope in
                let info = state.calculateItemInfo(index)
                if state.orientation == .horizontal {
                    scope.translate(left: info.parallax) { scope.drawContent() }
                } else {
                    scope.translate(top: info.parallax) { scope.drawContent() }
                }
            }
    }
}
#endif
