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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A bar that fills up to `progress` (0 to 1), read while drawing.
public func LinearProgressIndicator(progress: @escaping () -> Float, modifier: Modifier = .empty, color: Color? = nil, trackColor: Color? = nil,
                                    strokeCap: StrokeCap = .round, gapSize: CGFloat = 4, drawStopIndicator: ((DrawScope) -> Void)? = nil,
                                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameFunction(progress), modifier, color as Any, trackColor as Any, strokeCap, gapSize, SameFunction(drawStopIndicator)]) {
        let color = color ?? ProgressIndicatorDefaults.linearColor, track = trackColor ?? ProgressIndicatorDefaults.linearTrackColor
        let coerced = { let p = progress(); return p.isNaN ? 0 : min(max(p, 0), 1) }, rtl = LocalLayoutDirection.current == .rtl
        Canvas(modifier.increaseVerticalSemanticsBounds().progressValue(coerced).size(LinearIndicatorWidth, LinearProgressIndicatorTokens.height), file: file, line: line, column: column) { d in
            let width = d.size.height, p = CGFloat(coerced()), start = p + min(p, linearGap(d.size, strokeCap, gapSize))
            if start <= 1 { drawLinearIndicator(d, start, 1, track, width, strokeCap, rtl) }
            drawLinearIndicator(d, 0, p, color, width, strokeCap, rtl)
            if let drawStopIndicator { drawStopIndicator(d) }
            else { ProgressIndicatorDefaults.drawStopIndicator(d, stopSize: ProgressIndicatorDefaults.LinearTrackStopIndicatorSize, color: color, strokeCap: strokeCap, rtl: rtl) }
        }
    }
}

/// A bar two lines run through while something of unknown length goes on.
public func LinearProgressIndicator(modifier: Modifier = .empty, color: Color? = nil, trackColor: Color? = nil, strokeCap: StrokeCap = .round, gapSize: CGFloat = 4,
                                    file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [modifier, color as Any, trackColor as Any, strokeCap, gapSize]) {
        let color = color ?? ProgressIndicatorDefaults.linearColor, track = trackColor ?? ProgressIndicatorDefaults.linearTrackColor, rtl = LocalLayoutDirection.current == .rtl
        let l = LinearIndeterminateLines(rememberInfiniteTransition())
        Canvas(modifier.increaseVerticalSemanticsBounds().progressSemantics().size(LinearIndicatorWidth, LinearProgressIndicatorTokens.height), file: file, line: line, column: column) { d in
            let width = d.size.height, gap = linearGap(d.size, strokeCap, gapSize)
            let h1 = CGFloat(l.firstHead.value), t1 = CGFloat(l.firstTail.value), h2 = CGFloat(l.secondHead.value), t2 = CGFloat(l.secondTail.value)
            func line(_ a: CGFloat, _ b: CGFloat, _ c: Color) { drawLinearIndicator(d, a, b, c, width, strokeCap, rtl) }
            if h1 < 1 - gap { line(h1 > 0 ? h1 + gap : 0, 1, track) }
            if h1 - t1 > 0 { line(h1, t1, color) }
            if t1 > gap { line(h2 > 0 ? h2 + gap : 0, t1 < 1 ? t1 - gap : 1, track) }
            if h2 - t2 > 0 { line(h2, t2, color) }
            if t2 > gap { line(0, t2 < 1 ? t2 - gap : 1, track) }
        }
    }
}

private func linearGap(_ size: CGSize, _ cap: StrokeCap, _ gap: CGFloat) -> CGFloat {
    (cap == .butt || size.height > size.width ? gap : gap + size.height) / size.width
}

private func drawLinearIndicator(_ d: DrawScope, _ start: CGFloat, _ end: CGFloat, _ color: Color, _ strokeWidth: CGFloat, _ cap: StrokeCap, _ rtl: Bool) {
    let width = d.size.width, y = d.size.height / 2
    var a = (rtl ? 1 - end : start) * width, b = (rtl ? 1 - start : end) * width
    if cap == .butt || d.size.height > width { d.drawLine(color, start: CGPoint(x: a, y: y), end: CGPoint(x: b, y: y), strokeWidth: strokeWidth); return }
    guard abs(end - start) > 0 else { return }
    a = min(max(a, strokeWidth / 2), width - strokeWidth / 2); b = min(max(b, strokeWidth / 2), width - strokeWidth / 2)
    d.drawLine(color, start: CGPoint(x: a, y: y), end: CGPoint(x: b, y: y), strokeWidth: strokeWidth, cap: cap)
}

/// Where the two lines of a bar of unknown length start and end.
struct LinearIndeterminateLines {
    let firstHead, firstTail, secondHead, secondTail: InfiniteTransitionAnimationState<Float>
    init(_ t: InfiniteTransition) {
        func run(_ delay: Int, _ duration: Int) -> InfiniteTransitionAnimationState<Float> {
            t.animateFloat(initialValue: 0, targetValue: 1, animationSpec: .infiniteRepeatable(keyframes(durationMillis: 1750) {
                $0.at(delay, 0, easing: Easing(0.3, 0, 0.8, 0.15)); $0.at(delay + duration, 1)
            }))
        }
        firstHead = run(0, 1000); firstTail = run(250, 1000); secondHead = run(650, 850); secondTail = run(900, 850)
    }
}
let LinearIndicatorWidth: CGFloat = 240

extension Modifier {
    /// The value for screen readers, read when they ask for it.
    __consuming func progressValue(_ progress: @escaping () -> Float) -> Modifier {
        semantics(mergeDescendants: true) { $0.progressBarRangeInfo = ProgressBarRangeInfo(progress(), 0...1) }
    }
}

/// A circle that fills up to `progress` (0 to 1), read while drawing.
public func CircularProgressIndicator(progress: @escaping () -> Float, modifier: Modifier = .empty, color: Color? = nil,
                                      strokeWidth: CGFloat = ProgressIndicatorDefaults.CircularStrokeWidth, trackColor: Color? = nil,
                                      strokeCap: StrokeCap = .round, gapSize: CGFloat = ProgressIndicatorDefaults.CircularIndicatorTrackGapSize,
                                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [SameFunction(progress), modifier, color as Any, strokeWidth, trackColor as Any, strokeCap, gapSize]) {
        let color = color ?? ProgressIndicatorDefaults.circularColor, track = trackColor ?? ProgressIndicatorDefaults.circularDeterminateTrackColor
        let coerced = { let p = progress(); return p.isNaN ? 0 : min(max(p, 0), 1) }
        Canvas(modifier.progressValue(coerced).size(CircularProgressIndicatorTokens.size), file: file, line: line, column: column) { d in
            let sweep = CGFloat(coerced()) * 360, gap = gapSweep(d.size, strokeWidth, strokeCap, gapSize)
            let stroke = Stroke(width: strokeWidth, cap: strokeCap)
            drawCircularIndicator(d, 270 + sweep + min(sweep, gap), 360 - sweep - min(sweep, gap) * 2, track, strokeWidth, stroke)
            drawCircularIndicator(d, 270, sweep, color, strokeWidth, stroke)
        }
    }
}

/// A circle that turns while something of unknown length goes on.
public func CircularProgressIndicator(modifier: Modifier = .empty, color: Color? = nil,
                                      strokeWidth: CGFloat = ProgressIndicatorDefaults.CircularStrokeWidth, trackColor: Color? = nil,
                                      strokeCap: StrokeCap = .round, gapSize: CGFloat = ProgressIndicatorDefaults.CircularIndicatorTrackGapSize,
                                      file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    restartable(siteKey(file, line, column), [modifier, color as Any, strokeWidth, trackColor as Any, strokeCap, gapSize]) {
        let color = color ?? ProgressIndicatorDefaults.circularColor, track = trackColor ?? ProgressIndicatorDefaults.circularIndeterminateTrackColor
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
    public static var linearColor: Color { ProgressIndicatorTokens.activeIndicatorColor(LocalMaterialColorScheme.current) }
    public static var linearTrackColor: Color { ProgressIndicatorTokens.trackColor(LocalMaterialColorScheme.current) }
    public static let LinearTrackStopIndicatorSize = LinearProgressIndicatorTokens.stopSize
    public static let LinearIndicatorTrackGapSize = LinearProgressIndicatorTokens.trackActiveSpace
    /// The dot (or square) at the end of the track.
    public static func drawStopIndicator(_ d: DrawScope, stopSize: CGFloat, color: Color, strokeCap: StrokeCap, rtl: Bool? = nil) {
        let stop = min(stopSize, d.size.height), offset = min((d.size.height - stop) / 2, 6), right = d.size.width - offset
        let x = rtl ?? (d.layoutDirection == .rtl) ? offset : right - stop
        if strokeCap == .round { d.drawCircle(color, radius: stop / 2, center: CGPoint(x: x + stop / 2, y: d.size.height / 2)) }
        else { d.drawRect(color, topLeft: CGPoint(x: x, y: (d.size.height - stop) / 2), size: CGSize(width: stop, height: stop)) }
    }
    public static let CircularStrokeWidth = CircularProgressIndicatorTokens.activeThickness
    public static let CircularIndicatorTrackGapSize = CircularProgressIndicatorTokens.trackActiveSpace
    public static var circularColor: Color { LocalMaterialColorScheme.current.primary }
    public static var circularTrackColor: Color { .clear }
    public static var circularIndeterminateTrackColor: Color { .clear }
    public static let LinearStrokeCap = StrokeCap.round, CircularDeterminateStrokeCap = StrokeCap.round, CircularIndeterminateStrokeCap = StrokeCap.round
    /// What an app animates `progress` with: `animateFloatAsState(progress, ProgressIndicatorDefaults.ProgressAnimationSpec)`.
    public static let ProgressAnimationSpec = AnimationSpec.spring(dampingRatio: Spring.DampingRatioNoBouncy, stiffness: Spring.StiffnessVeryLow, visibilityThreshold: 1.0 / 1000)
    public static var circularDeterminateTrackColor: Color { LocalMaterialColorScheme.current.secondaryContainer }
}

let CircularIndeterminateMinProgress: Float = 0.1
let CircularIndeterminateMaxProgress: Float = 0.87
let circularIndeterminateGlobalRotationAnimationSpec = AnimationSpec.infiniteRepeatable(.tween(durationMillis: 6000, easing: LinearEasing))
/// A quarter turn in 300 ms, then a rest until the next 1500 ms.
let circularIndeterminateRotationAnimationSpec = AnimationSpec.infiniteRepeatable(keyframes(durationMillis: 6000) {
    $0.at(300, 90, easing: Easing(0.05, 0.7, 0.1, 1)); $0.at(1500, 90); $0.at(1800, 180); $0.at(3000, 180)
    $0.at(3300, 270); $0.at(4500, 270); $0.at(4800, 360); $0.at(6000, 360)
})
let circularIndeterminateProgressAnimationSpec = AnimationSpec.infiniteRepeatable(keyframes(durationMillis: 6000) {
    $0.at(3000, CircularIndeterminateMaxProgress, easing: Easing(0.2, 0, 0, 1)); $0.at(6000, CircularIndeterminateMinProgress)
})
#endif
