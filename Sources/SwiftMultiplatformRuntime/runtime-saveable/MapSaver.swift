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
// Modified for SwiftMultiplatform: translated to Swift; saved as a dictionary, not as a list of names and values.

/// Saves a value as names with things that can be saved. An empty one saves nothing.
public func mapSaver<Original>(save: @escaping (Original) -> [String: Any], restore: @escaping ([String: Any]) -> Original?) -> Saver<Original, [String: Any]> {
    Saver(save: { let map = save($0); return map.isEmpty ? nil : map }, restore: restore)
}
