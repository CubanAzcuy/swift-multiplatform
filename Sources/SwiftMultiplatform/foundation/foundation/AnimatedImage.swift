#if canImport(UIKit)
import UIKit
import ImageIO

/// Animated GIF / APNG / HEICS frames decoded with ImageIO (Android: `AnimatedImageDrawable`,
/// Coil's `GifDecoder`). Frames are decoded lazily in the background and kept once decoded.
public final class AnimatedImageBitmap: @unchecked Sendable {
    public let frameCount: Int
    /// Per-frame delay in seconds (browsers clamp delays under 20 ms to 100 ms; so does this).
    public let delays: [Double]
    public let loopCount: Int          // 0 = forever
    public let totalDuration: Double
    private let source: CGImageSource
    private let maxPixelSize: Int?
    private let density: CGFloat
    /// Decoded frames, up to 64 MB of them: the others are decoded again when their turn comes, and all go when memory is short.
    private let frames: NSCache<NSNumber, ImageBitmap> = { let c = NSCache<NSNumber, ImageBitmap>(); c.totalCostLimit = 64 << 20; return c }()

    public init?(data: Data, maxPixelSize: Int? = nil, density: CGFloat = 1) {
        guard let src = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        source = src
        self.maxPixelSize = maxPixelSize
        self.density = density
        frameCount = CGImageSourceGetCount(src)
        guard frameCount > 0 else { return nil }
        var delays: [Double] = []
        var loops = 0
        if let props = CGImageSourceCopyProperties(src, nil) as? [CFString: Any] {
            for key in [kCGImagePropertyGIFDictionary, kCGImagePropertyPNGDictionary, kCGImagePropertyHEICSDictionary] {
                if let d = props[key] as? [CFString: Any] {
                    loops = (d[kCGImagePropertyGIFLoopCount] ?? d[kCGImagePropertyAPNGLoopCount] ?? d[kCGImagePropertyHEICSLoopCount]) as? Int ?? 0
                }
            }
        }
        for i in 0..<frameCount {
            var delay = 0.1
            if let p = CGImageSourceCopyPropertiesAtIndex(src, i, nil) as? [CFString: Any] {
                let dicts: [(CFString, CFString, CFString)] = [
                    (kCGImagePropertyGIFDictionary, kCGImagePropertyGIFUnclampedDelayTime, kCGImagePropertyGIFDelayTime),
                    (kCGImagePropertyPNGDictionary, kCGImagePropertyAPNGUnclampedDelayTime, kCGImagePropertyAPNGDelayTime),
                    (kCGImagePropertyHEICSDictionary, kCGImagePropertyHEICSUnclampedDelayTime, kCGImagePropertyHEICSDelayTime),
                ]
                for (k, u, c) in dicts {
                    if let d = p[k] as? [CFString: Any], let v = (d[u] as? Double) ?? (d[c] as? Double) { delay = v }
                }
            }
            delays.append(delay < 0.02 ? 0.1 : delay)
        }
        self.delays = delays
        loopCount = loops
        totalDuration = delays.reduce(0, +)
    }

    public convenience init?(contentsOf url: URL, maxPixelSize: Int? = nil, density: CGFloat = 1) {
        guard let data = try? Data(contentsOf: url) else { return nil }
        self.init(data: data, maxPixelSize: maxPixelSize, density: density)
    }

    /// Frame index at `time` seconds since the start (respects the loop count; holds the last frame).
    public func frameIndex(at time: Double) -> Int {
        guard frameCount > 1, totalDuration > 0 else { return 0 }
        if loopCount > 0, time >= totalDuration * Double(loopCount) { return frameCount - 1 }
        var t = time.truncatingRemainder(dividingBy: totalDuration)
        for (i, d) in delays.enumerated() { if t < d { return i }; t -= d }
        return frameCount - 1
    }

    public func cachedFrame(_ i: Int) -> ImageBitmap? { frames.object(forKey: i as NSNumber) }

    /// Decodes a frame (thread-safe; call off the main thread).
    public func frame(_ i: Int) -> ImageBitmap? {
        if let f = cachedFrame(i) { return f }
        var opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                     kCGImageSourceCreateThumbnailWithTransform: true,
                                     kCGImageSourceShouldCacheImmediately: true]
        if let m = maxPixelSize { opts[kCGImageSourceThumbnailMaxPixelSize] = m }
        else if let p = CGImageSourceCopyPropertiesAtIndex(source, i, nil) as? [CFString: Any],
                let w = p[kCGImagePropertyPixelWidth] as? Int, let h = p[kCGImagePropertyPixelHeight] as? Int {
            opts[kCGImageSourceThumbnailMaxPixelSize] = max(w, h)
        }
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, i, opts as CFDictionary) else { return nil }
        let bmp = ImageBitmap(cgImage: cg, density: density)
        frames.setObject(bmp, forKey: i as NSNumber, cost: cg.bytesPerRow * cg.height)
        return bmp
    }
}

/// Plays an AnimatedImage: frames advance on the frame clock; the next frame decodes in the background.
/// `isPlaying = false` pauses on the current frame. Respects Reduce Motion (shows the first frame).
public func AnimatedImage(_ image: AnimatedImageBitmap, contentDescription: String?, modifier: Modifier = .empty,
                          alignment: Alignment = .center, contentScale: ContentScale = .fit, isPlaying: Bool = true,
                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let current = remember(ObjectIdentifier(image), file: file, line: line, column: column) {
        mutableStateOf(image.frame(0))
    }
    let animate = isPlaying && image.frameCount > 1 && !UIAccessibility.isReduceMotionEnabled
    LaunchedEffect(ObjectIdentifier(image), animate, file: file, line: line, column: column) { _ in
        guard animate else { return }
        let start = await withFrameNanos()
        var shown = 0
        if let first = image.cachedFrame(0), current.value !== first { current.value = first }      // a new run starts at the first frame
        while !Task.isCancelled {
            let now = await withFrameNanos()
            let i = image.frameIndex(at: Double(now - start) / 1e9)
            if i != shown {
                if let f = image.cachedFrame(i) { current.value = f; shown = i }
                else {
                    let f = await Task.detached(priority: .userInitiated) { image.frame(i) }.value
                    if let f { current.value = f; shown = i }
                }
                // Warm the following frame so the next switch doesn't wait on decode.
                let next = (i + 1) % image.frameCount
                if image.cachedFrame(next) == nil { Task.detached(priority: .utility) { _ = image.frame(next) } }
            }
        }
    }
    // The frame is read in the draw phase (FramePainter), so playback re-records one layer instead of
    // recomposing the caller every frame.
    let painter = remember(ObjectIdentifier(image), file: file, line: line, column: column) { FramePainter(current, image) }
    Image(painter: painter, contentDescription: contentDescription, modifier: modifier, alignment: alignment,
          contentScale: contentScale, file: file, line: line, column: column)
}

/// Draws whichever frame `state` holds; the read happens while drawing.
final class FramePainter: Painter {
    let state: MutableState<ImageBitmap?>
    let size: CGSize
    private var cache: (ImageBitmap, BitmapPainter)?
    init(_ state: MutableState<ImageBitmap?>, _ image: AnimatedImageBitmap) {
        self.state = state
        let first = state.untrackedValue
        size = first.map { CGSize(width: CGFloat($0.width) / $0.density, height: CGFloat($0.height) / $0.density) }
            ?? Painter.unspecifiedSize
    }
    override var intrinsicSize: CGSize { size }
    private var alpha: CGFloat = 1
    override func applyAlpha(_ alpha: CGFloat) -> Bool { self.alpha = alpha; return true }
    override func onDraw(_ scope: DrawScope) {
        guard let bmp = state.value else { return }
        let p: BitmapPainter
        if let c = cache, c.0 === bmp { p = c.1 } else { p = BitmapPainter(bmp); cache = (bmp, p) }
        p.draw(scope, size: scope.size, alpha: alpha)
    }
}
#endif
