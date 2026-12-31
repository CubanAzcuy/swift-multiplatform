import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// What a form sheet on an iPad is for the views inside it.
@MainActor
final class PadFormSheetTests: XCTestCase {
    func testAFormSheetIsCompactAndAPageSheetRegular() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "the sheets of an iPad")
        for (sizing, expected) in [(PresentationSizing.automatic, UIUserInterfaceSizeClass.compact), (.fitted, .compact), (.page, .regular)] {
            let inside = Ref(UIUserInterfaceSizeClass.unspecified), nested = Ref(UIUserInterfaceSizeClass.unspecified), roomy = Ref(false), outside = Ref(UIUserInterfaceSizeClass.unspecified)
            try runComposeUiTest(size: CGSize(width: 1180, height: 820)) { t in
                try t.setContent {
                    outside.value = LocalConfiguration.current.horizontalSizeClass
                    Sheet(isPresented: mutableStateOf(true), presentationSizing: sizing) {
                        inside.value = LocalConfiguration.current.horizontalSizeClass
                        roomy.value = Pad.isRoomy
                        Sheet(isPresented: mutableStateOf(true)) {
                            nested.value = LocalConfiguration.current.horizontalSizeClass
                            Box(Modifier.size(100, 100).testTag("nested")) {}
                        }
                    }
                }
                try t.waitForIdle()
                XCTAssertEqual(outside.value, .regular)
                XCTAssertEqual(inside.value, expected, "\(sizing)")
                XCTAssertEqual(nested.value, .compact, "a sheet on a sheet")
                XCTAssertTrue(roomy.value, "20 pt margins stay")
            }
        }
    }

    func testPopoverPaddingIsNotPartOfTheAnchor() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "the sheets of an iPad")
        try runComposeUiTest(size: CGSize(width: 1180, height: 820)) { t in
            try t.setContent {
                Box(Modifier.fillMaxSize()) {
                    Popover(isPresented: mutableStateOf(true), modifier: Modifier.padding(start: 500, top: 500),
                            anchor: { Box(Modifier.size(40, 20)) {} }) { Text("Inside") }
                }
            }
            for _ in 0..<10 { t.mainClock.advanceTimeBy(100); try t.waitForIdle() }
            let pane = try t.onNode(SemanticsMatcher("Popover") { $0.config.paneTitle == "Popover" }).getBoundsInRoot()
            XCTAssertEqual(pane.maxY, 500 - 13, accuracy: 0.5, "the arrow (13 pt) touches what `anchor` draws, under the padding")
            XCTAssertEqual(pane.midX, 520, accuracy: 0.5)
        }
    }
}
