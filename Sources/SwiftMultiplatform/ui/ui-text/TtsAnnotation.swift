/*
 * Copyright 2020 The Android Open Source Project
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

/// Compose's TtsAnnotation: how a part of a text is to be spoken.
public enum TtsAnnotation: Hashable {
    case verbatim(String)
    /// What is said sign by sign.
    public var verbatim: String { switch self { case .verbatim(let s): return s } }
}

/// Compose's VerbatimTtsAnnotation: spoken letter by letter.
public func VerbatimTtsAnnotation(_ verbatim: String) -> TtsAnnotation { .verbatim(verbatim) }
#endif
