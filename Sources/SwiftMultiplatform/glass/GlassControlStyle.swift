#if !os(WASI)
#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif

/// Which version of a glass control is drawn: made for a finger, or for an Apple TV's focus. An Android TV app passes `.tv`:
/// the build can't tell it from a phone.
public enum GlassControlStyle: Equatable, Sendable {
    case touch, tv
    #if os(tvOS)
    public static let platform = GlassControlStyle.tv
    #else
    public static let platform = GlassControlStyle.touch
    #endif
}

/// The numbers of the TV version. The times are those of `TV` in cupertino/TVControls.swift, measured on tvOS 26.
enum GlassTVMetrics {
    /// What has the focus is this much larger. To be measured against tvOS 26.
    static let lift: CGFloat = 1.1
    /// A wide control grows no more than this in all, or it would leave the screen. To be measured against tvOS 26.
    static let maxGrowth: CGFloat = 48
    /// How much of the lift a press takes back, as the TV's cards.
    static let pressSink: CGFloat = 0.6
    /// The lean after the finger comes from `TV.tiltDegrees`; this is how far a drawn pill moves after it. To be measured against tvOS 26.
    static let parallax: CGFloat = 3
    /// The shadow under what has the focus. To be measured against tvOS 26.
    static let elevation: CGFloat = 16, shadowAlpha: Float = 0.5
    /// The light on it. To be measured against tvOS 26.
    static let shine: Float = 0.12, edge: Float = 0.22
    static let gainMillis = 125, loseMillis = 330, pressMillis = 90, releaseMillis = 140

    /// `focus` and `press` are 0...1, `width` the control's.
    static func scale(focus: CGFloat, press: CGFloat, width: CGFloat) -> CGFloat {
        1 + min(lift - 1, maxGrowth / max(1, width)) * focus * (1 - pressSink * press)
    }
    static func elevation(focus: CGFloat) -> CGFloat { elevation * max(0, min(1, focus)) }
}

/// The values of a `GlassSlider`.
enum GlassSliderSteps {
    static func snapped(_ v: Float, in range: ClosedRange<Float>, step: Float?) -> Float {
        let v = min(max(v, range.lowerBound), range.upperBound)
        guard let step, step > 0 else { return v }
        return min(range.lowerBound + ((v - range.lowerBound) / step).rounded() * step, range.upperBound)
    }
    /// One press of left or right: by `step`, without one by a twentieth of the range. Right to left, left is more.
    static func moved(_ v: Float, left: Bool, rtl: Bool, in range: ClosedRange<Float>, step: Float?) -> Float {
        let by = step ?? (range.upperBound - range.lowerBound) / 20
        return snapped(v + (left != rtl ? -by : by), in: range, step: step)
    }
}

/// The pill of a TV's tabs at `p`, counted in tabs: between two of them it has a size between theirs.
func glassTVPill(at p: CGFloat, tabs: [Int: CGRect], count: Int) -> CGRect? {
    guard count > 0 else { return nil }
    let q = max(0, min(CGFloat(count - 1), p)), i = Int(q), t = q - CGFloat(i)
    guard let a = tabs[i], let b = tabs[min(i + 1, count - 1)] else { return nil }
    return CGRect(x: a.minX + (b.minX - a.minX) * t, y: a.minY, width: a.width + (b.width - a.width) * t, height: a.height)
}
#endif
