/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Item values are derived while drawing, not set while placing. No debug keylines, no item zIndex.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// Information about a carousel item, updated as it moves.
public protocol CarouselItemDrawInfo: AnyObject {
    /// The size of the item's mask in the main axis.
    var size: CGFloat { get }
    /// The smallest size the item can be masked to.
    var minSize: CGFloat { get }
    /// The size of the item when fully unmasked.
    var maxSize: CGFloat { get }
    /// The area of the item that is shown.
    var maskRect: CGRect { get }
}

struct CarouselItemPlacement: Equatable {
    var size: CGFloat = 0
    var minSize: CGFloat = 0
    var maxSize: CGFloat = 0
    var maskRect: CGRect = .zero
    var translation: CGFloat = 0
    var clip = false
}

/// Kotlin sets these values while placing. Here they are derived from the scroll position and read while
/// drawing, so only what reads them updates.
final class CarouselItemDrawInfoImpl: CarouselItemDrawInfo {
    let index = mutableStateOf(0)
    let mirrored = mutableStateOf(false)
    let itemSize = mutableStateOf(CGSize.zero)
    let state: CarouselState
    private var derived: DerivedState<CarouselItemPlacement>!

    init(_ state: CarouselState) {
        self.state = state
        derived = derivedStateOf { [unowned self] in compute() }
    }

    var placement: CarouselItemPlacement { derived.value }
    var size: CGFloat { placement.size }
    var minSize: CGFloat { placement.minSize }
    var maxSize: CGFloat { placement.maxSize }
    var maskRect: CGRect { placement.maskRect }

    private func compute() -> CarouselItemPlacement {
        let strategy = state.strategy
        var result = CarouselItemPlacement()
        let item = itemSize.value
        if !strategy.isValid || item == .zero { return result }
        let scrollOffset = state.scrollOffset
        let keylines = strategy.getKeylineListForScrollOffset(scrollOffset, calculateMaxScrollOffset(state, strategy))
        let itemSizeWithSpacing = strategy.itemMainAxisSize + strategy.itemSpacing
        let unadjustedCenter = CGFloat(index.value) * itemSizeWithSpacing + strategy.itemMainAxisSize / 2 - scrollOffset
        let before = keylines.getKeylineBefore(unadjustedCenter)
        let after = keylines.getKeylineAfter(unadjustedCenter)
        let progress = before == after ? 1 : (unadjustedCenter - before.unadjustedOffset) / (after.unadjustedOffset - before.unadjustedOffset)
        let keyline = lerpKeyline(before, after, progress)
        let centerX = strategy.itemMainAxisSize / 2, centerY = item.height / 2
        let halfMaskWidth = keyline.size / 2, halfMaskHeight = item.height / 2
        result.size = keyline.size
        result.minSize = strategy.minItemSize
        result.maxSize = strategy.maxItemSize
        result.maskRect = CGRect(x: centerX - halfMaskWidth, y: centerY - halfMaskHeight, width: halfMaskWidth * 2, height: halfMaskHeight * 2)
        result.translation = keyline.offset - unadjustedCenter
        if before == after {          // outside the keylines: keep it moving past them
            result.translation += (unadjustedCenter - keyline.unadjustedOffset) / keyline.size
        }
        // Android clips to whole pixels. The move and both edges of the mask are rounded as they show on screen,
        // so an edge never steps back while the item moves one way.
        let sign: CGFloat = mirrored.value ? -1 : 1, shown = sign * result.translation
        let moved = PixelGrid.round(shown)
        let left = PixelGrid.round(shown + result.maskRect.minX) - moved, right = PixelGrid.round(shown + result.maskRect.maxX) - moved
        result.translation = sign * moved
        result.maskRect = CGRect(x: left, y: result.maskRect.minY, width: right - left, height: result.maskRect.height)
        result.clip = result.maskRect.minX != 0 || result.maskRect.minY != 0 || result.maskRect.maxX != item.width || result.maskRect.maxY != item.height
        return result
    }
}

/// The page size of the carousel's pager: the large item size of the current keylines.
final class CarouselPageSize {
    var keylineList: (_ availableSpace: CGFloat, _ itemSpacing: CGFloat, _ itemCount: Int) -> KeylineList = { _, _, _ in .empty }
    var beforeContentPadding: CGFloat = 0
    var afterContentPadding: CGFloat = 0
    var spacingPx: CGFloat = 0
    private(set) var viewport: CGFloat = 0
    private(set) var pagePx: CGFloat = 0
    /// What the keylines were made from, besides the space.
    var inputs: [CGFloat] = []
    private var key: [CGFloat] = []
    private let strategyState = mutableStateOf(Strategy.empty)
    var strategy: Strategy { strategyState.value }

    /// Returns whether the keylines changed.
    func update(_ availableSpace: CGFloat, itemCount: Int) -> Bool {
        let newKey = inputs + [availableSpace, spacingPx, CGFloat(itemCount), beforeContentPadding, afterContentPadding]
        if newKey == key { return false }
        key = newKey
        viewport = availableSpace
        let new = Strategy(keylineList(availableSpace, spacingPx, itemCount), availableSpace: availableSpace, itemSpacing: spacingPx,
                           beforeContentPadding: beforeContentPadding, afterContentPadding: afterContentPadding)
        let size = new.isValid ? PixelGrid.round(new.itemMainAxisSize) : availableSpace
        let changed = new != strategyState.untrackedValue || size != pagePx
        pagePx = size
        if changed { strategyState.value = new }
        return changed
    }
}

/// The largest scroll offset for the item count, sizes and spacing.
func calculateMaxScrollOffset(_ state: CarouselState, _ strategy: Strategy) -> CGFloat {
    let itemCount = CGFloat(state.itemCount())
    let maxScrollPossible = strategy.itemMainAxisSize * itemCount + strategy.itemSpacing * (itemCount - 1)
    return max(0, maxScrollPossible - strategy.availableSpace)
}

/// A carousel that shows as many large items as fit, then a medium and a small one, changing size as they move.
public func HorizontalMultiBrowseCarousel(state: CarouselState, preferredItemWidth: CGFloat, _ modifier: Modifier = .empty,
                                          itemSpacing: CGFloat = CarouselDefaults.ItemSpacing, flingBehavior: FlingBehavior? = nil,
                                          userScrollEnabled: Bool = true, minSmallItemWidth: CGFloat = CarouselDefaults.MinSmallItemSize,
                                          maxSmallItemWidth: CGFloat = CarouselDefaults.MaxSmallItemSize,
                                          contentPadding: EdgeInsets = CarouselDefaults.ContentPadding,
                                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                          content: @escaping (CarouselItemScope, Int) -> Void) {
    restartable(siteKey(file, line, column), [state, preferredItemWidth, modifier, itemSpacing, flingBehavior as Any, userScrollEnabled, minSmallItemWidth, maxSmallItemWidth, contentPadding, SameFunction(content)]) {
        Carousel(state: state, inputs: [preferredItemWidth, minSmallItemWidth, maxSmallItemWidth],
                 keylineList: { space, spacing, count in
                     multiBrowseKeylineList(carouselMainAxisSize: space, preferredItemSize: preferredItemWidth, itemSpacing: spacing,
                                            itemCount: count, minSmallItemSize: minSmallItemWidth, maxSmallItemSize: maxSmallItemWidth)
                 }, contentPadding: contentPadding, maxNonFocalVisibleItemCount: 2, modifier, itemSpacing: itemSpacing,
                 flingBehavior: flingBehavior ?? CarouselDefaults.singleAdvanceFlingBehavior(state: state),
                 userScrollEnabled: userScrollEnabled, file: file, line: line, column: column, content: content)
    }
}

/// The same with `modifier` by its name, as Compose writes it.
public func HorizontalMultiBrowseCarousel(state: CarouselState, preferredItemWidth: CGFloat, modifier: Modifier,
                                          itemSpacing: CGFloat = CarouselDefaults.ItemSpacing, flingBehavior: FlingBehavior? = nil,
                                          userScrollEnabled: Bool = true, minSmallItemWidth: CGFloat = CarouselDefaults.MinSmallItemSize,
                                          maxSmallItemWidth: CGFloat = CarouselDefaults.MaxSmallItemSize,
                                          contentPadding: EdgeInsets = CarouselDefaults.ContentPadding,
                                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                          content: @escaping (CarouselItemScope, Int) -> Void) {
    HorizontalMultiBrowseCarousel(state: state, preferredItemWidth: preferredItemWidth, modifier, itemSpacing: itemSpacing, flingBehavior: flingBehavior, userScrollEnabled: userScrollEnabled, minSmallItemWidth: minSmallItemWidth, maxSmallItemWidth: maxSmallItemWidth, contentPadding: contentPadding, file: file, line: line, column: column, content: content)
}

/// A carousel of items of one size that scrolls freely; items at the end are cut off and shrink as they leave.
public func HorizontalUncontainedCarousel(state: CarouselState, itemWidth: CGFloat, _ modifier: Modifier = .empty,
                                          itemSpacing: CGFloat = CarouselDefaults.ItemSpacing, flingBehavior: FlingBehavior? = nil,
                                          userScrollEnabled: Bool = true, contentPadding: EdgeInsets = CarouselDefaults.ContentPadding,
                                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                          content: @escaping (CarouselItemScope, Int) -> Void) {
    restartable(siteKey(file, line, column), [state, itemWidth, modifier, itemSpacing, flingBehavior as Any, userScrollEnabled, contentPadding, SameFunction(content)]) {
        Carousel(state: state, inputs: [itemWidth],
                 keylineList: { space, spacing, _ in uncontainedKeylineList(carouselMainAxisSize: space, itemSize: itemWidth, itemSpacing: spacing) },
                 contentPadding: contentPadding, maxNonFocalVisibleItemCount: 0, modifier, itemSpacing: itemSpacing,
                 flingBehavior: flingBehavior ?? CarouselDefaults.noSnapFlingBehavior(),
                 userScrollEnabled: userScrollEnabled, file: file, line: line, column: column, content: content)
    }
}

/// The same with `modifier` by its name, as Compose writes it.
public func HorizontalUncontainedCarousel(state: CarouselState, itemWidth: CGFloat, modifier: Modifier,
                                          itemSpacing: CGFloat = CarouselDefaults.ItemSpacing, flingBehavior: FlingBehavior? = nil,
                                          userScrollEnabled: Bool = true, contentPadding: EdgeInsets = CarouselDefaults.ContentPadding,
                                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                          content: @escaping (CarouselItemScope, Int) -> Void) {
    HorizontalUncontainedCarousel(state: state, itemWidth: itemWidth, modifier, itemSpacing: itemSpacing, flingBehavior: flingBehavior, userScrollEnabled: userScrollEnabled, contentPadding: contentPadding, file: file, line: line, column: column, content: content)
}

/// A carousel with one large item between two small ones. `preferredItemWidth` nil: as large as fits.
public func HorizontalCenteredHeroCarousel(state: CarouselState, _ modifier: Modifier = .empty, preferredItemWidth: CGFloat? = nil,
                                           itemSpacing: CGFloat = CarouselDefaults.ItemSpacing, flingBehavior: FlingBehavior? = nil,
                                           userScrollEnabled: Bool = true, minSmallItemWidth: CGFloat = CarouselDefaults.MinSmallItemSize,
                                           maxSmallItemWidth: CGFloat = CarouselDefaults.MaxSmallItemSize,
                                           contentPadding: EdgeInsets = CarouselDefaults.ContentPadding,
                                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                           content: @escaping (CarouselItemScope, Int) -> Void) {
    restartable(siteKey(file, line, column), [state, modifier, preferredItemWidth as Any, itemSpacing, flingBehavior as Any, userScrollEnabled, minSmallItemWidth, maxSmallItemWidth, contentPadding, SameFunction(content)]) {
        Carousel(state: state, inputs: [preferredItemWidth ?? -1, minSmallItemWidth, maxSmallItemWidth],
                 keylineList: { space, spacing, count in
                     heroKeylineList(carouselMainAxisSize: space, preferredItemSize: preferredItemWidth, itemSpacing: spacing,
                                     itemCount: count, isCentered: true, minSmallItemSize: minSmallItemWidth, maxSmallItemSize: maxSmallItemWidth)
                 }, contentPadding: contentPadding, maxNonFocalVisibleItemCount: 2, modifier, itemSpacing: itemSpacing,
                 flingBehavior: flingBehavior ?? CarouselDefaults.singleAdvanceFlingBehavior(state: state),
                 userScrollEnabled: userScrollEnabled, file: file, line: line, column: column, content: content)
    }
}

/// The same with `modifier` by its name, as Compose writes it.
public func HorizontalCenteredHeroCarousel(state: CarouselState, modifier: Modifier, preferredItemWidth: CGFloat? = nil,
                                           itemSpacing: CGFloat = CarouselDefaults.ItemSpacing, flingBehavior: FlingBehavior? = nil,
                                           userScrollEnabled: Bool = true, minSmallItemWidth: CGFloat = CarouselDefaults.MinSmallItemSize,
                                           maxSmallItemWidth: CGFloat = CarouselDefaults.MaxSmallItemSize,
                                           contentPadding: EdgeInsets = CarouselDefaults.ContentPadding,
                                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                           content: @escaping (CarouselItemScope, Int) -> Void) {
    HorizontalCenteredHeroCarousel(state: state, modifier, preferredItemWidth: preferredItemWidth, itemSpacing: itemSpacing, flingBehavior: flingBehavior, userScrollEnabled: userScrollEnabled, minSmallItemWidth: minSmallItemWidth, maxSmallItemWidth: maxSmallItemWidth, contentPadding: contentPadding, file: file, line: line, column: column, content: content)
}

/// Only horizontal: Compose's public carousels are all horizontal.
func Carousel(state: CarouselState, inputs: [CGFloat],
              keylineList: @escaping (CGFloat, CGFloat, Int) -> KeylineList,
              contentPadding: EdgeInsets, maxNonFocalVisibleItemCount: Int, _ modifier: Modifier, itemSpacing: CGFloat,
              flingBehavior: FlingBehavior, userScrollEnabled: Bool, file: StaticString, line: UInt, column: UInt,
              content: @escaping (CarouselItemScope, Int) -> Void) {
    let pageSize = remember(ObjectIdentifier(state), file: file, line: line, column: column) { CarouselPageSize() }
    let spacing = PixelGrid.round(itemSpacing)
    // The first item is on the right where the language is read from there.
    let rtl = LocalLayoutDirection.current == .rtl
    let before = rtl ? contentPadding.right : contentPadding.left, after = rtl ? contentPadding.left : contentPadding.right
    let changed = pageSize.inputs != inputs || pageSize.spacingPx != spacing
        || pageSize.beforeContentPadding != before || pageSize.afterContentPadding != after
    pageSize.keylineList = keylineList
    pageSize.inputs = inputs
    pageSize.spacingPx = spacing
    pageSize.beforeContentPadding = before
    pageSize.afterContentPadding = after
    state.pageSize = pageSize
    state.pagerState.pageSizeProvider = { [unowned pageSize] viewport in pageSize.pagePx > 0 ? pageSize.pagePx : viewport }
    if changed { state.pagerState.listState.node?.requestLayout() }
    HorizontalPager(state: state.pagerState, modifier.semantics(file: file, line: line, column: column) { $0.role = .carousel },
                    contentPadding: EdgeInsets(top: contentPadding.top, bottom: contentPadding.bottom),
                    beyondViewportPageCount: maxNonFocalVisibleItemCount, pageSpacing: itemSpacing, flingBehavior: flingBehavior,
                    userScrollEnabled: userScrollEnabled, snapPosition: KeylineSnapPosition(pageSize: pageSize), file: file, line: line, column: column) { page in
        let info = remember(ObjectIdentifier(state)) { CarouselItemDrawInfoImpl(state) }
        let scope = remember(ObjectIdentifier(info)) { CarouselItemScopeImpl(info) }
        if info.index.untrackedValue != page { info.index.value = page }
        let rtl = LocalLayoutDirection.current == .rtl
        if info.mirrored.untrackedValue != rtl { info.mirrored.value = rtl }
        Box(Modifier.empty.carouselItem(info, isRtl: rtl)) {
            content(scope, page)
        }
    }
    // After the pager, which puts its own there before the first layout.
    state.pagerState.listState.beforeMeasure = { [unowned state] viewport in state.beforeMeasure(viewport) }
}

private extension Modifier {
    /// Gives the item the large size, then masks and moves it for its place among the keylines. (Kotlin also
    /// sets a zIndex; items never overlap once masked.)
    __consuming func carouselItem(_ info: CarouselItemDrawInfoImpl, isRtl: Bool) -> Modifier {
        layout { measurable, constraints in
            let strategy = info.state.strategy
            if !strategy.isValid { return SwiftMultiplatform.layout(0, 0) { _ in } }
            let mainAxisSize = PixelGrid.round(strategy.itemMainAxisSize)
            let placeable = measurable.measure(constraints.copy(minWidth: mainAxisSize, maxWidth: mainAxisSize))
            let size = CGSize(width: placeable.width, height: placeable.height)
            if info.itemSize.untrackedValue != size { info.itemSize.value = size }
            return SwiftMultiplatform.layout(placeable.width, placeable.height) { _ in placeable.place(x: 0, y: 0) }
        }
        // Compose places with a layer. In a layout modifier here that layer would be lost, so it is one of its own.
        .graphicsLayer { g in
            let p = info.placement
            g.clip = p.clip
            g.outlineRect = p.clip ? p.maskRect : nil
            g.translationX = isRtl ? -p.translation : p.translation
        }
    }
}

/// Default values of the carousels.
public enum CarouselDefaults {
    /// One item at a time.
    public static func singleAdvanceFlingBehavior(state: CarouselState,
                                                  snapAnimationSpec: AnimationSpec = .spring(stiffness: Spring.StiffnessMediumLow)) -> FlingBehavior {
        CarouselSnapFlingBehavior(state: state, maxOne: true, decay: nil, snap: snapAnimationSpec)
    }
    /// As many items as the fling carries, then snaps.
    public static func multiBrowseFlingBehavior(state: CarouselState, decayAnimationSpec: DecayAnimationSpec = rememberSplineBasedDecay(),
                                                snapAnimationSpec: AnimationSpec = .spring(stiffness: Spring.StiffnessMediumLow)) -> FlingBehavior {
        CarouselSnapFlingBehavior(state: state, maxOne: false, decay: decayAnimationSpec, snap: snapAnimationSpec)
    }
    /// Android's fling, no snapping.
    public static func noSnapFlingBehavior() -> FlingBehavior { AndroidFlingBehavior() }

    public static let MinSmallItemSize: CGFloat = 40
    public static let MaxSmallItemSize: CGFloat = 56
    public static let ItemSpacing: CGFloat = 0
    public static let ContentPadding = EdgeInsets()
    static let AnchorSize: CGFloat = 10
    static let MediumLargeItemDiffThreshold: CGFloat = 0.85
}

struct CarouselSnapFlingBehavior: FlingBehavior {
    let state: CarouselState
    let maxOne: Bool
    let decay: DecayAnimationSpec?
    let snap: AnimationSpec

    @MainActor
    func performFling(_ scope: ScrollScope, initialVelocity: CGFloat, clock: FrameClock?) async -> CGFloat {
        await state.performSnapFling(scope, initialVelocity, clock, maxOne: maxOne, decay: decay, snap: snap)
    }
}
#endif
