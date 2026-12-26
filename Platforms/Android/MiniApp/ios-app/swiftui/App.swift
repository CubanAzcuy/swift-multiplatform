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

    init(live: Bool) {
        self.live = live
        super.init()
        let link = CADisplayLink(target: self, selector: #selector(frame))
        let most = Float(UIScreen.main.maximumFramesPerSecond)
        link.preferredFrameRateRange = CAFrameRateRange(minimum: most, maximum: most, preferred: most)
        link.add(to: .main, forMode: .common)
        self.link = link
    }
    @objc private func frame() {
        frames += 1
        if live { value += 1 }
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

/// `MC_SPEED=dashboard`, `dashboardFull` or `dashboardStill`, as the other two apps.
@main
final class App: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        application.isIdleTimerDisabled = true
        let page = ProcessInfo.processInfo.environment["MC_SPEED"] ?? "dashboard", still = page == "dashboardStill"
        let tick = SpeedTick(live: !still)
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = UIHostingController(rootView: SwiftUIDashboard(cards: still ? 300 : 60, full: page == "dashboardFull", tick: tick))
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

    /// The same line as the other two print. SwiftUI's drawing happens in a process of the system, which this doesn't see.
    private func measure(_ tick: SpeedTick) async {
        for (name, seconds) in [("warmup", 15.0), ("measured", 10.0)] {
            let first = tick.frames, cpu = cpuSeconds(), start = CACurrentMediaTime()
            try? await Task.sleep(for: .seconds(seconds))
            let used = cpuSeconds() - cpu, percent = Int(used * 100 / (CACurrentMediaTime() - start)), count = tick.frames - first
            print("\(name) frames=\(count) cpums=\(String(format: "%.2f", used * 1000 / Double(max(1, count)))) percent=\(percent)")
            fflush(stdout)
        }
    }
}
