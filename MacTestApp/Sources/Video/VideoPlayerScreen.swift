import UIKit
import AVFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

// MARK: - Custom CompositionLocals

/// The app's player, provided once at the root of every ComposeView (HostViewController). A
/// `staticCompositionLocalOf`: the instance never changes, so no read tracking is needed, and providing a new
/// one would recompose the whole subtree (Compose's rule for static locals).
let LocalVideoPlayer = staticCompositionLocalOf { () -> VideoPlayerController in
    fatalError("No VideoPlayerController provided: wrap content in CompositionLocalProvider(LocalVideoPlayer.provides(...))")
}

/// Player styling. A `compositionLocalOf` (dynamic): when the provided value changes, only the composables
/// that read `LocalPlayerChrome.current` recompose, not everything under the provider.
struct PlayerChrome: Equatable {
    var accent = Color(1, 1, 1)
    var scrubberHeight: CGFloat = 4
    var cornerRadius: CGFloat = 14
    var accentName = "White"
}
let LocalPlayerChrome = compositionLocalOf { PlayerChrome() }

private let accents: [(String, Color)] = [
    ("White", Color(1, 1, 1)), ("Blue", Color(0.04, 0.52, 1)), ("Pink", Color(1, 0.22, 0.45)), ("Green", Color(0.2, 0.84, 0.29)),
]

// MARK: - Screen

/// AVPlayer in Compose: the video is a native AVPlayerLayer placed *behind* Compose (split mode), with the
/// controls drawn by Compose on top. The player lives outside the composition (`LocalVideoPlayer`), so leaving
/// this screen keeps it playing in the mini-player, and audio keeps playing in the background.
@Composable
func VideoPlayerScreen() {
    let player = LocalVideoPlayer.current
    let accent = remember { mutableStateOf(0) }

    // First visit: start the generated demo clip.
    LaunchedEffect("autoload") { _ in
        if !player.hasMedia.value { player.loadDemoClip() }
    }

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(24), spacing: 18) {
        ScreenHeader(title: "Video player",
                     subtitle: "AVPlayerLayer behind Compose, Compose controls on top. Leave the screen or background the app: playback continues.")

        ChromedSurface(accent: accent)

        Row(spacing: 10) {
            Button("Demo clip (offline)") { player.loadDemoClip() }
            Button("Apple HLS stream") { player.loadSampleStream() }
            Button("Stop") { player.stop() }
        }

        NativeControlsRow()
        CompositionLocalDemo(accent: accent)

        Column(spacing: 6) {
            Text("How it stays alive", size: 15, fontWeight: .semiBold)
            Text("• The controller is created by the host view controller, not remembered in this screen, and provided to every ComposeView with LocalVideoPlayer.", size: 13, color: .gray)
            Text("• Switch screens: a Compose mini-player (with its own AVPlayerLayer on the same AVPlayer) keeps showing the video.", size: 13, color: .gray)
            Text("• Background the app: the audio session is .playback and the player layers are detached, so the soundtrack keeps playing.", size: 13, color: .gray)
        }
        Box(Modifier.height(140)) {}
    }
}

/// The video with Compose chrome. Tapping the video shows or hides the controls; they fade out after 3 s
/// of playback.
/// The only reader of the accent: a pick recomposes this and the readers of the local, not the screen.
@Composable
private func ChromedSurface(accent: MutableState<Int>) {
    let a = accents[accent.value]
    CompositionLocalProvider(LocalPlayerChrome.provides(PlayerChrome(accent: a.1, scrubberHeight: 4, cornerRadius: 14, accentName: a.0))) {
        VideoSurface(Modifier.widthIn(max: 720).fillMaxWidth().aspectRatio(16.0 / 9.0))
    }
}

@Composable
func VideoSurface(_ modifier: Modifier) {
    let player = LocalVideoPlayer.current
    let chrome = LocalPlayerChrome.current
    let controlsVisible = remember { mutableStateOf(true) }
    let interaction = remember { mutableStateOf(0) }       // bumps restart the auto-hide timer
    // The state form: read while drawing, so the fade doesn't recompose.
    let alpha = animateFloatState(controlsVisible.value ? 1 : 0, animationSpec: tween(durationMillis: 250, easing: LinearEasing))
    let shown = remember { derivedStateOf { alpha.value > 0.01 } }

    LaunchedEffect(interaction.value, player.isPlaying.value) { _ in
        guard player.isPlaying.value, controlsVisible.value,
              ProcessInfo.processInfo.environment["MC_VIDEO_PIN"] == nil else { return }
        try? await Task.sleep(nanoseconds: 3_000_000_000)
        if !Task.isCancelled, player.isPlaying.value { controlsVisible.value = false }
    }

    Box(modifier.clip(.rounded(chrome.cornerRadius)).background(Color(0, 0, 0))
            .pointerInput("toggle-controls") { scope in
                try await scope.detectTapGestures(onTap: { _ in
                    controlsVisible.value.toggle(); interaction.value += 1
                })
            }
            .semantics { $0.contentDescription = "video" }) {
        UIKitView(factory: { PlayerLayerView(controller: player) }, modifier: Modifier.fillMaxSize(),
                  update: { v in v.layer.cornerRadius = chrome.cornerRadius; v.layer.cornerCurve = .continuous; v.layer.masksToBounds = true },
                  properties: UIKitInteropProperties(placedAsOverlay: false))

        if player.isPreparing.value || (player.hasMedia.value && !player.isReady.value) {
            ActivityIndicator(Modifier.align(.center), style: .large, color: Color(1, 1, 1))
        }

        // Controls (alpha only: fading never recomposes or relayouts the chrome).
        Box(Modifier.fillMaxSize().graphicsLayer { $0.alpha = CGFloat(alpha.value) }) {
            // Scrim for legibility.
            Box(Modifier.align(.bottomStart).fillMaxWidth().height(70).background(Color(0, 0, 0, 0.45))) {}
            Box(Modifier.align(.topStart).fillMaxWidth().height(44).background(Color(0, 0, 0, 0.35))) {}

            Row(Modifier.align(.topStart).fillMaxWidth().padding(horizontal: 12, vertical: 10), spacing: 8,
                verticalAlignment: .center) {
                Text(player.title.value, modifier: Modifier.weight(1), size: 14, fontWeight: .semiBold,
                     color: Color(1, 1, 1), maxLines: 1)
                Pill(rateLabel(player.rate.value)) { player.cycleRate(); interaction.value += 1 }
                Pill(player.isMuted.value ? "Unmute" : "Mute") { player.toggleMute(); interaction.value += 1 }
            }

            if shown.value {
                Row(Modifier.align(.center), spacing: 28, verticalAlignment: .center) {
                    RoundIcon("gobackward.10", size: 44) { player.skip(-10); interaction.value += 1 }
                    RoundIcon(player.isPlaying.value ? "pause.fill" : "play.fill", size: 64) {
                        player.togglePlay(); interaction.value += 1
                    }
                    RoundIcon("goforward.10", size: 44) { player.skip(10); interaction.value += 1 }
                }
            }

            Column(Modifier.align(.bottomStart).fillMaxWidth().padding(horizontal: 14, vertical: 10), spacing: 6) {
                Scrubber(onScrub: { interaction.value += 1 })
                Row(Modifier.fillMaxWidth()) {
                    TimeLabel(isDuration: false)
                    Spacer(Modifier.weight(1))
                    TimeLabel(isDuration: true)
                }
            }
        }
    }
}

private func rateLabel(_ r: Float) -> String { r == 1 ? "1×" : r == 0.5 ? "0.5×" : String(format: "%g×", r) }

private func formatTime(_ s: Double) -> String {
    guard s.isFinite, s >= 0 else { return "--:--" }
    let t = Int(s.rounded(.down)); return String(format: "%d:%02d", t / 60, t % 60)
}

/// The player writes `position` 30×/s for the scrubber, which reads it in the draw phase (redraw only).
/// The label shows whole seconds, so it reads a derived state: it recomposes once a second, when its text
/// actually changes (Compose's `derivedStateOf` pattern for high-frequency state).
@Composable
func TimeLabel(isDuration: Bool) {
    let player = LocalVideoPlayer.current
    let seconds = remember(ObjectIdentifier(player), isDuration) {
        derivedStateOf { Int(isDuration ? player.duration.value : player.position.value) }
    }
    Text(formatTime(Double(seconds.value)), size: 12, role: .mono, color: Color(1, 1, 1, 0.9))
}

/// Seek bar: tap or drag to seek. Drawn in the draw phase from the state value, so time ticks only redraw.
@Composable
func Scrubber(onScrub: @escaping () -> Void) {
    let player = LocalVideoPlayer.current
    let chrome = LocalPlayerChrome.current
    let width = remember { mutableStateOf(CGFloat(1)) }
    let dragging = remember { mutableStateOf(Optional<Double>.none) }
    let thumb = animateFloatState(dragging.value != nil ? 1 : 0, animationSpec: .spring(dampingRatio: 1, stiffness: 600))

    func seconds(_ x: CGFloat) -> Double {
        let d = player.duration.value
        return d > 0 ? Double(max(0, min(1, x / max(1, width.value)))) * d : 0
    }

    Box(Modifier.fillMaxWidth().height(22)
            .onSizeChanged { width.value = $0.width }
            .semantics { $0.contentDescription = "seek bar" }
            .pointerInput("scrub") { scope in
                try await scope.detectDragGestures(onDragStart: { p in dragging.value = seconds(p.x); onScrub() },
                                                   onDragEnd: {
                                                       if let s = dragging.value { player.seek(to: s) }
                                                       dragging.value = nil
                                                   },
                                                   onDragCancel: { dragging.value = nil }) { change, _ in
                    change.consume()
                    let s = seconds(change.position.x)
                    dragging.value = s
                    player.seek(to: s)     // live scrubbing, as AVPlayerViewController
                }
            }
            .pointerInput("scrub-tap") { scope in
                try await scope.detectTapGestures(onTap: { p in player.seek(to: seconds(p.x)); onScrub() })
            }
            .drawBehind { s in
                let d = player.duration.value
                let pos = dragging.value ?? player.position.value
                let f = d > 0 ? CGFloat(pos / d) : 0
                let h = chrome.scrubberHeight + CGFloat(thumb.value) * 3
                let y = (s.size.height - h) / 2
                s.drawRoundRect(Color(1, 1, 1, 0.3), topLeft: CGPoint(x: 0, y: y), size: CGSize(width: s.size.width, height: h),
                                cornerRadius: h / 2)
                s.drawRoundRect(chrome.accent, topLeft: CGPoint(x: 0, y: y), size: CGSize(width: s.size.width * f, height: h),
                                cornerRadius: h / 2)
                let r = 6 + CGFloat(thumb.value) * 3
                s.drawCircle(chrome.accent, radius: r, center: CGPoint(x: s.size.width * f, y: s.size.height / 2))
            }) {}
}

@Composable
func RoundIcon(_ symbol: String, size: CGFloat, onClick: @escaping () -> Void) {
    Box(Modifier.size(size).background(Color(0, 0, 0, 0.45), cornerRadius: size / 2).clickable { onClick() }
            .semantics { $0.contentDescription = symbol },
        contentAlignment: .center) {
        Icon(systemName: symbol, contentDescription: nil, pointSize: size * 0.42)
    }
}

@Composable
func Pill(_ label: String, onClick: @escaping () -> Void) {
    Box(Modifier.background(Color(1, 1, 1, 0.18), cornerRadius: 12).clickable { onClick() }
            .padding(horizontal: 10, vertical: 4)) {
        Text(label, size: 12, fontWeight: .semiBold, color: Color(1, 1, 1))
    }
}

// MARK: - Native controls (UIKit controls inside Compose: touches must reach them on iPad)

@Composable
func NativeControlsRow() {
    let player = LocalVideoPlayer.current
    Column(spacing: 8) {
        Text("Native UIKit controls in Compose", size: 15, fontWeight: .semiBold)
        Row(spacing: 14, verticalAlignment: .center) {
            Text("Loop", size: 14)
            UIKitView(factory: { () -> UISwitch in
                let s = UISwitch()
                s.addAction(UIAction { [weak s] _ in player.loops.value = s?.isOn ?? true }, for: .valueChanged)
                return s
            }, modifier: Modifier.size(63, 31), update: { $0.setOn(player.loops.value, animated: true) })
            Text(player.loops.value ? "on" : "off", size: 13, color: .gray)
            Spacer(Modifier.width(20))
            Text("Volume", size: 14)
            UIKitView(factory: { () -> UISlider in
                let s = UISlider(); s.value = player.player.volume
                s.addAction(UIAction { [weak s] _ in player.player.volume = s?.value ?? 1 }, for: .valueChanged)
                return s
            }, modifier: Modifier.size(180, 34))
        }
    }
}

// MARK: - CompositionLocal demo

@Composable
func CompositionLocalDemo(accent: MutableState<Int>) {
    Column(spacing: 8) {
        Text("Custom CompositionLocals", size: 15, fontWeight: .semiBold)
        Text("LocalVideoPlayer (static) provides the player; LocalPlayerChrome (dynamic) styles the controls. Pick an accent: only the readers of LocalPlayerChrome recompose.", size: 13, color: .gray)
        Row(spacing: 8) {
            for (i, a) in accents.enumerated() {
                Box(Modifier.size(36).background(a.1, cornerRadius: 18)
                        .border(3, i == accent.value ? Color(1, 1, 1) : .transparent, shape: .rounded(18))
                        .clickable { accent.value = i }
                        .semantics { $0.contentDescription = "accent \(a.0)" }) {}
            }
        }
        // A nested provider overrides the local for one subtree only.
        CompositionLocalProvider(LocalPlayerChrome.provides(PlayerChrome(accent: Color(1, 0.6, 0), accentName: "Orange (nested override)"))) {
            ChromeBadge()
        }
    }
}

@Composable
func ChromeBadge() {
    let chrome = LocalPlayerChrome.current
    Row(spacing: 8, verticalAlignment: .center) {
        Box(Modifier.size(14).background(chrome.accent, cornerRadius: 7)) {}
        Text("LocalPlayerChrome.current = \(chrome.accentName)", size: 13, role: .mono)
    }
}

// MARK: - Mini-player (shown on every other screen while media is loaded)

@Composable
func MiniPlayerHost(isVideoScreen: Bool) {
    let player = LocalVideoPlayer.current
    if player.hasMedia.value && !isVideoScreen {
        Box(Modifier.fillMaxSize().padding(16), contentAlignment: .bottomEnd) {
            Row(Modifier.shadow(12, shape: RoundedCornerShape(14))
                    .background(Color(0.12, 0.12, 0.14), cornerRadius: 14).padding(8)
                    .semantics { $0.contentDescription = "mini player" },
                spacing: 10, verticalAlignment: .center) {
                Box(Modifier.size(112, 63).clip(.rounded(8)).clickable { LabActions.openScreen?(.video) }) {
                    UIKitView(factory: { PlayerLayerView(controller: player, gravity: .resizeAspectFill) },
                              modifier: Modifier.fillMaxSize())
                }
                Column(Modifier.width(150), spacing: 2) {
                    Text(player.title.value, size: 13, fontWeight: .semiBold, color: Color(1, 1, 1), overflow: .ellipsis, maxLines: 1)
                    TimeLabel(isDuration: false)
                }
                RoundIcon(player.isPlaying.value ? "pause.fill" : "play.fill", size: 36) { player.togglePlay() }
                RoundIcon("xmark", size: 30) { player.stop() }
            }
        }
    }
}
