/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
// Modified for SwiftMultiplatform: date and time for a desktop. The same for every look: a field to type in, a popover under it
// with a button, the arrows to move, Page Up and Page Down for the month, Escape to close. No clock dial.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// A month. Weeks start on `LinuxDate.firstWeekday`, the system's.
@Composable
public func LinuxCalendar(_ selected: LinuxDate, today: LinuxDate = .today(), focusSelected: Bool = false, onPick: @escaping (LinuxDate) -> Void) {
    let l = LocalLinuxLook.current
    let shown = remember { mutableStateOf(selected) }, focus = remember { FocusRequester() }
    // Plasma's calendar shows days, months or years.
    let view = remember { mutableStateOf(0) }
    LaunchedEffect(selected) { _ in shown.value = selected }
    LaunchedEffect(focusSelected) { _ in if focusSelected { _ = await withFrameNanos(); focus.requestFocus() } }
    let month = shown.value, first = LinuxDate(month.year, month.month, 1), start = first.days - first.daysIntoWeek
    let cell: CGFloat = l.style == .cosmic ? 44 : l.style == .mintY ? 34 : l.style == .breeze ? 40 : 36
    let shape = l.style == .adwaita ? Shape.rounded(9) : l.style == .breeze ? Shape.rounded(3) : l.style == .cosmic ? Shape.rounded(min(l.buttonRadius, cell / 2)) : Shape.circle
    // What the arrows of the head step by: a month, a year or ten.
    let months = view.value == 0 ? 1 : view.value == 1 ? 12 : 120
    // Right to left the row is mirrored, and "previous" points outward only when its chevron turns too.
    let back: Turn = LocalLayoutDirection.current == .rtl ? .right : .left, forth: Turn = back == .left ? .right : .left
    Column(Modifier.empty.width(cell * 7).wheelSteps(AnyHashable([month.days, months])) { n in shown.value = shown.value.addingMonths(-n * months) }.onKeyEvent { e in
        guard e.type == .keyDown, e.key == .PageUp || e.key == .PageDown else { return false }
        shown.value = shown.value.addingMonths(e.key == .PageUp ? -1 : 1)
        return true
    }, spacing: 6) {
        if l.style == .mintY {
            // Cinnamon's applet: the day in words on top, the month and the year each with arrows.
            Column(Modifier.empty.fillMaxWidth(), horizontalAlignment: .center) {
                LinuxLabel(LinuxDate.weekdays[selected.weekday], dim: true)
                LinuxLabel("\(LinuxDate.months[selected.month - 1]) \(selected.day), \(selected.year)", heading: true)
            }
            Row(Modifier.empty.fillMaxWidth(), verticalAlignment: .center) {
                LinuxStepper("month", LinuxDate.months[month.month - 1], width: cell * 4) { shown.value = shown.value.addingMonths($0) }
                LinuxStepper("year", String(month.year), width: cell * 3) { shown.value = shown.value.addingMonths(12 * $0) }
            }
        } else {
            Row(Modifier.empty.fillMaxWidth(), spacing: 2, verticalAlignment: .center) {
                if l.style == .cosmic {
                    Column(Modifier.empty.weight(1)) { LinuxLabel("\(LinuxDate.months[month.month - 1]) \(month.year)", heading: true); LinuxLabel(LinuxDate.weekdays[selected.weekday], dim: true) }
                    LinuxIconButton(linuxText("Previous month"), draw: { $0.drawChevron(l.text, back) }) { shown.value = shown.value.addingMonths(-1) }
                    LinuxIconButton(linuxText("Next month"), draw: { $0.drawChevron(l.text, forth) }) { shown.value = shown.value.addingMonths(1) }
                } else {
                    if l.style == .breeze {
                        let start = month.year / 10 * 10
                        LinuxLabel(view.value == 0 ? "\(LinuxDate.months[month.month - 1]) \(month.year)" : view.value == 1 ? String(month.year) : "\(start) - \(start + 9)", heading: true)
                    } else {
                        LinuxIconButton(linuxText("Previous month"), draw: { $0.drawChevron(l.text, back) }) { shown.value = shown.value.addingMonths(-1) }
                        Box(Modifier.empty.weight(1), contentAlignment: .center) { LinuxLabel("\(LinuxDate.months[month.month - 1]) \(month.year)", heading: true) }
                        LinuxIconButton(linuxText("Next month"), draw: { $0.drawChevron(l.text, forth) }) { shown.value = shown.value.addingMonths(1) }
                    }
                }
            }
        }
        if l.style == .breeze {
            // Days, Months, Years, then the arrows with Today between them; a large font moves the arrows to a line of their own.
            FlowRow(Modifier.empty.fillMaxWidth(), horizontalArrangement: .spaceBetween, itemVerticalAlignment: .center) {
                LinuxTabs(["Days", "Months", "Years"].map { linuxText($0) }, selected: view.value, minWidth: 40) { view.value = $0 }
                Row(verticalAlignment: .center) {
                    LinuxIconButton(linuxText("Previous"), size: 24, draw: { $0.drawChevron(l.text, back) }) { shown.value = shown.value.addingMonths(-months) }
                    LinuxButton(linuxText("Today"), kind: .flat) { shown.value = today; view.value = 0 }
                    LinuxIconButton(linuxText("Next"), size: 24, draw: { $0.drawChevron(l.text, forth) }) { shown.value = shown.value.addingMonths(months) }
                }
            }
        }
        if view.value != 0 {
            // Twelve months, or the years of the decade and one before and after it.
            Column(Modifier.empty.height(22 + cell * 6 + 6)) {
                for r in 0..<4 {
                    key(r) {
                        Row(Modifier.empty.fillMaxWidth().weight(1), verticalAlignment: .center) {
                            for c in 0..<3 {
                                key(c) {
                                    let n = r * 3 + c, year = month.year / 10 * 10 - 1 + n
                                    Box(Modifier.empty.weight(1), contentAlignment: .center) {
                                        LinuxButton(view.value == 1 ? String(LinuxDate.months[n].prefix(3)) : String(year),
                                                    kind: (view.value == 1 ? n + 1 == month.month : year == month.year) ? .suggested : .flat) {
                                            shown.value = shown.value.addingMonths(view.value == 1 ? n + 1 - month.month : (year - month.year) * 12)
                                            view.value -= 1
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        } else {
        Row {
            for d in 0..<7 { key(d) { Box(Modifier.empty.size(cell, 22), contentAlignment: .center) { LinuxLabel(String(LinuxDate.weekdays[(d + LinuxDate.firstWeekday) % 7].prefix(2)), dim: true) } } }
        }
        Column {
            for w in 0..<6 {
                key(w) {
                    Row {
                        for d in 0..<7 {
                            key(d) {
                                let date = LinuxDate(days: start + w * 7 + d)
                                var m = Modifier.empty
                                if date == selected { m = m.focusRequester(focus) }
                                LinuxDay(date, size: cell, shape: shape, inMonth: date.month == month.month, selected: date == selected, today: date == today, modifier: m) { onPick(date) }
                            }
                        }
                    }
                }
            }
        }
        }
    }
}

@Composable
func LinuxStepper(_ what: String, _ shown: String, width: CGFloat, onStep: @escaping (Int) -> Void) {
    let l = LocalLinuxLook.current
    let back: Turn = LocalLayoutDirection.current == .rtl ? .right : .left, forth: Turn = back == .left ? .right : .left
    Row(Modifier.empty.width(width), verticalAlignment: .center) {
        LinuxIconButton(linuxText("Previous " + what), size: 24, draw: { $0.drawChevron(l.text, back) }) { onStep(-1) }
        Box(Modifier.empty.weight(1), contentAlignment: .center) { LinuxLabel(shown) }
        LinuxIconButton(linuxText("Next " + what), size: 24, draw: { $0.drawChevron(l.text, forth) }) { onStep(1) }
    }
}

@Composable
func LinuxDay(_ date: LinuxDate, size: CGFloat, shape: Shape, inMonth: Bool, selected: Bool, today: Bool, modifier: Modifier, onClick: @escaping () -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    let fill: Color = selected ? l.accent : today && l.style == .cosmic ? l.button : .transparent
    var m = modifier.size(size, size).padding(2).clip(shape).background(fill).background(l.state(i))
    if today && !selected && l.style != .cosmic { m = m.border(1, l.accent, shape: shape) }
    Box(m.ring(l, i.focused, shape).focusOnClick(i).hoverable(i.source).selectable(selected: selected, interactionSource: i.source, indication: nil, role: .button, onClick: onClick)
        .semantics { $0.contentDescription = "\(LinuxDate.weekdays[date.weekday]) \(date.text)" }, contentAlignment: .center) {
        LinuxLabel(String(date.day), color: selected ? l.onAccent : inMonth ? l.text : l.dimText.copy(alpha: 0.5))
    }
}

/// A typed date (year-month-day) with a calendar under it.
@Composable
public func LinuxDateField(_ value: LinuxDate, label: String? = nil, open: Bool = false, today: LinuxDate = .today(), onChange: @escaping (LinuxDate) -> Void) {
    let label = label ?? linuxText("Date")
    let l = LocalLinuxLook.current, shown = remember { mutableStateOf(open) }, chosen = remember { mutableStateOf(value) }
    let text = remember { TextFieldState(initialText: value.text) }
    // Breeze and Cinnamon keep a choice until it is confirmed; GNOME and COSMIC take it at once.
    let confirms = l.style == .breeze || l.style == .mintY
    LaunchedEffect(value) { _ in chosen.value = value; if LinuxDate(text.text) != value { text.setTextAndPlaceCursorAtEnd(value.text) } }
    LaunchedEffect(text.text) { _ in if let d = LinuxDate(text.text), d != value { onChange(d) } }
    let done: (LinuxDate) -> Void = { d in shown.value = false; text.setTextAndPlaceCursorAtEnd(d.text); if d != value { onChange(d) } }
    Box {
        LinuxTextField(text, placeholder: "yyyy-mm-dd", modifier: Modifier.empty.width(170).semantics { $0.contentDescription = label },
                       trailing: { LinuxIconButton(linuxText("Choose %@", label), size: l.controlHeight - 4, draw: { $0.drawCalendar(l.text) }) { chosen.value = value; shown.value.toggle() } })
        if shown.value {
            LinuxPopover(onDismiss: { shown.value = false }) {
                Column(Modifier.empty.padding(12), spacing: 10) {
                    LinuxCalendar(chosen.value, today: today, focusSelected: true) { d in if confirms { chosen.value = d } else { done(d) } }
                    if confirms {
                        Row(Modifier.empty.width(l.style == .mintY ? 238 : l.style == .breeze ? 280 : 252), spacing: 6, verticalAlignment: .center) {
                            if l.style == .mintY { LinuxButton(linuxText("Today")) { chosen.value = today } }
                            Spacer(Modifier.empty.weight(1))
                            LinuxButton(linuxText("Cancel")) { shown.value = false }
                            LinuxButton(linuxText(l.style == .mintY ? "OK" : "Select"), kind: .suggested) { done(chosen.value) }
                        }
                    }
                }
            }
        }
    }
}

/// One of the hour or the minute, going round.
@Composable
func LinuxTimeColumn(_ value: Int, count: Int, label: String, step: Int, focus: FocusRequester? = nil, onChange: @escaping (Int) -> Void) {
    let l = LocalLinuxLook.current, i = rememberLinuxInteraction()
    let round: (Int) -> Int = { (($0 % count) + count) % count }
    func two(_ v: Int) -> String { v < 10 ? "0\(v)" : "\(v)" }
    var m = Modifier.empty.size(56, l.controlHeight + 6).clip(.rounded(min(l.fieldRadius, 9)))
    m = l.style == .breeze ? m.background(l.accent.copy(alpha: 0.3)) : l.style == .mintY ? m : m.background(l.field)
    if let focus { m = m.focusRequester(focus) }
    // A tumbler rolls with the wheel like a list; a spin button's wheel goes up to a later time.
    Column(Modifier.empty.wheelSteps(value) { n in onChange(round(value + (l.style == .breeze ? -n : n))) }.onKeyEvent { e in
        guard e.type == .keyDown else { return false }
        if e.key == .DirectionUp { onChange(round(value + (l.style == .breeze ? -1 : 1))) }
        else if e.key == .DirectionDown { onChange(round(value + (l.style == .breeze ? 1 : -1))) }
        else if e.key == .PageUp { onChange(round(value + step)) }
        else if e.key == .PageDown { onChange(round(value - step)) }
        else { return false }
        return true
    }, spacing: 4, horizontalAlignment: .center) {
        // Plasma rolls a tumbler with the numbers above and below; the others step with a button above and below.
        if l.style == .breeze {
            LinuxButton(two(round(value - 1)), kind: .flat) { onChange(round(value - 1)) }
        } else {
            LinuxIconButton(linuxText("Later " + label), draw: { $0.drawChevron(l.text, .up) }) { onChange(round(value + 1)) }
        }
        Box(m.ring(l, i.focused, .rounded(min(l.fieldRadius, 9))).focusOnClick(i).focusable(true, interactionSource: i.source)
            .semantics { $0.contentDescription = linuxText(label) + " " + two(value) }, contentAlignment: .center) {
            Text(two(value), size: l.font * (l.style == .mintY ? 1.8 : 1.3), fontWeight: l.style == .mintY ? .bold : .regular, color: l.text, fontFamily: l.family)
        }
        if l.style == .breeze {
            LinuxButton(two(round(value + 1)), kind: .flat) { onChange(round(value + 1)) }
        } else {
            LinuxIconButton(linuxText("Earlier " + label), draw: { $0.drawChevron(l.text, .down) }) { onChange(round(value - 1)) }
        }
    }
}

/// A typed time with the hour and minute under it.
@Composable
public func LinuxTimeField(_ value: LinuxTime, label: String? = nil, open: Bool = false, onChange: @escaping (LinuxTime) -> Void) {
    let label = label ?? linuxText("Time")
    let l = LocalLinuxLook.current, shown = remember { mutableStateOf(open) }, chosen = remember { mutableStateOf(value) }
    let text = remember { TextFieldState(initialText: value.text) }, focus = remember { FocusRequester() }
    let confirms = l.style == .breeze || l.style == .mintY
    LaunchedEffect(value) { _ in chosen.value = value; if LinuxTime(text.text) != value { text.setTextAndPlaceCursorAtEnd(value.text) } }
    LaunchedEffect(text.text) { _ in if let t = LinuxTime(text.text), t != value { onChange(t) } }
    let set: (LinuxTime) -> Void = { t in chosen.value = t; if !confirms { text.setTextAndPlaceCursorAtEnd(t.text); onChange(t) } }
    Box {
        LinuxTextField(text, placeholder: "hh:mm", modifier: Modifier.empty.width(120).semantics { $0.contentDescription = label },
                       trailing: { LinuxIconButton(linuxText("Choose %@", label), size: l.controlHeight - 4, draw: { $0.drawClock(l.text) }) { chosen.value = value; shown.value.toggle() } })
        if shown.value {
            LinuxPopover(onDismiss: { shown.value = false }) {
                Column(Modifier.empty.padding(12), spacing: 10, horizontalAlignment: .center) {
                    Row(spacing: 8, verticalAlignment: .center) {
                        LinuxTimeColumn(chosen.value.hour, count: 24, label: "hour", step: 5, focus: focus) { set(LinuxTime($0, chosen.value.minute)) }
                        LinuxLabel(":", heading: true)
                        LinuxTimeColumn(chosen.value.minute, count: 60, label: "minute", step: 10) { set(LinuxTime(chosen.value.hour, $0)) }
                    }
                    if confirms {
                        Row(spacing: 6) {
                            LinuxButton(linuxText("Cancel")) { shown.value = false }
                            LinuxButton(linuxText(l.style == .mintY ? "OK" : "Select"), kind: .suggested) { shown.value = false; text.setTextAndPlaceCursorAtEnd(chosen.value.text); onChange(chosen.value) }
                        }
                    }
                }
                LaunchedEffect(true) { _ in _ = await withFrameNanos(); focus.requestFocus() }
            }
        }
    }
}
#endif
