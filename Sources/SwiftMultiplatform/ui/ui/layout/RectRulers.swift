/*
 * Copyright 2024 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift. RectRulers is a class: RectRulers() makes one, and the companion's functions are its static ones.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Compose's RectRulers: the four sides of a rectangle as rulers.
public class RectRulers: CustomStringConvertible {
    public let left: VerticalRuler, top: HorizontalRuler, right: VerticalRuler, bottom: HorizontalRuler
    private let name: String?
    public convenience init() { self.init(nil) }
    init(_ name: String?, left: VerticalRuler = VerticalRuler(), top: HorizontalRuler = HorizontalRuler(), right: VerticalRuler = VerticalRuler(), bottom: HorizontalRuler = HorizontalRuler()) {
        self.name = name; self.left = left; self.top = top; self.right = right; self.bottom = bottom
    }
    /// What is inside all of them.
    public static func innermostOf(_ rulers: RectRulers...) -> RectRulers { innermostOf(rulers) }
    public static func innermostOf(_ rulers: [RectRulers]) -> RectRulers {
        RectRulers("innermostOf(\(rulers.map(\.description).joined(separator: ", ")))", left: .maxOf(rulers.map(\.left)), top: .maxOf(rulers.map(\.top)),
                   right: .minOf(rulers.map(\.right)), bottom: .minOf(rulers.map(\.bottom)))
    }
    /// The least that is around all of them.
    public static func outermostOf(_ rulers: RectRulers...) -> RectRulers { outermostOf(rulers) }
    public static func outermostOf(_ rulers: [RectRulers]) -> RectRulers {
        RectRulers("outermostOf(\(rulers.map(\.description).joined(separator: ", ")))", left: .minOf(rulers.map(\.left)), top: .minOf(rulers.map(\.top)),
                   right: .maxOf(rulers.map(\.right)), bottom: .maxOf(rulers.map(\.bottom)))
    }
    public var description: String { name.map { $0.contains("(") ? $0 : "RectRulers(\($0))" } ?? "RectRulers" }
}
#endif
