#if DEBUG && !targetEnvironment(macCatalyst)
import SwiftUI
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

private final class Lines { var widths: [CGFloat] = [] }
@available(iOS 18, *)
private struct Collect: SwiftUI.TextRenderer {
    let out: Lines
    func draw(layout: SwiftUI.Text.Layout, in ctx: inout SwiftUI.GraphicsContext) { out.widths = layout.map { $0.typographicBounds.width } }
}

/// Text wraps where SwiftUI's does (iOS 26.5), which leaves no lone word on a last line when it can help it.
@MainActor
final class LineBreakTests: XCTestCase {
    private static let sentences = [
        "The quick brown fox jumps over the lazy dog.", "Turn on notifications to know when your order is ready.",
        "Your changes have been saved to this device only.", "We could not reach the server. Check your connection and try again.",
        "This action cannot be undone, so think before you go on.", "Allow the app to use your location while you are using it?",
        "Photos you delete stay in Recently Deleted for 30 days.", "Sign in to keep your lists in step across all of your devices.",
        "A new version is available with faster search and fewer bugs.", "Nothing here yet. Tap the plus button to add your first item.",
        "Low Power Mode may pause some background work until you charge.", "Enter the six digit code we sent to the number ending in 42.",
        "Share your progress with friends and see how far they got.", "Storage is almost full. Remove a few downloads to make room.",
        "The meeting was moved to Thursday at half past nine in room B.", "Please read the terms carefully before you agree to them.",
        "Weather data is provided by a third party and may be late.", "Face ID is used to unlock your private notes and nothing else.",
        "You are all caught up, there is nothing new to see today.", "Choose a password that you have not used anywhere else.",
        "Swipe left on a row to delete it or swipe right to pin it.", "If you cancel now you keep access until the end of the month.",
    ]

    func testBreaksAsSwiftUI() throws {
        guard #available(iOS 18, *) else { throw XCTSkip("needs TextRenderer") }
        let widths = Array(stride(from: 110, through: 370, by: 13))
        var theirs: [(String, Int, [CGFloat])] = []
        for s in Self.sentences {
            for w in widths {
                let lines = Lines()
                _ = ImageRenderer(content: SwiftUI.Text(s).font(.system(size: 17)).textRenderer(Collect(out: lines))
                    .frame(width: CGFloat(w), alignment: .leading).fixedSize(horizontal: false, vertical: true)).cgImage
                if lines.widths.count > 1 { theirs.append((s, w, lines.widths)) }
            }
        }
        var ours: [Int: TextLayoutResult] = [:]
        try runComposeUiTest(size: CGSize(width: 402, height: 800)) { t in
            try t.setContent {
                // Laid out in pieces: hundreds of texts in one column would be slow to compose.
                Box {
                    for (i, c) in theirs.enumerated() {
                        key(i) { Text(c.0, modifier: Modifier.width(CGFloat(c.1)), style: TextStyle(size: 17), onTextLayout: { ours[i] = $0 }) }
                    }
                }
            }
            try t.waitForIdle()
        }
        var same = 0, lone = 0, loneSame = 0
        for (i, c) in theirs.enumerated() {
            guard let r = ours[i], r.lineCount == c.2.count else { continue }
            let match = (0..<r.lineCount).allSatisfy { abs(r.getLineRight($0) - r.getLineLeft($0) - c.2[$0]) <= 5 }
            if match { same += 1 }
            // The cases greedy wrapping gets wrong end in a lone word: they must be right too.
            if (c.2.last ?? 0) > 50 { continue }
            lone += 1; if match { loneSame += 1 }
        }
        XCTAssertGreaterThanOrEqual(theirs.count, 200)
        XCTAssertGreaterThanOrEqual(Double(same) / Double(theirs.count), 0.98, "\(same) of \(theirs.count)")
        XCTAssertGreaterThanOrEqual(Double(loneSame) / Double(max(1, lone)), 0.9, "\(loneSame) of \(lone) short last lines")
        print("BREAKS \(same) of \(theirs.count), short last lines \(loneSame) of \(lone)")
    }

    /// An explicit LineBreak keeps Compose's behaviour.
    func testExplicitLineBreakIsGreedy() throws {
        var plain = 0, simple = 0
        let s = "The quick brown fox jumps over the lazy dog."
        try runComposeUiTest(size: CGSize(width: 402, height: 800)) { t in
            try t.setContent {
                var style = LocalTypography.current.body
                Column {
                    Text(s, modifier: Modifier.width(318), style: style, onTextLayout: { plain = $0.getLineEnd(0) })
                    style.paragraph.lineBreak = .simple
                    Text(s, modifier: Modifier.width(318), style: style, onTextLayout: { simple = $0.getLineEnd(0) })
                }
            }
            try t.waitForIdle()
        }
        XCTAssertLessThan(plain, simple, "the default gives the last line a second word")
    }
}
#endif
