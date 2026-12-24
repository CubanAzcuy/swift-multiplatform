/*
 * Copyright 2019 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. Apple's unspecified default is the color scheme's tint.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

public struct TextSelectionColors: Equatable {
    public var handleColor: Color, backgroundColor: Color
    public init(handleColor: Color, backgroundColor: Color) { self.handleColor = handleColor; self.backgroundColor = backgroundColor }
}

#if os(Android) || os(Linux)
private let DefaultSelectionColor = Color(0xFF4286F4)
private let DefaultTextSelectionColors = TextSelectionColors(handleColor: DefaultSelectionColor, backgroundColor: DefaultSelectionColor.copy(alpha: 0.4))
#else
private let DefaultTextSelectionColors = TextSelectionColors(handleColor: .unspecified, backgroundColor: .unspecified)
#endif

public let LocalTextSelectionColors = compositionLocalOf { DefaultTextSelectionColors }
#endif
