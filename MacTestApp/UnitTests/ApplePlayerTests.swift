import AVFoundation
import MediaPlayer
import XCTest
@testable import SwiftMultiplatformPlayer
@testable import SwiftMultiplatform

/// SwiftMultiplatformPlayer's AVPlayer engine with a real clip: it plays, seeks, ends and starts over, and lets go of everything.
@MainActor
final class ApplePlayerTests: XCTestCase {
    private func wait(_ what: String, _ seconds: Double = 10, file: StaticString = #filePath, line: UInt = #line, until ok: () -> Bool) {
        let end = Date().addingTimeInterval(seconds)
        while !ok() && Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
        XCTAssertTrue(ok(), what, file: file, line: line)
    }
    private let all = PlayerOptions(mediaSession: true, backgroundPlayback: true, pictureInPicture: true)

    func testPlaysPausesSeeksAndEnds() {
        let e = AVPlayerEngine(options: all)
        defer { e.release() }
        e.open(MediaSource("asset:clip.mp4", title: "Clip"))
        wait("plays: \(e.snapshot.value)") { e.snapshot.value.state == .playing && e.snapshot.value.positionMs > 200 }
        XCTAssertGreaterThan(e.snapshot.value.durationMs, 10_000)
        XCTAssertGreaterThan(e.snapshot.value.videoWidth, 0)
        XCTAssertEqual(AVAudioSession.sharedInstance().category, .playback, "or the sound stops with the screen locked")
        XCTAssertEqual(e.player.currentItem?.nowPlayingInfo?[MPMediaItemPropertyTitle] as? String, "Clip")
        XCTAssertEqual(e.player.audiovisualBackgroundPlaybackPolicy, .continuesIfPossible)
        e.pause()
        wait("pauses") { e.snapshot.value.state == .paused }
        e.seek(toMs: e.snapshot.value.durationMs - 700)
        e.play()
        wait("ends: \(e.snapshot.value)") { e.snapshot.value.state == .ended }
        e.play()
        wait("starts over: \(e.snapshot.value)") { e.snapshot.value.state == .playing && e.snapshot.value.positionMs < 5_000 }
    }

    func testAMissingFileFails() {
        let e = AVPlayerEngine()
        defer { e.release() }
        e.open(MediaSource("/no/such/file.mp4"))
        wait("fails: \(e.snapshot.value)") { if case .failed = e.snapshot.value.state { return true }; return false }
        e.open(MediaSource("asset:clip.mp4"))
        wait("and can play another: \(e.snapshot.value)") { e.snapshot.value.state == .playing }
    }

    func testReleasedEnginesGoAway() {
        weak var gone: AVPlayerEngine?
        autoreleasepool {
            let e = AVPlayerEngine(options: all)
            e.open(MediaSource("asset:clip.mp4", title: "Clip"))
            gone = e
            wait("plays") { e.snapshot.value.state == .playing }
            e.release()
        }
        wait("nothing keeps it", 3) { gone == nil }
    }

    func testThePageShowsThePictureBelowCompose() throws {
        try runComposeUiTest(size: CGSize(width: 400, height: 800)) { t in
            var engine: (any VideoPlayerEngine)?
            try t.setContent {
                let e = rememberVideoPlayer(options: self.all)
                engine = e
                SwiftMultiplatformPlayer.VideoSurface(engine: e, modifier: Modifier.size(320, 180))
            }
            let view = try XCTUnwrap(t.view), box = try XCTUnwrap(view.interopContainers.first)
            XCTAssertFalse(box.placedAsOverlay, "controls have to lie over the picture")
            XCTAssertTrue((box.subviews.first?.layer as? AVPlayerLayer)?.player === (engine as? AVPlayerEngine)?.player)
        }
    }
}
