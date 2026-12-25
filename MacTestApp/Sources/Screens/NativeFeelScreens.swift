import UIKit
import SwiftMultiplatform

// Three pages for what makes an app feel native beyond its controls: shadows, haptics and accessibility.

@Composable
private func FeelPage(_ title: String, _ subtitle: String, content: @escaping () -> Void) {
    Column(Modifier.fillMaxSize().background(LocalColorScheme.current.groupedBackground).verticalScroll(rememberScrollState())
            .windowInsetsPadding(WindowInsets.safeDrawing.only(.horizontal)).padding(20), spacing: 20) {
        ScreenHeader(title: title, subtitle: subtitle)
        content()
        Box(Modifier.height(60)) {}
    }
}

@Composable
private func FeelCard(_ title: String, content: @escaping () -> Void) {
    Column(Modifier.fillMaxWidth(), spacing: 8) {
        Text(title, modifier: Modifier.semantics { $0.heading() }, size: 15, fontWeight: .semiBold)
        Column(Modifier.fillMaxWidth().background(LocalColorScheme.current.secondaryGroupedBackground, shape: .continuous(16)).padding(16), spacing: 14) { content() }
    }
}

// MARK: Shadows

/// `Modifier.shadow` on grounds of your choice: a black page swallows a black shadow.
@Composable
func ShadowsScreen() {
    @Remembered var ground = 1
    @Remembered var elevation = 12.0
    @Remembered var raised = false
    let colors = LocalColorScheme.current
    func plain(_ v: Float) -> Brush { .linearGradient([Color(v, v, v), Color(v, v, v)]) }
    let grounds: [Brush] = [plain(0), plain(0.45), plain(0.95), plain(1), .linearGradient([Color(1, 0.45, 0.2), Color(0.9, 0.2, 0.6), Color(0.2, 0.5, 1)])]
    let lift = animateValueAsState(Float(raised ? 24 : 2), converter: .float, animationSpec: spring(dampingRatio: 0.7, stiffness: 300))
    func tile(_ label: String, _ e: CGFloat, _ shape: Shape = .continuous(14), color: Color? = nil, size: CGFloat = 64) {
        Box((color.map { Modifier.size(size).shadow(e, shape: shape, color: $0) } ?? Modifier.size(size).shadow(e, shape: shape))
                .background(colors.secondaryGroupedBackground, shape: shape), contentAlignment: .center) { Text(label, size: 13, color: colors.label) }
    }
    FeelPage("Shadow and elevation", "Compose's elevation: a soft shadow all around and a stronger one below. Pick the ground they fall on.") {
        SegmentedControl(selection: $ground, segments: ["Black", "Gray", "Light", "White", "Colour"])
        Column(Modifier.fillMaxWidth().background(grounds[ground], shape: .continuous(16)).padding(28).semantics { $0.testTag = "ground" }, spacing: 32) {
            FlowRow(horizontalArrangement: .spacedBy(28), verticalArrangement: .spacedBy(28)) {
                for e: CGFloat in [0, 1, 2, 4, 8, 16, 24] { key(e) { tile("\(Int(e))", e) } }
            }
            FlowRow(horizontalArrangement: .spacedBy(28), verticalArrangement: .spacedBy(28)) {
                tile("square", 12, .rectangle)
                tile("round", 12, .rounded(16))
                tile("circle", 12, .circle)
                tile("blue", 16, color: Color(0, 0.35, 1))
                tile("red", 16, color: Color(1, 0.1, 0.2))
            }
            Box(Modifier.size(200, 90).shadow(CGFloat(elevation), shape: .continuous(20)).background(colors.secondaryGroupedBackground, shape: .continuous(20)),
                contentAlignment: .center) { Text("\(Int(elevation)) pt", color: colors.label) }
            // Read while drawing: only the layer changes, nothing is composed again.
            Box(Modifier.size(200, 64).graphicsLayer { $0.shadowElevation = CGFloat(lift.value); $0.shape = .continuous(20); $0.clip = true }
                    .background(colors.secondaryGroupedBackground).clickable { raised.toggle() }, contentAlignment: .center) { Text("Tap: lift and drop", color: colors.label) }
        }
        FeelCard("Elevation of the wide card") { Slider(value: $elevation, in: 0...40) }
        // Apple's elevation: in dark mode a surface that comes forward (sheet, popover, alert) is lighter, not shadowed.
        FeelCard("Surfaces: base and raised") {
            Row(Modifier.fillMaxWidth(), spacing: 16) {
                Column(Modifier.weight(1), spacing: 8) { SurfaceSteps("Base") }
                ElevatedSurface { Column(Modifier.weight(1), spacing: 8) { SurfaceSteps("Raised") } }
            }
            Text("Differs in dark mode only, as on iPhone and iPad.", size: 13, color: .gray)
        }
        FeelCard("Behind glass and text") {
            Row(Modifier.fillMaxWidth(), spacing: 16, verticalAlignment: .center) {
                Button("Glass", style: .glass) {}
                Button("Prominent", style: .glassProminent) {}
                Text(buildAnnotatedString { b in b.withStyle(SpanStyle(shadow: Shadow(color: Color(0, 0, 0, 0.5), offset: CGPoint(x: 0, y: 2), blurRadius: 4))) { $0.append("Text shadow") } }, size: 22)
            }
        }
    }
}

/// The three backgrounds a surface can have, inside each other.
@Composable
private func SurfaceSteps(_ title: String) {
    let c = LocalColorScheme.current
    Text(title, size: 13, color: c.secondaryLabel)
    Box(Modifier.fillMaxWidth().background(c.background, shape: .continuous(16)).border(0.5, c.separator, shape: .continuous(16)).padding(14)) {
        Box(Modifier.fillMaxWidth().background(c.secondaryBackground, shape: .continuous(12)).padding(14)) {
            Box(Modifier.fillMaxWidth().height(44).background(c.tertiaryBackground, shape: .continuous(8)), contentAlignment: .center) { Text("Text", color: c.label) }
        }
    }
}

// MARK: Haptics

/// Every feedback, by button and by the controls that play one themselves. The list shows what was asked for, as an iPad and a Mac have
/// nothing to vibrate with.
@Composable
func HapticsScreen() {
    let log = remember { mutableStateOf([String]()) }
    @Remembered var on = true
    @Remembered var level = 0.5
    @Remembered var count = 3
    @Remembered var tab = 0
    @Remembered var strength = 1.0
    @Remembered var hits = 0
    DisposableEffect("log") {
        MainActor.assumeIsolated { Haptics.onFeedback = { log.value = Array(([$0] + log.value).prefix(8)) } }
        return { MainActor.assumeIsolated { Haptics.onFeedback = nil } }
    }
    func play(_ name: String, _ f: @escaping @MainActor () -> Void) { Button(name, style: .bordered) { MainActor.assumeIsolated(f) } }
    FeelPage("Haptics", UIDevice.current.userInterfaceIdiom == .phone ? "Tap and feel. The list shows what was played."
             : "This device can't vibrate. The list shows what an iPhone would play.") {
        FeelCard("Played") {
            Column(Modifier.fillMaxWidth().heightIn(min: 150).semantics { $0.testTag = "log" }, spacing: 4) {
                if log.value.isEmpty { Text("Nothing yet", color: .gray) }
                for (i, l) in log.value.enumerated() { key(i) { Text(l, size: 14, role: .mono, color: i == 0 ? LocalColorScheme.current.label : .gray) } }
            }
        }
        FeelCard("Impact") {
            FlowRow(horizontalArrangement: .spacedBy(10), verticalArrangement: .spacedBy(10)) {
                play("Light") { Haptics.impact(.light, intensity: CGFloat(strength)) }
                play("Medium") { Haptics.impact(.medium, intensity: CGFloat(strength)) }
                play("Heavy") { Haptics.impact(.heavy, intensity: CGFloat(strength)) }
                play("Soft") { Haptics.impact(.soft, intensity: CGFloat(strength)) }
                play("Rigid") { Haptics.impact(.rigid, intensity: CGFloat(strength)) }
            }
            Text("Strength \(Int(strength * 100)) %", size: 13, color: .gray)
            Slider(value: $strength, in: 0.1...1)
        }
        FeelCard("Notification and selection") {
            FlowRow(horizontalArrangement: .spacedBy(10), verticalArrangement: .spacedBy(10)) {
                play("Success") { Haptics.notify(.success) }
                play("Warning") { Haptics.notify(.warning) }
                play("Error") { Haptics.notify(.error) }
                play("Selection") { Haptics.selection() }
            }
        }
        FeelCard("From controls") {
            Toggle("Switch", isOn: $on, style: .switch)
            Slider(value: $level, step: 0.1)
            Stepper("Count \(count)", value: $count, in: 0...10)
            SegmentedControl(selection: $tab, segments: ["One", "Two", "Three"])
            Button("sensoryFeedback(.success)", style: .bordered) { hits += 1 }
            Box(Modifier.sensoryFeedback(.success, trigger: hits)) {}
            ContextMenu(items: [MenuItem("Copy") {}]) { Text("Hold me: context menu", modifier: Modifier.padding(vertical: 8)) }
            SelectionContainer { Text("Hold a word to select it, then drag.") }
        }
    }
}

// MARK: Touch

/// What the page knows of a finger or Pencil.
private struct Finger: Equatable { var id: Int, at: CGPoint, start: CGPoint, pressure: CGFloat, pen: Bool, tilt: CGFloat? }

/// iPhone and iPad: every finger and the Pencil as they arrive, and what the gesture detectors make of them.
@Composable
func TouchScreen() {
    let fingers = remember { mutableStateOf([Finger]()) }
    let most = remember { mutableStateOf(0) }
    let gesture = remember { mutableStateOf("Tap, double tap or hold") }
    let zoom = remember { mutableStateOf(CGFloat(1)) }
    let turn = remember { mutableStateOf(CGFloat(0)) }
    let colors = LocalColorScheme.current
    let hues = [Color(0, 0.48, 1), Color(1, 0.3, 0.3), Color(0.2, 0.75, 0.35), Color(1, 0.6, 0), Color(0.65, 0.35, 0.9)]
    FeelPage("Touch", "Put several fingers or a Pencil on the pad. The ring grows with pressure; the line leads back to where it began.") {
        // Outside the scroll's reach: the pad keeps every finger, so a drag here doesn't scroll the page.
        Canvas(Modifier.fillMaxWidth().height(320).semantics { $0.testTag = "pad" }.background(colors.secondaryGroupedBackground, shape: .continuous(16))
                .pointerInput("pad") { scope in
                    try await scope.awaitPointerEventScope { s in
                        while true {
                            let e = try await s.awaitPointerEvent(.initial)
                            let old = fingers.value
                            fingers.value = e.changes.filter { $0.pressed && $0.type != .mouse }.map { c in
                                c.consume()
                                return Finger(id: c.id.value, at: c.position, start: old.first { $0.id == c.id.value }?.start ?? c.position, pressure: c.pressure,
                                              pen: c.type == .stylus, tilt: c.altitudeAngle)
                            }
                            most.value = max(most.value, fingers.value.count)
                        }
                    }
                }) { s in
            for f in fingers.value {
                let hue = hues[abs(f.id % hues.count)], r = (f.pen ? 14 : 38) + 26 * min(1, f.pressure)
                s.drawLine(hue, start: f.start, end: f.at, strokeWidth: 2)
                s.drawCircle(hue.copy(alpha: 0.25), radius: r, center: f.at)
                s.drawCircle(hue, radius: r, center: f.at, style: .stroke(width: 2))
            }
        }
        FeelCard("On the pad") {
            Text("\(fingers.value.count) now, \(most.value) at most", modifier: .testTag("count"), size: 15)
            for f in fingers.value {
                key(f.id) {
                    Text((f.pen ? "Pencil" : "Finger") + String(format: "  %.0f, %.0f  pressure %.2f", f.at.x, f.at.y, f.pressure)
                         + (f.pen ? String(format: "  tilt %.0f°", (f.tilt ?? 0) * 180 / .pi) : ""), size: 13, role: .mono, color: colors.secondaryLabel)
                }
            }
        }
        FeelCard("Gestures") {
            Box(Modifier.fillMaxWidth().height(72).background(Color(0, 0.48, 1, 0.15), shape: .continuous(12)).pointerInput("taps") { scope in
                try await scope.detectTapGestures(onDoubleTap: { _ in gesture.value = "Double tap" }, onLongPress: { _ in gesture.value = "Held"; MainActor.assumeIsolated { Haptics.impact(.medium) } },
                                                  onTap: { _ in gesture.value = "Tap" })
            }, contentAlignment: .center) { Text(gesture.value) }
            Box(Modifier.fillMaxWidth().height(200).clipToBounds().pointerInput("pinch") { scope in
                try await scope.detectTransformGestures { _, _, z, r in zoom.value = min(3, max(0.4, zoom.value * z)); turn.value += r }
            }, contentAlignment: .center) {
                Box(Modifier.size(100).graphicsLayer { $0.scaleX = zoom.value; $0.scaleY = zoom.value; $0.rotationZ = turn.value }.background(Color(1, 0.6, 0), shape: .continuous(16)),
                    contentAlignment: .center) { Text("Pinch, turn", size: 13, color: .white) }
            }
            ContextMenu(items: [MenuItem("Copy", systemImage: "doc.on.doc") {}, MenuItem("Share", systemImage: "square.and.arrow.up") {}, MenuItem("Delete", systemImage: "trash", role: .destructive) {}]) {
                Text("Hold, then slide over the menu without lifting", modifier: Modifier.padding(vertical: 10))
            }
        }
    }
}

// MARK: Accessibility

/// What VoiceOver gets to know, the system's settings, and the same content with them changed.
@Composable
func AccessibilityScreen() {
    let settings = LocalAccessibilityManager.current, colors = LocalColorScheme.current
    @Remembered var scale = 1.0
    @Remembered var rtl = false
    @Remembered var contrast = false
    @Remembered var wifi = true
    @Remembered var volume = 0.4
    @Remembered var liked = 3
    let spoken = remember { mutableStateOf([String]()) }
    // Weak: the view owns this page.
    let read: () -> Void = { [weak view = LocalView.current] in MainActor.assumeIsolated { spoken.value = spokenElements(view) } }
    let density = LocalDensity.current
    func yes(_ v: Bool) -> String { v ? "On" : "Off" }
    FeelPage("Accessibility", "Turn on VoiceOver to hear the page, or tap Read to see what it would say.") {
        FeelCard("This device's settings") {
            LabeledContent("VoiceOver", value: yes(settings.isVoiceOverRunning))
            LabeledContent("Reduce Motion", value: yes(settings.isReduceMotionEnabled))
            LabeledContent("Reduce Transparency", value: yes(settings.isReduceTransparencyEnabled))
            LabeledContent("Increase Contrast", value: yes(settings.isDarkerSystemColorsEnabled))
            LabeledContent("Bold Text", value: yes(settings.isBoldTextEnabled))
            LabeledContent("Differentiate Without Color", value: yes(settings.shouldDifferentiateWithoutColor))
            LabeledContent("Text size", value: String(format: "%.2f x", density.fontScale))
        }
        FeelCard("Try it here") {
            Text("Text size \(String(format: "%.1f", scale)) x", size: 13, color: .gray)
            Slider(value: $scale, in: 0.8...3)
            Toggle("Right to left", isOn: $rtl, style: .switch)
            Toggle("Increase Contrast", isOn: $contrast, style: .switch)
        }
        let theme = contrast ? ColorScheme.resolve(UITraitCollection(userInterfaceStyle: colors.isDark ? .dark : .light), elevated: false, highContrast: true, tint: .systemBlue) : colors
        ComposeTheme(colorScheme: theme) {
            CompositionLocalProvider(LocalDensity.provides(Density(density: density.density, fontScale: CGFloat(scale))), LocalHighContrast.provides(contrast),
                                     LocalLayoutDirection.provides(rtl ? .rtl : .ltr)) {
                let themed = LocalColorScheme.current        // the contrast toggle's, not the page's
                FeelCard("Sample") {
                    Column(Modifier.fillMaxWidth().semantics { $0.testTag = "sample" }, spacing: 14) {
                        Text("A heading", modifier: Modifier.semantics { $0.heading() }, size: 20 * CGFloat(scale), fontWeight: .bold)
                        // One stop: icon, title and value are read together.
                        Row(Modifier.fillMaxWidth().semantics(mergeDescendants: true) { _ in }, spacing: 10, verticalAlignment: .center) {
                            Icon(systemName: "battery.75percent", contentDescription: nil, pointSize: 20 * CGFloat(scale), tint: themed.label)
                            Text("Battery", modifier: Modifier.weight(1), size: 17 * CGFloat(scale))
                            Text("75 %", size: 17 * CGFloat(scale), color: themed.secondaryLabel)
                        }
                        Toggle("Wi-Fi", isOn: $wifi, style: .switch)
                        // Adjustable: swipe up or down with VoiceOver.
                        Slider(value: $volume, modifier: Modifier.semantics { $0.contentDescription = "Volume" })
                        // Named actions, for what a sighted user does with a swipe.
                        Row(Modifier.fillMaxWidth().clickable { liked += 1 }.semantics(mergeDescendants: true) {
                                $0.contentDescription = "Message from Ada"
                                $0.customActions = [CustomAccessibilityAction(label: "Delete") { spoken.value = ["Delete was chosen"]; return true },
                                                    CustomAccessibilityAction(label: "Archive") { spoken.value = ["Archive was chosen"]; return true }]
                            }, spacing: 8) { Text("Ada", size: 17 * CGFloat(scale), fontWeight: .semiBold); Text("See you tomorrow", size: 17 * CGFloat(scale)) }
                        // Read out by itself when it changes.
                        Text("Liked \(liked) times", modifier: Modifier.semantics { $0.liveRegion = .polite }, size: 15 * CGFloat(scale), color: themed.secondaryLabel)
                        Text("Decoration, not read", modifier: Modifier.semantics { $0.hideFromAccessibility() }, size: 13, color: .gray)
                        Button("Delete", style: .bordered, enabled: false) {}
                    }
                }
            }
        }
        FeelCard("What VoiceOver reads") {
            Button("Read", style: .bordered, onClick: read)
            Column(Modifier.fillMaxWidth().clearAndSetSemantics { $0.testTag = "spoken" }, spacing: 6) {
                for (i, s) in spoken.value.enumerated() { key(i) { Text("\(i + 1). \(s)", size: 13, color: colors.secondaryLabel) } }
            }
        }
    }
}

/// The page's elements in reading order, as VoiceOver words them.
@MainActor private func spokenElements(_ view: UIView?) -> [String] {
    var out: [String] = []
    func walk(_ o: NSObject, _ depth: Int) {
        guard depth < 12, out.count < 80, !o.accessibilityElementsHidden else { return }
        if o.isAccessibilityElement {
            let t = o.accessibilityTraits
            let kinds: [(UIAccessibilityTraits, String)] = [(.header, "heading"), (.selected, "selected"), (.button, "button"), (.link, "link"), (.adjustable, "adjustable"), (.image, "image"), (.notEnabled, "dimmed")]
            var parts = [o.accessibilityLabel, o.accessibilityValue].compactMap { $0 }.filter { !$0.isEmpty }
            parts += kinds.filter { t.contains($0.0) }.map(\.1)
            if let a = o.accessibilityCustomActions, !a.isEmpty { parts.append("actions: " + a.map(\.name).joined(separator: ", ")) }
            if let h = o.accessibilityHint, !h.isEmpty { parts.append(h) }
            if !parts.isEmpty { out.append(parts.joined(separator: ", ")) }
            return
        }
        for c in o.accessibilityElements ?? [] { if let c = c as? NSObject { walk(c, depth + 1) } }
    }
    if let view { walk(view, 0) }
    return out
}
