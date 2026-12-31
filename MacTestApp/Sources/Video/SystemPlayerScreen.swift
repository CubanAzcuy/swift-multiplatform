import SwiftMultiplatformVideo
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import UIKit

/// SwiftMultiplatformVideo's engine on Apple (AetherEngine): background audio, the lock screen and Control Center, picture in picture, tracks.
/// Lock the phone or leave the app while it plays.
@Composable
func SystemPlayerScreen() {
    let engine = rememberVideoPlayer(options: PlayerOptions(mediaSession: true, backgroundPlayback: true, pictureInPicture: true))
    let s = engine.snapshot.value
    func clip() { engine.open(MediaSource("asset:clip.mp4", title: "SwiftMultiplatformVideo clip")) }
    LaunchedEffect("open") { _ in clip() }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(24), spacing: 16) {
        ScreenHeader(title: "SwiftMultiplatformVideo", subtitle: "Lock the phone or leave the app while it plays: sound, lock screen controls and picture in picture.")
        SwiftMultiplatformVideo.VideoSurface(engine: engine, modifier: Modifier.widthIn(max: 720).fillMaxWidth().aspectRatio(16.0 / 9.0).testTag("video"))
        Text("\(state(s.state))   \(PlaybackTime.text(s.positionMs)) / \(PlaybackTime.text(s.durationMs))\(s.isPictureInPicture ? "   in picture" : "")", modifier: Modifier.testTag("state"))
        FlowRow(horizontalArrangement: .spacedBy(10), verticalArrangement: .spacedBy(10)) {
            Button(s.isPlayingOrBuffering ? "Pause" : "Play") { engine.togglePlayPause() }
            Button("Back 10") { engine.skip(byMs: -10_000) }
            Button("Forward 10") { engine.skip(byMs: 10_000) }
            Button("Speed \(s.speed == 1 ? "1x" : "2x")") { engine.setSpeed(s.speed == 1 ? 2 : 1) }
            if engine.supportsPictureInPicture { Button("Picture in picture") { engine.enterPictureInPicture() } }
        }
        FlowRow(horizontalArrangement: .spacedBy(10), verticalArrangement: .spacedBy(10)) {
            Button("Clip in the app") { clip() }
            Button("Apple's stream with tracks") {
                engine.open(MediaSource("https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8", title: "Apple's sample stream"))
            }
        }
        for kind in [TrackKind.audio, .subtitle] {
            key(kind) {
                let tracks = s.tracks(kind)
                if !tracks.isEmpty {
                    Text(kind == .audio ? "Audio" : "Subtitles", fontWeight: .semiBold)
                    FlowRow(horizontalArrangement: .spacedBy(10), verticalArrangement: .spacedBy(10)) {
                        if kind == .subtitle { Button("Off") { engine.selectTrack(kind, id: nil) } }
                        for t in tracks { key(t.id) { Button(t.isSelected ? "\(t.label) ✓" : t.label) { engine.selectTrack(kind, id: t.id) } } }
                    }
                }
            }
        }
    }
}

private func state(_ s: PlaybackState) -> String {
    switch s {
    case .idle: return "Nothing open"
    case .buffering: return "Loading"
    case .playing: return "Playing"
    case .paused: return "Paused"
    case .ended: return "Ended"
    case .failed(let why): return "Failed: \(why)"
    }
}
