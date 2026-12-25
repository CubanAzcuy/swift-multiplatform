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
// Modified for SwiftMultiplatform: translated to Swift, on pointerInput. No trackpad pan and scale events yet (PointerEventType.Pan*/Scale*).
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// How many pixels of Ctrl+wheel double the zoom (power of two).
private let SCROLL_FACTOR: CGFloat = 545

/// What one notch of the wheel is in pixels: Apple's deltas are points already.
private func wheelZoomPixels(_ delta: CGFloat, height: CGFloat) -> CGFloat {
    #if os(Android)
    return delta * 64 * PixelGrid.scale                 // ViewConfiguration's scaledVerticalScrollFactor
    #elseif os(Linux)
    return LinuxGnomeConfig.calculateMouseWheelScroll(delta, bounds: height * PixelGrid.scale)
    #else
    return delta * PixelGrid.scale
    #endif
}

public extension Modifier {
    /// Compose's `transformable(state, lockRotationOnZoomPan, enabled)`: pinch zoom, pan and rotate, and Ctrl+wheel zoom.
    /// `canPan`: whether a pan by this much is taken; otherwise what is around it gets it.
    func transformable(_ state: TransformableState, canPan: @escaping (CGPoint) -> Bool = { _ in true }, lockRotationOnZoomPan: Bool = false,
                       enabled: Bool = true, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        guard enabled else { return self }
        let can = memoLambda(file, line, column, canPan)
        return pointerInput(ObjectIdentifier(state), lockRotationOnZoomPan) { scope in
            var active = false
            let stop = { if active { active = false; MainActor.assumeIsolated { state.end() } } }
            defer { stop() }
            try await scope.detectTransform(panZoomLock: lockRotationOnZoomPan, canPan: { can.fn($0) }, onEnd: stop, finalPass: true) { centroid, pan, zoom, rotation in
                MainActor.assumeIsolated {
                    if !active { active = state.begin() }
                    state.drag(centroid: centroid, zoom: zoom, pan: pan, rotation: rotation)
                }
            }
        }
        .pointerInput(ObjectIdentifier(state)) { scope in
            var active = false
            defer { if active { MainActor.assumeIsolated { state.end() } } }
            try await scope.awaitPointerEventScope { events in
                while true {
                    let e = try await events.awaitPointerEvent()
                    let delta = e.type == .scroll && e.keyboardModifiers.isCtrlPressed ? e.changes.reduce(0) { $0 + $1.scrollDelta.y } : 0
                    let zooming = delta != 0 && !e.changes.contains(where: { $0.isConsumed })
                    let height = events.size.height
                    MainActor.assumeIsolated {
                        if zooming {
                            if !active { active = state.begin() }
                            let pixels = -wheelZoomPixels(delta, height: height)
                            state.drag(centroid: e.changes[0].position, zoom: pow(2, pixels / SCROLL_FACTOR), pan: .zero, rotation: 0)
                        } else if active {
                            active = false
                            state.end()
                        }
                    }
                    if zooming { for c in e.changes { c.consume() } }
                }
            }
        }
    }
}
#endif
