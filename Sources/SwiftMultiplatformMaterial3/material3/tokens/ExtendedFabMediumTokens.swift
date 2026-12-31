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

enum ExtendedFabMediumTokens {
    static var containerHeight: CGFloat { 80 }
    static func containerShape(_ s: MaterialShapes) -> Shape { s.fromToken(.cornerLargeIncreased) }
    static var iconLabelSpace: CGFloat { 16 }
    static var iconSize: CGFloat { 28 }
    static var leadingSpace: CGFloat { 26 }
    static var trailingSpace: CGFloat { 26 }
}
#endif
