#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// Compose material3 `Icon`: a painter tinted with the content color, 24 pt when it has no intrinsic size.

public func Icon(painter: Painter, contentDescription: String?, modifier: Modifier = .empty,
                 tint: Color? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let color = tint ?? modifier.glassTone?.labelColor ?? LocalContentColor.current
    let filter: ColorFilter? = color.isSpecified ? .tint(color) : nil
    var m = modifier
    if let contentDescription {
        m = m.semantics(file: file, line: line, column: column) { $0.contentDescription = contentDescription; $0.role = .image }
    }
    let i = painter.intrinsicSize
    let noIntrinsic = !i.isSpecified || i.width.isInfinite || i.height.isInfinite
    if LocalRedactionReasons.current.contains(.placeholder) {      // a box instead of the picture
        let c = color.isSpecified ? color : LocalContentColor.current
        m = m.drawWithContent { s in s.drawRoundRect(c.copy(alpha: c.alpha * Redaction.alpha), topLeft: .zero, size: s.size, cornerRadius: 2) }
    }
    m = (noIntrinsic ? m.size(24) : m).paint(painter, colorFilter: filter)
    Layout(m, file: file, line: line, column: column, content: {}) { _, c in layout(c.minW, c.minH) { _ in } }
}

private extension UIImage.SymbolWeight {
    var withBoldText: UIImage.SymbolWeight {
        switch self {
        case .ultraLight: return .thin
        case .thin: return .light
        case .light: return .regular
        case .regular, .unspecified: return .medium
        case .medium: return .semibold
        case .semibold: return .bold
        case .bold: return .heavy
        default: return .black
        }
    }
}

/// `Icon(systemName: "heart.fill")`: an SF Symbol at `pointSize`, tinted with the content color.
public func Icon(systemName: String, contentDescription: String?, modifier: Modifier = .empty, pointSize: CGFloat = 20,
                 weight: UIImage.SymbolWeight = .regular, scale: UIImage.SymbolScale = .medium, tint: Color? = nil,
                 file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    // Bold Text makes symbols bolder too.
    let bold = LocalConfiguration.current.fontWeightAdjustment > 0
    let p = rememberSymbolPainter(systemName, pointSize: pointSize, weight: bold ? weight.withBoldText : weight, scale: scale, file: file, line: line, column: column)
    if LocalRedactionReasons.current.contains(.placeholder) {      // a square of the font's size
        let c = tint ?? LocalContentColor.current
        return Box(modifier.size(pointSize).drawBehind { s in s.drawRoundRect(c.copy(alpha: c.alpha * Redaction.alpha), topLeft: .zero, size: s.size, cornerRadius: 2) }) {}
    }
    Icon(painter: p, contentDescription: contentDescription, modifier: modifier, tint: tint,
         file: file, line: line, column: column)
}
#endif
