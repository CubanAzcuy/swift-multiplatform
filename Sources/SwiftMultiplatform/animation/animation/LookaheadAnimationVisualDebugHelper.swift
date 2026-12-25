/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; drawn by the overlay; with the file's CompositionLocals, config and flag.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

// androidx.compose.animation: LookaheadAnimationVisualDebugging and what it draws over a SharedTransitionLayout.
// (Compose's LookaheadAnimationVisualDebugConfig.kt, CompositionLocals.kt and IsLookaheadAnimationVisualDebuggingEnabled.kt are here too.)

/// Compose's LookaheadAnimationVisualDebugConfig.
struct LookaheadAnimationVisualDebugConfig: Equatable {
    var isEnabled = true
    var overlayColor = Color(0x34 / 255.0, 0xA8 / 255.0, 0x53 / 255.0, 0x80 / 255.0)
    var multipleMatchesColor = Color(0xEA / 255.0, 0x43 / 255.0, 0x35 / 255.0)
    var unmatchedElementColor = Color(0x9A / 255.0, 0xA0 / 255.0, 0xA6 / 255.0)
    var inactiveElementColor = Color(0, 0, 0)
    var isShowKeyLabelEnabled = false
}

let LocalLookaheadAnimationVisualDebugConfig = staticCompositionLocalOf { LookaheadAnimationVisualDebugConfig(isEnabled: false) }
/// nil: each key gets a colour of its own.
let LocalLookaheadAnimationVisualDebugColor = staticCompositionLocalOf { nil as Color? }

/// Compose's `LookaheadAnimationVisualDebugging(...) { }`: the SharedTransitionLayouts inside show their shared elements, where
/// their bounds go and along which path.
public func LookaheadAnimationVisualDebugging(
    isEnabled: Bool = true,
    overlayColor: Color = Color(0x34 / 255.0, 0xA8 / 255.0, 0x53 / 255.0, 0x80 / 255.0),
    multipleMatchesColor: Color = Color(0xEA / 255.0, 0x43 / 255.0, 0x35 / 255.0),
    unmatchedElementColor: Color = Color(0x9A / 255.0, 0xA0 / 255.0, 0xA6 / 255.0),
    inactiveElementColor: Color = Color(0, 0, 0),
    isShowKeyLabelEnabled: Bool = false,
    content: @escaping () -> Void
) {
    CompositionLocalProvider(LocalLookaheadAnimationVisualDebugConfig.provides(
        LookaheadAnimationVisualDebugConfig(isEnabled: isEnabled, overlayColor: overlayColor, multipleMatchesColor: multipleMatchesColor,
                                            unmatchedElementColor: unmatchedElementColor, inactiveElementColor: inactiveElementColor,
                                            isShowKeyLabelEnabled: isShowKeyLabelEnabled)), content: content)
}

/// Compose's `CustomizedLookaheadAnimationVisualDebugging(debugColor) { }`: one colour for the elements inside.
public func CustomizedLookaheadAnimationVisualDebugging(_ debugColor: Color, content: @escaping () -> Void) {
    CompositionLocalProvider(LocalLookaheadAnimationVisualDebugColor.provides(debugColor), content: content)
}

private nonisolated(unsafe) var colorIndex = 0
private nonisolated(unsafe) var keyToColor: [AnyHashable: Color] = [:]
private let debugColors = [
    Color(0xEA / 255.0, 0x43 / 255.0, 0x35 / 255.0), Color(0xF2 / 255.0, 0x90 / 255.0, 0x27 / 255.0),
    Color(0xD1 / 255.0, 0x48 / 255.0, 0xDB / 255.0), Color(0x42 / 255.0, 0x85 / 255.0, 0xF4 / 255.0),
    Color(0x3A / 255.0, 0xB8 / 255.0, 0xBA / 255.0),
]

/// Compose's LookaheadAnimationVisualDebugHelper. Sizes are in points; the caller gives the element's own draw scope.
final class LookaheadAnimationVisualDebugHelper {
    let config: LookaheadAnimationVisualDebugConfig
    private let textMeasurer: TextMeasurer
    init(config: LookaheadAnimationVisualDebugConfig, textMeasurer: TextMeasurer) { self.config = config; self.textMeasurer = textMeasurer }

    func chooseColor(_ key: AnyHashable) -> Color {
        if let c = keyToColor[key] { return c }
        if colorIndex >= debugColors.count { colorIndex = 0 }
        let c = debugColors[colorIndex]
        colorIndex += 1
        keyToColor[key] = c
        return c
    }

    private func label(_ scope: DrawScope, _ text: String, _ color: Color, _ background: Color, _ fontSize: TextUnit, at: CGPoint) {
        let result = textMeasurer.measure(text, style: TextStyle(color: color, fontSize: fontSize, background: background))
        scope.drawText(result, topLeft: CGPoint(x: at.x + 10, y: at.y + 10))
    }

    private func outline(_ scope: DrawScope, _ color: Color, _ strokeWidth: CGFloat, at: CGPoint = .zero, size: CGSize? = nil) {
        scope.drawRect(color, topLeft: at, size: size ?? scope.size, style: .stroke(width: strokeWidth))
    }

    func drawInactiveVisualizations(_ scope: DrawScope, _ key: AnyHashable) {
        let color = config.inactiveElementColor, width: CGFloat = 2.5
        guard color.alpha > 0 else { return }
        outline(scope, Color(1, 1, 1), width * 2)
        outline(scope, color, width)
        if config.isShowKeyLabelEnabled { label(scope, "\(key.base)", color, Color(1, 1, 1, 0.6), 18.sp, at: .zero) }
    }

    /// The element's box, the box it goes to, and the path of its centre between them.
    func drawLocalVisualizations(_ scope: DrawScope, color animationColor: Color?, current: CGRect, target: CGRect,
                                 spec: AnimationSpec, key: AnyHashable) {
        if let animationColor, animationColor.alpha == 0 { return }
        let width: CGFloat = 2.5, white = Color(1, 1, 1)
        let to = CGPoint(x: target.minX - current.minX, y: target.minY - current.minY)
        let path = centerPath(spec, current, target)
        // The path ends in the middle of the target.
        path.translate(CGPoint(x: to.x + target.width / 2 - (target.midX - current.midX),
                               y: to.y + target.height / 2 - (target.midY - current.midY)))
        let color = animationColor ?? chooseColor(key)
        if animationColor == nil {
            outline(scope, white, width * 2)
            outline(scope, white, width * 2, at: to, size: target.size)
            scope.drawPath(path, color: white, style: Stroke(width: width * 2, pathEffect: .dashPathEffect([20, 10])))
            scope.drawPath(diamond(width * 3.5, scope.size), color: white)
        }
        outline(scope, color, width)
        outline(scope, color, width, at: to, size: target.size)
        scope.drawPath(path, color: color, style: Stroke(width: width, pathEffect: .dashPathEffect([20, 10])))
        scope.drawPath(diamond(width * 3, scope.size), color: color)
        if config.isShowKeyLabelEnabled {
            label(scope, "\(key.base)", color, Color(1, 1, 1, 0.6), 18.sp, at: .zero)
            label(scope, "\(key.base)", color, Color(1, 1, 1, 0.6), 18.sp, at: to)
        }
    }

    func drawMultipleMatchesElement(_ scope: DrawScope, _ key: AnyHashable, matches: Int) {
        let width: CGFloat = 7.5, color = config.multipleMatchesColor
        outline(scope, Color(1, 1, 1), width * 2)
        outline(scope, color, width)
        if config.isShowKeyLabelEnabled {
            let count = matches > 9 ? "> 9" : "\(matches)"
            label(scope, "\(key.base): \(count)\u{FE0F}\u{20E3} matches", Color(1, 1, 1), color.copy(alpha: 0.8), 22.sp, at: .zero)
        }
    }

    func drawUnmatchedElement(_ scope: DrawScope, _ key: AnyHashable) {
        let width: CGFloat = 2.5, color = config.unmatchedElementColor
        outline(scope, Color(1, 1, 1), width * 2)
        outline(scope, color, width)
        scope.clipRect {
            let w = scope.size.width, h = scope.size.height
            var x = -h
            while x < w {
                scope.drawLine(color.copy(alpha: 0.3), start: CGPoint(x: x, y: h), end: CGPoint(x: x + h, y: 0), strokeWidth: width)
                x += width * 4
            }
        }
        if config.isShowKeyLabelEnabled {
            label(scope, "\(key.base): 0\u{FE0F}\u{20E3} matches", Color(1, 1, 1), color.copy(alpha: 0.8), 22.sp, at: .zero)
        }
    }

    /// The rainbow frame that runs around the SharedTransitionLayout while a transition is active. `time` in seconds.
    func drawGlobalVisualizations(_ scope: DrawScope, time: CFTimeInterval) {
        let size = scope.size
        let restart = CGFloat(time.truncatingRemainder(dividingBy: 1)), half = CGFloat(time.truncatingRemainder(dividingBy: 1)) * 2
        let reverse = half <= 1 ? half : 2 - half
        let center = position(alongPerimeter: (2 * size.width + 2 * size.height) * restart, size)
        let gradient = [debugColors[0], debugColors[3], Color(0x34 / 255.0, 0xA8 / 255.0, 0x53 / 255.0),
                        Color(0xFB / 255.0, 0xBC / 255.0, 0x04 / 255.0), debugColors[0]]
        scope.drawRect(Brush.radialGradient(gradient, center: center, radius: 2000 / PixelGrid.scale),
                       style: .stroke(width: 8 * reverse + 4))
    }

    private func position(alongPerimeter d: CGFloat, _ size: CGSize) -> CGPoint {
        let w = size.width, h = size.height
        if d <= w { return CGPoint(x: d, y: 0) }
        if d <= w + h { return CGPoint(x: w, y: d - w) }
        if d <= w * 2 + h { return CGPoint(x: w * 2 + h - d, y: h) }
        return CGPoint(x: 0, y: h * 2 + w * 2 - d)
    }

    private func diamond(_ r: CGFloat, _ size: CGSize) -> Path {
        let p = Path(), c = CGPoint(x: size.width / 2, y: size.height / 2)
        p.moveTo(c.x, c.y - r)
        p.lineTo(c.x + r, c.y)
        p.lineTo(c.x, c.y + r)
        p.lineTo(c.x - r, c.y)
        p.close()
        return p
    }

    /// Compose's `calculatePath`: where the centre goes, relative to where it starts.
    private func centerPath(_ spec: AnimationSpec, _ current: CGRect, _ target: CGRect) -> Path {
        let path = Path()
        path.moveTo(0, 0)
        var straight = false
        switch spec {
        case .tween, .snap: straight = true
        case .arc(.ArcLinear, _, _, _): straight = true
        default: break
        }
        if straight {
            path.lineTo(target.midX - current.midX, target.midY - current.midY)
            return path
        }
        let animation = TargetBasedAnimation(animationSpec: spec, typeConverter: .rect, initialValue: current, targetValue: target)
        let duration = animation.durationNanos, steps = 400
        for i in 0...steps {
            let time = duration - Int64(Double(duration) * Double(i) / Double(steps - 1))
            let r = animation.getValueFromNanos(max(0, time))
            if i == 0 { path.moveTo(r.midX - current.midX, r.midY - current.midY) }
            else { path.lineTo(r.midX - current.midX, r.midY - current.midY) }
        }
        return path
    }
}
#endif
