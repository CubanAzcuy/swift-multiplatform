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
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

struct AndroidUriHandler: UriHandler, Equatable {
    weak var view: ComposeView?
    static func == (a: Self, b: Self) -> Bool { a.view === b.view }        // the root provides a new one each pass: unequal, everything below would run
    func openUri(_ uri: String) throws {
        #if os(Linux)
        // Whether the desktop has an app for a link is known only afterwards; one without a scheme is none.
        guard Self.hasScheme(uri) else { throw UriNotOpened(uri: uri) }
        #endif
        if let view, !view.openUri(uri) { throw UriNotOpened(uri: uri) }
    }
    #if os(Linux)
    /// RFC 3986: a letter, then letters, digits, `+`, `-` and `.`, up to the colon; no spaces anywhere.
    private static func hasScheme(_ uri: String) -> Bool {
        guard let colon = uri.firstIndex(of: ":"), let first = uri.first, first.isASCII, first.isLetter, !uri.contains(where: \.isWhitespace) else { return false }
        return uri[..<colon].allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "+-.".contains($0)) }
    }
    #endif
}
#endif
