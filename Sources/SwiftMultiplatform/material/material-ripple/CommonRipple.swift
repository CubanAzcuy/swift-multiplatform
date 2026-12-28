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
// Modified for SwiftMultiplatform: translated to Swift. The nodes are Ripple.android.swift's RippleNode, which draws these on Linux.
#if canImport(UIKit) || os(Android) || os(Linux)
#if canImport(UIKit)
import UIKit
#else
import SwiftMultiplatformFoundation
#endif
import SwiftMultiplatformRuntime

/// The presses of one element: the last one grows while those before it fade.
final class CommonRipples {
    private var ripples: [(press: ObjectIdentifier, animation: RippleAnimation)] = []
    var isEmpty: Bool { ripples.isEmpty }

    /// `changed` is called when the element has to be drawn again because a ripple is gone.
    func add(_ press: AnyObject, in scope: TaskScope, at position: CGPoint, radius: CGFloat, bounded: Bool, changed: @escaping () -> Void) {
        ripples.forEach { $0.animation.finish() }
        let animation = RippleAnimation(origin: bounded ? position : nil, radius: radius, bounded: bounded)
        ripples.append((ObjectIdentifier(press), animation))
        // In the element's own scope, so on the frames of its window.
        scope.launch { [weak self] in
            await animation.animate()
            self?.ripples.removeAll { $0.animation === animation }
            changed()
        }
    }
    func remove(_ press: AnyObject) { ripples.first { $0.press == ObjectIdentifier(press) }?.animation.finish() }
    func draw(_ scope: DrawScope, color: Color) { ripples.forEach { $0.animation.draw(scope, color: color) } }
    func clear() { ripples.forEach { $0.animation.finish() }; ripples.removeAll() }
}
#endif
