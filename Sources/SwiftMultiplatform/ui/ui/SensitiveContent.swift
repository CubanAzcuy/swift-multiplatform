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
// Modified for SwiftMultiplatform: translated to Swift. Android 15 and later hide the window from screen sharing; Apple has no such request, so there it does nothing.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Hides the window's content from screen sharing and recording while this element shows something private: Android 15 and later.
    __consuming func sensitiveContent(_ isContentSensitive: Bool = true) -> Modifier { then(SensitiveNodeElement(isContentSensitive: isContentSensitive)) }
}

private struct SensitiveNodeElement: ModifierNodeElement {
    let isContentSensitive: Bool
    func create() -> SensitiveContentNode { SensitiveContentNode(isContentSensitive) }
    func update(_ node: SensitiveContentNode) { node.isContentSensitive = isContentSensitive }
}

private final class SensitiveContentNode: ModifierNode {
    var isContentSensitive: Bool { didSet { if isAttached { count(isContentSensitive) } } }
    private var isCounted = false
    private weak var view: ComposeView?
    init(_ sensitive: Bool) { isContentSensitive = sensitive }
    private func count(_ on: Bool) {
        guard on != isCounted else { return }
        isCounted = on
        view?.sensitiveComponentCount += on ? 1 : -1
    }
    override func onAttach() { view = owner?.rootOwner as? ComposeView; count(isContentSensitive) }
    override func onDetach() { count(false) }
}
#endif
