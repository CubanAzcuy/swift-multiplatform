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
// Modified for SwiftMultiplatform: translated to Swift. A resource goes by its name.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// A colour of `res/values/colors.xml`, or with `android:name` one of the system's. A name of the app's that does not exist
/// stops here, as Compose's `Resources.NotFoundException`; a system colour this Android has not got is transparent.
public func colorResource(_ name: String) -> Color {
    if let v = androidResource("color", name).flatMap(Int32.init) { return androidColor(v) }
    if !name.hasPrefix("android:") { preconditionFailure("No colour resource named \(name)") }
    return .transparent
}
#endif
