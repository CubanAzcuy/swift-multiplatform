/*
 * Copyright 2021 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift: a struct.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's FontLoadingStrategy: how a font of a FontFamily is loaded.
public struct FontLoadingStrategy: Hashable, CustomStringConvertible {
    public let value: Int
    private init(_ value: Int) { self.value = value }
    /// Loaded while the text is laid out (the default): the first frame has it.
    public static let Blocking = FontLoadingStrategy(0)
    /// Loaded while the text is laid out if it can be; else the next font of the family is used.
    public static let OptionalLocal = FontLoadingStrategy(1)
    /// Loaded apart; the text shows the fallback until it arrives and is then laid out again.
    public static let Async = FontLoadingStrategy(2)
    public var description: String {
        self == .Blocking ? "Blocking" : self == .OptionalLocal ? "Optional" : "Async"
    }
}
#endif
