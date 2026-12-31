/*
 * Copyright 2023 The Android Open Source Project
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
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

@usableFromInline enum Elevation {
    @usableFromInline static let Level0: CGFloat = 0
    @usableFromInline static let Level1: CGFloat = 1
    @usableFromInline static let Level2: CGFloat = 3
    @usableFromInline static let Level3: CGFloat = 6
    @usableFromInline static let Level4: CGFloat = 8
    @usableFromInline static let Level5: CGFloat = 12
}
#endif
