#if canImport(UIKit) && DEBUG && !targetEnvironment(macCatalyst)
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// A phone's search with a scope bar and with suggestions, as SwiftUI's on iOS 26.5.
@MainActor
final class SearchDockTests: XCTestCase {
    func testScopesShowOnceTypedAndSuggestionsTakeThePage() throws {
        let text = mutableStateOf("")
        for suggests in [false, true] {
            text.value = ""
            try runComposeUiTest(size: CGSize(width: 402, height: 874)) { t in
                try t.setContent {
                    NavigationStack {
                        NavigationTitle("Mail")
                        if suggests { Searchable(text: text.binding, suggestions: { Text("Photos") }) }
                        else { Searchable(text: text.binding, scopes: (["All", "Unread"], .constant(0))) }
                        List { ListRow(title: "First") }
                    }
                }
                try t.waitForIdle()
                try t.onNodeWithText("Photos").assertDoesNotExist()
                try t.onNodeWithText("Unread").assertDoesNotExist()
                try t.onNodeWithContentDescription("Search").performClick()
                try t.waitForIdle()
                try t.onNodeWithText("Unread").assertDoesNotExist()
                if suggests {
                    XCTAssertLessThan(try t.onNodeWithText("Photos").getBoundsInRoot().minY, 150, "at the top of the page")
                    return
                }
                text.value = "Fi"
                try t.waitForIdle()
                XCTAssertLessThan(try t.onNodeWithText("Unread").getBoundsInRoot().midY, 120, "under the status bar")
            }
        }
    }
}
#endif
