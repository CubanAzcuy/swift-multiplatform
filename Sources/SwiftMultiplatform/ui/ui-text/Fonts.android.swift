#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

// Text strategy (glyph atlas, CTTypesetter shaping):
//  - CoreText shaping, CoreGraphics rasterization into 1 B/px `.r8Unorm` atlas pages
//  - shelf packing, rows zeroed lazily so untouched atlas area never becomes dirty memory
//  - integer-pixel glyph origins + 2-phase (Retina) / 4-phase (1x) subpixel variants
//  - two-generation shaped-line cache (bounded, no per-entry LRU bookkeeping)
//  - soft page cap -> recycle all pages; old pages retired for 0.35 s so in-flight GPU work stays valid
//  - pages marked `.volatile` while idle so the OS can reclaim them
// Differences: iOS gray-8 raster context (ink on white, inverted to coverage); colour glyphs (emoji) are RGBA
// bitmaps drawn as images (`colorGlyph`) instead of RGBA atlas pages.


/// Compose's FontWeight (100...900).
public struct FontWeight: Hashable, Comparable {
    public let weight: Int
    public init(_ weight: Int) {
        precondition((1...1000).contains(weight), "Font weight can be in range [1, 1000]. Current value: \(weight)")
        self.weight = weight
    }
    public static func < (a: FontWeight, b: FontWeight) -> Bool { a.weight < b.weight }

    public static let thin = FontWeight(100)
    public static let extraLight = FontWeight(200)
    public static let light = FontWeight(300)
    public static let normal = FontWeight(400)
    public static let medium = FontWeight(500)
    public static let semiBold = FontWeight(600)
    public static let bold = FontWeight(700)
    public static let extraBold = FontWeight(800)
    public static let black = FontWeight(900)
    // UIFont names
    public static let ultraLight = extraLight
    public static let regular = normal
    public static let semibold = semiBold
    public static let heavy = extraBold

    /// One step heavier (Settings > Accessibility > Bold Text).
    var bolder: FontWeight { FontWeight(min(weight + 200, 900)) }
}

/// System font design (SF Pro, New York, SF Pro Rounded, SF Mono). Compose's FontFamily for system fonts.
public enum FontDesign: Hashable {
    case `default`, serif, rounded, monospaced
}

/// Font selection: weight, italic and design. The old cases remain as static members
/// (`.regular`, `.medium`, `.semibold`, `.mono`).
public struct FontRole: Hashable {
    public var weight: FontWeight
    public var italic: Bool
    public var design: FontDesign
    public init(weight: FontWeight = .normal, italic: Bool = false, design: FontDesign = .default) {
        self.weight = weight; self.italic = italic; self.design = design
    }

    public static let regular = FontRole()
    public static let medium = FontRole(weight: .medium)
    public static let semibold = FontRole(weight: .semiBold)
    public static let bold = FontRole(weight: .bold)
    public static let mono = FontRole(design: .monospaced)

    public func with(weight: FontWeight? = nil, italic: Bool? = nil, design: FontDesign? = nil) -> FontRole {
        FontRole(weight: weight ?? self.weight, italic: italic ?? self.italic, design: design ?? self.design)
    }
}
#endif
