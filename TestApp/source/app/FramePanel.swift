import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// The Mac app's frame monitor for a phone: a line at the bottom, and the graph when it is tapped.
final class FrameStats {
    struct Sample { let at, recompose, layout, record, total, gpu: Double; let late: Bool; let turns: Int }
    private var samples: [Sample] = [], late = 0, scopes = 0
    private var held: [FrameTimings] = [], waiting = false
    private var own = 0      // frames still to come that are the panel's own
    struct Shown { var bars: [Sample] = [], fps = 0, hz = 60, late = 0, scopes = 0, swift = 0.0, worst = 0.0, total = 0.0, gpu = 0.0, runs = "" }
    let shown = mutableStateOf(Shown(), policy: neverEqualPolicy())

    func add(_ t: FrameTimings) {
        // Showing new numbers takes a frame or two itself. Counting those would keep the panel, and the phone, awake
        // forever, so the first three after an update wait until more follow or one was late.
        if own > 0 { own -= 1; return }
        held.append(t)
        guard held.count > 3 || t.isLate || waiting else { return }
        for h in held { count(h) }
        held.removeAll()
        let hz = Int((1 / t.targetInterval).rounded())
        guard !waiting else { return }
        waiting = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            waiting = false; publish(hz)
        }
    }

    private func count(_ t: FrameTimings) {
        samples.append(Sample(at: t.timestamp, recompose: t.recomposeMs, layout: t.layoutMs, record: t.recordMs, total: t.totalMs, gpu: t.gpuMs, late: t.isLate,
                              turns: t.isLate ? max(2, Int((t.totalMs / 1000 / t.targetInterval).rounded(.up))) : 1))
        if samples.count > 90 { samples.removeFirst() }
        if t.isLate { late += 1 }
        scopes += t.recomposedScopes
    }

    private func publish(_ hz: Int) {
        // Frames in a row until now, at most a second. A late frame counts for every turn of the screen it took; waiting for
        // the next key or finger counts for nothing, as there is nothing to draw then.
        var run: [Sample] = []
        for s in samples.reversed() {
            if let next = run.last, next.at - s.at > 0.1 || run[0].at - s.at > 1 { break }
            run.append(s)
        }
        var n = shown.untrackedValue
        n.bars = samples; n.hz = hz; n.late = late; n.scopes = scopes
        // A frame or two on their own say nothing: the last real run stays.
        if run.count > 5 {
        // The turns between two frames of the run, from their times: a frame on time after a gap still missed them.
        let turns = run.indices.reduce(0) { sum, i in
            sum + (i + 1 < run.count ? max(run[i].turns, Int(((run[i].at - run[i + 1].at) * Double(hz)).rounded())) : run[i].turns)
        }
        n.fps = Int((Double(hz * run.count) / Double(turns)).rounded())
        let own = run.map { $0.recompose + $0.layout + $0.record }, count = Double(run.count)
        n.swift = own.reduce(0, +) / count; n.worst = own.max() ?? 0
        n.total = run.map(\.total).reduce(0, +) / count; n.gpu = run.map(\.gpu).reduce(0, +) / count
        }
        n.runs = Recompositions.order.map { "\($0) ×\(Recompositions.counts[$0] ?? 0)" }.joined(separator: "   ")
        own = 1          // the frame that shows these numbers is not one of them
        shown.value = n
    }

    func reset() { samples.removeAll(); late = 0; scopes = 0; Recompositions.reset(); held.removeAll(); shown.value = Shown() }
}

private let recomposeColor = Color(0xFF4F9DFF), layoutColor = Color(0xFF4CD07D), recordColor = Color(0xFFFFA940), restColor = Color(0xFF6B6B75)
// The same as text on a light panel.
private let layoutInk = Color(0xFF146C36), recordInk = Color(0xFF8A4B00)

@Composable
func FramePanel() {
    let stats = remember { FrameStats() }, open = rememberSaveable { mutableStateOf(false) }
    DisposableEffect("frames") {
        ComposeView.current?.onFrame = { stats.add($0) }
        return { ComposeView.current?.onFrame = nil }
    }
    let s = stats.shown.value, c = MaterialThemeValues.colorScheme, dim = c.onSurfaceVariant
    let dark = LocalColorScheme.current.isDark
    Column(Modifier.empty.fillMaxWidth().background(c.surfaceContainer).clickable(onClickLabel: open.value ? "show less" : "show the graph") { open.value.toggle() }
            .navigationBarsPadding().padding(horizontal: 16, vertical: 8), spacing: 8) {
        Row(Modifier.empty.fillMaxWidth(), spacing: 12, verticalAlignment: .center) {
            Text("\(s.fps) fps", modifier: Modifier.empty.width(64), size: 14, role: .mono, color: s.late == 0 ? (dark ? layoutColor : layoutInk) : (dark ? recordColor : recordInk), maxLines: 1)
            Text("late \(s.late)", modifier: Modifier.empty.width(72), size: 12, role: .mono, color: dim, maxLines: 1)
            Text("Swift \(ms(s.swift)) ms", modifier: Modifier.empty.weight(1), size: 12, role: .mono, color: dim, maxLines: 1)
            Text(open.value ? "▾" : "▴", size: 14, color: dim)
        }
        if open.value {
            Canvas(Modifier.empty.fillMaxWidth().height(96).clip(.rounded(6)).background(c.surfaceContainerLowest)) { d in
                let w = d.size.width / 90, h = d.size.height, scale = h / 20
                for (i, b) in s.bars.enumerated() {
                    let x = d.size.width - CGFloat(s.bars.count - i) * w
                    var y = h
                    d.drawRect(restColor.copy(alpha: 0.45), topLeft: CGPoint(x: x, y: h - min(h, b.total * scale)), size: CGSize(width: w - 0.8, height: min(h, b.total * scale)))
                    for (v, c) in [(b.recompose, recomposeColor), (b.layout, layoutColor), (b.record, recordColor)] {
                        let part = min(y, v * scale); y -= part
                        d.drawRect(c, topLeft: CGPoint(x: x, y: y), size: CGSize(width: w - 0.8, height: part))
                    }
                    if b.late { d.drawRect(Color(0xFFFF5A5A), topLeft: CGPoint(x: x, y: 0), size: CGSize(width: w - 0.8, height: 3)) }
                }
                for budget in [8.33, 16.67] { d.drawRect(c.onSurface.copy(alpha: 0.35), topLeft: CGPoint(x: 0, y: h - budget * scale), size: CGSize(width: d.size.width, height: 0.7)) }
            }
            FlowRow(horizontalArrangement: .spacedBy(12), verticalArrangement: .spacedBy(4)) {
                Key("recompose", recomposeColor); Key("layout", layoutColor); Key("draw", recordColor); Key("Android's part", restColor); Key("late", Color(0xFFFF5A5A))
            }
            Text("worst \(ms(s.worst)) ms · whole frame \(ms(s.total)) · GPU \(ms(s.gpu)) · display \(s.hz) Hz · lines at 8.3 and 16.7 ms", size: 12, color: dim)
            Text("\(s.scopes) composables run again\(s.runs.isEmpty ? "" : "   " + s.runs)", size: 12, color: dim, maxLines: 3)
            Button("Reset") { stats.reset() }
        }
    }
}

@Composable
func Key(_ name: String, _ color: Color) {
    Row(spacing: 5, verticalAlignment: .center) {
        Box(Modifier.empty.size(8).background(color, cornerRadius: 2))
        Text(name, size: 11, color: MaterialThemeValues.colorScheme.onSurfaceVariant)
    }
}

/// One decimal, without Foundation.
private func ms(_ v: Double) -> String { let t = Int((v * 10).rounded()); return "\(t / 10).\(t % 10)" }
