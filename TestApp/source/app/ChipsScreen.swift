import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Material's sliders, and the four kinds of chips with icons that come and go.
@Composable
func ChipsScreen() {
    let level = rememberSaveable { mutableStateOf(Float(0.4)) }, stars = rememberSaveable { mutableStateOf(Float(3)) }, on = rememberSaveable { mutableStateOf(true) }
    let wanted = remember { mutableStateOf(Set<Int>([0])) }, people = remember { mutableStateOf([0, 1, 2]) }, said = remember { mutableStateOf("Tap a chip") }
    let names = ["Ana", "Ben", "Cleo"], kinds = ["Fruit", "Bread", "Cheese"]
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal: pagePadding, vertical: 8), spacing: 8) {
        SwitchRow("On", on)
        Text("Level: \(Int((level.value * 100).rounded())) %")
        Slider(value: level.value, onValueChange: { level.value = $0 }, enabled: on.value)
        Text("Stars: \(Int(stars.value))")
        Slider(value: stars.value, onValueChange: { stars.value = $0 }, enabled: on.value, valueRange: 0...5, steps: 4)
        Text("What to show, with shapes that move")
        Row(spacing: 8) {
            for i in kinds.indices {
                let chosen = wanted.value.contains(i)
                FilterChip(selected: chosen, onClick: { if chosen { wanted.value.remove(i) } else { wanted.value.insert(i) } }, label: { SwiftMultiplatformMaterial3.Text(kinds[i]) }, shapes: FilterChipDefaults.shapes(), enabled: on.value,
                           leadingIcon: chosen ? { Icon(imageVector: LabIcons.heart, contentDescription: nil, modifier: Modifier.empty.size(FilterChipDefaults.IconSize)) } : nil)
            }
        }
        Text("People; a tap removes one")
        Row(spacing: 8) {
            for i in people.value {
                key(i) {
                    InputChip(selected: false, onClick: { people.value.removeAll { $0 == i }; said.value = "\(names[i]) removed" }, label: { SwiftMultiplatformMaterial3.Text(names[i]) }, enabled: on.value,
                              trailingIcon: { Icon(imageVector: LabIcons.add, contentDescription: "Remove", modifier: Modifier.empty.size(InputChipDefaults.IconSize)) })
                }
            }
        }
        Text("Something to do")
        Row(spacing: 8) {
            AssistChip(onClick: { people.value = [0, 1, 2]; said.value = "Everyone is back" }, label: { SwiftMultiplatformMaterial3.Text("Everyone") }, enabled: on.value,
                       leadingIcon: { Icon(imageVector: LabIcons.add, contentDescription: nil, modifier: Modifier.empty.size(AssistChipDefaults.IconSize)) })
            ElevatedSuggestionChip(onClick: { said.value = "Yes, please" }, label: { SwiftMultiplatformMaterial3.Text("Yes, please") }, enabled: on.value)
        }
        Text(said.value)
    }
}
