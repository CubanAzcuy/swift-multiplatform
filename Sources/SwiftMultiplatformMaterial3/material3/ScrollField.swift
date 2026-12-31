/*
 * Copyright 2026 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 * http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. SnapPosition.Center is made with content padding.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

private let infinitePageCount = 100_000

/// Which option a ScrollField shows. The list of options goes round without an end.
public final class ScrollFieldState {
    let pagerState: PagerState
    public let itemCount: Int

    init(_ pagerState: PagerState, _ itemCount: Int) {
        precondition(itemCount > 0, "itemCount must be greater than 0")
        self.pagerState = pagerState; self.itemCount = itemCount
    }

    public var selectedOption: Int {
        get { pagerState.currentPage % itemCount }
        set { pagerState.scrollToPage(targetPage(min(max(newValue, 0), itemCount - 1))) }
    }
    public func scrollToOption(_ option: Int) { pagerState.scrollToPage(targetPage(min(max(option, 0), itemCount - 1))) }
    public func animateScrollToOption(_ option: Int) async { await pagerState.animateScrollToPage(targetPage(min(max(option, 0), itemCount - 1))) }
    private func targetPage(_ option: Int) -> Int {
        let current = pagerState.currentPage
        return current + option - current % itemCount
    }
    public var targetOption: Int { pagerState.targetPage % itemCount }
    public var isScrollInProgress: Bool { pagerState.isScrollInProgress }
}

public func rememberScrollFieldState(itemCount: Int, index: Int = 0, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> ScrollFieldState {
    let initialPage = remember(itemCount, index, file: file, line: line, column: column) {
        infinitePageCount / 2 - (infinitePageCount / 2 % itemCount) + min(max(index, 0), itemCount - 1)
    }
    let pagerState = rememberPagerState(initialPage: initialPage, file: file, line: line, column: column) { infinitePageCount }
    return remember(ObjectIdentifier(pagerState), itemCount, file: file, line: line, column: column) { ScrollFieldState(pagerState, itemCount) }
}

/// A field whose value is chosen by scrolling through it, such as the hours of a time.
///
/// - Parameter flingBehavior: how it goes on after a flick. Without one it rolls on and slows down. Compose's wheel has no such parameter
///   and goes one number further: `ScrollFieldDefaults.steppingFlingBehavior`.
public func ScrollField(state: ScrollFieldState, contentDescription: String?, modifier: Modifier = .empty, enabled: Bool = true, colors: ScrollFieldColors? = nil,
                        fieldAccessibilityDescription: ((Int) -> String)? = nil, interactionSource: MutableInteractionSource? = nil, flingBehavior: FlingBehavior? = nil,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, field: ((Int, Bool, Bool) -> Void)? = nil) {
    restartable(siteKey(file, line, column), [state, contentDescription as Any, modifier, enabled, colors as Any, SameFunction(fieldAccessibilityDescription), interactionSource as Any, SameFunction(field), flingBehavior != nil]) {
        ScrollFieldImpl(state: state, contentDescription: contentDescription, modifier: modifier, enabled: enabled, colors: colors ?? ScrollFieldDefaults.colors(),
                        fieldAccessibilityDescription: fieldAccessibilityDescription ?? { $0.toLocalString() }, itemHeight: ScrollFieldDefaults.ItemHeight, interactionSource: interactionSource,
                        flingBehavior: flingBehavior, field: field, file: file, line: line, column: column)
    }
}

func ScrollFieldImpl(state: ScrollFieldState, contentDescription: String?, modifier: Modifier, enabled: Bool = true, colors: ScrollFieldColors,
                     fieldAccessibilityDescription: @escaping (Int) -> String, itemHeight: CGFloat, interactionSource: MutableInteractionSource? = nil, flingBehavior: FlingBehavior? = nil,
                     field: ((Int, Bool, Bool) -> Void)? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let own = remember(file: file, line: line, column: column) { MutableInteractionSource() }
    let source = interactionSource ?? own
    let scope = rememberCoroutineScope(file: file, line: line, column: column)
    let item = field ?? { index, selected, enabled in ScrollFieldDefaults.Item(index: index, selected: selected, enabled: enabled, colors: colors) }
    let surface = modifier.indication(source, ripple(focusRingShape: ScrollFieldDefaults.shape))
        .background(enabled ? colors.containerColor : colors.disabledContainerColor, shape: ScrollFieldDefaults.shape)
        .onKeyEvent(file: file, line: line, column: column) { event in
            if event.type != .keyDown { return false }
            if event.key != .DirectionDown && event.key != .DirectionUp { return false }
            let next = state.pagerState.targetPage + (event.key == .DirectionDown ? 1 : -1)
            scope.launch { await state.pagerState.animateScrollToPage(next) }
            return true
        }
        .focusable(enabled, interactionSource: source, file: file, line: line, column: column)
        .clearAndSetSemantics(file: file, line: line, column: column) {
            if let contentDescription { $0.contentDescription = contentDescription }
            $0.stateDescription = fieldAccessibilityDescription(state.targetOption)
            $0.progressBarRangeInfo = ProgressBarRangeInfo(Float(state.pagerState.targetPage), 0...Float(infinitePageCount - 1), steps: infinitePageCount - 2)
            $0.setProgress { value in
                let page = Int(value.rounded())
                if page == state.pagerState.targetPage { return false }
                scope.launch { await state.pagerState.animateScrollToPage(page) }
                return true
            }
        }
    // The chosen page rests in the middle: Compose's SnapPosition.Center, made here with padding above and below.
    BoxWithConstraints(surface, propagateMinConstraints: true, file: file, line: line, column: column) { constraints in
        let padding = max(0, PixelGrid.halved(constraints.maxH - itemHeight))
        VerticalPager(state: state.pagerState, Modifier.empty.fillMaxHeight(), contentPadding: EdgeInsets(left: 0, top: padding, right: 0, bottom: padding), pageSize: .fixed(itemHeight),
                      horizontalAlignment: .center, flingBehavior: flingBehavior ?? ScrollFieldDefaults.rollingFlingBehavior(state), userScrollEnabled: enabled) { page in
            let index = page % state.itemCount
            let isSelected = state.pagerState.currentPage == page
            Box(Modifier.empty.fillMaxHeight().focusProperties { $0.canFocus = false }.clickable(enabled: enabled) { scope.launch { await state.animateScrollToOption(index) } }
                    .semantics { $0.selected = isSelected }.wrapContentHeight(unbounded: true), contentAlignment: .center) {
                item(index, isSelected, enabled)
            }
        }
    }
}

/// The colours of a ScrollField.
public struct ScrollFieldColors: Equatable {
    public var containerColor, contentColor, selectedContentColor, disabledContainerColor, disabledContentColor, disabledSelectedContentColor: Color
    public init(containerColor: Color, contentColor: Color, selectedContentColor: Color, disabledContainerColor: Color, disabledContentColor: Color, disabledSelectedContentColor: Color) {
        self.containerColor = containerColor; self.contentColor = contentColor; self.selectedContentColor = selectedContentColor
        self.disabledContainerColor = disabledContainerColor; self.disabledContentColor = disabledContentColor; self.disabledSelectedContentColor = disabledSelectedContentColor
    }
    public func copy(containerColor: Color? = nil, contentColor: Color? = nil, selectedContentColor: Color? = nil, disabledContainerColor: Color? = nil,
                     disabledContentColor: Color? = nil, disabledSelectedContentColor: Color? = nil) -> ScrollFieldColors {
        ScrollFieldColors(containerColor: containerColor.specified ?? self.containerColor, contentColor: contentColor.specified ?? self.contentColor,
                          selectedContentColor: selectedContentColor.specified ?? self.selectedContentColor, disabledContainerColor: disabledContainerColor.specified ?? self.disabledContainerColor,
                          disabledContentColor: disabledContentColor.specified ?? self.disabledContentColor, disabledSelectedContentColor: disabledSelectedContentColor.specified ?? self.disabledSelectedContentColor)
    }
}

public enum ScrollFieldDefaults {
    public static let ScrollFieldHeight: CGFloat = 120
    static let ItemHeight: CGFloat = 52
    public static var shape: Shape { ShapeDefaults.Large }

    /// A flick rolls the wheel on until it slows down, then it rests on a number. It stops sooner than a list would. Not in Compose.
    public static func rollingFlingBehavior(_ state: ScrollFieldState) -> FlingBehavior {
        var f = PagerSnapFlingBehavior(state: state.pagerState)
        f.pagerSnapDistance = .atMost(infinitePageCount)
        f.decay = splineBasedDecay(density: 3.5)      // 3.5 times the friction: about 0.4 of the way a list goes
        return f
    }
    /// A flick goes one number further, as in Compose.
    public static func steppingFlingBehavior(_ state: ScrollFieldState) -> FlingBehavior { PagerSnapFlingBehavior(state: state.pagerState) }

    public static func colors(containerColor: Color? = nil, contentColor: Color? = nil, selectedContentColor: Color? = nil, disabledContainerColor: Color? = nil,
                              disabledContentColor: Color? = nil, disabledSelectedContentColor: Color? = nil) -> ScrollFieldColors {
        // Compose's takeOrElse: an unspecified colour means the default.
        let containerColor = containerColor.specified
        let contentColor = contentColor.specified
        let selectedContentColor = selectedContentColor.specified
        let disabledContainerColor = disabledContainerColor.specified
        let disabledContentColor = disabledContentColor.specified
        let disabledSelectedContentColor = disabledSelectedContentColor.specified
        let s = LocalMaterialColorScheme.current
        return ScrollFieldColors(containerColor: containerColor ?? s.surfaceContainerLowest, contentColor: contentColor ?? s.outline, selectedContentColor: selectedContentColor ?? s.onSurface,
                                 disabledContainerColor: disabledContainerColor ?? s.surfaceContainerLowest.copy(alpha: 0.38), disabledContentColor: disabledContentColor ?? s.onSurface.copy(alpha: 0.38),
                                 disabledSelectedContentColor: disabledSelectedContentColor ?? s.onSurface.copy(alpha: 0.38))
    }

    /// The usual option: two digits, larger and darker when chosen.
    public static func Item(index: Int, selected: Bool, enabled: Bool = true, colors: ScrollFieldColors? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [index, selected, enabled, colors as Any]) {
            let colors = colors ?? ScrollFieldDefaults.colors()
            let target = enabled ? (selected ? colors.selectedContentColor : colors.contentColor) : (selected ? colors.disabledSelectedContentColor : colors.disabledContentColor)
            let fraction = animateFloatAsState(selected ? 1 : 0, animationSpec: MotionSchemeKeyTokens.fastSpatial, file: file, line: line, column: column)
            let color = animateColorAsState(target, animationSpec: MotionSchemeKeyTokens.fastSpatial, file: file, line: line, column: column)
            let type = LocalMaterialTypography.current
            Text(index.toLocalString(minDigits: 2), style: lerp(type.displayMedium, type.displayLargeEmphasized, min(max(fraction, 0), 1)), color: color, file: file, line: line, column: column)
        }
    }
}
#endif
