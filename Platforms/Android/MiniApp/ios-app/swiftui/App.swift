import SwiftUI
import UIKit

// The dashboard of Platforms/Android/MiniApp/swift/Sources/Mini/Dashboard.swift in Apple's SwiftUI, element for element: the same cards, sizes,
// colours and words. Written as SwiftUI is meant to be: a LazyVStack, an @Observable model, and only the chart reads what moves.

/// Moves on by one with every frame of the screen.
@MainActor @Observable
final class SpeedTick: NSObject {
    private(set) var value = 0
    @ObservationIgnored private(set) var frames = 0
    @ObservationIgnored private var link: CADisplayLink?
    @ObservationIgnored private let live: Bool

    /// Gets the seconds since the frame before.
    @ObservationIgnored var onFrame: ((CFTimeInterval) -> Void)?
    @ObservationIgnored private var last: CFTimeInterval = 0

    init(live: Bool) {
        self.live = live
        super.init()
        let link = CADisplayLink(target: self, selector: #selector(frame(_:)))
        let most = Float(UIScreen.main.maximumFramesPerSecond)
        link.preferredFrameRateRange = CAFrameRateRange(minimum: most, maximum: most, preferred: most)
        link.add(to: .main, forMode: .common)
        self.link = link
    }
    @objc private func frame(_ link: CADisplayLink) {
        frames += 1
        if live { value += 1 }
        if last > 0 { onFrame?(link.timestamp - last) }
        last = link.timestamp
    }
}

private func rgb(_ v: UInt32) -> Color { Color(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255) }
private let palette = [rgb(0x0A84FF), rgb(0x34C759), rgb(0xF28C33), rgb(0xBF66F2), rgb(0xF25973)]
private let dark = rgb(0x1D1B20), grey = rgb(0x5F5F64), panel = rgb(0xE6E6EB)
private let regions = ["us-east", "eu-west", "ap-south"]

/// `full`: every visible card runs again each frame; otherwise only its chart.
struct SwiftUIDashboard: View {
    let cards: Int, full: Bool, tick: SpeedTick
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(0..<cards, id: \.self) { i in
                    if full { FullCard(index: i, tick: tick) } else { Card(index: i, now: nil, tick: tick) }
                }
            }
            .padding(16)
        }
        .background(Color.white)
    }
}

private struct FullCard: View {
    let index: Int, tick: SpeedTick
    var body: some View { Card(index: index, now: tick.value, tick: tick) }
}

private struct Words: View {
    let text: String, size: CGFloat, color: Color, weight: Font.Weight, lines: Int?
    init(_ text: String, _ size: CGFloat, _ color: Color, _ weight: Font.Weight = .regular, lines: Int? = nil) {
        self.text = text; self.size = size; self.color = color; self.weight = weight; self.lines = lines
    }
    var body: some View { Text(text).font(.system(size: size, weight: weight)).foregroundStyle(color).lineLimit(lines) }
}

private struct Card: View {
    let index: Int, now: Int?, tick: SpeedTick
    @State private var starred = false

    var body: some View {
        let accent = palette[index % palette.count]
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Words("\(index % 100)", 16, dark, .semibold)
                    .frame(width: 44, height: 44).background(accent, in: .rect(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 2) {
                    Words("Service \(index) · region \(regions[index % 3])", 17, dark, .semibold, lines: 1)
                    Words("Latency, throughput and error budget for the last hour. Tap the star to pin this card to the top of your dashboard.", 13, grey)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Words(starred ? "★" : "☆", 18, dark)
                    .frame(width: 36, height: 36).background(starred ? rgb(0xFFEDB3) : panel, in: .rect(cornerRadius: 18))
                    .onTapGesture { starred.toggle() }
            }
            HStack(spacing: 8) {
                Tile(label: "p50", value: "\(12 + index % 9) ms", accent: accent)
                Tile(label: "p99", value: "\(80 + index % 40) ms", accent: accent)
                Tile(label: "rps", value: "\(1000 + index * 13 % 900)", accent: accent)
                Tile(label: "errors", value: "0.\(index % 10)%", accent: accent)
            }
            if let now { Chart(index: index, t: now, accent: accent) } else { ScopedChart(index: index, tick: tick, accent: accent) }
            HStack(spacing: 6) {
                ForEach(["prod", "k8s", "v\(index % 7).\(index % 4)", index % 2 == 0 ? "canary" : "stable"], id: \.self) { tag in
                    Words(tag, 12, grey, .medium, lines: 1)
                        .padding(.horizontal, 8).padding(.vertical, 4).background(panel, in: .rect(cornerRadius: 8))
                }
            }
            Bar(label: "CPU", percent: index * 37 % 100, accent: accent)
            Bar(label: "Memory", percent: index * 53 % 100, accent: accent)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(rgb(0xF2F2F7), in: .rect(cornerRadius: 16))
    }
}

private struct Tile: View {
    let label: String, value: String, accent: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Words(value, 16, dark, .semibold, lines: 1)
            Words(label, 11, accent, .medium, lines: 1)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(panel, in: .rect(cornerRadius: 10))
    }
}

/// Reads the tick itself, so only this runs again each frame.
private struct ScopedChart: View {
    let index: Int, tick: SpeedTick, accent: Color
    var body: some View { Chart(index: index, t: tick.value, accent: accent) }
}

private struct Chart: View {
    let index: Int, t: Int, accent: Color
    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(0..<24, id: \.self) { i in
                RoundedRectangle(cornerRadius: 2, style: .circular).fill(accent).frame(maxWidth: .infinity).frame(height: height(i))
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity).frame(height: 64, alignment: .bottom)
        .background(panel, in: .rect(cornerRadius: 10))
    }
    private func height(_ i: Int) -> CGFloat {
        let phase = Double(t) * 0.06 + Double(i) * 0.45 + Double(index)
        return 6 + 42 * (0.5 + 0.5 * sin(phase))
    }
}

private struct Bar: View {
    let label: String, percent: Int, accent: Color
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Words(label, 12, grey, lines: 1).frame(width: 64, alignment: .leading)
            GeometryReader { g in
                RoundedRectangle(cornerRadius: 4).fill(accent).frame(width: g.size.width * CGFloat(percent) / 100)
            }
            .frame(height: 8).background(panel, in: .rect(cornerRadius: 4))
            Words("\(percent)%", 12, grey, lines: 1).frame(width: 40, alignment: .leading)
        }
    }
}

// The document page of Platforms/Android/MiniApp/swift/Sources/Mini/MarkdownPage.swift: the same parsing rules, blocks, sizes and colours.

enum BlockKind { case h1, h2, h3, text, bullet, quote, code, table }
struct Block: Identifiable { let id: Int; let kind: BlockKind; let text: String; var rows: [[String]] = [] }

private func add(_ out: inout [Block], _ kind: BlockKind, _ text: String, _ rows: [[String]] = []) {
    out.append(Block(id: out.count, kind: kind, text: text, rows: rows))
}

func parseMarkdown(_ s: String) -> [Block] {
    var out: [Block] = [], code: [String]? = nil, table: [[String]] = []
    for sub in s.split(separator: "\n", omittingEmptySubsequences: false) {
        let l = String(sub)
        if l.hasPrefix("```") { if let c = code { add(&out, .code, c.joined(separator: "\n")); code = nil } else { code = [] }; continue }
        if code != nil { code!.append(l); continue }
        if l.hasPrefix("|") {
            if !l.hasPrefix("|-") { table.append(l.split(separator: "|").map { String($0.dropFirst().dropLast()) }) }
            continue
        }
        if !table.isEmpty { add(&out, .table, "", table); table = [] }
        if l.isEmpty { continue }
        if l.hasPrefix("### ") { add(&out, .h3, String(l.dropFirst(4))) } else if l.hasPrefix("## ") { add(&out, .h2, String(l.dropFirst(3))) }
        else if l.hasPrefix("# ") { add(&out, .h1, String(l.dropFirst(2))) } else if l.hasPrefix("- ") { add(&out, .bullet, String(l.dropFirst(2))) }
        else if l.hasPrefix("> ") { add(&out, .quote, String(l.dropFirst(2))) } else { add(&out, .text, l) }
    }
    return out
}

private enum SpanKind { case plain, bold, italic, code, link }

private func find(_ u: [UInt16], _ c: UInt16, _ from: Int, double: Bool = false) -> Int? {
    var j = from
    while j < u.count { if u[j] == c && (!double || (j + 1 < u.count && u[j + 1] == c)) { return j }; j += 1 }
    return nil
}

private func run(_ u: ArraySlice<UInt16>, _ kind: SpanKind, _ size: CGFloat) -> AttributedString {
    var a = AttributedString(String(decoding: u, as: UTF16.self))
    switch kind {
    case .plain: break
    case .bold: a.font = .system(size: size, weight: .bold)
    case .italic: a.font = .system(size: size).italic()
    case .code:
        a.font = .system(size: 14, design: .monospaced)
        a.backgroundColor = rgb(0xECE6F0)
    case .link:
        a.foregroundColor = rgb(0x0B57D0)
        a.underlineStyle = .single
    }
    return a
}

/// The text of one paragraph with its bold, italic, code and link runs.
private func inline(_ s: String) -> AttributedString {
    let u = Array(s.utf16); var out = AttributedString(), i = 0, plain = 0
    let star = UInt16(42), tick = UInt16(96), open = UInt16(91), close = UInt16(93), paren = UInt16(41)
    while i < u.count {
        var kind = SpanKind.plain, a = 0, b = 0, next = 0
        if u[i] == star, i + 1 < u.count, u[i + 1] == star, let e = find(u, star, i + 2, double: true) { (kind, a, b, next) = (.bold, i + 2, e, e + 2) }
        else if u[i] == star, let e = find(u, star, i + 1) { (kind, a, b, next) = (.italic, i + 1, e, e + 1) }
        else if u[i] == tick, let e = find(u, tick, i + 1) { (kind, a, b, next) = (.code, i + 1, e, e + 1) }
        else if u[i] == open, let e = find(u, close, i + 1), let p = find(u, paren, e) { (kind, a, b, next) = (.link, i + 1, e, p + 1) }
        else { i += 1; continue }
        if plain < i { out += run(u[plain..<i], .plain, 16) }
        out += run(u[a..<b], kind, 16)
        i = next; plain = next
    }
    if plain < u.count { out += run(u[plain...], .plain, 16) }
    return out
}

/// The characters the page shows, without the bullets. The four speed test apps must count the same.
func shownCharacters(_ all: [Block]) -> Int {
    var n = 0
    for b in all {
        switch b.kind {
        case .h1, .h2, .h3, .code: n += b.text.utf16.count
        case .text, .bullet, .quote: n += String(inline(b.text).characters).utf16.count
        case .table:
            for cells in b.rows { for c in cells { n += c.utf16.count } }
        }
    }
    return n
}

private struct BlockView: View {
    let block: Block
    var body: some View {
        switch block.kind {
        case .h1: Words(block.text, 28, dark, .bold)
        case .h2: Words(block.text, 22, dark, .bold).padding(.top, 12)
        case .h3: Words(block.text, 18, dark, .semibold).padding(.top, 4)
        case .text: Text(inline(block.text)).font(.system(size: 16)).foregroundStyle(dark)
        case .bullet:
            HStack(alignment: .top, spacing: 8) {
                Words("•", 16, dark)
                Text(inline(block.text)).font(.system(size: 16)).foregroundStyle(dark).frame(maxWidth: .infinity, alignment: .leading)
            }
        case .quote:
            Text(inline(block.text)).font(.system(size: 16)).foregroundStyle(rgb(0x49454F))
                .padding(.leading, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(alignment: .leading) { Rectangle().fill(rgb(0xCAC4D0)).frame(width: 4) }
        case .code:
            ScrollView(.horizontal) {
                Text(block.text).font(.system(size: 13, design: .monospaced)).foregroundStyle(dark).fixedSize().padding(12)
            }
            .scrollIndicators(.hidden)
            .background(rgb(0xECE6F0))
            .clipShape(.rect(cornerRadius: 8))
        case .table:
            VStack(spacing: 0) {
                ForEach(block.rows.indices, id: \.self) { r in
                    HStack(alignment: .top, spacing: 0) {
                        ForEach(block.rows[r].indices, id: \.self) { c in
                            Words(block.rows[r][c], 14, dark, r == 0 ? .bold : .regular)
                                .padding(8)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .background(r % 2 == 0 ? rgb(0xF3EDF7) : Color.white)
                }
            }
            .border(rgb(0xCAC4D0), width: 1)
        }
    }
}

/// The speed test's scroll, one step a frame: 360 points a second (6 a frame at 60), down to the end and back.
@MainActor
final class AutoScroll {
    var offset: CGFloat = 0, end: CGFloat = 0
    private var down = true

    /// Where to go next, once the list has told its size.
    func next(_ seconds: CFTimeInterval) -> CGFloat? {
        guard end > 0 else { return nil }
        if down ? offset >= end - 0.5 : offset <= 0.5 { down.toggle() }
        return min(end, max(0, offset + CGFloat(down ? 360 * seconds : -360 * seconds)))
    }
}

struct SwiftUIDocument: View {
    let blocks: [Block], tick: SpeedTick
    @State private var position = ScrollPosition(edge: .top)
    @State private var scroll = AutoScroll()

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    ForEach(blocks) { block in
                        BlockView(block: block).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16)
                    }
                }
            }
            .scrollPosition($position)
            // x: where the list is, y: as far as it goes.
            .onScrollGeometryChange(for: CGPoint.self) { g in
                CGPoint(x: g.contentOffset.y + g.contentInsets.top, y: max(0, g.contentSize.height - g.containerSize.height))
            } action: { _, new in
                scroll.offset = new.x
                scroll.end = new.y
            }
        }
        .background(Color.white)
        .ignoresSafeArea()
        .onAppear {
            tick.onFrame = { seconds in
                if let y = scroll.next(seconds) { position.scrollTo(y: y) }
            }
        }
    }
}

/// `MC_SPEED=dashboard`, `dashboardFull`, `dashboardStill` or `document`, as the other apps.
@main
final class App: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        application.isIdleTimerDisabled = true
        let page = ProcessInfo.processInfo.environment["MC_SPEED"] ?? "dashboard", still = page == "dashboardStill"
        let tick = SpeedTick(live: !still && page != "document")
        let window = UIWindow(frame: UIScreen.main.bounds)
        if page == "document" {
            let blocks = parseMarkdown(try! String(contentsOf: Bundle.main.url(forResource: "doc", withExtension: "md")!, encoding: .utf8))
            print("document blocks=\(blocks.count) characters=\(shownCharacters(blocks))")
            fflush(stdout)
            window.rootViewController = UIHostingController(rootView: SwiftUIDocument(blocks: blocks, tick: tick))
        } else {
            window.rootViewController = UIHostingController(rootView: SwiftUIDashboard(cards: still ? 300 : 60, full: page == "dashboardFull", tick: tick))
        }
        window.makeKeyAndVisible()
        self.window = window
        Task { await measure(tick) }
        return true
    }

    private func cpuSeconds() -> Double {
        var u = rusage()
        getrusage(RUSAGE_SELF, &u)
        return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
    }

    /// Cycles and instructions of the whole process: its milliseconds grow when the system slows the processor down, these don't.
    private func work() -> (cycles: Double, instructions: Double) {
        typealias Usage = @convention(c) (Int32, Int32, UnsafeMutableRawPointer) -> Int32
        guard let f = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "proc_pid_rusage") else { return (0, 0) }
        var v = [UInt64](repeating: 0, count: 64)       // rusage_info_v4: 16 bytes, then numbers
        guard v.withUnsafeMutableBytes({ unsafeBitCast(f, to: Usage.self)(getpid(), 4, $0.baseAddress!) }) == 0 else { return (0, 0) }
        return (Double(v[32]), Double(v[31]))
    }

    /// The same line as the other two print. SwiftUI's drawing happens in a process of the system, which this doesn't see.
    private func measure(_ tick: SpeedTick) async {
        for (name, seconds) in [("warmup", 15.0), ("measured", 10.0)] {
            let first = tick.frames, before = work(), cpu = cpuSeconds(), start = CACurrentMediaTime()
            try? await Task.sleep(for: .seconds(seconds))
            let used = cpuSeconds() - cpu, percent = Int(used * 100 / (CACurrentMediaTime() - start)), count = tick.frames - first
            let after = work()
            print("\(name) frames=\(count) cpums=\(String(format: "%.2f", used * 1000 / Double(max(1, count)))) percent=\(percent) mcycles=\(String(format: "%.2f", (after.cycles - before.cycles) / 1e6 / Double(max(1, count)))) minstructions=\(String(format: "%.2f", (after.instructions - before.instructions) / 1e6 / Double(max(1, count))))")
            fflush(stdout)
        }
    }
}
