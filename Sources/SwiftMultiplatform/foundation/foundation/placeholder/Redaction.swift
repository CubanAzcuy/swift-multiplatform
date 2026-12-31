#if canImport(UIKit)
import UIKit
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

/// SwiftUI's `RedactionReasons`.
public struct RedactionReasons: OptionSet, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    /// Bars for every line of text and boxes for every symbol, in their own color at 16 %.
    public static let placeholder = RedactionReasons(rawValue: 1)
}
public let LocalRedactionReasons = compositionLocalOf { RedactionReasons() }

/// SwiftUI's `.redacted(reason:)`: `content` as it will stand, before it is there. `Redacted(reason: [])` is `.unredacted()`.
public func Redacted(reason: RedactionReasons, content: () -> Void) {
    CompositionLocalProvider(LocalRedactionReasons.provides(reason), content: content)
}

package enum Redaction {
    package static let alpha: Float = 0.16
    /// A bar from the baseline up to the capitals, as wide as the line.
    package static func bars(_ s: DrawScope, _ t: TextLayoutResult?, _ color: Color) {
        guard let t else { return }
        let cap = t.layoutInput.style.size * 0.7046, c = color.copy(alpha: color.alpha * alpha)
        for i in 0..<t.lineCount where t.getLineWidth(i) > 0 {
            s.drawRoundRect(c, topLeft: CGPoint(x: t.getLineLeft(i), y: t.getLineBaseline(i) - cap), size: CGSize(width: t.getLineWidth(i), height: cap), cornerRadius: 2)
        }
    }
}
package final class TextLayoutBox { package var layout: TextLayoutResult?; package init() {} }
#endif
