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
// Modified for SwiftMultiplatform: converted to Swift by script, values unchanged.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform

enum NavigationRailHorizontalItemTokens {
    static var activeIndicatorHeight: CGFloat { 56 }
    static var fullWidthLeadingSpace: CGFloat { 16 }
    static var fullWidthTrailingSpace: CGFloat { 16 }
    static var iconLabelSpace: CGFloat { 8 }
    static var leadingSpace: CGFloat { 16 }
    static func labelTextFont(_ t: MaterialTypography) -> TextStyle { t.labelLarge }
}
#endif
