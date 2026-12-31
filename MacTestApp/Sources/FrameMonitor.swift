import UIKit
import SwiftMultiplatform
import SwiftMultiplatformCupertino

// MARK: - Model

/// The monitor's view of one display-link tick, adapted from SwiftMultiplatform's `FrameTimings` (seconds).
struct FrameInfo {
    let timestamp: Double, targetInterval: Double
    let animation: Double, recompose: Double, layout: Double, draw: Double, gpu: Double
    let presented: Bool, gpuBlocked: Bool, resumedFromIdle: Bool
    let busyReasons: [String]
    let recordedLayers: Int
    let drawCalls: Int
    /// Milliseconds; `wait` is the part of `encode` spent waiting.
    let record: Double, encode: Double, wait: Double
    let glyphs: Int, glyphMs: Double, offscreenAllocs: Int, offscreenLayers: Int
    var cpuTotal: Double { animation + recompose + layout + draw }

    init(_ t: FrameTimings) {
        timestamp = t.timestamp; targetInterval = t.targetInterval
        animation = t.frameClockMs / 1000; recompose = t.recomposeMs / 1000; layout = t.layoutMs / 1000
        // encodeMs holds the waits for a drawable and for the GPU to take the work; commitMs is Core Animation's part of the frame.
        draw = max(0, t.recordMs + t.encodeMs - t.drawableWaitMs - t.scheduleWaitMs + t.commitMs) / 1000; gpu = t.gpuMs / 1000
        presented = t.presented; gpuBlocked = t.gpuBlocked; resumedFromIdle = t.resumedFromIdle
        busyReasons = t.busyReasons; recordedLayers = t.recordedLayers; drawCalls = t.drawCalls
        record = t.recordMs; encode = t.encodeMs; wait = t.drawableWaitMs + t.scheduleWaitMs
        glyphs = t.rasterizedGlyphs; glyphMs = t.glyphRasterMs
        offscreenAllocs = t.offscreenTexturesAllocated; offscreenLayers = t.renderedOffscreenLayers
    }
}

/// Ring of recent display-link ticks from ComposeView.onFrame, plus derived stats.
final class FrameStats {
    struct Sample {
        let time: CFTimeInterval
        let info: FrameInfo
    }

    static let capacity = 120       // bars in the graph
    static let kept = 600           // more than one log interval at 120 Hz
    private(set) var samples: [Sample] = []
    private(set) var totalPresented = 0
    private(set) var totalDropped = 0
    private(set) var lastInfo: FrameInfo?
    /// Vsyncs skipped while work was pending (the main thread was late): real dropped frames.
    private(set) var missedVsyncs = 0
    private(set) var recentMissed: [CFTimeInterval] = []

    func record(_ info: FrameInfo) {
        // Display-link ticks are one interval apart while the link runs; a longer gap (not caused by
        // an idle pause) means the main thread was late and vsyncs were skipped.
        if let prev = lastInfo, !info.resumedFromIdle, info.targetInterval > 0 {
            let gap = info.timestamp - prev.timestamp
            let missed = Int((gap / info.targetInterval).rounded()) - 1
            if missed > 0 {
                missedVsyncs += missed
                recentMissed.append(CACurrentMediaTime())
            }
        }
        recentMissed.removeAll { CACurrentMediaTime() - $0 > 1 }
        samples.append(Sample(time: CACurrentMediaTime(), info: info))
        if samples.count > Self.kept { samples.removeFirst(samples.count - Self.kept) }
        if info.presented { totalPresented += 1 }
        if info.gpuBlocked { totalDropped += 1 }
        lastInfo = info
    }

    func reset() {
        samples.removeAll()
        totalPresented = 0
        totalDropped = 0
        missedVsyncs = 0
        recentMissed.removeAll()
        lastInfo = nil
    }

    /// Frames presented during the last second.
    var fps: Int {
        let now = CACurrentMediaTime()
        return samples.reduce(0) { $0 + ($1.info.presented && now - $1.time <= 1 ? 1 : 0) }
    }

    /// Refresh rate the display link is running at, from its target interval.
    var displayHz: Int? {
        guard let t = lastInfo?.targetInterval, t > 0 else { return nil }
        return Int((1 / t).rounded())
    }

    struct Summary { let avg: Double, p95: Double, max: Double, count: Int }

    /// CPU time of frames that actually drew (ms). Idle ticks don't count.
    var cpu: Summary? {
        let v = samples.suffix(Self.capacity).filter(\.info.presented).map { $0.info.cpuTotal * 1000 }.sorted()
        guard !v.isEmpty else { return nil }
        let p95 = v[min(v.count - 1, Int(Double(v.count) * 0.95))]
        return Summary(avg: v.reduce(0, +) / Double(v.count), p95: p95, max: v.last!, count: v.count)
    }

    var gpuMs: Double? {
        guard let g = samples.last(where: \.info.presented)?.info.gpu, g > 0 else { return nil }
        return g * 1000
    }
}

// MARK: - Graph

/// One bar per display-link tick (newest on the right), stacked by phase, with 120 Hz / 60 Hz
/// budget lines. A bar under the green line fits a 120 Hz frame.
/// Rendered into a bitmap on a background queue so the monitor itself doesn't steal main-thread time.
final class FrameGraphView: UIView {
    weak var stats: FrameStats?
    static let maxMs: Double = 20
    static let phaseColors: [UIColor] = [.systemPurple, .systemBlue, .systemGreen, .systemOrange]
    private static let queue = DispatchQueue(label: "frame-graph", qos: .utility)
    private var rendering = false

    private struct Bar { let phases: (Double, Double, Double, Double); let blocked: Bool; let empty: Bool }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(white: 0, alpha: 0.35)
        layer.cornerRadius = 8
        clipsToBounds = true
        layer.contentsGravity = .resize
    }
    required init?(coder: NSCoder) { fatalError() }

    func update() {
        guard !rendering, bounds.width > 0, let stats else { return }
        rendering = true
        let bars = stats.samples.suffix(FrameStats.capacity).map { s -> Bar in
            let i = s.info
            return Bar(phases: (i.animation * 1000, i.recompose * 1000, i.layout * 1000, i.draw * 1000),
                       blocked: i.gpuBlocked, empty: !(i.presented || i.cpuTotal > 0.0005))
        }
        let size = bounds.size
        let scale = window?.screen.scale ?? 2
        let colors = Self.phaseColors.map(\.cgColor)
        Self.queue.async { [weak self] in
            let image = Self.render(bars, size: size, scale: scale, colors: colors)
            DispatchQueue.main.async {
                guard let self else { return }
                self.layer.contents = image
                self.rendering = false
            }
        }
    }

    private static func render(_ bars: [Bar], size: CGSize, scale: CGFloat, colors: [CGColor]) -> CGImage? {
        let w = Int(size.width * scale), h = Int(size.height * scale)
        guard w > 0, h > 0, let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                               space: CGColorSpaceCreateDeviceRGB(),
                                               bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.scaleBy(x: scale, y: scale)
        ctx.translateBy(x: 0, y: size.height)   // UIKit-style y-down
        ctx.scaleBy(x: 1, y: -1)
        let H = size.height, W = size.width
        func y(_ ms: Double) -> CGFloat { H - CGFloat(min(ms, maxMs) / maxMs) * H }
        let barW = W / CGFloat(FrameStats.capacity)
        let start = FrameStats.capacity - bars.count
        let red = UIColor.systemRed.cgColor
        for (i, b) in bars.enumerated() {
            let x = CGFloat(start + i) * barW
            if b.blocked { ctx.setFillColor(red); ctx.fill(CGRect(x: x, y: 0, width: max(1, barW - 1), height: 3)) }
            if b.empty { continue }
            var base = 0.0
            for (phase, ms) in [b.phases.0, b.phases.1, b.phases.2, b.phases.3].enumerated() where ms > 0 {
                ctx.setFillColor(colors[phase])
                let top = y(base + ms), bottom = y(base)
                ctx.fill(CGRect(x: x, y: top, width: max(1, barW - 1), height: max(0.5, bottom - top)))
                base += ms
            }
            if base > maxMs { ctx.setFillColor(red); ctx.fill(CGRect(x: x, y: 0, width: max(1, barW - 1), height: 2)) }
        }
        UIGraphicsPushContext(ctx)
        for (ms, label, color) in [(1000.0 / 120, "120 Hz · 8.3 ms", UIColor.systemGreen),
                                   (1000.0 / 60, "60 Hz · 16.7 ms", UIColor.systemYellow)] {
            let ly = y(ms)
            ctx.setStrokeColor(color.withAlphaComponent(0.8).cgColor)
            ctx.setLineWidth(1)
            ctx.setLineDash(phase: 0, lengths: [4, 3])
            ctx.move(to: CGPoint(x: 0, y: ly))
            ctx.addLine(to: CGPoint(x: W, y: ly))
            ctx.strokePath()
            (label as NSString).draw(at: CGPoint(x: 4, y: ly - 13), withAttributes: [
                .font: UIFont.monospacedSystemFont(ofSize: 9, weight: .medium), .foregroundColor: color,
            ])
        }
        UIGraphicsPopContext()
        return ctx.makeImage()
    }
}

// MARK: - Panel

/// Floating diagnostics panel over the ComposeView. It only polls stats; it never touches the
/// composition, so showing it can't cause extra recompositions or frames.
final class FrameMonitorPanel: UIView {
    let stats = FrameStats()
    var onRecreate: (() -> Void)?

    private let statusDot = UIView()
    private let statusLabel = QuietLabel()
    private let collapseButton = UIButton(type: .system)
    private let body = UIStackView()
    private let fpsTile = StatTile(title: "Drawn / s")
    private let framesTile = StatTile(title: "Frames drawn")
    private let missedTile = StatTile(title: "Missed vsyncs")
    private let hzTile = StatTile(title: "Display")
    private let graph = FrameGraphView()
    private let cpuLabel = QuietLabel()
    private let gpuLabel = QuietLabel()
    private let budgetLabel = QuietLabel()
    private let awakeLabel = QuietLabel()
    private let recompLabel = QuietLabel()
    private let helpLabel = UILabel()
    private var collapsed = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(white: 0.09, alpha: 0.92)
        layer.cornerRadius = 14
        layer.borderWidth = 1
        layer.borderColor = UIColor(white: 1, alpha: 0.1).cgColor
        graph.stats = stats

        // Header: status + collapse
        statusDot.layer.cornerRadius = 5
        statusDot.translatesAutoresizingMaskIntoConstraints = false
        statusDot.widthAnchor.constraint(equalToConstant: 10).isActive = true
        statusDot.heightAnchor.constraint(equalToConstant: 10).isActive = true
        statusLabel.font = .systemFont(ofSize: 14, weight: .semibold)
        statusLabel.adjustsFontSizeToFitWidth = true
        statusLabel.minimumScaleFactor = 0.7
        collapseButton.setImage(UIImage(systemName: "chevron.up"), for: .normal)
        collapseButton.addAction(UIAction { [weak self] _ in self?.toggleCollapsed() }, for: .primaryActionTriggered)
        let header = UIStackView(arrangedSubviews: [statusDot, statusLabel, UIView(), collapseButton])
        header.spacing = 8
        header.alignment = .center

        // Tiles
        let tiles = UIStackView(arrangedSubviews: [fpsTile, missedTile, framesTile, hzTile])
        tiles.distribution = .fillEqually
        tiles.spacing = 6

        // Graph + legend
        graph.translatesAutoresizingMaskIntoConstraints = false
        graph.heightAnchor.constraint(equalToConstant: 96).isActive = true
        let legend = UIStackView(arrangedSubviews: zip(["anim", "recompose", "layout", "record+encode"],
                                                       FrameGraphView.phaseColors).map { LegendItem($0, $1) })
        legend.spacing = 10

        for l in [cpuLabel, gpuLabel, budgetLabel, awakeLabel] {
            l.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
            l.textColor = .label
            l.numberOfLines = 0
        }
        awakeLabel.textColor = .secondaryLabel

        let recompTitle = UILabel()
        recompTitle.text = "RECOMPOSITIONS (body runs)"
        recompTitle.font = .systemFont(ofSize: 11, weight: .semibold)
        recompTitle.textColor = .secondaryLabel
        recompLabel.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        recompLabel.numberOfLines = 0

        helpLabel.font = .systemFont(ofSize: 12)
        helpLabel.textColor = .secondaryLabel
        helpLabel.numberOfLines = 0
        helpLabel.isHidden = true
        helpLabel.text = """
        • Drawn / s counts frames actually presented in the last second. It drops below the display rate \
        whenever a vsync has nothing new to draw (input arrived between vsyncs, or the link idled), which \
        is not a stutter.
        • Missed vsyncs are real drops: work was pending but the next tick came late because the main \
        thread was busy. Red while one happened in the last second.
        • Each bar is one display-link tick, newest on the right. Its height is the CPU time ComposeView \
        spent: animation clock, recompose, measure/layout, then building + encoding the Metal frame and Core Animation's commit. Waits for the GPU are not in it.
        • Under the green line (8.3 ms) the frame fits a 120 Hz display; under yellow (16.7 ms), 60 Hz. \
        A 60 Hz Mac can't show 120 fps, but p95 under 8.3 ms means it would hold 120 Hz.
        • GPU is the GPU's own execution time for the last finished frame.
        • Red mark on top: the GPU still had all 3 buffers busy, so the frame was dropped.
        • Idle (0 Hz): nothing to do, the display link is paused. It should return to idle after \
        every interaction; "Awake because" says why it isn't.
        • Recompositions: how many times each tracked composable body ran. Skipped calls don't count.
        """
        #if DEBUG
        helpLabel.text? += "\n• Timings are from a Debug build. Use Release for real numbers."
        #endif

        let helpButton = UIButton(configuration: .plain())
        helpButton.setTitle("What does this mean?", for: .normal)
        helpButton.configuration?.contentInsets = .zero
        helpButton.contentHorizontalAlignment = .leading
        helpButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.helpLabel.isHidden.toggle()
        }, for: .primaryActionTriggered)

        let reset = UIButton(configuration: .gray())
        reset.setTitle("Reset", for: .normal)
        reset.addAction(UIAction { [weak self] _ in
            self?.stats.reset()
            Recompositions.reset()
            self?.refresh()
        }, for: .primaryActionTriggered)
        let recreate = UIButton(configuration: .gray())
        recreate.setTitle("Recreate screen", for: .normal)
        recreate.addAction(UIAction { [weak self] _ in self?.onRecreate?() }, for: .primaryActionTriggered)
        let buttons = UIStackView(arrangedSubviews: [reset, recreate, UIView()])
        buttons.spacing = 8

        for v in [tiles, graph, legend, cpuLabel, gpuLabel, budgetLabel, awakeLabel,
                  recompTitle, recompLabel, helpButton, helpLabel, buttons] as [UIView] {
            body.addArrangedSubview(v)
        }
        body.axis = .vertical
        body.spacing = 8
        body.setCustomSpacing(4, after: graph)
        body.setCustomSpacing(12, after: awakeLabel)
        body.setCustomSpacing(2, after: recompTitle)

        let root = UIStackView(arrangedSubviews: [header, body])
        root.axis = .vertical
        root.spacing = 10
        root.translatesAutoresizingMaskIntoConstraints = false
        addSubview(root)
        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            root.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            root.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            root.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
        ])
        refresh()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func toggleCollapsed() { setCollapsed(!collapsed) }

    /// Collapsed shows only the status line (the default on iPhone, where the panel would cover the screen).
    func setCollapsed(_ value: Bool) {
        collapsed = value
        body.isHidden = collapsed
        collapseButton.setImage(UIImage(systemName: collapsed ? "chevron.down" : "chevron.up"), for: .normal)
    }

    func refresh(idle: Bool = true) {
        let fps = stats.fps
        statusDot.backgroundColor = idle ? .systemGreen : .systemOrange
        statusLabel.textColor = idle ? .systemGreen : .systemOrange
        statusLabel.text = idle ? "Idle · 0 Hz (display link paused)" : "Rendering · \(fps) drawn/s"
        guard !collapsed else { return }

        fpsTile.value = "\(fps)"
        framesTile.value = "\(stats.totalPresented)"
        missedTile.value = "\(stats.missedVsyncs)"
        missedTile.valueColor = stats.recentMissed.contains { CACurrentMediaTime() - $0 <= 1 } ? .systemRed : .label
        hzTile.value = stats.displayHz.map { "\($0) Hz" } ?? "–"

        if let c = stats.cpu {
            cpuLabel.text = String(format: "CPU/frame  avg %.2f  p95 %.2f  max %.2f ms, waited %.2f", c.avg, c.p95, c.max, stats.samples.last?.info.wait ?? 0)
            let budget = 1000.0 / 120
            let fits = c.p95 <= budget
            budgetLabel.text = String(format: "120 Hz budget 8.33 ms: %@ (p95 uses %.0f%%)",
                                      fits ? "fits ✓" : "over ✗", c.p95 / budget * 100)
            budgetLabel.textColor = fits ? .systemGreen : .systemRed
        } else {
            cpuLabel.text = "CPU/frame  – (no frames drawn yet; interact with the screen)"
            budgetLabel.text = "120 Hz budget 8.33 ms: –"
            budgetLabel.textColor = .secondaryLabel
        }
        gpuLabel.text = stats.gpuMs.map { String(format: "GPU/frame  %.2f ms (last finished)   dropped %d", $0, stats.totalDropped) }
            ?? "GPU/frame  –   dropped \(stats.totalDropped)"
        if idle {
            awakeLabel.text = "Awake because: nothing (idle)"
        } else {
            let reasons = stats.lastInfo?.busyReasons ?? []
            awakeLabel.text = "Awake because: " + (reasons.isEmpty ? "settling" : reasons.joined(separator: ", "))
        }

        let lines = Recompositions.order.prefix(10).map { name in
            name.padding(toLength: 20, withPad: " ", startingAt: 0) + " ×\(Recompositions.counts[name] ?? 0)"
        }
        let scopes = "scopes re-run: \(RecomposedScopes.total) total, last frame \(RecomposedScopes.lastFrame), "
            + "in \(RecomposedScopes.framesWithRecomposition) frames"
        recompLabel.text = ([scopes] + (lines.isEmpty ? ["(no screen trackers here)"] : lines)).joined(separator: "\n")
        graph.update()
    }
}

/// Skips identical assignments: setting the same text still invalidates layout in UILabel.
final class QuietLabel: UILabel {
    override var text: String? {
        get { super.text }
        set { if newValue != super.text { super.text = newValue } }
    }
}

private final class StatTile: UIView {
    private let valueLabel = QuietLabel()
    var value: String {
        get { valueLabel.text ?? "" }
        set { valueLabel.text = newValue }
    }
    var valueColor: UIColor {
        get { valueLabel.textColor }
        set { valueLabel.textColor = newValue }
    }

    init(title: String) {
        super.init(frame: .zero)
        backgroundColor = UIColor(white: 1, alpha: 0.06)
        layer.cornerRadius = 8
        let t = UILabel()
        t.text = title
        t.font = .systemFont(ofSize: 10, weight: .medium)
        t.textColor = .secondaryLabel
        t.adjustsFontSizeToFitWidth = true
        t.minimumScaleFactor = 0.7
        valueLabel.font = .monospacedDigitSystemFont(ofSize: 22, weight: .semibold)
        valueLabel.adjustsFontSizeToFitWidth = true
        valueLabel.minimumScaleFactor = 0.5
        let s = UIStackView(arrangedSubviews: [valueLabel, t])
        s.axis = .vertical
        s.spacing = 0
        s.translatesAutoresizingMaskIntoConstraints = false
        addSubview(s)
        NSLayoutConstraint.activate([
            s.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            s.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            s.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            s.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
        ])
    }
    required init?(coder: NSCoder) { fatalError() }
}

private final class LegendItem: UIStackView {
    init(_ text: String, _ color: UIColor) {
        let dot = UIView()
        dot.backgroundColor = color
        dot.layer.cornerRadius = 3
        dot.translatesAutoresizingMaskIntoConstraints = false
        dot.widthAnchor.constraint(equalToConstant: 8).isActive = true
        dot.heightAnchor.constraint(equalToConstant: 8).isActive = true
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 10)
        l.textColor = .secondaryLabel
        super.init(frame: .zero)
        addArrangedSubview(dot)
        addArrangedSubview(l)
        spacing = 4
        alignment = .center
    }
    required init(coder: NSCoder) { fatalError() }
}
