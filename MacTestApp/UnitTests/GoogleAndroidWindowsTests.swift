import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// What of Android's popups, dialogs and EmojiCompat can be checked without a phone: the public types.
/// The windows themselves and the drawn emoji are looked at on one (TestApp's GoogleWindowsScreen).
final class GoogleAndroidWindowsTests: XCTestCase {
    func testEmojiSupportMatchNames() {
        XCTAssertEqual(EmojiSupportMatch.Default.description, "EmojiSupportMatch.Default")
        XCTAssertEqual(EmojiSupportMatch.None.description, "EmojiSupportMatch.None")
        XCTAssertEqual(EmojiSupportMatch.All.description, "EmojiSupportMatch.All")
        XCTAssertEqual(PlatformParagraphStyle().emojiSupportMatch, .Default)
        XCTAssertEqual(PlatformTextStyle(includeFontPadding: true).paragraphStyle?.emojiSupportMatch, .Default)
    }

    // Savers.kt: the platform style's emoji support match comes back with the text.
    func testEmojiSupportMatchIsSaved() throws {
        for match in [EmojiSupportMatch.Default, .None, .All] {
            let platform = PlatformTextStyle(emojiSupportMatch: match)
            let text = AnnotatedString("a", paragraphStyles: [AnnotatedString.Range(ParagraphStyle(platformStyle: platform), start: 0, end: 1)])
            let saved = try XCTUnwrap(AnnotatedString.Saver.save(text))
            XCTAssertEqual(AnnotatedString.Saver.restore(saved)?.paragraphStyles.first?.item.platformStyle, platform)
        }
    }

    func testEmojiSupportMatchMerges() {
        let style = TextStyle(platformStyle: PlatformTextStyle(emojiSupportMatch: .All))
        XCTAssertEqual(TextStyle().merge(style).platformStyle?.paragraphStyle?.emojiSupportMatch, .All)
        XCTAssertEqual(style.merge(TextStyle()).platformStyle?.paragraphStyle?.emojiSupportMatch, .All)
    }
}
