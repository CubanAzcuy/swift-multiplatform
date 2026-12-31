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
// Modified for SwiftMultiplatform: translated to Swift. A node of its own instead of `composed`.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

extension Modifier {
    /// When something inside gets the focus, all of this comes into view.
    __consuming func bringIntoViewIfChildrenAreFocused() -> Modifier { then(BringAllIntoViewElement()) }
}
private struct BringAllIntoViewElement: ModifierNodeElement {
    func create() -> BringAllIntoViewNode { BringAllIntoViewNode() }
    func update(_ node: BringAllIntoViewNode) {}
}
private final class BringAllIntoViewNode: ModifierNode, BringIntoViewModifierNode {
    @MainActor func bringIntoView(_ childCoordinates: LayoutCoordinates, boundsProvider: @escaping () -> CGRect?) async {
        await bringIntoView { [weak self] in
            guard let self, self.isAttached else { return nil }
            return CGRect(origin: .zero, size: self.requireLayoutCoordinates().size)
        }
    }
}
#endif
