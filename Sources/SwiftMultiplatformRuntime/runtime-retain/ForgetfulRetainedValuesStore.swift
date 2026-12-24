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
// Modified for SwiftMultiplatform: translated to Swift; an object is a class with one instance, `shared`.

/// Keeps nothing: `retain` then does what `remember` does. The store unless another is provided.
public final class ForgetfulRetainedValuesStore: RetainedValuesStore {
    public static let shared = ForgetfulRetainedValuesStore()
    private init() {}
    public func onContentEnteredComposition() {}
    public func onContentExitComposition() {}
    public func consumeExitedValueOrDefault(key: AnyHashable, defaultValue: Any?) -> Any? { defaultValue }
    public func saveExitingValue(key: AnyHashable, value: Any?) { (value as? RetainObserver)?.onRetired() }
}
