#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#endif
#if canImport(UIKit) || os(Android) || os(Linux)
import SwiftMultiplatformRuntime
import SwiftMultiplatform
#if os(Android) || os(Linux)
import SwiftMultiplatformMaterial3
#else
import SwiftMultiplatformCupertino
#endif

/// Colours for glass over a picture. `average` is the picture's own colour, which the glass takes on a little.
public struct GlassColors: Equatable {
    public var isDark: Bool, average: Color
    public init(isDark: Bool = true, average: Color = Color(0xFF1E1F23)) { self.isDark = isDark; self.average = average }
    /// Text on glass.
    public var onGlass: Color { Color(1, 1, 1) }
    /// Text straight on the picture.
    public var onBackground: Color { isDark ? Color(1, 1, 1) : Color(0, 0, 0) }
    /// Lightens a dark picture and darkens a light one.
    public func tint(_ alpha: Float) -> Color { mix(isDark ? 1 : 0, 0.8, alpha) }
    /// Darker, for glass that holds text: white stays readable on any picture.
    public func shade(_ alpha: Float) -> Color { mix(0, 0.5, alpha) }
    private func mix(_ to: Float, _ t: Float, _ alpha: Float) -> Color { Color(average.r + (to - average.r) * t, average.g + (to - average.g) * t, average.b + (to - average.b) * t, alpha) }
}
public let LocalGlassColors = staticCompositionLocalOf { GlassColors() }

/// How a finger or the focus shows on glass.
func glassIndication() -> any Indication {
    #if os(Android) || os(Linux)
    ripple(color: Color(1, 1, 1))
    #else
    HighlightIndication()
    #endif
}

enum GlassText {
    static func style(_ size: CGFloat, _ weight: FontWeight = .normal, _ color: Color) -> TextStyle {
        var s = TextStyle(color: color, fontSize: .sp(size), fontWeight: weight)
        s.spSize = false        // a control's measured size, which Apple doesn't scale
        return s
    }
}

extension Modifier {
    /// Glass as the controls here use it: tinted and with a thin white edge. Large ones are computed at half the resolution: under the blur it doesn't show, and the edge is drawn apart.
    __consuming func controlGlass(_ state: HazeState, _ shape: Shape, _ colors: GlassColors, tint: Color, blur: CGFloat, border: Float, mode: HazePerformanceMode? = nil) -> Modifier {
        var style = (colors.isDark ? GlassStyle.regularDark : .regularLight).then { $0.shape(shape); $0.tint(tint); $0.blurRadius(blur) }
        style.inputs = .init(dark: colors.isDark, shape: shape, tint: tint, blur: blur)
        return hazeGlass(state, style: style, performanceMode: mode).border(1, Color(1, 1, 1, border), shape: shape)
    }
}
#endif
