import UIKit
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// The keyboard and scrolling, the back button's history, subtitles, a bar that hides, find and replace, fields in alerts.
@MainActor
final class NavExtrasTests: XCTestCase {
    private let size = CGSize(width: 402, height: 800)

    private func drag(_ t: ComposeUiTest, from: CGFloat, to: CGFloat, ms: Int64 = 300) throws {
        try t.onRoot().performTouchInput { s in s.swipe(start: CGPoint(x: 200, y: from), end: CGPoint(x: 200, y: to), durationMillis: ms) }
        try t.waitForIdle()
    }

    /// UIAlertController's rule (NativeMetricsProbeTests.testAlertTexts): alone on one line a title stands in the middle, else at the start.
    func testAnAlertsTitle() throws {
        guard CupertinoMetrics.isGlass else { throw XCTSkip("iOS 26's alert") }
        for (title, message, centred) in [("Sure?", nil, true), ("Sure?", "", true), ("Sure?", "Really?", false), ("Do you want to remove this film from every one of your lists?", nil, false)] as [(String, String?, Bool)] {
            try runComposeUiTest(size: CGSize(width: 402, height: 874)) { t in
                try t.setContent { Alert(title, isPresented: mutableStateOf(true), message: message, actions: [AlertAction("Yes"), .cancel("No")]) }
                for _ in 0..<4 { t.mainClock.advanceTimeBy(400); try t.waitForIdle() }
                let r = try t.onNodeWithText(title).getUnclippedBoundsInRoot()
                if centred { XCTAssertEqual(r.midX, 201, accuracy: 1, title); XCTAssertLessThan(r.width, 100) } else { XCTAssertEqual(r.minX, 71, accuracy: 1, title) }
            }
        }
    }

    func testAlertFieldsTakeText() throws {
        let shown = mutableStateOf(true), name = mutableStateOf(""), secret = mutableStateOf("")
        var signedIn: [String] = []
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                Alert("Sign in", isPresented: shown, message: "Enter your details.", actions: [.cancel(), AlertAction("OK") { signedIn = [name.value, secret.value] }],
                      textFields: [AlertTextField("Name", text: name), AlertTextField("Password", text: secret, isSecure: true)])
            }
            try t.waitForIdle()
            try t.onNodeWithContentDescription("Name").performTextInput("Ada")
            try t.onNodeWithContentDescription("Password").performTextInput("pw")
            try t.waitForIdle()
            XCTAssertEqual([name.value, secret.value], ["Ada", "pw"])
            try t.onNodeWithText("OK").performClick(); try t.waitForIdle()
            XCTAssertEqual(signedIn, ["Ada", "pw"]); XCTAssertFalse(shown.value)
        }
    }

    func testBackHistoryGoesToAnEarlierPage() throws {
        guard CupertinoMetrics.isGlass else { throw XCTSkip("iOS 26") }
        let nav = NavigationController()
        try runComposeUiTest(size: size) { t in
            try t.setContent { NavigationStack(controller: nav) { NavigationTitle("Library", displayMode: .inline); Text("root") } }
            for title in ["Albums", "Summer", "Song"] { nav.push(animated: false) { NavigationTitle(title, displayMode: .inline); Text("in " + title) }; try t.waitForIdle() }
            try t.onNodeWithContentDescription("Summer").performTouchInput { s in s.longClick() }
            try t.waitForIdle()
            XCTAssertEqual(nav.depth, 3, "holding doesn't go back")
            let y = try ["Summer", "Albums", "Library"].map { try t.onNodeWithText($0).getBoundsInRoot().minY }
            XCTAssertEqual(y, y.sorted(), "the nearest page first")
            XCTAssertEqual(try t.onNodeWithText("Library").getBoundsInRoot().minX, 16, accuracy: 1, "at the button's own edge")
            try t.onNodeWithText("Albums").performClick(); try t.waitForIdle()
            XCTAssertEqual(nav.depth, 1); try t.onNodeWithText("in Albums").assertExists()
        }
    }

    func testSubtitleStandsUnderTheTitle() throws {
        for mode in [NavigationBarTitleDisplayMode.inline, .large] {
            try runComposeUiTest(size: size) { t in
                try t.setContent { NavigationStack { NavigationTitle("Inbox", displayMode: mode); NavigationSubtitle("Updated just now"); List { ListRow(title: "One") } } }
                try t.waitForIdle()
                let under = try t.onAllNodesWithText("Updated just now").onLast().getBoundsInRoot(), first = try t.onNodeWithText("One").getBoundsInRoot()
                XCTAssertGreaterThan(under.height, 10); XCTAssertLessThan(under.maxY, first.minY)
                if mode == .inline { XCTAssertEqual(under.midX, 201, accuracy: 1) } else { XCTAssertEqual(under.minX, 16, accuracy: 1) }
            }
        }
    }

    func testTheBarHidesOnSwipe() throws {
        try runComposeUiTest(size: size) { t in
            try t.setContent {
                NavigationStack { NavigationTitle("Feed", displayMode: .inline); NavigationBarHidesOnSwipe(); List(style: .plain) { for i in 0..<60 { ListRow(title: "Row \(i)") } } }
            }
            try t.waitForIdle()
            func bar() throws -> CGFloat { try t.onNodeWithText("Feed").getUnclippedBoundsInRoot().minY }
            let there = try bar(), row = try t.onNodeWithText("Row 5").getBoundsInRoot().minY
            try drag(t, from: 600, to: 585); XCTAssertEqual(try bar(), there, accuracy: 0.5, "a small move leaves it")
            try drag(t, from: 600, to: 300); XCTAssertLessThan(try bar(), 0)
            try drag(t, from: 300, to: 334); XCTAssertLessThan(try bar(), 0, "a small pull leaves it hidden")
            try drag(t, from: 200, to: 600); try drag(t, from: 200, to: 600)
            XCTAssertEqual(try bar(), there, accuracy: 0.5)
            XCTAssertEqual(try t.onNodeWithText("Row 5").getBoundsInRoot().minY, row, accuracy: 1, "the list rests where it began")
        }
    }

    func testFindMatches() {
        let text = "Cat, concat the cats. CAT"
        func at(_ q: String, _ o: NSString.CompareOptions = [.caseInsensitive], word: Int = 0) -> [Int] { FindMarks.matches(q, in: text, options: o, word: word).map(\.location) }
        XCTAssertEqual(at("cat"), [0, 8, 16, 22]); XCTAssertEqual(at("cat", []), [8, 16])
        XCTAssertEqual(at("cat", word: 1), [0, 16, 22]); XCTAssertEqual(at("cat", word: 2), [0, 22])
        XCTAssertEqual(at(""), []); XCTAssertEqual(at("dog"), [])
        XCTAssertEqual(FindMarks.matches("aa", in: "aaaa", options: [], word: 0).count, 2, "matches don't overlap")
    }

    func testReplaceAllIsOneChange() throws {
        let c = TextFieldController(TextFieldState(initialText: "one cat, two cats")), host = FindHostView(c, FindMarks())
        host.decorate(foundTextRange: TextRng(4, 7), document: nil, usingStyle: .found); host.decorate(foundTextRange: TextRng(4, 7), document: nil, usingStyle: .highlighted)
        XCTAssertEqual(host.marks.chosen.value, NSRange(location: 4, length: 3))
        host.replace(foundTextRange: TextRng(4, 7), document: nil, withText: "ox")
        XCTAssertEqual(c.state.text, "one ox, two cats"); XCTAssertNil(host.marks.chosen.value)
        c.state.undoState.undo(); XCTAssertEqual(c.state.text, "one cat, two cats")
    }

    func testKeyboardDismissModes() throws {
        for (mode, stays) in [(ScrollDismissesKeyboardMode.immediately, false), (.never, true)] {
            try runComposeUiTest(size: size) { t in
                let text = mutableStateOf("Some text")
                try t.setContent { Box(Modifier.fillMaxSize().scrollDismissesKeyboard(mode)) { List { TextField("Name", text: text, modifier: .testTag("f")); for i in 0..<60 { ListRow(title: "Row \(i)") } } } }
                try t.onNodeWithTag("f").performClick(); try t.waitForIdle()
                let v = t.view!
                XCTAssertEqual(v.keyboardDismissMode(at: CGPoint(x: 200, y: 500)), mode)
                v.windowInsets.imeTarget.value = 300
                v.scrollBegan(at: CGPoint(x: 200, y: 500)); try t.waitForIdle()
                XCTAssertEqual(v.textInputService.isTyping, stays, "\(mode)")
            }
        }
    }
}
