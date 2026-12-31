#if canImport(UIKit)
import UIKit
#endif
#if canImport(UIKit)
import Foundation
#endif
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// Toggling the panel adds/removes a subtree with LaunchedEffect, DisposableEffect, a
/// RememberObserver and lifecycle effects. The log shows the order callbacks arrive in.
@Composable
func EffectsScreen() {
    Recompositions.track("EffectsScreen")
    let log: SnapshotStateList<String> = remember { mutableStateListOf() }
    let shown = remember { mutableStateOf(false) }
    let effectKey = remember { mutableStateOf(0) }

    Column(Modifier.fillMaxSize().padding(pagePadding), spacing: 12) {
        ScreenHeader(title: "Effects & lifecycle",
                     subtitle: "Enter/leave the composition and change effect keys; watch the callback order.")
        FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
            Button(shown.value ? "Remove panel" : "Add panel") { shown.value.toggle() }
            Button("Change key", enabled: shown.value) { effectKey.value += 1 }
            Button("Clear log") { log.removeAll() }
        }
        if shown.value {
            EffectsPanel(effectKey: effectKey.value, log: log)
        }
        LogView(log: log)
    }
}

final class LoggingObserver: RememberObserver {
    let log: SnapshotStateList<String>
    init(log: SnapshotStateList<String>) { self.log = log }
    func onRemembered() { log.append("RememberObserver.onRemembered") }
    func onForgotten() { log.append("RememberObserver.onForgotten") }
    func onAbandoned() { log.append("RememberObserver.onAbandoned") }
}

@Composable
func EffectsPanel(effectKey: Int, log: SnapshotStateList<String>) {
    Recompositions.track("EffectsPanel")
    let seconds = remember { mutableStateOf(0) }
    _ = remember { LoggingObserver(log: log) }

    LaunchedEffect(effectKey) { _ in
        log.append("LaunchedEffect(\(effectKey)) started")
        seconds.value = 0
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            if Task.isCancelled { break }
            seconds.value += 1
        }
        log.append("LaunchedEffect(\(effectKey)) cancelled")
    }
    DisposableEffect(effectKey) {
        log.append("DisposableEffect(\(effectKey)) enter")
        return { log.append("DisposableEffect(\(effectKey)) onDispose") }
    }
    LifecycleResumeEffect("panel") {
        log.append("LifecycleResumeEffect resume")
        return { log.append("LifecycleResumeEffect pause") }
    }
    SideEffect { /* runs after every successful composition of this scope */ }

    Column(Modifier.fillMaxWidth().background(.card, cornerRadius: 12).padding(16), spacing: 6) {
        Text("Panel (effect key \(effectKey))", size: 18, role: .semibold)
        TickerLabel(seconds: seconds)
    }
}

@Composable
func TickerLabel(seconds: MutableState<Int>) {
    Recompositions.track("TickerLabel")
    Text("LaunchedEffect ticks: \(seconds.value) s", size: 15, role: .mono, color: .ink(.green))
}

@Composable
func LogView(log: SnapshotStateList<String>, size: Modifier = Modifier.weight(1)) {
    Recompositions.track("LogView")
    let lines = Array(log.values.suffix(16))
    Column(size.fillMaxWidth().background(.both(Color(0.9, 0.9, 0.92), Color(0.06, 0.06, 0.07)), cornerRadius: 12).padding(12),
           spacing: 4) {
        Text("log (\(log.count) entries, newest last)", size: 13, role: .semibold, color: .secondaryText)
        for (i, line) in lines.enumerated() {
            key(i) { Text(line, size: 13, role: .mono) }
        }
    }
}
