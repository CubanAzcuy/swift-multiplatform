import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Dialogs, alerts, covers, sidebars and tabs as filmed beside SwiftUI.
@MainActor
final class DialogMotionTests: XCTestCase {
    private func pane(_ t: ComposeUiTest, _ title: String) throws -> CGRect {
        try t.onNode(SemanticsMatcher(title) { $0.config.paneTitle == title }).getBoundsInRoot()
    }
    private func settle(_ t: ComposeUiTest) throws { for _ in 0..<10 { t.mainClock.advanceTimeBy(100); try t.waitForIdle() } }

    func testADialogWithASourceIsAPopoverPointingAtIt() throws {
        let open = mutableStateOf(true), done = Ref([String]()), wide = Ref(false)
        try runComposeUiTest(size: CGSize(width: 393, height: 852)) { t in
            try t.setContent {
                wide.value = Pad.isWide
                Box(Modifier.fillMaxSize().padding(start: 156, top: 400)) {
                    ConfirmationDialog("Title", isPresented: open, actions: [AlertAction("One") { done.value.append("one") },
                                                                             .cancel { done.value.append("cancel") }]) {
                        Box(Modifier.size(80, 40)) {}
                    }
                }
            }
            try self.settle(t)
            let p = try self.pane(t, "Popover")
            XCTAssertEqual(p.width, wide.value ? 288 : 240, accuracy: 0.5)
            XCTAssertEqual(p.maxY, 400 - 13, accuracy: 0.5, "the arrow touches the source")
            XCTAssertThrowsError(try t.onNodeWithText("Cancel", useUnmergedTree: true).fetchSemanticsNode(), "no cancel button")
            try t.onRoot().performTouchInput { $0.click(CGPoint(x: 20, y: 800)) }; try self.settle(t)
            XCTAssertFalse(open.value); XCTAssertEqual(done.value, ["cancel"], "a tap outside is the cancel action")
            open.value = true; try self.settle(t)
            try t.onNodeWithText("One", useUnmergedTree: true).performClick(); try self.settle(t)
            XCTAssertEqual(done.value, ["cancel", "one"]); XCTAssertFalse(open.value)
        }
    }

    /// What is left of an exit after `ms`.
    private func gone(_ show: @escaping (MutableState<Bool>) -> Void, text: String? = nil, after ms: Int64) throws -> Bool {
        let open = mutableStateOf(true), there = Ref(false)
        try runComposeUiTest(size: CGSize(width: 393, height: 852)) { t in
            try t.setContent { show(open) }
            try self.settle(t)
            t.mainClock.autoAdvance = false
            open.value = false
            t.mainClock.advanceTimeBy(ms)
            there.value = (try? (text.map { t.onNodeWithText($0) } ?? t.onNodeWithTag("in")).fetchSemanticsNode()) != nil
        }
        return !there.value
    }

    func testAnAlertLeavesAfterItsFadeAndNotAtOnce() throws {
        let alert: (MutableState<Bool>) -> Void = { open in Alert("T", isPresented: open, message: "gone soon", actions: [.cancel()]) }
        XCTAssertFalse(try gone(alert, text: "gone soon", after: 60))
        XCTAssertTrue(try gone(alert, text: "gone soon", after: 800))
    }

    func testACoverLeavesInHalfASecond() throws {
        let cover: (MutableState<Bool>) -> Void = { open in FullScreenCover(isPresented: open) { Box(Modifier.size(10, 10).testTag("in")) {} } }
        // A critically damped spring of stiffness 333 to a threshold of 0.001 ends near 505 ms.
        XCTAssertFalse(try gone(cover, after: 400))
        XCTAssertTrue(try gone(cover, after: 650))
    }

    /// The rightmost dark pixel (points) of the tab bar's band: the last tab's icon and title, which a tap elsewhere doesn't change.
    private func lastInk(_ image: UIImage) -> CGFloat {
        let cg = image.cgImage!, w = cg.width, h = cg.height
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let c = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        let k = CGFloat(w) / 393
        for x in stride(from: w - 1, through: w / 2, by: -1) {
            for y in Int(786 * k)..<Int(836 * k) where Int(px[(y * w + x) * 4]) + Int(px[(y * w + x) * 4 + 1]) < 140 { return CGFloat(x) / k }
        }
        return 0
    }

    func testTappingATabSwellsTheBarAndReturns() throws {
        try runComposeUiTest(size: CGSize(width: 393, height: 852)) { t in
            try t.setContent {
                TabView { for n in ["One", "Two", "Three", "Four"] { Tab(n, systemImage: "gearshape") { Text(n) } } }
            }
            try self.settle(t)
            let rest = self.lastInk(try t.onRoot().captureToImage())
            t.mainClock.autoAdvance = false
            try t.onAllNodes(hasContentDescription("Two").and(SemanticsMatcher("a tab") { $0.config.selected != nil })).onFirst().performClick()
            var widest: CGFloat = 0
            for _ in 0..<12 { t.mainClock.advanceTimeByFrame(); widest = max(widest, self.lastInk(try t.onRoot().captureToImage())) }
            // The last tab is 141 pt from the middle of the bar: 3.5 % of that.
            XCTAssertEqual(widest - rest, 4.9, accuracy: 1.5)
            t.mainClock.autoAdvance = true; try self.settle(t)
            XCTAssertEqual(self.lastInk(try t.onRoot().captureToImage()), rest, accuracy: 0.6)
        }
    }
}
