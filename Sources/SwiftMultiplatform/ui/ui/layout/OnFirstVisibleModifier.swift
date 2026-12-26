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
// Modified for SwiftMultiplatform: translated to Swift, on the node of onVisibilityChanged.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Calls `callback` once, when the element first comes into view. In a lazy list that is again each time the item comes back.
    @available(*, deprecated, message: "Use onVisibilityChanged and remember yourself whether it was visible before.")
    __consuming func onFirstVisible(minDurationMs: Int = 0, minFractionVisible: Float = 1, viewportBounds: LayoutBoundsHolder? = nil,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, _ callback: @escaping () -> Void) -> Modifier {
        then(OnFirstVisibleElement(duration: minDurationMs, fraction: minFractionVisible, viewport: viewportBounds, callback: memoLambda(file, line, column, callback)))
    }
}

private struct OnFirstVisibleElement: ModifierNodeElement {
    let duration: Int, fraction: Float, viewport: LayoutBoundsHolder?, callback: Lambda<() -> Void>
    static func == (a: Self, b: Self) -> Bool { a.duration == b.duration && a.fraction == b.fraction && a.viewport === b.viewport && a.callback == b.callback }
    func create() -> OnFirstVisibleNode { OnFirstVisibleNode(self) }
    func update(_ node: OnFirstVisibleNode) { node.change(to: self) }
}
private final class OnFirstVisibleNode: DelegatingNode {
    private var element: OnFirstVisibleElement, watch: ModifierNode?, told = false
    init(_ e: OnFirstVisibleElement) { element = e; super.init(); start() }
    private func start() {
        watch = delegate(onVisibilityChangedNode(minDurationMs: element.duration, minFractionVisible: element.fraction, viewportBounds: element.viewport) { [unowned self] in
            guard $0, !told else { return }
            told = true
            element.callback.fn()
            if let w = watch { watch = nil; undelegate(w) }      // told: no more watching (Compose unregisters)
        })
    }
    func change(to e: OnFirstVisibleElement) {
        let same = e.duration == element.duration && e.fraction == element.fraction && e.viewport === element.viewport
        element = e
        if !same, !told { if let w = watch { undelegate(w) }; start() }
    }
    override func onReset() { super.onReset(); told = false; if watch == nil { start() } }
}
#endif
