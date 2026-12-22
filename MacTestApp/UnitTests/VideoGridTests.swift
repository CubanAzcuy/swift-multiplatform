import XCTest
@testable import MetalCompose
@testable import MetalComposeLab

/// Many AVPlayers in a lazy grid: cells own a player only while composed, so scrolling through 60 cells
/// keeps the live count near what is on screen and releases the rest.
@MainActor
final class VideoGridTests: XCTestCase {
    func testPlayersAreReleasedWhenCellsScrollAway() throws {
        let before = VideoGridPool.live.value
        let createdBefore = VideoGridPool.created
        try runComposeUiTest(size: CGSize(width: 820, height: 1180)) { t in
            try t.setContent { VideoGridScreen() }
            let initial = VideoGridPool.live.value - before
            XCTAssertGreaterThan(initial, 0, "visible cells have players")
            for _ in 0..<12 {
                try t.onNodeWithTag("grid").performTouchInput { $0.swipeUp(durationMillis: 120) }
                try t.waitForIdle()
            }
            try t.onNodeWithTag("cell-0").assertDoesNotExist()
            let live = VideoGridPool.live.value - before
            XCTAssertLessThanOrEqual(live, initial + 6, "players for off-screen cells are released (live \(live), initial \(initial))")
            XCTAssertGreaterThan(VideoGridPool.created - createdBefore, initial, "scrolling created players for new cells")
        }
        XCTAssertEqual(VideoGridPool.live.value, before, "disposing the screen releases every player")
    }
}
