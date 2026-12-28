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
// Modified for SwiftMultiplatform: translated to Swift: the ComposeViews made while a test runs and in a window.
#if canImport(UIKit) || os(Android) || os(Linux)
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import UIKit
#endif
import SwiftMultiplatformRuntime

/// Every ComposeView made during the test besides the one `setContent` made: the finders search them too.
final class ComposeRootRegistry {
    private struct Root { weak var view: ComposeView? }
    private var roots: [Root] = []

    /// Starts listening; `setUp` readies a new view for the test's clock before it composes.
    func setUp(_ prepare: @escaping (ComposeView) -> Void) {
        ComposeView.onViewCreatedForTest = { [weak self] view in
            prepare(view)
            self?.roots.append(Root(view: view))
        }
    }
    func tearDown() {
        ComposeView.onViewCreatedForTest = nil
        roots.removeAll()
    }
    /// Those on screen (in a window), but not `own`.
    func others(than own: ComposeView) -> [ComposeView] {
        roots.compactMap(\.view).filter { $0 !== own && $0.isShownForTest }
    }
}
#endif
