import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformRuntime

/// A contrast theme like Windows' "Night sky", to see that every control follows the user's colours.
private let sampleContrast = FluentContrast(window: Color(0xFF000000), windowText: Color(0xFFFFFFFF), buttonFace: Color(0xFF000000), buttonText: Color(0xFFFFEE32),
                                            highlight: Color(0xFFD6B4FD), highlightText: Color(0xFF2B2B2B), grayText: Color(0xFFA6A6A6), hotlight: Color(0xFF8080FF))

/// The Fluent controls. The switches at the top choose the dark and the contrast theme.
@Composable
func FluentScreen() {
    let system = isSystemInDarkTheme()
    let dark = rememberSaveable { mutableStateOf(system) }, contrast = rememberSaveable { mutableStateOf(false) }
    FluentTheme(dark: dark.value, contrast: contrast.value ? sampleContrast : nil) {
        let look = LocalFluentTheme.current
        Column(Modifier.empty.fillMaxSize().background(look.colors.solidBackgroundBase).verticalScroll(rememberScrollState()).padding(16), spacing: 12) {
            FluentToggleSwitch(dark.value, label: "Dark") { dark.value = $0 }
            FluentToggleSwitch(contrast.value, label: "Contrast theme") { contrast.value = $0 }
            FluentSamples()
        }
    }
}

@Composable
private func FluentSamples() {
    let look = LocalFluentTheme.current
    let clicks = rememberSaveable { mutableStateOf(0) }, on = rememberSaveable { mutableStateOf(true) }, checked = rememberSaveable { mutableStateOf(true) }
    let mixed = remember { mutableStateOf(ToggleableState.indeterminate) }, pick = rememberSaveable { mutableStateOf(0) }
    let volume = rememberSaveable { mutableStateOf(0.4) }, name = remember { TextFieldState() }, off = remember { TextFieldState(initialText: "Disabled") }
    BasicText("Buttons: \(clicks.value) clicks", style: FluentTextStyle.subtitle.textStyle(look.colors.textPrimary))
    FlowRow(horizontalArrangement: .spacedBy(8), verticalArrangement: .spacedBy(8)) {
        FluentButton("Standard") { clicks.value += 1 }
        FluentButton("Accent", kind: .accent) { clicks.value += 1 }
        FluentButton("Subtle", kind: .subtle) { clicks.value += 1 }
        FluentButton("Disabled", enabled: false) {}
        FluentButton("Disabled accent", kind: .accent, enabled: false) {}
    }
    BasicText("Toggles and choices", style: FluentTextStyle.subtitle.textStyle(look.colors.textPrimary))
    FluentToggleSwitch(on.value, label: on.value ? "On" : "Off") { on.value = $0 }
    FluentToggleSwitch(on.value, label: "Disabled", enabled: false) { _ in }
    FluentCheckBox(checked.value, "Check box") { checked.value = $0 }
    FluentTriStateCheckBox(mixed.value, "Three states") { mixed.value = mixed.value == .off ? .on : mixed.value == .on ? .indeterminate : .off }
    FluentCheckBox(true, "Disabled", enabled: false) { _ in }
    Column(Modifier.empty.selectableGroup()) {
        FluentRadioButton(pick.value == 0, "First") { pick.value = 0 }
        FluentRadioButton(pick.value == 1, "Second") { pick.value = 1 }
        FluentRadioButton(false, "Disabled", enabled: false) {}
    }
    BasicText("Slider: \(Int((volume.value * 100).rounded()))", style: FluentTextStyle.subtitle.textStyle(look.colors.textPrimary))
    FluentSlider(volume.value, label: "Volume", modifier: Modifier.empty.widthIn(max: 320)) { volume.value = $0 }
    FluentSlider(0.6, label: "Disabled slider", enabled: false, modifier: Modifier.empty.widthIn(max: 320)) { _ in }
    FluentTextBox(name, header: "Name", placeholder: "Type a name", modifier: Modifier.empty.width(280))
    FluentTextBox(off, enabled: false, modifier: Modifier.empty.width(280))
    BasicText("Progress", style: FluentTextStyle.subtitle.textStyle(look.colors.textPrimary))
    FluentProgressBar(volume.value, modifier: Modifier.empty.widthIn(max: 320))
    FluentProgressBar(modifier: Modifier.empty.widthIn(max: 320))
    Row(spacing: 16) {
        FluentProgressRing(volume.value)
        FluentProgressRing()
    }
}
