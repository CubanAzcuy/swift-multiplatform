#if os(Android) || os(Linux)
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// The windows that Material opens, each a real one here. The window manager refuses a dialog's type on a popup and the reverse, and the
/// app stops, which happened with every sheet.
@MainActor
final class SheetWindowTests: XCTestCase {
    /// Opens `content` over an empty page and closes it again. `dialog`: whether its window is a dialog's or a popup's.
    private func check(_ text: String, dialog: Bool = true, file: StaticString = #filePath, line: UInt = #line, content: @escaping () -> Void) throws {
        let open = mutableStateOf(false)
        try runComposeUiTest(size: CGSize(width: 360, height: 640)) { t in
            try t.setContent {
                MaterialTheme {
                    Box(Modifier.empty.fillMaxSize())
                    if open.value { content() }
                }
            }
            #if os(Android) || os(Linux)
            // The tests' view is not laid out by Android, which tells an app's view this. From here on the windows are real ones.
            let host = try XCTUnwrap(t.view), w = Int32(360 * host.scale), h = Int32(640 * host.scale)
            host.setOverlayArea(x: 0, y: 0, width: w, height: h, visibleWidth: w, visibleHeight: h, left: 0, top: 0, right: w, bottom: h)
            #endif
            open.value = true
            try t.waitForIdle()
            try t.onNodeWithText(text).assertExists()
            #if os(Android) || os(Linux)
            let view = try XCTUnwrap(t.view), words = view.sentWindows
            XCTAssertNotNil(view.windowsArea, "without windows of its own this checks nothing", file: file, line: line)
            XCTAssertEqual(words.count, 11, "one window", file: file, line: line)
            if words.count == 11 {
                XCTAssertEqual(words[2], dialog ? 1 : 0, file: file, line: line)
                // TYPE_APPLICATION, or one of the types for a window that belongs to another.
                if dialog { XCTAssertEqual(words[10], 2, file: file, line: line) } else { XCTAssertTrue((1000..<2000).contains(words[10]), "\(words[10])", file: file, line: line) }
            }
            #endif
            open.value = false
            try t.waitForIdle()
            try t.onNodeWithText(text).assertDoesNotExist()
        }
    }

    func testModalSheet() throws {
        try check("In the sheet") { ModalBottomSheet(onDismissRequest: {}) { Text("In the sheet", modifier: Modifier.empty.padding(24)) } }
    }
    func testFullScreenSearch() throws {
        try check("Results") {
            let state = rememberSearchBarState(initialValue: .Expanded)
            ExpandedFullScreenSearchBar(state: state, inputField: { Text("Field") }) { Text("Results") }
        }
    }
    func testFullScreenContainedSearch() throws {
        try check("Results") {
            let state = rememberSearchBarState(initialValue: .Expanded)
            ExpandedFullScreenContainedSearchBar(state: state, inputField: { Text("Field") }) { Text("Results") }
        }
    }
    func testModalRail() throws {
        try check("Mail") {
            let state = rememberWideNavigationRailState(initialValue: .expanded)
            ModalWideNavigationRail(state: state, hideOnCollapse: true) { Text("Mail") }
        }
    }
    func testAlert() throws {
        try check("Sure?") { AlertDialog(onDismissRequest: {}, confirmButton: { Text("Yes") }, title: { Text("Sure?") }) }
    }
    func testDatePicker() throws {
        try check("Pick") { DatePickerDialog(onDismissRequest: {}, confirmButton: { Text("Pick") }) { DatePicker(state: rememberDatePickerState()) } }
    }
    func testTimePicker() throws {
        try check("When") { TimePickerDialog(onDismissRequest: {}, confirmButton: { Text("OK") }, title: { Text("When") }) { TimePicker(state: rememberTimePickerState()) } }
    }
    func testMenu() throws {
        try check("Copy", dialog: false) { Box { DropdownMenu(expanded: true, onDismissRequest: {}) { DropdownMenuItem(text: { Text("Copy") }, onClick: {}) } } }
    }
}
#endif
