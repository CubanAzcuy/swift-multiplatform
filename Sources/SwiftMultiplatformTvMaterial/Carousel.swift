/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. What the carousel does when its page is on its way or arrived, and which key goes where, as Google's.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Large pages, one at a time, that change by themselves until the carousel has the focus.
public func Carousel(itemCount: Int, modifier: Modifier = .empty, carouselState: CarouselState? = nil, autoScrollDurationMillis: Int = CarouselDefaults.TimeToDisplayItemMillis,
                     contentTransformStartToEnd: ContentTransform? = nil, contentTransformEndToStart: ContentTransform? = nil, carouselIndicator: (() -> Void)? = nil,
                     file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping (AnimatedContentScope, Int) -> Void) {
    let own = rememberCarouselState(file: file, line: line, column: column), state = carouselState ?? own
    LaunchedEffect(ObjectIdentifier(state), itemCount, file: file, line: line, column: column) { _ in
        if itemCount != 0 { state.activeItemIndex = floorMod(state.activeItemIndex, itemCount) }
    }
    let focusState = remember(file: file, line: line, column: column) { mutableStateOf(Optional<FocusState>.none) }, autoScrolls = remember(file: file, line: line, column: column) { CarouselFlag() }
    let focusManager = LocalFocusManager.current, isLtr = LocalLayoutDirection.current == .ltr, reader = LocalAccessibilityManager.current.isVoiceOverRunning
    let outerBox = remember(file: file, line: line, column: column) { FocusRequester() }
    AutoScrollSideEffect(autoScrollDurationMillis, itemCount, state, doAutoScroll: !reader && !(focusState.value?.isFocused ?? false || focusState.value?.hasFocus ?? false), autoScrolls, file, line, column)

    let keys = CarouselKeys(state: state, outerBox: outerBox, focusManager: focusManager, itemCount: itemCount, isLtr: isLtr, focusState: focusState)
    Box(modifier.carouselSemantics(itemCount: itemCount, state: state, file, line, column).bringIntoViewIfChildrenAreFocused().focusRequester(outerBox)
        .onFocusChanged(file: file, line: line, column: column) {
            focusState.value = $0
            if $0.isFocused, autoScrolls.isActive { focusManager.moveFocus(.enter) }
        }
        .onKeyEvent(file: file, line: line, column: column) { keys.onKeyEvent($0) }
        .focusProperties(file: file, line: line, column: column) { p in
            p.onExit = { scope in if !keys.mayLeave(scope.requestedFocusDirection) { scope.cancelFocusChange() } }
        }
        .focusable(), file: file, line: line, column: column) {
        AnimatedContent(state.activeItemIndex, transitionSpec: { _ in
            state.isMovingBackward ? contentTransformEndToStart ?? CarouselDefaults.contentTransform : contentTransformStartToEnd ?? CarouselDefaults.contentTransform
        }, label: "CarouselAnimation") { scope, activeItemIndex in
            LaunchedEffect(0) { _ in
                if reader { _ = outerBox.requestFocus() }
                for await arrived in snapshotFlow({ scope.transition.currentState == scope.transition.targetState }) as SnapshotFlow<Bool> where arrived { break }
                if !autoScrolls.isActive, focusState.value?.isFocused == true {
                    _ = outerBox.requestFocus()
                    focusManager.moveFocus(.enter)
                }
            }
            // The number of items may have changed while the page was on its way.
            if itemCount > 0 { content(scope, activeItemIndex < itemCount ? activeItemIndex : 0) }
        }
        if let carouselIndicator { carouselIndicator() } else {
            CarouselDefaults.IndicatorRow(itemCount: itemCount, activeItemIndex: state.activeItemIndex, modifier: Modifier.align(.bottomEnd).padding(16))
        }
    }
}

/// Whether the pages change by themselves now. Nothing composed reads it.
private final class CarouselFlag { var isActive = false }

private func AutoScrollSideEffect(_ autoScrollDurationMillis: Int, _ itemCount: Int, _ carouselState: CarouselState, doAutoScroll: Bool, _ active: CarouselFlag, _ file: StaticString, _ line: UInt, _ column: UInt) {
    if autoScrollDurationMillis == .max || autoScrollDurationMillis < 0 { return }
    let count = rememberUpdatedState(itemCount, file: file, line: line, column: column)
    if doAutoScroll {
        LaunchedEffect(ObjectIdentifier(carouselState), file: file, line: line, column: column &+ 1) { _ in
            while !Task.isCancelled {
                do { try await delay(autoScrollDurationMillis) } catch { return }
                if carouselState.activePauseHandlesCount > 0 {
                    for await handles in snapshotFlow({ carouselState.activePauseHandlesCount }) as SnapshotFlow<Int> where handles == 0 { break }
                    if Task.isCancelled { return }
                }
                carouselState.moveToNextItem(count.value)
            }
        }
    }
    active.isActive = doAutoScroll
}

private struct CarouselKeys {
    let state: CarouselState, outerBox: FocusRequester, focusManager: FocusManager, itemCount: Int, isLtr: Bool, focusState: MutableState<FocusState?>

    func mayLeave(_ direction: FocusDirection) -> Bool {
        if direction == .left { return isLtr ? state.isFirstItem() : state.isLastItem(itemCount) }
        if direction == .right { return isLtr ? state.isLastItem(itemCount) : state.isFirstItem() }
        return true
    }
    private func show(_ direction: FocusDirection) {
        if (direction == .right) == isLtr { state.moveToNextItem(itemCount) } else { state.moveToPreviousItem(itemCount) }
        _ = outerBox.requestFocus()
    }
    private func horizontal(_ e: KeyEvent, _ direction: FocusDirection) -> Bool {
        // Not for a key held down: each press shows one more page.
        if e.repeatCount > 0 { return KeyEventPropagation.StopPropagation }
        if focusState.value?.isFocused == true {
            if mayLeave(direction) { return KeyEventPropagation.ContinuePropagation }
            show(direction)
        } else if !focusManager.moveFocus(direction), focusState.value?.hasFocus == true { show(direction) }
        return KeyEventPropagation.StopPropagation
    }
    func onKeyEvent(_ e: KeyEvent) -> Bool {
        if e.type == .keyUp { return KeyEventPropagation.ContinuePropagation }
        if e.key == .Back { focusManager.moveFocus(.exit); return KeyEventPropagation.ContinuePropagation }
        if e.key == .DirectionLeft { return horizontal(e, .left) }
        if e.key == .DirectionRight { return horizontal(e, .right) }
        return KeyEventPropagation.ContinuePropagation
    }
}

public func rememberCarouselState(initialActiveItemIndex: Int = 0, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> CarouselState {
    rememberSaveable(saver: CarouselState.Saver, file: file, line: line, column: column) { CarouselState(initialActiveItemIndex: initialActiveItemIndex) }
}

/// Which page a carousel shows.
public final class CarouselState {
    private let index: MutableState<Int>, pauses = mutableStateOf(0)
    private(set) var isMovingBackward = false
    var activePauseHandlesCount: Int { get { pauses.value } set { pauses.value = newValue } }
    public internal(set) var activeItemIndex: Int { get { index.value } set { index.value = newValue } }
    public init(initialActiveItemIndex: Int = 0) { index = mutableStateOf(initialActiveItemIndex) }

    /// The page stays until the handle's `resumeAutoScroll`. Nothing happens when `itemIndex` isn't the page shown.
    public func pauseAutoScroll(itemIndex: Int) -> ScrollPauseHandle { activeItemIndex == itemIndex ? ScrollPauseHandleImpl(self) : NoOpScrollPauseHandle() }

    func isFirstItem() -> Bool { activeItemIndex == 0 }
    func isLastItem(_ itemCount: Int) -> Bool { activeItemIndex == itemCount - 1 }
    func moveToPreviousItem(_ itemCount: Int) {
        if itemCount == 0 { return }
        isMovingBackward = true
        activeItemIndex = floorMod(activeItemIndex - 1, itemCount)
    }
    func moveToNextItem(_ itemCount: Int) {
        if itemCount == 0 { return }
        isMovingBackward = false
        activeItemIndex = floorMod(activeItemIndex + 1, itemCount)
    }
    public static var Saver: SwiftMultiplatformRuntime.Saver<CarouselState, Int> {
        SwiftMultiplatformRuntime.Saver(save: { $0.activeItemIndex }, restore: { CarouselState(initialActiveItemIndex: $0) })
    }
}
private func floorMod(_ a: Int, _ n: Int) -> Int { let r = a % n; return r < 0 ? r + n : r }

public protocol ScrollPauseHandle {
    func resumeAutoScroll()
}
struct NoOpScrollPauseHandle: ScrollPauseHandle { func resumeAutoScroll() {} }
final class ScrollPauseHandleImpl: ScrollPauseHandle {
    private let carouselState: CarouselState
    private var active = true
    init(_ s: CarouselState) { carouselState = s; s.activePauseHandlesCount += 1 }
    func resumeAutoScroll() {
        guard active else { return }
        active = false
        carouselState.activePauseHandlesCount -= 1
    }
}

public enum CarouselDefaults {
    public static let TimeToDisplayItemMillis = 5000
    public static var contentTransform: ContentTransform { fadeIn(animationSpec: .tween(durationMillis: 100)).togetherWith(fadeOut(animationSpec: .tween(durationMillis: 100))) }

    /// A dot for each page.
    public static func IndicatorRow(itemCount: Int, activeItemIndex: Int, modifier: Modifier = .empty, spacing: CGFloat = 8, indicator: ((Bool) -> Void)? = nil,
                                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        Row(modifier, horizontalArrangement: .spacedBy(spacing), verticalAlignment: .center, file: file, line: line, column: column) {
            for i in 0..<itemCount {
                key(i) { if let indicator { indicator(i == activeItemIndex) } else { Box(.size(8).background(i == activeItemIndex ? .white : Color.white.copy(alpha: 0.3), shape: .circle)) {} } }
            }
        }
    }
}

private extension Modifier {
    func carouselSemantics(itemCount: Int, state: CarouselState, _ file: StaticString, _ line: UInt, _ column: UInt) -> Modifier {
        semantics(file: file, line: line, column: column) {
            $0.horizontalScrollAxisRange = ScrollAxisRange(value: { Float(state.activeItemIndex) }, maxValue: { Float(itemCount - 1) })
            $0.scrollBy { x, _ in
                if x > 0 { state.moveToNextItem(itemCount) } else if x < 0 { state.moveToPreviousItem(itemCount) }
                return x != 0
            }
            $0.collectionInfo = CollectionInfo(rowCount: 1, columnCount: itemCount)
        }
    }
}
#endif
