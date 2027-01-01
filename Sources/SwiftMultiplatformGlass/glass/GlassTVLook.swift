#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform
#if canImport(UIKit)
import SwiftMultiplatformCupertino
#endif

// The TV version of the glass controls: what has the focus grows, casts a shadow, shines and, on an Apple TV, leans after the finger.

/// The focus and press of one control, animated; read while drawing.
struct GlassFocus {
    let grow: any ComposeState<Float>, press: any ComposeState<Float>
    let width: Ref<CGFloat>
}

func rememberGlassFocus(_ focused: Bool, _ pressed: Bool, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> GlassFocus {
    let easing = CubicBezierEasing(0.25, 0.1, 0.25, 1)
    let gain = AnimationSpec.tween(durationMillis: GlassTVMetrics.gainMillis, easing: easing), lose = AnimationSpec.tween(durationMillis: GlassTVMetrics.loseMillis, easing: EaseInOut)
    let down = AnimationSpec.tween(durationMillis: GlassTVMetrics.pressMillis, easing: easing), up = AnimationSpec.tween(durationMillis: GlassTVMetrics.releaseMillis, easing: easing)
    return GlassFocus(grow: animateValueAsState(Float(focused ? 1 : 0), converter: .float, animationSpec: focused ? gain : lose, file: file, line: line, column: column &+ 31),
                      press: animateValueAsState(Float(pressed ? 1 : 0), converter: .float, animationSpec: pressed ? down : up, file: file, line: line, column: column &+ 32),
                      width: remember(file: file, line: line, column: column &+ 33) { Ref(CGFloat(1)) })
}

/// Where the finger rests on the remote, -1…1 from the middle. Only an Apple TV's remote says.
private func glassTilt() -> CGPoint {
    #if canImport(UIKit)
    return TV.tilt.value
    #else
    return .zero
    #endif
}

private func glassTiltDegrees() -> CGFloat {
    #if canImport(UIKit)
    return TV.tiltDegrees
    #else
    return 0
    #endif
}

extension Modifier {
    /// Lifts the control with the focus: larger, leaning, with a shadow under it. Without `shadow` for what lies on a pill that has one.
    __consuming func glassTVLift(_ f: GlassFocus, shape: Shape, alpha: CGFloat = 1, shadow: Bool = true, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        onSizeChanged(file: file, line: line, column: column) { f.width.value = $0.width }
            .graphicsLayer(file: file, line: line, column: column) { layer in
                let g = CGFloat(f.grow.value), k = GlassTVMetrics.scale(focus: g, press: CGFloat(f.press.value), width: f.width.value)
                layer.scaleX = k; layer.scaleY = k; layer.alpha = alpha
                guard g > 0 else { return }
                let t = glassTilt(), most = glassTiltDegrees()
                layer.rotationX = -t.y * most * g; layer.rotationY = t.x * most * g
                guard shadow else { return }
                let dark = Color(0, 0, 0, GlassTVMetrics.shadowAlpha)
                layer.shape = shape; layer.shadowElevation = GlassTVMetrics.elevation(focus: g); layer.ambientShadowColor = dark; layer.spotShadowColor = dark
            }
    }
    /// The light on it, which moves with the finger, and its bright edge. `radius`: of the corners.
    __consuming func glassTVShine(_ f: GlassFocus, radius: CGFloat, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> Modifier {
        drawWithContent(file: file, line: line, column: column) { s in
            s.drawContent()
            let g = f.grow.value
            guard g > 0 else { return }
            let t = glassTilt(), r = min(radius, s.size.height / 2)
            s.drawRoundRect(.radialGradient([Color(1, 1, 1, GlassTVMetrics.shine * g), Color(1, 1, 1, 0)], center: CGPoint(x: (0.4 + 0.3 * t.x) * s.size.width, y: (-0.15 + 0.3 * t.y) * s.size.height), radius: s.size.width * 0.42),
                            size: s.size, cornerRadius: r)
            s.drawInnerStroke(Color(1, 1, 1, GlassTVMetrics.edge * g), topLeft: CGPoint(x: 1, y: 1), size: CGSize(width: s.size.width - 2, height: s.size.height - 2), cornerRadius: r, width: 2)
        }
    }
}
#endif
