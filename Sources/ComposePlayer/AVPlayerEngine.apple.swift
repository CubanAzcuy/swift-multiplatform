/*
 * Copyright 2026 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for MetalCompose: the small Apple engine, AVPlayer with the system's own decoders. No tracks, subtitles, headers
// or media session yet.
#if canImport(UIKit)
import AVFoundation
import MetalCompose
import MetalComposeRuntime
import UIKit

public final class AVPlayerEngine: VideoPlayerEngine {
    public let snapshot = mutableStateOf(PlaybackSnapshot())
    let player = AVPlayer()
    private var ticker: Any?, speed: Float = 1, ended = false, observer: NSObjectProtocol?

    public init() {
        ticker = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 4), queue: .main) { [weak self] _ in self?.update() }
        observer = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { [weak self] n in
            guard let self, (n.object as? AVPlayerItem) === self.player.currentItem else { return }
            self.ended = true; self.update()
        }
    }
    private func update() {
        var s = snapshot.value
        func ms(_ t: CMTime) -> Int64 { t.isNumeric ? Int64(t.seconds * 1000) : 0 }
        if let item = player.currentItem {
            if item.status == .failed { s.state = .failed(item.error?.localizedDescription ?? "It can't be played.") }
            else if ended { s.state = .ended }
            else if player.timeControlStatus == .waitingToPlayAtSpecifiedRate { s.state = .buffering }
            else { s.state = player.timeControlStatus == .playing ? .playing : .paused }
            s.positionMs = ms(player.currentTime()); s.durationMs = ms(item.duration)
            s.bufferedMs = item.loadedTimeRanges.map { ms($0.timeRangeValue.end) }.max() ?? 0
            s.videoWidth = Int(item.presentationSize.width); s.videoHeight = Int(item.presentationSize.height)
        } else { s.state = .idle }
        s.speed = speed
        if s != snapshot.value { snapshot.value = s }
    }
    public func open(_ source: MediaSource) {
        let url = source.url.hasPrefix("asset:") ? Bundle.main.url(forResource: String(source.url.dropFirst(6)), withExtension: nil)
            : source.url.hasPrefix("/") ? URL(fileURLWithPath: source.url) : URL(string: source.url)
        guard let url else { snapshot.value.state = .failed("No such address: \(source.url)"); return }
        ended = false
        player.replaceCurrentItem(with: AVPlayerItem(url: url))
        if source.startPositionMs > 0 { seek(toMs: source.startPositionMs) }
        play()
    }
    public func play() { if ended { ended = false; player.seek(to: .zero) }; player.rate = speed; update() }
    public func pause() { player.pause(); update() }
    public func seek(toMs: Int64) {
        ended = false
        player.seek(to: CMTime(value: toMs, timescale: 1000), toleranceBefore: .zero, toleranceAfter: .zero)
        snapshot.value.positionMs = toMs
    }
    public func setSpeed(_ speed: Float) { self.speed = speed; if player.rate != 0 { player.rate = speed }; update() }
    public func selectTrack(_ kind: TrackKind, id: String?) {}
    public func release() {
        player.replaceCurrentItem(with: nil)
        if let ticker { player.removeTimeObserver(ticker) }; ticker = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }; observer = nil
    }
}

private final class PlayerLayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
}
public func VideoSurface(engine: any VideoPlayerEngine, modifier: Modifier = .empty, contentMode: VideoContentMode = .fit,
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let player = (engine as? AVPlayerEngine)?.player
    UIKitView(factory: { PlayerLayerView() }, modifier: modifier, update: { view in
        guard let layer = view.layer as? AVPlayerLayer else { return }
        layer.player = player
        layer.videoGravity = contentMode == .fit ? .resizeAspect : contentMode == .fill ? .resizeAspectFill : .resize
    }, onRelease: { ($0.layer as? AVPlayerLayer)?.player = nil })
}
#endif
