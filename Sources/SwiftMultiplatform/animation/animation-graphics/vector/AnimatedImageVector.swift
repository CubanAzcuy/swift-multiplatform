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
// Modified for SwiftMultiplatform: translated to Swift. An app can make one itself, for only Android has them as resources.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// A vector whose groups and paths move, by their names, between two states: `rememberAnimatedVectorPainter` plays it.
public final class AnimatedImageVector {
    public let imageVector: ImageVector
    public let targets: [AnimatedVectorTarget]
    /// In milliseconds.
    public let totalDuration: Int
    public init(_ imageVector: ImageVector, targets: [AnimatedVectorTarget]) {
        self.imageVector = imageVector; self.targets = targets
        totalDuration = targets.map(\.animator.totalDuration).max() ?? 0
    }
}

/// What moves the group or path of this name.
public struct AnimatedVectorTarget {
    public let name: String, animator: Animator
    public init(_ name: String, _ animator: Animator) { self.name = name; self.animator = animator }
}
#endif
