// Screenshot (golden) tests on Android (GoldenSnapshot.android.swift). They run on a phone, with TestApp/uitests-android.
#if os(Android)
import Android
import XCTest
import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformRuntime

final class GoldenSnapshotAndroidTests: XCTestCase {
    /// The sample: the card as `__goldens__/golden_card.android.png` has it.
    func testGoldenSnapshot() throws {
        try runComposeUiTest(size: CGSize(width: 240, height: 120)) { t in
            try t.setContent {
                Box(Modifier.size(160, 80).background(Color.Blue).testTag("card"))
            }
            try t.onNodeWithTag("card").assertAgainstGolden("golden_card")
        }
    }

    /// With a folder of its own, which holds nothing at first: recorded, then equal, then another colour.
    func testAChangedColourFails() throws {
        try XCTSkipIf(getenv("MC_RECORD_GOLDENS").map { String(cString: $0) } == "1", "every call records")
        // Inside the results, but not brought back: host.py takes the pictures at the top only.
        let folder = String(cString: try XCTUnwrap(getenv("MC_GOLDEN_RESULTS_DIR"))) + "/own"
        unlink(folder + "/colour.android.png")
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            let color = mutableStateOf(Color.Red)
            try t.setContent { Box(Modifier.size(40, 40).background(color.value).testTag("box")) }
            let box = t.onNodeWithTag("box")
            XCTAssertThrowsError(try box.assertAgainstGolden("colour", directory: folder)) { XCTAssertTrue("\($0)".contains("Recorded")) }
            try box.assertAgainstGolden("colour", directory: folder)
            color.value = Color.Blue
            XCTAssertThrowsError(try box.assertAgainstGolden("colour", directory: folder)) { XCTAssertTrue("\($0)".contains("pixels differ")) }
        }
    }
}
#endif
