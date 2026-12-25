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
// Modified for SwiftMultiplatform: translated to Swift, in points.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A state that scrolls both ways at once.
public protocol Scrollable2DState: AnyObject {
    /// Runs `block` as the one thing that scrolls. It ends when something of the same or a higher priority starts.
    @MainActor func scroll(_ scrollPriority: MutatePriority, _ block: @escaping @MainActor (Scroll2DScope) async -> Void) async
    /// Scrolls at once, past whatever runs. Returns what was used.
    func dispatchRawDelta(_ delta: CGPoint) -> CGPoint
    var isScrollInProgress: Bool { get }
    /// Whether there is anything to scroll in the direction of `offset`.
    func canScroll(_ offset: CGPoint) -> Bool
}
public extension Scrollable2DState {
    @MainActor func scroll(_ block: @escaping @MainActor (Scroll2DScope) async -> Void) async { await scroll(.default, block) }
    /// Compose's suspending `scrollBy(value)`: returns what was used.
    @MainActor @discardableResult func scrollBy(value: CGPoint) async -> CGPoint {
        var consumed = CGPoint.zero
        await scroll { consumed = $0.scrollBy(value) }
        return consumed
    }
    /// Compose's `animateScrollBy(value, animationSpec)`: returns what was used.
    @MainActor @discardableResult func animateScrollBy(value: CGPoint, animationSpec: AnimationSpec = .spring()) async -> CGPoint {
        var previous = CGPoint.zero
        await scroll { scope in
            await animate(typeConverter: TwoWayConverter<CGPoint>.point, initialValue: CGPoint.zero, targetValue: value, animationSpec: animationSpec) { current, _ in
                let used = scope.scrollBy(CGPoint(x: current.x - previous.x, y: current.y - previous.y))
                previous = CGPoint(x: previous.x + used.x, y: previous.y + used.y)
            }
        }
        return previous
    }
    /// Compose's `stopScroll(scrollPriority)`.
    @MainActor func stopScroll(_ scrollPriority: MutatePriority = .default) async {
        await scroll(scrollPriority) { _ in }
    }
}

public protocol Scroll2DScope: AnyObject {
    /// Scrolls by `delta` and returns what was used.
    func scrollBy(_ delta: CGPoint) -> CGPoint
}

/// Compose's `Scrollable2DState { }`: the closure gets the points to scroll and returns those it used.
public final class DefaultScrollable2DState: Scrollable2DState, Scroll2DScope {
    let onDelta: LambdaBox<(CGPoint) -> CGPoint>
    private let scrollMutex = MutatorMutex(), progress = ScrollProgress()
    public convenience init(_ consumeScrollDelta: @escaping (CGPoint) -> CGPoint) { self.init(box: LambdaBox(consumeScrollDelta)) }
    init(box: LambdaBox<(CGPoint) -> CGPoint>) { onDelta = box }

    public func scrollBy(_ delta: CGPoint) -> CGPoint { delta.x.isNaN || delta.y.isNaN ? .zero : onDelta.fn(delta) }
    @MainActor public func scroll(_ scrollPriority: MutatePriority, _ block: @escaping @MainActor (Scroll2DScope) async -> Void) async {
        _ = await scrollMutex.mutate(scrollPriority) { [self] in
            // Counted: a cancelled scroll may end after the one that took over began.
            progress.begin()
            defer { progress.end() }
            await block(self)
        }
    }
    public func dispatchRawDelta(_ delta: CGPoint) -> CGPoint { onDelta.fn(delta) }
    public var isScrollInProgress: Bool { progress.state.value }
    public func canScroll(_ offset: CGPoint) -> Bool { true }
}

public func rememberScrollable2DState(file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                                      _ consumeScrollDelta: @escaping (CGPoint) -> CGPoint) -> Scrollable2DState {
    let box = memoLambda(file, line, column, consumeScrollDelta)
    return remember(file: file, line: line, column: column) { DefaultScrollable2DState(box: box) }
}
#endif
