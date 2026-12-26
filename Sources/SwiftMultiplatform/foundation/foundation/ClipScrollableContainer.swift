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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public extension Modifier {
    /// Clips a scroll container to its bounds, but leaves 30 dp beside it for the shadows of what is inside.
    __consuming func clipScrollableContainer(_ orientation: Orientation) -> Modifier {
        clip(orientation == .vertical ? verticalScrollableClipShape : horizontalScrollableClipShape)
    }
}

let MaxSupportedElevation: CGFloat = 30
private func inflated(_ dx: CGFloat, _ dy: CGFloat) -> Shape {
    GenericShape { path, size, _ in path.addRect(CGRect(x: -dx, y: -dy, width: size.width + 2 * dx, height: size.height + 2 * dy)) }
}
private let horizontalScrollableClipShape = inflated(0, MaxSupportedElevation)
private let verticalScrollableClipShape = inflated(MaxSupportedElevation, 0)
#endif
