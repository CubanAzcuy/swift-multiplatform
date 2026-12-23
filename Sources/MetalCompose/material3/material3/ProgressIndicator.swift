/*
 * Copyright 2022 The Android Open Source Project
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
// Modified for MetalCompose: translated to Swift. Here so far: the circular indicators.
#if os(Android)
import ComposeFoundation
import MetalComposeRuntime

/// A circle that fills up to `progress` (0 to 1), read while drawing.
public func CircularProgressIndicator(progress: @escaping () -> Float, modifier: Modifier = .empty, color: Color? = nil,
                                      strokeWidth: CGFloat = ProgressIndicatorDefaults.CircularStrokeWidth, trackColor: Color? = nil,
                                      strokeCap: StrokeCap = .round, gapSize: CGFloat = ProgressIndicatorDefaults.CircularIndicatorTrackGapSize,
                                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let color = color ?? ProgressIndicatorDefaults.circularColor, track = trackColor ?? ProgressIndicatorDefaults.circularDeterminateTrackColor
    let coerced = { let p = progress(); return p.isNaN ? 0 : min(max(p, 0), 1) }
    Canvas(modifier.progressSemantics(coerced()).size(CircularProgressIndicatorTokens.size), file: file, line: line, column: column) { d in
        let sweep = CGFloat(coerced()) * 360, gap = gapSweep(d.size, strokeWidth, strokeCap, gapSize)
        let stroke = Stroke(width: strokeWidth, cap: strokeCap)
        drawCircularIndicator(d, 270 + sweep + min(sweep, gap), 360 - sweep - min(sweep, gap) * 2, track, strokeWidth, stroke)
        drawCircularIndicator(d, 270, sweep, color, strokeWidth, stroke)
    }
}

/// A circle that turns while something of unknown length goes on.
public func CircularProgressIndicator(modifier: Modifier = .empty, color: Color? = nil,
                                      strokeWidth: CGFloat = ProgressIndicatorDefaults.CircularStrokeWidth, trackColor: Color? = nil,
                                      strokeCap: StrokeCap = .round, gapSize: CGFloat = ProgressIndicatorDefaults.CircularIndicatorTrackGapSize,
                                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let color = color ?? ProgressIndicatorDefaults.circularColor, track = trackColor ?? Color(0, 0, 0, 0)
    let transition = rememberInfiniteTransition()
    let globalRotation = transition.animateFloat(initialValue: 0, targetValue: 1080, animationSpec: circularIndeterminateGlobalRotationAnimationSpec)
    let additionalRotation = transition.animateFloat(initialValue: 0, targetValue: 360, animationSpec: circularIndeterminateRotationAnimationSpec)
    let progress = transition.animateFloat(initialValue: CircularIndeterminateMinProgress, targetValue: CircularIndeterminateMaxProgress,
                                           animationSpec: circularIndeterminateProgressAnimationSpec)
    Canvas(modifier.progressSemantics().size(CircularProgressIndicatorTokens.size), file: file, line: line, column: column) { d in
        let sweep = CGFloat(progress.value) * 360, gap = gapSweep(d.size, strokeWidth, strokeCap, gapSize)
        let stroke = Stroke(width: strokeWidth, cap: strokeCap)
        d.rotate(CGFloat(globalRotation.value + additionalRotation.value)) {
            if track.a > 0 { drawCircularIndicator(d, sweep + min(sweep, gap), 360 - sweep - min(sweep, gap) * 2, track, strokeWidth, stroke) }
            drawCircularIndicator(d, 0, sweep, color, strokeWidth, stroke)
        }
    }
}

private func gapSweep(_ size: CGSize, _ strokeWidth: CGFloat, _ cap: StrokeCap, _ gapSize: CGFloat) -> CGFloat {
    let gap = cap == .butt || size.height > size.width ? gapSize : gapSize + strokeWidth
    return gap / (.pi * size.width) * 360
}

private func drawCircularIndicator(_ d: DrawScope, _ startAngle: CGFloat, _ sweep: CGFloat, _ color: Color, _ width: CGFloat, _ stroke: DrawStyle) {
    // The rectangle's edges line up with the middle of the stroke.
    let offset = width / 2, side = d.size.width - 2 * offset
    d.drawArc(color, startAngle: startAngle, sweepAngle: sweep, useCenter: false, topLeft: CGPoint(x: offset, y: offset),
              size: CGSize(width: side, height: side), style: stroke)
}

public enum ProgressIndicatorDefaults {
    public static let CircularStrokeWidth = CircularProgressIndicatorTokens.activeThickness
    public static let CircularIndicatorTrackGapSize = CircularProgressIndicatorTokens.trackActiveSpace
    public static var circularColor: Color { LocalMaterialColorScheme.current.primary }
    public static var circularDeterminateTrackColor: Color { LocalMaterialColorScheme.current.secondaryContainer }
}

private let CircularIndeterminateMinProgress: Float = 0.1
private let CircularIndeterminateMaxProgress: Float = 0.87
private let circularIndeterminateGlobalRotationAnimationSpec = AnimationSpec.infiniteRepeatable(.tween(durationMillis: 6000, easing: LinearEasing))
/// A quarter turn in 300 ms, then a rest until the next 1500 ms.
private let circularIndeterminateRotationAnimationSpec = AnimationSpec.infiniteRepeatable(keyframes(durationMillis: 6000) {
    $0.at(300, 90, easing: Easing(0.05, 0.7, 0.1, 1)); $0.at(1500, 90); $0.at(1800, 180); $0.at(3000, 180)
    $0.at(3300, 270); $0.at(4500, 270); $0.at(4800, 360); $0.at(6000, 360)
})
private let circularIndeterminateProgressAnimationSpec = AnimationSpec.infiniteRepeatable(keyframes(durationMillis: 6000) {
    $0.at(3000, CircularIndeterminateMaxProgress, easing: Easing(0.2, 0, 0, 1)); $0.at(6000, CircularIndeterminateMinProgress)
})
#endif
