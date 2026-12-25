#if canImport(UIKit)
import UIKit

// iOS: SF Symbols as Compose Painters (the native counterpart of ImageVector icons).

/// How a symbol's layers are colored (UIKit's symbol rendering modes).
public enum SymbolRenderingMode: Equatable {
    /// One color: drawn as a mask, tinted by `Icon(tint:)` / the color filter.
    case monochrome
    /// One color at layer-dependent opacities.
    case hierarchical(Color)
    /// Explicit colors per layer.
    case palette([Color])
    /// The symbol's built-in colors.
    case multicolor
}

/// Rasterizes `UIImage(systemName:)` at device scale for a point size, weight and scale.
/// `variableValue` (0...1) drives variable-color symbols (wifi, speaker.wave.3, ...).
public final class SymbolPainter: Painter {
    public let systemName: String
    public let bitmap: ImageBitmap?
    public let renderingMode: SymbolRenderingMode
    private var alpha: CGFloat = 1
    private var colorFilter: ColorFilter?

    public init(systemName: String, pointSize: CGFloat = 17, weight: UIImage.SymbolWeight = .regular,
                scale: UIImage.SymbolScale = .medium, renderingMode: SymbolRenderingMode = .monochrome,
                variableValue: Double? = nil, displayScale: CGFloat? = nil) {
        self.systemName = systemName
        self.renderingMode = renderingMode
        let density = displayScale ?? max(UITraitCollection.current.displayScale, 2)
        let key = Self.key(systemName, pointSize, weight, scale, renderingMode, variableValue, density)
        if let known = Self.drawn.object(forKey: key) { bitmap = known; super.init(); return }
        var config = UIImage.SymbolConfiguration(pointSize: pointSize, weight: weight, scale: scale)
        switch renderingMode {
        case .monochrome: break
        case .hierarchical(let c): config = config.applying(UIImage.SymbolConfiguration(hierarchicalColor: c.uiColor))
        case .palette(let cs): config = config.applying(UIImage.SymbolConfiguration(paletteColors: cs.map(\.uiColor)))
        case .multicolor: config = config.applying(UIImage.SymbolConfiguration.preferringMulticolor())
        }
        let image: UIImage?
        if let v = variableValue {
            image = UIImage(systemName: systemName, variableValue: v, configuration: config)
        } else {
            image = UIImage(systemName: systemName, withConfiguration: config)
        }
        guard var img = image else { bitmap = nil; super.init(); return }
        if case .monochrome = renderingMode { img = img.withTintColor(.white, renderingMode: .alwaysOriginal) }
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = density
        fmt.opaque = false
        let rendered = UIGraphicsImageRenderer(size: img.size, format: fmt).image { _ in img.draw(at: .zero) }
        bitmap = rendered.cgImage.map { ImageBitmap(cgImage: $0, density: fmt.scale) }
        if let bitmap { Self.drawn.setObject(bitmap, forKey: key, cost: bitmap.width * bitmap.height * 4) }
        super.init()
    }

    /// Symbols drawn so far. A page that opens again finds its icons here, and their pixels in the renderer's atlas.
    private static let drawn: NSCache<NSString, ImageBitmap> = { let c = NSCache<NSString, ImageBitmap>(); c.totalCostLimit = 8 << 20; return c }()

    private static func key(_ name: String, _ size: CGFloat, _ weight: UIImage.SymbolWeight, _ scale: UIImage.SymbolScale,
                            _ mode: SymbolRenderingMode, _ value: Double?, _ density: CGFloat) -> NSString {
        let t = UITraitCollection.current             // colours and mirrored symbols depend on it
        return "\(name)|\(size)|\(weight.rawValue)|\(scale.rawValue)|\(mode)|\(value ?? -1)|\(density)|\(t.userInterfaceStyle.rawValue)|\(t.accessibilityContrast.rawValue)|\(t.layoutDirection.rawValue)" as NSString
    }

    public override var intrinsicSize: CGSize {
        guard let b = bitmap else { return .zero }
        return CGSize(width: CGFloat(b.width) / b.density, height: CGFloat(b.height) / b.density)
    }
    public override func applyAlpha(_ alpha: CGFloat) -> Bool { self.alpha = alpha; return true }
    public override func applyColorFilter(_ colorFilter: ColorFilter?) -> Bool { self.colorFilter = colorFilter; return true }
    public override func onDraw(_ scope: DrawScope) {
        guard let b = bitmap else { return }
        scope.drawImage(b, srcOffset: .zero, srcSize: CGSize(width: b.width, height: b.height), dstOffset: .zero,
                        dstSize: scope.size, alpha: alpha, colorFilter: colorFilter, filterQuality: .medium)
    }
}

/// `rememberSymbolPainter("heart.fill", pointSize: 20)`.
public func rememberSymbolPainter(_ systemName: String, pointSize: CGFloat = 17, weight: UIImage.SymbolWeight = .regular,
                                  scale: UIImage.SymbolScale = .medium, renderingMode: SymbolRenderingMode = .monochrome,
                                  variableValue: Double? = nil,
                                  file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) -> SymbolPainter {
    let t = UITraitCollection.current      // colours and mirrored symbols are rendered for these
    return remember(systemName, pointSize, weight.rawValue, scale.rawValue, String(describing: renderingMode), variableValue,
                    t.userInterfaceStyle.rawValue, t.accessibilityContrast.rawValue, t.layoutDirection.rawValue,
                    file: file, line: line, column: column) {
        SymbolPainter(systemName: systemName, pointSize: pointSize, weight: weight, scale: scale,
                      renderingMode: renderingMode, variableValue: variableValue)
    }
}
#endif
