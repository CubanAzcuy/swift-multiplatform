#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// The Lab app's complex dashboard, as Dashboard.kt: about 70 elements a card and a chart that moves every frame.
private let dashPalette = [Color(0xFF0A84FF), Color(0xFF34C759), Color(0xFFF28C33), Color(0xFFBF66F2), Color(0xFFF25973)]
private let dashDark = Color(0xFF1D1B20), dashGrey = Color(0xFF5F5F64), dashPanel = Color(0xFFE6E6EB)
private let dashRegions = ["us-east", "eu-west", "ap-south"]

/// `full`: every visible card runs again each frame; otherwise only its chart. `live`: the chart moves.
@Composable
func DashboardScreen(cards: Int, live: Bool, full: Bool) {
    let tick = remember { mutableStateOf(0) }
    LaunchedEffect(live) { _ in
        while live, !Task.isCancelled { _ = try? await withFrameNanos { _ in tick.value += 1 } }
    }
    LazyColumn(Modifier.empty.fillMaxSize().background(.white), contentPadding: EdgeInsets(horizontal: 16, vertical: 16), verticalArrangement: .spacedBy(12)) { scope in
        scope.items(count: cards, key: { $0 }, contentType: { _ in "card" }) { i in
            if full { DashCard(i, tick.value, nil) } else { DashCard(i, 0, tick) }
        }
    }
}

@Composable
private func DashText(_ text: String, _ size: CGFloat, _ color: Color, _ weight: FontWeight = .normal, maxLines: Int = .max, modifier: Modifier = .empty) {
    BasicText(text, modifier: modifier, style: TextStyle(color: color, fontSize: .sp(size), fontWeight: weight), maxLines: maxLines)
}

@Composable
private func DashCard(_ index: Int, _ tickValue: Int, _ tick: MutableState<Int>?) {
    rowBodies += 1
    let accent = dashPalette[index % dashPalette.count]
    let starred = rememberSaveable { mutableStateOf(false) }
    Column(Modifier.empty.fillMaxWidth().background(Color(0xFFF2F2F7), shape: .rounded(16)).padding(16), spacing: 12) {
        Row(Modifier.empty.fillMaxWidth(), spacing: 12) {
            Box(Modifier.empty.size(44).background(accent, shape: .rounded(12)), contentAlignment: .center) { DashText("\(index % 100)", 16, dashDark, .semiBold) }
            Column(Modifier.empty.weight(1), spacing: 2) {
                DashText("Service \(index) · region \(dashRegions[index % 3])", 17, dashDark, .semiBold, maxLines: 1)
                DashText("Latency, throughput and error budget for the last hour. Tap the star to pin this card to the top of your dashboard.", 13, dashGrey)
            }
            Box(Modifier.empty.size(36).background(starred.value ? Color(0xFFFFEDB3) : dashPanel, shape: .rounded(18)).clickable { starred.value.toggle() }, contentAlignment: .center) {
                DashText(starred.value ? "★" : "☆", 18, dashDark)
            }
        }
        Row(Modifier.empty.fillMaxWidth(), spacing: 8) {
            DashTile("p50", "\(12 + index % 9) ms", accent)
            DashTile("p99", "\(80 + index % 40) ms", accent)
            DashTile("rps", "\(1000 + index * 13 % 900)", accent)
            DashTile("errors", "0.\(index % 10)%", accent)
        }
        if let tick { DashScopedChart(index, tick, accent) } else { DashChart(index, tickValue, accent) }
        Row(Modifier.empty.fillMaxWidth(), spacing: 6) {
            for tag in ["prod", "k8s", "v\(index % 7).\(index % 4)", index % 2 == 0 ? "canary" : "stable"] {
                key(tag) {
                    Box(Modifier.empty.background(dashPanel, shape: .rounded(8)).padding(horizontal: 8, vertical: 4)) { DashText(tag, 12, dashGrey, .medium, maxLines: 1) }
                }
            }
        }
        DashBar("CPU", index * 37 % 100, accent)
        DashBar("Memory", index * 53 % 100, accent)
    }
}

@Composable
private func DashTile(_ label: String, _ value: String, _ accent: Color) {
    Column(Modifier.empty.weight(1).background(dashPanel, shape: .rounded(10)).padding(10), spacing: 2) {
        DashText(value, 16, dashDark, .semiBold, maxLines: 1)
        DashText(label, 11, accent, .medium, maxLines: 1)
    }
}

/// Reads the tick itself, so only this runs again each frame.
@Composable
private func DashScopedChart(_ index: Int, _ tick: MutableState<Int>, _ accent: Color) { DashChart(index, tick.value, accent) }

@Composable
private func DashChart(_ index: Int, _ t: Int, _ accent: Color) {
    Row(Modifier.empty.fillMaxWidth().height(64).background(dashPanel, shape: .rounded(10)).padding(8), spacing: 3, verticalAlignment: .bottom) {
        for i in 0..<24 {
            let phase: Double = Double(t) * 0.06 + Double(i) * 0.45 + Double(index)
            let h: Double = 6 + 42 * (0.5 + 0.5 * sin(phase))
            key(i) { Box(Modifier.empty.weight(1).height(CGFloat(h)).background(accent, shape: .rounded(2))) }
        }
    }
}

@Composable
private func DashBar(_ label: String, _ percent: Int, _ accent: Color) {
    Row(Modifier.empty.fillMaxWidth(), spacing: 10) {
        DashText(label, 12, dashGrey, maxLines: 1, modifier: Modifier.empty.width(64))
        Box(Modifier.empty.weight(1).height(8).background(dashPanel, shape: .rounded(4))) {
            Box(Modifier.empty.fillMaxWidth(CGFloat(percent) / 100).height(8).background(accent, shape: .rounded(4)))
        }
        DashText("\(percent)%", 12, dashGrey, maxLines: 1, modifier: Modifier.empty.width(40))
    }
}
