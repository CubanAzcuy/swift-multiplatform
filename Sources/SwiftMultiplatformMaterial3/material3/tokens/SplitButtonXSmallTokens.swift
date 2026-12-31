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

enum SplitButtonXSmallTokens {
    static var betweenSpace: CGFloat { 2 }
    static var containerHeight: CGFloat { 32 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerFull) }
    static var innerCornerCornerSize: CGFloat { 4 }
    static var innerHoveredCornerCornerSize: CGFloat { 8 }
    static var innerPressedCornerCornerSize: CGFloat { 8 }
    static var leadingButtonLeadingSpace: CGFloat { 12 }
    static var leadingButtonTrailingSpace: CGFloat { 10 }
    static var outerCornerCornerSizePercent: Float { 50 }
    static var trailingIconSize: CGFloat { 22 }
    static var trailingInnerSelectedCornerCornerSizePercent: Float { 50 }
    static var trailingButtonLeadingSpace: CGFloat { 13 }
    static var trailingButtonTrailingSpace: CGFloat { 13 }
}
#endif
