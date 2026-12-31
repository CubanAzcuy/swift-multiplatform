/*
 * Copyright 2020 The Android Open Source Project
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
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A line around a component: its width and what it is painted with.
public struct BorderStroke: Equatable {
    public var width: CGFloat, brush: Brush
    public init(_ width: CGFloat, _ brush: Brush) { self.width = width; self.brush = brush }
    public init(_ width: CGFloat, _ color: Color) { self.init(width, .solid(color)) }
    public func copy(width: CGFloat? = nil, brush: Brush? = nil) -> BorderStroke { BorderStroke(width ?? self.width, brush ?? self.brush) }

    /// The component's own border: what a `border` parameter has unless the app gives one. `nil` is no border, as in Compose.
    public static let unspecified = BorderStroke(-1, Color.clear)
    var isUnspecified: Bool { width < 0 }
}

extension Optional where Wrapped == BorderStroke {
    package func orDefault(_ own: @autoclosure () -> BorderStroke?) -> BorderStroke? { self?.isUnspecified == true ? own() : self }
}
#endif
