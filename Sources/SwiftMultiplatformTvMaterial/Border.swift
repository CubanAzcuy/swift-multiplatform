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

/// A border around a component: its line, how far inside the component it lies (negative: outside), and its shape, the component's own unless given.
public struct Border: Equatable {
    public let border: BorderStroke, inset: CGFloat, shape: Shape
    public init(border: BorderStroke, inset: CGFloat = 0, shape: Shape? = nil) { self.border = border; self.inset = inset; self.shape = shape ?? ShapeTokens.BorderDefaultShape }
    public func copy(border: BorderStroke? = nil, inset: CGFloat? = nil, shape: Shape? = nil) -> Border {
        Border(border: border ?? self.border, inset: inset ?? self.inset, shape: shape ?? self.shape)
    }
    public static let None = Border(border: BorderStroke(0, Color.clear), inset: 0, shape: .rectangle)
}
#endif
