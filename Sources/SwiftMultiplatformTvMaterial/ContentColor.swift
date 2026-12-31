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
// Modified for SwiftMultiplatform: translated to Swift. LocalContentColor is the one all of Swift Multiplatform has, black unless a component says otherwise, as Google's. This file makes the rest of
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

// the library come with this module: an app for Android TV imports SwiftMultiplatformTvMaterial in place of SwiftMultiplatform, and what has the
// same name in both (Button, Surface, MaterialTheme, ...) is the television's.
@_exported import SwiftMultiplatform
@_exported import SwiftMultiplatformMaterial3
#endif
