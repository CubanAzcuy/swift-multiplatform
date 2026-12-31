import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Badges, outlines, section spacing, label styles and the placeholder look.
final class ListPartsTests: XCTestCase {
    private struct Node: Identifiable { var id: String; var children: [Node]? }

    @MainActor func testOutlineOpens() throws {
        try runComposeUiTest(size: CGSize(width: 402, height: 874)) { t in
            try t.setContent { List { Section { OutlineGroup([Node(id: "Folder", children: [Node(id: "File")]), Node(id: "Leaf")], children: \.children) { Text($0.id) } } } }
            try t.waitForIdle()
            XCTAssertThrowsError(try t.onNodeWithText("File").assertExists())
            try t.onNodeWithText("Folder").performClick(); try t.waitForIdle()
            try t.onNodeWithText("File").assertExists()
        }
    }

    @MainActor func testSectionSpacing() throws {
        try runComposeUiTest(size: CGSize(width: 402, height: 874)) { t in
            var tops: [CGFloat] = Array(repeating: 0, count: 6)
            try t.setContent { List {
                for (i, s) in [ListSectionSpacing.default, .default, .compact, .compact, .custom(30), .default].enumerated() {
                    key(i) { Section(spacing: s) { Text("Row", modifier: Modifier.onGloballyPositioned { tops[i] = $0.boundsInRoot.minY }) } }
                }
            } }
            try t.waitForIdle()
            #if !targetEnvironment(macCatalyst)
            for (i, gap) in [35, 23.5, 12, 21, 30].enumerated() { XCTAssertEqual(tops[i + 1] - tops[i] - 52, gap, accuracy: 0.6, "gap \(i)") }
            #else
            throw XCTSkip("measured on iOS: the Mac spaces its sections otherwise")
            #endif
        }
    }

    @MainActor func testBadgeAndLabels() throws {
        try runComposeUiTest(size: CGSize(width: 402, height: 874)) { t in
            var width: CGFloat = 0
            try t.setContent { List { Section {
                Text("Inbox", modifier: Modifier.badge(12).onSizeChanged { width = $0.width })
                Label("Only text", systemImage: "star", labelStyle: .titleOnly); Label("Only icon", systemImage: "star", labelStyle: .iconOnly)
            } } }
            try t.waitForIdle()
            XCTAssertLessThan(width, 330, "room for the badge")
            XCTAssertEqual(try t.onNodeWithText("Inbox").fetchSemanticsNode().config.stateDescription, "12", "the badge says its number")
            try t.onNodeWithText("Only text").assertExists()
            try t.onNodeWithContentDescription("Only icon").assertExists()
        }
    }

    #if !os(tvOS) && !targetEnvironment(macCatalyst)
    @MainActor func testPasteButtonHasASize() async throws {
        let host = PasteHost()
        host.set(types: ["public.plain-text"], style: .titleAndIcon, capsule: false, tint: .systemBlue) { _ in }
        var told = CGSize.zero
        host.onSize = { told = $0 }
        let w = UIWindow(frame: CGRect(x: 0, y: 0, width: 400, height: 400)); w.isHidden = false; w.addSubview(host)
        let end = Date() + 4
        while told == .zero, Date() < end { try await Task.sleep(nanoseconds: 20_000_000) }
        XCTAssertNotNil(w.rootViewController ?? host.window, "the window is still there"); withExtendedLifetime(w) {}
        XCTAssertEqual(told, host.intrinsicContentSize)
        XCTAssertGreaterThan(host.intrinsicContentSize.width, 60); XCTAssertGreaterThan(host.intrinsicContentSize.height, 25)
    }
    #endif
}
