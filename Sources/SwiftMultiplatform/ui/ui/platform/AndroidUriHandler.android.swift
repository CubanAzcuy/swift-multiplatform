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

// Modified for SwiftMultiplatform: translated to Swift. A link nothing can open is logged; Swift has no exception to throw for it.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

struct AndroidUriHandler: UriHandler, Equatable {
    weak var view: ComposeView?
    static func == (a: Self, b: Self) -> Bool { a.view === b.view }        // the root provides a new one each pass: unequal, everything below would run
    func openUri(_ uri: String) { view?.openUri(uri) }
}
#endif
