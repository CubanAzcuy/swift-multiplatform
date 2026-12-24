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
// Modified for SwiftMultiplatform: translated to Swift. A drawable goes by its name.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

public extension ImageVector {
    /// The vector drawable of this name in the app's `res/drawable` folders; an empty one, and a line in the log, when there is none.
    static func vectorResource(_ name: String, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> ImageVector {
        rememberResource(name, file: file, line: line, column: column).vector ?? Builder(name: name, defaultWidth: 0, defaultHeight: 0, viewportWidth: 1, viewportHeight: 1).build()
    }
}
#endif
