#if os(Android) || os(Linux)
import XCTest
@testable import SwiftMultiplatform

/// A modal sheet's window on Android is a dialog's: given a popup's, the window manager refuses it and the app stops.
@MainActor
final class SheetWindowTests: XCTestCase {
    func testAModalSheetOpensAndCloses() throws {
        let open = mutableStateOf(false)
        try runComposeUiTest(size: CGSize(width: 360, height: 640)) { t in
            try t.setContent {
                MaterialTheme {
                    Box(Modifier.empty.fillMaxSize())
                    if open.value { ModalBottomSheet(onDismissRequest: { open.value = false }) { Text("In the sheet", modifier: Modifier.empty.padding(24)) } }
                }
            }
            open.value = true
            try t.waitForIdle()
            try t.onNodeWithText("In the sheet").assertExists()
            #if os(Android)
            let view = try XCTUnwrap(t.view)
            XCTAssertNotNil(view.windowsArea, "without windows of its own this checks nothing")
            XCTAssertEqual(view.sentWindows.count, 11, "one window")
            if view.sentWindows.count == 11 { XCTAssertEqual([view.sentWindows[2], view.sentWindows[10]], [1, 2], "a dialog, of a dialog's type") }
            #endif
            open.value = false
            try t.waitForIdle()
            try t.onNodeWithText("In the sheet").assertDoesNotExist()
        }
    }
}
#endif
