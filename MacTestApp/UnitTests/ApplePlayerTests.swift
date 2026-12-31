import AVFoundation
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformVideo

/// SwiftMultiplatformVideo inside an app, with the app's own clip. The engine has its tests in swift-multiplatform-video.
@MainActor
final class ApplePlayerTests: XCTestCase {
    private func wait(_ what: @autoclosure () -> String, _ seconds: Double = 20, file: StaticString = #filePath, line: UInt = #line, until ok: () -> Bool) {
        let end = Date().addingTimeInterval(seconds)
        while !ok() && Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
        XCTAssertTrue(ok(), what(), file: file, line: line)
    }

    func testThePagePlaysTheAppsClipBelowCompose() throws {
        try runComposeUiTest(size: CGSize(width: 400, height: 800)) { t in
            var engine: (any VideoPlayerEngine)?
            try t.setContent {
                let e = rememberVideoPlayer(options: PlayerOptions(mediaSession: true, backgroundPlayback: true, pictureInPicture: true))
                engine = e
                SwiftMultiplatformVideo.VideoSurface(engine: e, modifier: Modifier.size(320, 180))
            }
            let view = try XCTUnwrap(t.view), box = try XCTUnwrap(view.interopContainers.first), player = try XCTUnwrap(engine)
            XCTAssertFalse(box.placedAsOverlay, "controls have to lie over the picture")
            player.open(MediaSource("asset:clip.mp4", title: "Clip"))
            self.wait("plays: \(player.snapshot.value)") { player.snapshot.value.state == .playing && player.snapshot.value.positionMs > 200 }
            XCTAssertGreaterThan(player.snapshot.value.durationMs, 10_000)
            player.seek(toMs: player.snapshot.value.durationMs - 700)
            self.wait("ends: \(player.snapshot.value)") { player.snapshot.value.state == .ended }
            player.play()
            self.wait("starts over: \(player.snapshot.value)") { player.snapshot.value.state == .playing && player.snapshot.value.positionMs < 5_000 }
        }
    }
}
