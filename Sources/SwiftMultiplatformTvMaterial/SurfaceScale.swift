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
// Modified for SwiftMultiplatform: translated to Swift. The scale is read while drawing: a card that grows is not composed again for each frame, as Google's is.
#if os(Android) || os(Linux)
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

extension Modifier {
    __consuming func tvSurfaceScale(scale: CGFloat, interactionSource: MutableInteractionSource, file: StaticString, line: UInt, column: UInt) -> Modifier {
        let last = remember(ObjectIdentifier(interactionSource), file: file, line: line, column: column) { LastInteraction(interactionSource) }
        let now = animateFloatState(Float(scale), animationSpec: defaultScaleAnimationSpec(last.interaction), file: file, line: line, column: column)
        return graphicsLayer(file: file, line: line, column: column) { $0.scaleX = CGFloat(now.value); $0.scaleY = CGFloat(now.value) }
    }
}

/// The newest interaction, which chooses how long the scale takes. Google collects the flow into a state; whoever asks here is composed for that interaction anyway.
private final class LastInteraction: RememberObserver {
    private(set) var interaction: Interaction = FocusInteraction.Focus()
    private let source: MutableInteractionSource
    private var token: Int?
    init(_ s: MutableInteractionSource) { source = s; token = s.addObserver { [weak self] in self?.interaction = $0 } }
    private func stop() { if let t = token { source.removeObserver(t) }; token = nil }
    func onRemembered() {}
    func onForgotten() { stop() }
    func onAbandoned() { stop() }
}

private func defaultScaleAnimationSpec(_ interaction: Interaction) -> AnimationSpec {
    let duration: Int
    switch interaction {
    case is FocusInteraction.Focus: duration = SurfaceScaleTokens.focusDuration
    case is FocusInteraction.Unfocus: duration = SurfaceScaleTokens.unFocusDuration
    case is PressInteraction.Press: duration = SurfaceScaleTokens.pressedDuration
    default: duration = SurfaceScaleTokens.releaseDuration
    }
    return .tween(durationMillis: duration, easing: SurfaceScaleTokens.enterEasing)
}
#endif
