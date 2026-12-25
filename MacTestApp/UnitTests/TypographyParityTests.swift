import XCTest
import CoreText
@testable import SwiftMultiplatform

/// T15 typography parity: Dynamic Type size, weight, lineHeight and tracking for all 11 iOS text styles
/// across content size categories, against `UIFont.preferredFont(forTextStyle:compatibleWith:)` and
/// UILabel's own line metrics; plus the no-TimesNewRomanPSMT fallback guarantee for system designs,
/// italic and OpenType features.
@MainActor
final class TypographyParityTests: XCTestCase {

    static let styles: [(UIFont.TextStyle, WritableKeyPath<Typography, TextStyle>)] = [
        (.largeTitle, \.largeTitle), (.title1, \.title1), (.title2, \.title2), (.title3, \.title3),
        (.headline, \.headline), (.body, \.body), (.callout, \.callout), (.subheadline, \.subheadline),
        (.footnote, \.footnote), (.caption1, \.caption1), (.caption2, \.caption2),
    ]
    static let categories: [UIContentSizeCategory] = [.extraSmall, .large, .extraExtraExtraLarge, .accessibilityExtraLarge]

    override func setUp() {
        super.setUp()
        TextLayouter.shared.clear()
    }

    private func traits(_ category: UIContentSizeCategory) -> UITraitCollection {
        UITraitCollection(preferredContentSizeCategory: category)
    }

    // MARK: 1. pointSize + weight + line height across all styles and size categories

    func testPointSizeAndWeightMatchPreferredFonts() {
        for category in Self.categories {
            let traits = traits(category)
            let typography = Typography.resolve(traits)
            for (style, keyPath) in Self.styles {
                let ui = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits)
                let ours = typography[keyPath: keyPath]
                XCTAssertEqual(ours.size, ui.pointSize, accuracy: 0.01,
                               "\(style.rawValue) pointSize at \(category.rawValue)")
                let dict = ui.fontDescriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any]
                let weight = (dict?[.weight] as? CGFloat) ?? 0
                XCTAssertEqual(ours.role.weight.weight, Typography.fontWeight(fromTrait: weight).weight,
                               "\(style.rawValue) weight at \(category.rawValue)")
                // Unspecified lineHeight lets TextLayouter use CoreText's exact ascent+descent+leading per line,
                // while Typography.nativeLineHeight reports UIKit's exact pitch.
                XCTAssertEqual(Typography.nativeLineHeight(for: style, compatibleWith: traits),
                               ui.lineHeight + ui.leading, accuracy: 0.01,
                               "\(style.rawValue) lineHeight at \(category.rawValue)")
            }
        }
    }

    /// `headline` is semibold (UIFont.Weight trait 0.30 → 600) at every size category.
    func testHeadlineIsSemibold() {
        for category in Self.categories {
            let typography = Typography.resolve(traits(category))
            #if targetEnvironment(macCatalyst)
            let weight = 700        // the Mac's headline is bold
            #else
            let weight = 600
            #endif
            XCTAssertEqual(typography.headline.role.weight.weight, weight, "headline weight at \(category.rawValue)")
        }
    }

    // MARK: 2. Layout height parity vs UILabel (single- and multi-line)

    func testSingleLineHeightMatchesUILabel() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("the Mac look has text styles of its own (Mac.text)")
        #endif
        for category in Self.categories {
            let traits = traits(category)
            let typography = Typography.resolve(traits)
            for (style, keyPath) in Self.styles {
                let ui = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits)
                let label = UILabel()
                label.font = ui
                label.numberOfLines = 1
                label.text = "Hxg ty"
                let native = label.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)).height

                let r = TextLayouter.shared.layout(TextLayoutInput(
                    text: AnnotatedString("Hxg ty"), style: typography[keyPath: keyPath],
                    maxLines: 1, softWrap: false, overflow: .clip,
                    constraints: Constraints(minW: 0, maxW: .infinity, minH: 0, maxH: .infinity)))
                XCTAssertEqual(r.paragraphSize.height, native, accuracy: 1,
                               "\(style.rawValue) single-line height at \(category.rawValue)")
            }
        }
    }

    func testMultiLineHeightMatchesUILabel() {
        let text = "The quick brown fox jumps over the lazy dog while typography metrics stay honest."
        for category in Self.categories {
            let traits = traits(category)
            let typography = Typography.resolve(traits)
            for (style, keyPath) in Self.styles {
                let ui = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits)
                let label = UILabel()
                label.font = ui
                label.numberOfLines = 3
                label.text = text
                let native = label.sizeThatFits(CGSize(width: 220, height: CGFloat.greatestFiniteMagnitude)).height

                let r = TextLayouter.shared.layout(TextLayoutInput(
                    text: AnnotatedString(text), style: typography[keyPath: keyPath],
                    maxLines: 3, softWrap: true, overflow: .clip,
                    constraints: Constraints(minW: 0, maxW: 220, minH: 0, maxH: .infinity)))
                // UILabel adds ~1.3 pt inter-line font leading per wrapped line break while single-line height
                // omits trailing leading; CoreText CTLine ascent+descent+leading stays within ~1.8 pt/line (<=5.5 pt across 3 lines).
                XCTAssertEqual(r.paragraphSize.height, native, accuracy: 5.5,
                               "\(style.rawValue) 3-line height at \(category.rawValue)")
            }
        }
    }

    // MARK: 3. Tracking parity: our single-line width matches the native attributed measurement

    func testSingleLineWidthMatchesNative() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("the Mac look has text styles of its own (Mac.text)")
        #endif
        for category in [UIContentSizeCategory.large, .extraExtraExtraLarge] {
            let traits = traits(category)
            let typography = Typography.resolve(traits)
            for (style, keyPath) in Self.styles {
                let ui = UIFont.preferredFont(forTextStyle: style, compatibleWith: traits)
                let native = (NSAttributedString(string: "Hxg ty Sample", attributes: [.font: ui]).size()).width

                let r = TextLayouter.shared.layout(TextLayoutInput(
                    text: AnnotatedString("Hxg ty Sample"), style: typography[keyPath: keyPath],
                    maxLines: 1, softWrap: false, overflow: .clip,
                    constraints: Constraints(minW: 0, maxW: .infinity, minH: 0, maxH: .infinity)))
                XCTAssertEqual(r.paragraphSize.width, native, accuracy: 1,
                               "\(style.rawValue) single-line width at \(category.rawValue)")
            }
        }
    }

    // MARK: 4. No TimesNewRomanPSMT fallback for system designs, italic and OpenType features

    func testSystemFontsNeverFallBackToTimesNewRoman() {
        FontResolver.shared.reset()
        let cases: [(String, CTFont)] = [
            ("default", FontResolver.shared.font(size: 17, weight: .normal, italic: false, family: .Default, features: nil)),
            ("italic", FontResolver.shared.font(size: 17, weight: .normal, italic: true, family: .Default, features: nil)),
            ("rounded", FontResolver.shared.font(size: 17, weight: .normal, italic: false, family: .Rounded, features: nil)),
            ("serif", FontResolver.shared.font(size: 17, weight: .normal, italic: false, family: .Serif, features: nil)),
            ("monospaced", FontResolver.shared.font(size: 17, weight: .normal, italic: false, family: .Monospace, features: nil)),
            ("tnum", FontResolver.shared.font(size: 17, weight: .normal, italic: false, family: .Default, features: "tnum")),
        ]
        for (name, ct) in cases {
            let ps = CTFontCopyPostScriptName(ct) as String
            XCTAssertFalse(ps.contains("TimesNewRoman"), "\(name) fell back to TimesNewRomanPSMT: \(ps)")
            XCTAssertTrue(ps.contains("SF") || ps.contains("NewYork") || ps.contains("Menlo") || ps.contains("AppleSystemUIFont"),
                          "\(name) is not a system face: \(ps)")
        }
        FontResolver.shared.reset()
    }

    /// OpenType features must survive the clone (CTFontCreateCopyWithAttributes keeps the private name).
    func testOpenTypeFeaturesSurviveFontClone() {
        FontResolver.shared.reset()
        defer { FontResolver.shared.reset() }
        let plain = FontResolver.shared.font(size: 17, weight: .normal, italic: false, family: .Default, features: nil)
        let tnum = FontResolver.shared.font(size: 17, weight: .normal, italic: false, family: .Default, features: "tnum")
        let plainPS = CTFontCopyPostScriptName(plain) as String
        let tnumPS = CTFontCopyPostScriptName(tnum) as String
        // Same family, cloned in place (no descriptor re-resolution → no dot-name console warning).
        XCTAssertFalse(tnumPS.contains("TimesNewRoman"))
        XCTAssertEqual(plainPS.contains("SF"), tnumPS.contains("SF"))
        // What the feature does: every digit takes the same room.
        func width(_ text: String, _ font: CTFont) -> CGFloat {
            CGFloat(CTLineGetTypographicBounds(CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font as UIFont])), nil, nil, nil))
        }
        XCTAssertEqual(width("1111111111", tnum), width("0000000000", tnum), accuracy: 0.1)
        XCTAssertNotEqual(width("1111111111", plain), width("0000000000", plain))
    }
}
