import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformLab

/// Many AVPlayers in a lazy grid: only the cells on screen play, and scrolling through 60 cells
/// goes on with the players there are instead of making new ones.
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
            let created = VideoGridPool.created - createdBefore
            print("video grid: \(initial) at first, \(created) created")
            XCTAssertLessThanOrEqual(created, initial + 12, "cells keep their player when they are reused")
        }
        XCTAssertEqual(VideoGridPool.live.value, before, "disposing the screen releases every player")
    }
}
