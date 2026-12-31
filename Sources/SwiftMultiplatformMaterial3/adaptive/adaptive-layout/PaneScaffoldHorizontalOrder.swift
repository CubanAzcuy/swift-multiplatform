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
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatform
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif

public protocol PaneScaffoldHorizontalOrder {
    associatedtype Role: PaneScaffoldRole
    var size: Int { get }
    func indexOf(_ role: Role) -> Int
    subscript(index: Int) -> Role { get }
}

public extension PaneScaffoldHorizontalOrder {
    func forEach(_ action: (Role) -> Void) { for i in 0..<size { action(self[i]) } }
    func forEachIndexed(_ action: (Int, Role) -> Void) { for i in 0..<size { action(i, self[i]) } }
    func forEachIndexedReversed(_ action: (Int, Role) -> Void) { for i in stride(from: size - 1, through: 0, by: -1) { action(i, self[i]) } }
}
#endif
