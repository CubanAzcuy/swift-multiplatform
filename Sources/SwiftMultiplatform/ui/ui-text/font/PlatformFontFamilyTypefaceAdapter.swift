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
// Modified for SwiftMultiplatform: translated to Swift; the platform's families are drawn by their design, so only a description is answered.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

struct PlatformFontFamilyTypefaceAdapter {
    func resolve(_ typefaceRequest: TypefaceRequest) -> TypefaceResult {
        if case .loaded(let typeface)? = typefaceRequest.fontFamily?.kind { return TypefaceResult.Immutable(typeface) }
        return TypefaceResult.Immutable(Typeface(fontFamily: typefaceRequest.fontFamily))
    }
}
#endif
