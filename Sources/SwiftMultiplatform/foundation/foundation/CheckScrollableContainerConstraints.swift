/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. A scroll container of our own takes its content's size without a limit instead of stopping the app; this is for an app's own containers.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Stops with an explanation when a container that scrolls along `orientation` was given no limit there, so that it could never scroll.
public func checkScrollableContainerConstraints(_ constraints: Constraints, _ orientation: Orientation) {
    let vertical = orientation == .vertical
    precondition((vertical ? constraints.maxHeight : constraints.maxWidth).isFinite, """
        \(vertical ? "Vertically" : "Horizontally") scrollable component was measured with an infinite maximum \(vertical ? "height" : "width"), \
        which is disallowed. One of the common reasons is nesting layouts like \(vertical ? "LazyColumn and Column(.verticalScroll())" : "LazyRow and Row(.horizontalScroll())"). \
        To add a header before the list of items, add it as a separate item() before the main items(). Other reasons: \
        wrapContentSize(unbounded: true) or a custom layout above the scrolling container.
        """)
}
#endif
