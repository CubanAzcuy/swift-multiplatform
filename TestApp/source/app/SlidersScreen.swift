import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Range, centred and upright sliders. All of them can be moved, with TalkBack and a keyboard too.
@Composable
func SlidersScreen() {
    let range = rememberSaveable { mutableStateOf([Float(0.2), 0.7]) }, stepped = rememberSaveable { mutableStateOf([Float(20), 60]) }
    let balance = rememberSliderState(value: 0.25, trackRange: -1...1), notches = rememberSliderState(value: 0.6, steps: 4), down = rememberSliderState(value: 0.3), up = rememberSliderState(value: 0.3)
    let percent = { (v: Float) in "\(Int((v * 100).rounded()))%" }
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal: pagePadding, vertical: 8), spacing: 12) {
        SwiftMultiplatformMaterial3.Text("Range: \(percent(range.value[0])) to \(percent(range.value[1]))")
        RangeSlider(value: range.value[0]...range.value[1], onValueChange: { range.value = [$0.lowerBound, $0.upperBound] })
        SwiftMultiplatformMaterial3.Text("In steps of 20: \(Int(stepped.value[0])) to \(Int(stepped.value[1]))")
        RangeSlider(value: stepped.value[0]...stepped.value[1], onValueChange: { stepped.value = [$0.lowerBound, $0.upperBound] }, valueRange: 0...100, steps: 4)
        SwiftMultiplatformMaterial3.Text("From the middle: \(percent(balance.value))")
        Slider(state: balance, onValueChange: { balance.value = $0 }, track: { SliderDefaults.CenteredTrack($0) })
        SwiftMultiplatformMaterial3.Text("Upright: down \(percent(down.value)), up \(percent(up.value)), steps \(percent(notches.value))")
        Row(Modifier.empty.height(260), spacing: 40) {
            VerticalSlider(state: down, onValueChange: { down.value = $0 })
            VerticalSlider(state: up, onValueChange: { up.value = $0 }, topToBottom: false)
            VerticalSlider(state: notches, onValueChange: { notches.value = $0 })
        }
    }
}
