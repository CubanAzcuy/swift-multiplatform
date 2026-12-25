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
// Modified for SwiftMultiplatform: translated to Swift. What each kind of lazy layout answers is in LazyListHost, which is all of them.
#if canImport(UIKit) || os(Android) || os(Linux)

protocol LazyLayoutBeyondBoundsState {
    var itemCount: Int { get }
    var hasVisibleItems: Bool { get }
    var firstPlacedIndex: Int { get }
    var lastPlacedIndex: Int { get }
    func itemsPerViewport() -> Int
}
#endif
