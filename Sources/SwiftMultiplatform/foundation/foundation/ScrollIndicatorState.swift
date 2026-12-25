/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift, in points. ScrollIndicator.swift is the bar of Apple's systems.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// What a scroll bar needs to know. It changes with every scrolled frame: read it where you lay out or draw, not while composing.
public protocol ScrollIndicatorState {
    /// How far the content is scrolled. A lazy list guesses it from the sizes it knows.
    var scrollOffset: CGFloat { get }
    var contentSize: CGFloat { get }
    var viewportSize: CGFloat { get }
}

private struct ScrollStateIndicator: ScrollIndicatorState, Equatable {
    let state: ScrollState
    static func == (a: Self, b: Self) -> Bool { a.state === b.state }
    var scrollOffset: CGFloat { state.reverseScrolling && state.maxValue.isFinite ? state.maxValue - state.value : state.value }
    var contentSize: CGFloat { state.maxValue.isFinite ? state.maxValue + state.viewportSize : 0 }
    var viewportSize: CGFloat { state.viewportSize }
}
private struct LazyListIndicator: ScrollIndicatorState, Equatable {
    let state: LazyListState
    static func == (a: Self, b: Self) -> Bool { a.state === b.state }
    var scrollOffset: CGFloat { _ = state.layoutInfo; return state.extent?().position ?? 0 }
    var contentSize: CGFloat { _ = state.layoutInfo; return state.extent?().content ?? 0 }
    var viewportSize: CGFloat { state.layoutInfo.singleAxisViewportSize }
}
public extension ScrollState { var scrollIndicatorState: ScrollIndicatorState { ScrollStateIndicator(state: self) } }
public extension LazyListState { var scrollIndicatorState: ScrollIndicatorState { LazyListIndicator(state: self) } }
public extension PagerState { var scrollIndicatorState: ScrollIndicatorState { listState.scrollIndicatorState } }
#endif
