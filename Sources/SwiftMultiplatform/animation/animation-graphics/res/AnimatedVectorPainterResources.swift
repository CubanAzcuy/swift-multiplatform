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
// Modified for SwiftMultiplatform: translated to Swift, for every platform.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// Plays the vector's animation when `atEnd` turns true, and plays it back when it turns false.
public func rememberAnimatedVectorPainter(_ animatedImageVector: AnimatedImageVector, atEnd: Bool, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Painter {
    let v = animatedImageVector, i = v.imageVector
    return rememberVectorPainter(defaultWidth: i.defaultWidth, defaultHeight: i.defaultHeight, viewportWidth: i.viewportWidth, viewportHeight: i.viewportHeight, name: i.name,
                                 tintColor: i.tintColor ?? .unspecified, tintBlendMode: i.tintBlendMode, autoMirror: true, file: file, line: line, column: column) { _, _ in
        let transition = updateTransition(atEnd, label: i.name)
        // One that never ends goes back at once: a tween over its length would hardly move.
        let time = transition.animateFloat(transitionSpec: { s in !s.targetState && v.totalDuration >= Int(Int32.max) ? .snap() : .tween(durationMillis: v.totalDuration, easing: LinearEasing) }, label: "time") { $0 ? Float(v.totalDuration) : 0 }
        let configs = remember(ObjectIdentifier(v)) { Dictionary(grouping: v.targets, by: \.name).mapValues { StateVectorConfig($0.map(\.animator)) } }
        for c in configs.values { c.time = { Double(time.value) } }
        RenderVectorGroup(i.root, configs: configs)
    }
}
#endif
