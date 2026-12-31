#if canImport(UIKit)
import UIKit
#endif
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// animateFloatAsState springs driven by the frame clock. While moving, the status bar should show
/// "rendering"; when every spring settles it should drop back to "idle (0 Hz)".
@Composable
func AnimationScreen() {
    Recompositions.track("AnimationScreen")
    let on = remember { mutableStateOf(false) }
    let scroll = rememberScrollState()
    LaunchedEffect("scrollEnd") { _ in     // MC_SCROLL_END=1: jump to the bottom (screenshot checks)
        guard ProcessInfo.processInfo.environment["MC_SCROLL_END"] != nil else { return }
        try? await Task.sleep(nanoseconds: 300_000_000)
        scroll.scrollTo(scroll.maxValue.isFinite ? scroll.maxValue : 100_000)
    }

    Column(Modifier.fillMaxSize().verticalScroll(scroll).padding(pagePadding), spacing: 14) {
        ScreenHeader(title: "Animation",
                     subtitle: "Springs with different stiffness / damping. Retarget mid-flight by toggling again.")
        Button(on.value ? "Animate back" : "Animate") { on.value.toggle() }
        SpringBar(label: "stiffness 400, damping 1.0", target: on.value ? 1 : 0, stiffness: 400, damping: 1)
        SpringBar(label: "stiffness 200, damping 0.5", target: on.value ? 1 : 0, stiffness: 200, damping: 0.5)
        SpringBar(label: "stiffness 50, damping 0.3", target: on.value ? 1 : 0, stiffness: 50, damping: 0.3)
        SpringBar(label: "stiffness 1500, damping 0.75", target: on.value ? 1 : 0, stiffness: 1500, damping: 0.75)
        TransitionsDemo()
        LookaheadDemo()
        SharedTransitionDemo()
        SymbolEffectsDemo()
    }
}

#if canImport(UIKit)
/// AnimatedImageVector → SF Symbol effects (rememberAnimatedVectorPainter, atEnd toggles).
@Composable
func SymbolEffectsDemo() {
    let atEnd = remember { mutableStateOf(false) }
    Text("AnimatedImageVector · SF Symbol effects", size: 20, role: .semibold)
    Button("Play") { atEnd.value.toggle() }
    Row(spacing: 22) {
        let effects: [(String, AnimatedSymbolEffect, String)] = [
            ("heart.fill", .bounce, "bounce"), ("bell.fill", .pulse, "pulse"), ("wifi", .variableColor, "variableColor"),
            ("play.fill", .replace(to: "pause.fill"), "replace"), ("star.fill", .scaleUp, "scaleUp"), ("arrow.clockwise", .rotate, "rotate"),
        ]
        for (name, effect, label) in effects {
            Column(spacing: 6, horizontalAlignment: .center) {
                Image(painter: rememberAnimatedVectorPainter(.symbol(name, effect: effect, pointSize: 30), atEnd: atEnd.value),
                      contentDescription: label, modifier: Modifier.size(40, 40), colorFilter: .tint(.blue))
                Text(label, size: 11, color: .secondaryText)
            }
        }
    }
}
#endif

/// SharedTransitionLayout: tap a tile and it flies into the detail card (sharedElement); the title morphs
/// with sharedBounds. Tap the card to go back.
@Composable
func SharedTransitionDemo() {
    let selected = remember { mutableStateOf(-1) }
    let colors = [Color.blue, Color(0.9, 0.35, 0.3), Color(0.2, 0.7, 0.45), Color(0.6, 0.4, 0.9)]
    LaunchedEffect("sharedSelect") { _ in       // MC_SHARED_SELECT=<ms>: open item 1 after that delay (snapshots)
        guard let ms = ProcessInfo.processInfo.environment["MC_SHARED_SELECT"].flatMap(UInt64.init) else { return }
        try? await Task.sleep(nanoseconds: ms * 1_000_000)
        selected.value = 1
    }
    Text("SharedTransitionLayout", size: 20, role: .semibold)
    SharedTransitionLayout(Modifier.fillMaxWidth().height(260)) { scope in
        // SharedTransitionLayout hands no least size on (as Compose): the card fills it only when the content asks.
        AnimatedContent(selected.value, modifier: Modifier.fillMaxSize()) { av, sel in
            if sel < 0 {
                Row(spacing: 12) {
                    for i in 0..<4 {
                        Column(Modifier.clickable { selected.value = i }, spacing: 6) {
                            Box(Modifier.sharedElement(scope.rememberSharedContentState(key: "tile\(i)"), animatedVisibilityScope: av)
                                    .size(72, 72).background(colors[i], cornerRadius: 14))
                            Text("Item \(i)", modifier: Modifier.sharedBounds(scope.rememberSharedContentState(key: "title\(i)"),
                                                                             animatedVisibilityScope: av), size: 13)
                        }
                    }
                }
            } else {
                Row(Modifier.fillMaxWidth().background(Color(0.5, 0.5, 0.5, 0.12), cornerRadius: 18).padding(16)
                        .clickable { selected.value = -1 }, spacing: 16) {
                    Box(Modifier.sharedElement(scope.rememberSharedContentState(key: "tile\(sel)"), animatedVisibilityScope: av)
                            .size(220, 220).background(colors[sel], cornerRadius: 28))
                    Column(spacing: 8) {
                        Text("Item \(sel)", modifier: Modifier.sharedBounds(scope.rememberSharedContentState(key: "title\(sel)"),
                                                                           animatedVisibilityScope: av), size: 28, role: .semibold)
                        Text("Shared element detail. Tap to go back.", size: 14, color: .secondaryText)
                    }
                }
            }
        }
    }
}

/// LookaheadScope + animateBounds: chips re-flow (FlowRow width change) and each springs from where it was
/// to its lookahead position; the selected chip grows.
@Composable
func LookaheadDemo() {
    let narrow = remember { mutableStateOf(false) }
    let selected = remember { mutableStateOf(1) }
    Text("LookaheadScope · animateBounds", size: 20, role: .semibold)
    Button(narrow.value ? "Wide" : "Narrow") { narrow.value.toggle() }
    LookaheadScope { scope in
        FlowRow(Modifier.width(narrow.value ? 220 : 520).background(Color(0.5, 0.5, 0.5, 0.12), cornerRadius: 12).padding(10),
                horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
            for i in 0..<8 {
                let on = selected.value == i
                Box(Modifier.animateBounds(scope)
                        .size(on ? 120 : 56, 36)
                        .background(on ? Color.blue : Color(0.35, 0.55, 0.95, 0.35), cornerRadius: 18)
                        .clickable { selected.value = i }, contentAlignment: .center) {
                    Text("\(i)", color: on ? .white : LocalColorScheme.current.isDark ? .white : .black)      // the others are pale in light
                }
            }
        }
    }
}

/// androidx.compose.animation: AnimatedVisibility, AnimatedContent, Crossfade, animateContentSize,
/// updateTransition and rememberInfiniteTransition.
@Composable
func TransitionsDemo() {
    let shown = remember { mutableStateOf(true) }
    let count = remember { mutableStateOf(0) }
    let tab = remember { mutableStateOf(0) }
    let expanded = remember { mutableStateOf(false) }
    let selected = remember { mutableStateOf(false) }

    Text("Transitions", size: 20, role: .semibold)
    FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
        Button(shown.value ? "Hide panel" : "Show panel") { shown.value.toggle() }
        Button("Count +1") { count.value += 1 }
        Button("Count −1") { count.value -= 1 }
        Button("Next tab") { tab.value = (tab.value + 1) % 3 }
        Button(expanded.value ? "Collapse" : "Expand") { expanded.value.toggle() }
        Button(selected.value ? "Deselect" : "Select") { selected.value.toggle() }
    }

    AnimatedVisibility(shown.value, enter: fadeIn() + expandVertically(), exit: shrinkVertically() + fadeOut()) { _ in
        Box(Modifier.fillMaxWidth().height(70).background(.blue, cornerRadius: 12).padding(16)) {
            Text("AnimatedVisibility panel", color: .white)
        }
    }

    AnimatedContent(count.value, transitionSpec: { scope in
        let up = scope.targetState > scope.initialState
        return (slideInVertically { up ? $0 : -$0 } + fadeIn())
            .togetherWith(slideOutVertically { up ? -$0 : $0 } + fadeOut())
    }) { _, n in
        Text("count \(n)", size: 28, role: .semibold)
    }

    Crossfade(tab.value) { t in
        Box(Modifier.fillMaxWidth().height(56).background([Color.blue, .green, Color(0.9, 0.5, 0.1)][t], cornerRadius: 10).padding(16)) {
            Text("Crossfade tab \(t)", color: .white)
        }
    }

    Column(Modifier.fillMaxWidth().background(.card, cornerRadius: 12).animateContentSize().padding(16), spacing: 6) {
        Text("animateContentSize", role: .semibold)
        Text(expanded.value
             ? "Expanded: the card grows with a spring (StiffnessMediumLow) instead of jumping. Collapse to watch it shrink back."
             : "Collapsed.", color: .secondaryText)
    }

    let t = updateTransition(selected.value, label: "select")
    let size = t.animateDp(label: "size") { $0 ? 90 : 50 }
    let color = t.animateColor(label: "color") { $0 ? Color.green : Color.gray }
    let corner = t.animateDp(transitionSpec: { _ in .tween(durationMillis: 1200) }, label: "corner") { $0 ? 45 : 8 }
    Row(spacing: 16, verticalAlignment: .center) {
        Box(Modifier.size(size.value, size.value).background(color.value, cornerRadius: corner.value))
        Text(t.isRunning ? "updateTransition running" : "updateTransition idle", color: .secondaryText)
    }

    // Off at first: an endless animation asks for every frame, and the page would never come to rest.
    let pulsing = remember { mutableStateOf(false) }
    Button(pulsing.value ? "Stop pulse" : "Start pulse") { pulsing.value.toggle() }
    if pulsing.value { PulseRow() }
}

@Composable
func PulseRow() {
    let pulse = rememberInfiniteTransition(label: "pulse")
    let a = pulse.animateFloat(initialValue: 0.3, targetValue: 1,
                               animationSpec: infiniteRepeatable(.tween(durationMillis: 800), repeatMode: .reverse))
    Row(spacing: 12, verticalAlignment: .center) {
        Box(Modifier.size(24, 24).graphicsLayer { $0.alpha = CGFloat(a.value) }.background(.blue, cornerRadius: 12))
        Text("rememberInfiniteTransition", color: .secondaryText)
    }
}

@Composable
func SpringBar(label: String, target: Float, stiffness: Float, damping: Float) {
    let v = animateFloatAsState(target, stiffness: stiffness, dampingRatio: damping)
    Column(Modifier.fillMaxWidth(), spacing: 6) {
        Text("\(label)  →  \(String(format: "%.3f", v))", size: 14, role: .mono, color: .secondaryText)
        Box(Modifier.fillMaxWidth().height(28).background(.card, cornerRadius: 8)) {
            Box(Modifier.width(max(0, CGFloat(v)) * 520 + 28).height(28).background(.blue, cornerRadius: 8))
        }
    }
}
