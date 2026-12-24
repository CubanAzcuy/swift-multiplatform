/*
 * Copyright 2025 The Android Open Source Project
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

/// Where values go that `retain { }` made, when their call leaves the composition.
public protocol RetainedValuesStore: AnyObject {
    /// Takes the value kept for `key`, the last one that came in, or `defaultValue`.
    func consumeExitedValueOrDefault(key: AnyHashable, defaultValue: Any?) -> Any?
    /// A value leaves the composition: keep it, or retire it.
    func saveExitingValue(key: AnyHashable, value: Any?)
    /// The content this store is provided to is composed, the frame is over.
    func onContentEnteredComposition()
    /// That content leaves, before its values do.
    func onContentExitComposition()
}
