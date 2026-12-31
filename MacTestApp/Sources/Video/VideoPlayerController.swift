import UIKit
import AVFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// App-scoped video player. It lives outside any composition (owned by the host view controller), so
/// playback survives screen changes and the app going to the background. Compose reads its state through
/// snapshot state, so only the composables that read `position` recompose on each time tick.
final class VideoPlayerController {
    let player = AVPlayer()

    // Snapshot state: Compose observes these.
    let isPlaying = mutableStateOf(false)
    let position = mutableStateOf(0.0)          // seconds
    let duration = mutableStateOf(0.0)
    let isReady = mutableStateOf(false)
    let isPreparing = mutableStateOf(false)
    let isMuted = mutableStateOf(false)
    let rate = mutableStateOf(Float(1))
    let loops = mutableStateOf(true)
    let title = mutableStateOf("No video")
    /// True once something was loaded: the mini-player shows on other screens.
    let hasMedia = mutableStateOf(false)

    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var statusObservation: NSKeyValueObservation?
    private var rateObservation: NSKeyValueObservation?
    private var lifecycleObservers: [NSObjectProtocol] = []
    /// Player layers currently showing the video: detached in the background so audio keeps playing
    /// (AVFoundation pauses a player whose layer is visible when the app backgrounds).
    private var layers = NSHashTable<AVPlayerLayer>.weakObjects()

    init() {
        player.actionAtItemEnd = .pause
        timeObserver = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 30), queue: .main) { [weak self] t in
            guard let self else { return }
            let s = t.seconds
            if s.isFinite, abs(s - self.position.value) > 0.001 { self.position.value = s }
        }
        rateObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] p, _ in
            DispatchQueue.main.async { self?.isPlaying.value = p.timeControlStatus != .paused }
        }
        let nc = NotificationCenter.default
        lifecycleObservers.append(nc.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            self?.layers.allObjects.forEach { $0.player = nil }
        })
        lifecycleObservers.append(nc.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            self.layers.allObjects.forEach { $0.player = self.player }
        })
    }

    deinit {
        if let timeObserver { player.removeTimeObserver(timeObserver) }
        lifecycleObservers.forEach(NotificationCenter.default.removeObserver)
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
    }

    func attach(_ layer: AVPlayerLayer) {
        layers.add(layer)
        if UIApplication.shared.applicationState != .background { layer.player = player }
    }
    func detach(_ layer: AVPlayerLayer) { layers.remove(layer); layer.player = nil }

    // MARK: Loading

    /// The offline demo clip: generated once (animated video + a tone), cached in Caches/.
    func loadDemoClip() {
        guard !isPreparing.value else { return }
        isPreparing.value = true
        title.value = "Generating demo clip…"
        DemoClip.make { [weak self] item in
            guard let self else { return }
            self.isPreparing.value = false
            guard let item else { self.title.value = "Clip generation failed"; return }
            self.load(item, title: "SwiftMultiplatform demo clip")
        }
    }

    /// Apple's public HLS sample stream (needs network).
    func loadSampleStream() {
        let url = URL(string: "https://devstreaming-cdn.apple.com/videos/streaming/examples/bipbop_adv_example_hevc/master.m3u8")!
        load(AVPlayerItem(url: url), title: "Apple HLS sample (bipbop)")
    }

    func load(_ item: AVPlayerItem, title: String) {
        Self.activateAudioSession()
        isReady.value = false
        position.value = 0
        duration.value = 0
        self.title.value = title
        hasMedia.value = true
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                if item.status == .failed { self.title.value = "Could not load: \(item.error?.localizedDescription ?? "?")"; self.hasMedia.value = false; return }
                guard item.status == .readyToPlay else { return }
                self.isReady.value = true
                let d = item.duration.seconds
                self.duration.value = d.isFinite ? d : 0
            }
        }
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = NotificationCenter.default.addObserver(forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main) { [weak self] _ in
            guard let self, self.loops.value else { return }
            self.player.seek(to: .zero)
            self.player.playImmediately(atRate: self.rate.value)
        }
        player.replaceCurrentItem(with: item)
        player.playImmediately(atRate: rate.value)
    }

    // MARK: Transport

    func togglePlay() {
        if player.timeControlStatus == .paused {
            if duration.value > 0, position.value >= duration.value - 0.05 { player.seek(to: .zero) }
            player.playImmediately(atRate: rate.value)
        } else {
            player.pause()
        }
    }

    func seek(to seconds: Double) {
        let s = max(0, min(seconds, duration.value > 0 ? duration.value : seconds))
        position.value = s
        player.seek(to: CMTime(seconds: s, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    func skip(_ delta: Double) { seek(to: position.value + delta) }

    func cycleRate() {
        let rates: [Float] = [1, 1.5, 2, 0.5]
        let next = rates[((rates.firstIndex(of: rate.value) ?? 0) + 1) % rates.count]
        rate.value = next
        if player.timeControlStatus != .paused { player.rate = next }
    }

    func toggleMute() { isMuted.value.toggle(); player.isMuted = isMuted.value }

    func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        hasMedia.value = false
        isReady.value = false
        title.value = "No video"
    }

    /// `.playback` keeps audio running with the screen locked or the app in the background
    /// (with UIBackgroundModes = audio in Info.plist).
    static func activateAudioSession() {
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .moviePlayback)
        try? s.setActive(true)
    }
}

/// `UIView` whose backing layer is an AVPlayerLayer, registered with the controller while in a window.
final class PlayerLayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    weak var controller: VideoPlayerController?

    init(controller: VideoPlayerController, gravity: AVLayerVideoGravity = .resizeAspect) {
        self.controller = controller
        super.init(frame: .zero)
        backgroundColor = .black
        playerLayer.videoGravity = gravity
    }
    required init?(coder: NSCoder) { fatalError() }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { controller?.attach(playerLayer) } else { controller?.detach(playerLayer) }
    }
}

/// Generates an 8 s 640×360 H.264 clip (moving shapes and a timecode) plus a WAV tone, and combines them
/// in an AVMutableComposition: no bundled media, works offline, and has audio for background playback.
enum DemoClip {
    static let seconds = 8
    static let fps: Int32 = 30

    static func make(_ done: @escaping (AVPlayerItem?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            let video = dir.appendingPathComponent("mc-demo-v2.mp4"), audio = dir.appendingPathComponent("mc-demo-v2.wav")
            // Written beside and moved into place when whole: an app killed meanwhile leaves no broken clip for later.
            for (url, write) in [(video, writeVideo), (audio, writeTone)] where !FileManager.default.fileExists(atPath: url.path) {
                let part = dir.appendingPathComponent(UUID().uuidString + "." + url.pathExtension)
                if write(part) { try? FileManager.default.moveItem(at: part, to: url) } else { try? FileManager.default.removeItem(at: part) }
            }
            let item = composition(video: video, audio: audio)
            DispatchQueue.main.async { done(item) }
        }
    }

    private static func composition(video: URL, audio: URL) -> AVPlayerItem? {
        let comp = AVMutableComposition()
        let v = AVURLAsset(url: video), a = AVURLAsset(url: audio)
        let sem = DispatchSemaphore(value: 0)
        var vt: AVAssetTrack?, at: AVAssetTrack?
        Task {
            vt = try? await v.loadTracks(withMediaType: .video).first
            at = try? await a.loadTracks(withMediaType: .audio).first
            sem.signal()
        }
        sem.wait()
        guard let vt else { return nil }
        let range = CMTimeRange(start: .zero, duration: CMTime(value: CMTimeValue(seconds), timescale: 1))
        try? comp.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)?
            .insertTimeRange(range, of: vt, at: .zero)
        if let at {
            try? comp.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)?
                .insertTimeRange(range, of: at, at: .zero)
        }
        return AVPlayerItem(asset: comp)
    }

    private static func writeVideo(to url: URL) -> Bool {
        try? FileManager.default.removeItem(at: url)
        let w = 640, h = 360
        guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { return false }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: w, AVVideoHeightKey: h])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: w, kCVPixelBufferHeightKey as String: h])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        let frames = seconds * Int(fps)
        for f in 0..<frames {
            while !input.isReadyForMoreMediaData { usleep(1000) }
            guard let pool = adaptor.pixelBufferPool else { break }
            var pb: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pb)
            guard let pb else { break }
            CVPixelBufferLockBaseAddress(pb, [])
            if let ctx = CGContext(data: CVPixelBufferGetBaseAddress(pb), width: w, height: h, bitsPerComponent: 8,
                                   bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) {
                drawFrame(ctx, f, frames, w, h)
            }
            CVPixelBufferUnlockBaseAddress(pb, [])
            adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(f), timescale: fps))
        }
        input.markAsFinished()
        let sem = DispatchSemaphore(value: 0)
        writer.finishWriting { sem.signal() }
        sem.wait()
        return writer.status == .completed
    }

    private static func drawFrame(_ ctx: CGContext, _ f: Int, _ frames: Int, _ w: Int, _ h: Int) {
        let t = CGFloat(f) / CGFloat(fps)
        let hue = (t / CGFloat(seconds)).truncatingRemainder(dividingBy: 1)
        let c1 = UIColor(hue: hue, saturation: 0.7, brightness: 0.55, alpha: 1).cgColor
        let c2 = UIColor(hue: (hue + 0.35).truncatingRemainder(dividingBy: 1), saturation: 0.8, brightness: 0.35, alpha: 1).cgColor
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [c1, c2] as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: w, y: h), options: [])
        }
        // Orbiting balls.
        for i in 0..<5 {
            let a = t * 1.3 + CGFloat(i) * 2 * .pi / 5
            let r: CGFloat = 26 + CGFloat(i) * 4
            let cx = CGFloat(w) / 2 + cos(a) * 180, cy = CGFloat(h) / 2 + sin(a * 1.5) * 90
            ctx.setFillColor(UIColor(white: 1, alpha: 0.18 + CGFloat(i) * 0.12).cgColor)
            ctx.fillEllipse(in: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r))
        }
        // Progress bar baked into the video (shows video and Compose scrubber agree).
        ctx.setFillColor(UIColor(white: 1, alpha: 0.9).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: CGFloat(w) * CGFloat(f) / CGFloat(frames - 1), height: 6))
        // Timecode (flip for UIKit text drawing).
        ctx.saveGState()
        ctx.translateBy(x: 0, y: CGFloat(h)); ctx.scaleBy(x: 1, y: -1)
        UIGraphicsPushContext(ctx)
        let s = String(format: "%02d:%02d  frame %03d", Int(t) / 60, Int(t) % 60, f)
        (s as NSString).draw(at: CGPoint(x: 24, y: 26), withAttributes: [
            .font: UIFont.monospacedDigitSystemFont(ofSize: 34, weight: .bold), .foregroundColor: UIColor.white])
        ("SwiftMultiplatform · AVPlayer" as NSString).draw(at: CGPoint(x: 24, y: 72), withAttributes: [
            .font: UIFont.systemFont(ofSize: 18, weight: .medium), .foregroundColor: UIColor(white: 1, alpha: 0.8)])
        UIGraphicsPopContext()
        ctx.restoreGState()
    }

    /// 8 s, 44.1 kHz mono: a soft chord that changes every two seconds.
    private static func writeTone(to url: URL) -> Bool {
        let rate = 44100, n = rate * seconds
        var pcm = [Int16](repeating: 0, count: n)
        let chords: [[Double]] = [[261.63, 329.63, 392.0], [220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [196.0, 246.94, 293.66]]
        for i in 0..<n {
            let t = Double(i) / Double(rate)
            let chord = chords[(i / (rate * 2)) % chords.count]
            let local = t.truncatingRemainder(dividingBy: 2)
            let env = min(1, local * 8) * min(1, (2 - local) * 8)
            let v = chord.reduce(0) { $0 + sin(2 * .pi * $1 * t) } / Double(chord.count)
            pcm[i] = Int16(max(-1, min(1, v * env * 0.25)) * 32767)
        }
        var data = Data()
        func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
        data.append(contentsOf: Array("RIFF".utf8)); u32(UInt32(36 + n * 2)); data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(1); u16(1); u32(UInt32(rate)); u32(UInt32(rate * 2)); u16(2); u16(16)
        data.append(contentsOf: Array("data".utf8)); u32(UInt32(n * 2))
        pcm.withUnsafeBytes { data.append(contentsOf: $0) }
        return (try? data.write(to: url)) != nil
    }
}
