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
// Modified for SwiftMultiplatform: converted to Swift by script, values unchanged.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

enum SplitButtonLargeTokens {
    static var betweenSpace: CGFloat { 2 }
    static var containerHeight: CGFloat { 96 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var innerCornerCornerSize: CGFloat { 8 }
    static var innerHoveredCornerCornerSize: CGFloat { 20 }
    static var innerPressedCornerCornerSize: CGFloat { 20 }
    static var leadingButtonLeadingSpace: CGFloat { 48 }
    static var leadingButtonTrailingSpace: CGFloat { 48 }
    static var trailingIconSize: CGFloat { 38 }
    static var trailingInnerSelectedCornerCornerSizePercent: Float { 50 }
    static var trailingButtonLeadingSpace: CGFloat { 29 }
    static var trailingButtonTrailingSpace: CGFloat { 29 }
}
#endif
