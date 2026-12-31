#if canImport(UIKit)
import UIKit
#endif
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// A deliberately heavy screen: many nested cards (rows of stats, chips, progress, a 24-bar live chart).
/// "Live" advances a frame tick every vsync.
///  - scoped: only each card's chart reads the tick → only charts recompose (Compose best practice).
///  - full: the tick is passed as a parameter → every visible card recomposes every frame (worst case).
@Composable
func ComplexScreen() {
    Recompositions.track("ComplexScreen")
    let cardCount = remember { mutableStateOf(60) }
    let live = remember { mutableStateOf(true) }
    let fullRecompose = remember { mutableStateOf(false) }
    let tick = remember { mutableStateOf(0) }
    let listState = rememberLazyListState()
    ScrollStress(listState)

    LaunchedEffect(live.value) { clock in
        guard live.value else { return }
        while !Task.isCancelled {
            _ = await clock.awaitFrame()
            tick.value &+= 1
        }
    }

    Column(Modifier.fillMaxSize().padding(horizontal: pagePadding, vertical: min(20, pagePadding)), spacing: 10) {
        ScreenHeader(title: "Complex dashboard",
                     subtitle: "Deep nesting, ~70 nodes per card, live charts. Compare scoped vs full recomposition.")
        FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
            Button("12 cards") { cardCount.value = 12 }
            Button("60") { cardCount.value = 60 }
            Button("300") { cardCount.value = 300 }
            Button("2000") { cardCount.value = 2000 }
        }
        FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
            Button(live.value ? "Live: on" : "Live: off") { live.value.toggle() }
            Button(fullRecompose.value ? "Mode: full" : "Mode: scoped") { fullRecompose.value.toggle() }
            Text("\(cardCount.value) cards in a lazy list · ≈70 nodes each, only the visible ones composed", size: 13, role: .mono, color: .secondaryText)
        }
        let full = fullRecompose.value
        LazyColumn(Modifier.fillMaxWidth().weight(1), state: listState, spacing: 12) { scope in
            scope.items(count: cardCount.value, key: { $0 }, contentType: { _ in "card" }) { i in
                if full {
                    DashboardCard(index: i, tickValue: tick.value, tick: nil)
                } else {
                    DashboardCard(index: i, tickValue: 0, tick: tick)
                }
            }
        }
    }
}

private let palette: [Color] = [.blue, .green, Color(0.95, 0.55, 0.2), Color(0.75, 0.4, 0.95), Color(0.95, 0.35, 0.45)]

@Composable
func DashboardCard(index: Int, tickValue: Int, tick: MutableState<Int>?) {
    let accent = palette[index % palette.count]
    let starred = rememberSaveable { mutableStateOf(false) }
    Column(Modifier.fillMaxWidth().background(.card, cornerRadius: 16).padding(16), spacing: 12) {
        Row(Modifier.fillMaxWidth(), spacing: 12) {
            Box(Modifier.size(44, 44).background(.fill(accent), cornerRadius: 12), contentAlignment: .center) {
                Text("\(index % 100)", size: 16, role: .semibold)
            }
            Column(Modifier.weight(1), spacing: 2) {
                Text("Service \(index) · region \(["us-east", "eu-west", "ap-south"][index % 3])", size: 17, role: .semibold, maxLines: 1)
                Text("Latency, throughput and error budget for the last hour. Tap the star to pin this card to the top of your dashboard.",
                     size: 13, color: .secondaryText)
            }
            Box(Modifier.size(36, 36).background(starred.value ? .both(Color(1, 0.93, 0.7), Color(0.4, 0.33, 0.1)) : .cardHigh, cornerRadius: 18)
                    .clickable { starred.value.toggle() }, contentAlignment: .center) {
                Text(starred.value ? "★" : "☆", size: 18, color: starred.value ? .both(Color(0.6, 0.45, 0), Color(1, 0.8, 0.2)) : .both(Color(0.1, 0.1, 0.11), .gray))
            }
        }
        Row(Modifier.fillMaxWidth(), spacing: 8) {
            MetricTile(label: "p50", value: "\(12 + index % 9) ms", accent: accent)
            MetricTile(label: "p99", value: "\(80 + index % 40) ms", accent: accent)
            MetricTile(label: "rps", value: "\(1000 + index * 13 % 900)", accent: accent)
            MetricTile(label: "errors", value: "0.\(index % 10)%", accent: accent)
        }
        if let tick {
            ScopedChart(index: index, tick: tick, accent: accent)
        } else {
            LiveChart(index: index, t: tickValue, accent: accent)
        }
        Row(Modifier.fillMaxWidth(), spacing: 6) {
            for tag in ["prod", "k8s", "v\(index % 7).\(index % 4)", index % 2 == 0 ? "canary" : "stable"] {
                key(tag) {
                    Box(Modifier.background(.cardHigh, cornerRadius: 8).padding(horizontal: 8, vertical: 4)) {
                        Text(tag, size: 12, role: .medium, color: .secondaryText, maxLines: 1)
                    }
                }
            }
        }
        BudgetBar(label: "CPU", fraction: Float(index * 37 % 100) / 100, accent: accent)
        BudgetBar(label: "Memory", fraction: Float(index * 53 % 100) / 100, accent: accent)
    }
}

@Composable
func MetricTile(label: String, value: String, accent: Color) {
    Column(Modifier.weight(1).background(.both(Color(0.9, 0.9, 0.92), Color(0.14, 0.14, 0.15)), cornerRadius: 10).padding(10), spacing: 2) {
        Text(value, size: 16, role: .semibold, maxLines: 1)
        Text(label, size: 11, role: .medium, color: .ink(accent), maxLines: 1)
    }
}

/// Reads the tick itself: only this scope recomposes each frame.
@Composable
func ScopedChart(index: Int, tick: MutableState<Int>, accent: Color) {
    LiveChart(index: index, t: tick.value, accent: accent)
}

@Composable
func LiveChart(index: Int, t: Int, accent: Color) {
    Row(Modifier.fillMaxWidth().height(64).background(.both(Color(0.9, 0.9, 0.92), Color(0.09, 0.09, 0.1)), cornerRadius: 10).padding(8),
        spacing: 3, verticalAlignment: .bottom) {
        for i in 0..<24 {
            let phase = Double(t) * 0.06 + Double(i) * 0.45 + Double(index)
            let h = 6 + 42 * (0.5 + 0.5 * sin(phase))
            key(i) { Box(Modifier.weight(1).height(CGFloat(h)).background(accent, cornerRadius: 2)) }
        }
    }
}

@Composable
func BudgetBar(label: String, fraction: Float, accent: Color) {
    Row(Modifier.fillMaxWidth(), spacing: 10) {
        Text(label, modifier: Modifier.width(64), size: 12, color: .secondaryText, maxLines: 1)
        Box(Modifier.weight(1).height(8).background(.cardHigh, cornerRadius: 4)) {
            Box(Modifier.fillMaxWidth(CGFloat(fraction)).height(8).background(accent, cornerRadius: 4))
        }
        Text("\(Int(fraction * 100))%", modifier: Modifier.width(40), size: 12, role: .mono, color: .secondaryText, maxLines: 1)
    }
}
