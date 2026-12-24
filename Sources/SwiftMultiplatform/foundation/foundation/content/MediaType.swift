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
// Modified for SwiftMultiplatform: translated to Swift.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's MediaType: a kind of content, a MIME type or a pattern of them ("image/*").
public struct MediaType: Hashable, Sendable, CustomStringConvertible {
    public let representation: String
    public init(_ representation: String) { self.representation = representation }
    public static let Text = MediaType("text/*"), PlainText = MediaType("text/plain"), HtmlText = MediaType("text/html")
    public static let Image = MediaType("image/*"), All = MediaType("*/*")
    public var description: String { "MediaType(representation='\(representation)')" }
}
#endif
