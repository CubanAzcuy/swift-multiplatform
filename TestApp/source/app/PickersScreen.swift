import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

private let pickerCases = ["Date", "Range", "Time 12h", "Time 24h", "Input", "Scroll", "Field"]

/// Date and time pickers, one at a time, and the three dialogs.
@Composable
func PickersScreen() {
    let shown = rememberSaveable { mutableStateOf(0) }, dialog = remember { mutableStateOf(0) }
    let date = rememberDatePickerState()
    let range = rememberDateRangePickerState()
    let time12 = rememberTimePickerState(initialHour: 9, initialMinute: 30, is24Hour: false)
    let time24 = rememberTimePickerState(initialHour: 21, initialMinute: 45, is24Hour: true)
    let field = rememberScrollFieldState(itemCount: 100, index: 7)
    let rolls = rememberSaveable { mutableStateOf(true) }
    let disabledField = rememberScrollFieldState(itemCount: 100, index: 42)
    Column(Modifier.empty.fillMaxSize()) {
        Row(Modifier.empty.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(horizontal: 8), spacing: 6) {
            for i in 0..<pickerCases.count {
                key(i) { FilterChip(selected: shown.value == i, onClick: { shown.value = i }, label: { SwiftMultiplatformMaterial3.Text(pickerCases[i]) }) }
            }
        }
        Row(Modifier.empty.fillMaxWidth().padding(horizontal: 8), spacing: 6) {
            SwiftMultiplatformMaterial3.TextButton(onClick: { dialog.value = 1 }) { SwiftMultiplatformMaterial3.Text("Date dialog") }
            SwiftMultiplatformMaterial3.TextButton(onClick: { dialog.value = 2 }) { SwiftMultiplatformMaterial3.Text("Time dialog") }
            SwiftMultiplatformMaterial3.TextButton(onClick: { dialog.value = 3 }) { SwiftMultiplatformMaterial3.Text("Vibrant") }
        }
        Box(Modifier.empty.fillMaxWidth().weight(1), contentAlignment: .topCenter) {
            key(shown.value) {
                switch shown.value {
                case 0:
                    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState())) { DatePicker(state: date) }
                case 1: DateRangePicker(state: range, modifier: Modifier.empty.fillMaxSize())
                default:
                    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(16), spacing: 24, horizontalAlignment: .center) {
                        if shown.value >= 5 {
                            Row(spacing: 12, verticalAlignment: .center) {
                                Switch(checked: rolls.value, onCheckedChange: { rolls.value = $0 })
                                SwiftMultiplatformMaterial3.Text(rolls.value ? "A flick rolls on (ours)" : "A flick moves one number (Google's)")
                            }
                        }
                        switch shown.value {
                        case 2: TimePicker(state: time12)
                        case 3: TimePicker(state: time24)
                        case 4:
                            TimeInput(state: time12)
                            TimeInput(state: time24)
                        case 5:
                            TimeScroll(state: time12, shapes: TimePickerDefaults.shapes(), rolls: rolls.value)
                            TimeScroll(state: time24, shapes: TimePickerDefaults.shapes(), rolls: rolls.value)
                        default:
                            ScrollField(state: field, contentDescription: "Number", modifier: Modifier.empty.size(100, ScrollFieldDefaults.ScrollFieldHeight),
                                        flingBehavior: rolls.value ? nil : ScrollFieldDefaults.steppingFlingBehavior(field))
                            ScrollField(state: disabledField, contentDescription: "Disabled number", modifier: Modifier.empty.size(100, ScrollFieldDefaults.ScrollFieldHeight), enabled: false)
                        }
                    }
                }
            }
        }
        SwiftMultiplatformMaterial3.Text(chosen(shown.value, date, range, time12, time24, field), modifier: Modifier.empty.fillMaxWidth().padding(horizontal: 16, vertical: 8))
    }
    if dialog.value == 1 {
        DatePickerDialog(onDismissRequest: { dialog.value = 0 },
                         confirmButton: { SwiftMultiplatformMaterial3.TextButton(onClick: { dialog.value = 0 }) { SwiftMultiplatformMaterial3.Text("OK") } },
                         dismissButton: { SwiftMultiplatformMaterial3.TextButton(onClick: { dialog.value = 0 }) { SwiftMultiplatformMaterial3.Text("Cancel") } }) {
            DatePicker(state: date)
        }
    }
    if dialog.value == 2 { TimeDialog(time12) { dialog.value = 0 } }
    if dialog.value == 3 { VibrantDialog(time12) { dialog.value = 0 } }
}

@Composable
private func TimeDialog(_ state: TimePickerState, _ close: @escaping () -> Void) {
    let mode = remember { mutableStateOf(TimePickerDisplayMode.picker) }
    TimePickerDialog(onDismissRequest: close,
                     confirmButton: { SwiftMultiplatformMaterial3.TextButton(onClick: close) { SwiftMultiplatformMaterial3.Text("OK") } },
                     title: { TimePickerDialogDefaults.Title(displayMode: mode.value) },
                     modeToggleButton: {
                         TimePickerDialogDefaults.DisplayModeToggle(onDisplayModeChange: { mode.value = mode.value == .picker ? .input : .picker }, displayMode: mode.value)
                     },
                     dismissButton: { SwiftMultiplatformMaterial3.TextButton(onClick: close) { SwiftMultiplatformMaterial3.Text("Cancel") } }) {
        if mode.value == .picker { TimePicker(state: state) } else { TimeInput(state: state) }
    }
}

@Composable
private func VibrantDialog(_ state: TimePickerState, _ close: @escaping () -> Void) {
    let mode = remember { mutableStateOf(TimePickerDisplayMode.picker) }
    VibrantTimePickerDialog(onDismissRequest: close,
                            confirmButton: { SwiftMultiplatformMaterial3.TextButton(onClick: close) { SwiftMultiplatformMaterial3.Text("OK") } },
                            dismissButton: { SwiftMultiplatformMaterial3.TextButton(onClick: close) { SwiftMultiplatformMaterial3.Text("Cancel") } }) {
        switch mode.value {
        case .picker:
            TimePicker(state: state, shapes: TimePickerDefaults.shapes())
            SwiftMultiplatformMaterial3.TextButton(onClick: { mode.value = .scroll }) { SwiftMultiplatformMaterial3.Text("Scroll instead") }
        case .scroll:
            TimeScroll(state: state, shapes: TimePickerDefaults.shapes(), toggle: {
                TimePickerDialogDefaults.ScrollDisplayModeToggle(onDisplayModeChange: { mode.value = .input }, displayMode: .scroll)
            })
        case .input:
            TimeInput(state: state, shapes: TimeInputDefaults.shapes(), toggle: {
                TimePickerDialogDefaults.ScrollDisplayModeToggle(onDisplayModeChange: { mode.value = .picker }, displayMode: .input)
            })
        }
    }
}

private func chosen(_ shown: Int, _ date: DatePickerState, _ range: DateRangePickerState, _ time12: TimePickerState, _ time24: TimePickerState, _ field: ScrollFieldState) -> String {
    let formatter = DatePickerDefaults.dateFormatter()
    func day(_ millis: Int64?) -> String { formatter.formatDate(dateMillis: millis, locale: .default) ?? "none" }
    func clock(_ t: TimePickerState) -> String { "\(t.hour):\(t.minute < 10 ? "0" : "")\(t.minute)" }
    switch shown {
    case 0: return "Chosen: " + day(date.selectedDateMillis)
    case 1: return "Chosen: \(day(range.selectedStartDateMillis)) to \(day(range.selectedEndDateMillis))"
    case 2: return "Chosen: " + clock(time12)
    case 3: return "Chosen: " + clock(time24)
    case 4, 5: return "Chosen: \(clock(time12)) and \(clock(time24))"
    default: return "Chosen: \(field.selectedOption)"
    }
}
