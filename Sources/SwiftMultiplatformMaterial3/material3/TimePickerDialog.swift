/*
 * Copyright 2025 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. English strings.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

/// A dialog with a title and buttons, made to hold a TimePicker, a TimeInput or a TimeScroll.
public func TimePickerDialog(onDismissRequest: @escaping () -> Void, confirmButton: @escaping () -> Void, title: @escaping () -> Void, modifier: Modifier = .empty,
                             properties: DialogProperties = DialogProperties(usePlatformDefaultWidth: false), modeToggleButton: (() -> Void)? = nil, dismissButton: (() -> Void)? = nil,
                             shape: Shape? = nil, containerColor: Color? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onDismissRequest), SameClosure(f: confirmButton), SameClosure(f: title), modifier, properties, SameClosure(f: modeToggleButton), SameClosure(f: dismissButton), shape as Any, containerColor as Any, SameClosure(f: content)]) {
        let shape = shape ?? TimePickerDialogDefaults.shape, color = containerColor ?? TimePickerDialogDefaults.containerColor
        Dialog(onDismissRequest: onDismissRequest, properties: properties, file: file, line: line, column: column) {
            Surface(modifier, shape: shape, color: color, tonalElevation: DialogTokens.containerElevation) {
                TimePickerCustomLayout(title: title, actions: { TimePickerDialogActions(modeToggleButton, dismissButton, confirmButton) }, content: content)
            }
        }
    }
}

/// The expressive dialog: no title, on surfaceContainer.
public func VibrantTimePickerDialog(onDismissRequest: @escaping () -> Void, confirmButton: @escaping () -> Void, modifier: Modifier = .empty,
                                    properties: DialogProperties = DialogProperties(usePlatformDefaultWidth: false), modeToggleButton: (() -> Void)? = nil, dismissButton: (() -> Void)? = nil,
                                    shape: Shape? = nil, containerColor: Color? = nil, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, content: @escaping () -> Void) {
    restartable(siteKey(file, line, column), [SameClosure(f: onDismissRequest), SameClosure(f: confirmButton), modifier, properties, SameClosure(f: modeToggleButton), SameClosure(f: dismissButton), shape as Any, containerColor as Any, SameClosure(f: content)]) {
        let shape = shape ?? TimePickerDialogDefaults.vibrantShape, color = containerColor ?? TimePickerDialogDefaults.vibrantContainerColor
        Dialog(onDismissRequest: onDismissRequest, properties: properties, file: file, line: line, column: column) {
            Surface(modifier, shape: shape, color: color, tonalElevation: DialogTokens.containerElevation) {
                VibrantTimePickerCustomLayout(actions: { TimePickerDialogActions(modeToggleButton, dismissButton, confirmButton) }, content: content)
            }
        }
    }
}

private func TimePickerDialogActions(_ modeToggleButton: (() -> Void)?, _ dismissButton: (() -> Void)?, _ confirmButton: () -> Void) {
    Row(Modifier.empty.fillMaxWidth(), horizontalArrangement: .spacedBy(8)) {
        modeToggleButton?()
        Spacer(Modifier.empty.weight(1))
        dismissButton?()
        confirmButton()
    }
}

private func TimePickerCustomLayout(title: @escaping () -> Void, actions: @escaping () -> Void, content: @escaping () -> Void) {
    Layout(content: {
        Box(Modifier.empty.layoutId("title")) { title() }
        Box(Modifier.empty.layoutId("actions")) { actions() }
        Column(Modifier.empty.layoutId("timePickerContent")) { content() }
    }) { measurables, constraints in
        let titleMeasurable = measurables.first { $0.layoutId == AnyHashable("title") }!
        let contentMeasurable = measurables.first { $0.layoutId == AnyHashable("timePickerContent") }!
        let actionsMeasurable = measurables.first { $0.layoutId == AnyHashable("actions") }!
        let contentPadding: CGFloat = 24, landMaxDialogHeight: CGFloat = 384, landTitleTopPadding: CGFloat = 24, landContentTopPadding: CGFloat = 16
        let landContentActionsPadding: CGFloat = 4, landActionsBottomPadding: CGFloat = 8, portTitleTopPadding: CGFloat = 24, portActionsBottomPadding: CGFloat = 24
        let contentPlaceable = contentMeasurable.measure(constraints.copy(minHeight: 0))
        let isLandscape = contentPlaceable.width > contentPlaceable.height && contentPlaceable.height >= PixelGrid.floor(clockDialMinContainerSize)
        let dialogWidth = contentPlaceable.width + contentPadding * 2
        let slot = constraints.copy(minWidth: 0, maxWidth: contentPlaceable.width, minHeight: 0)
        let actionsPlaceable = actionsMeasurable.measure(slot), titlePlaceable = titleMeasurable.measure(slot)
        let layoutHeight: CGFloat
        if isLandscape {
            let total = contentPlaceable.height + actionsPlaceable.height + landActionsBottomPadding + landContentTopPadding + landContentActionsPadding
            layoutHeight = constraints.hasBoundedHeight ? constraints.maxH : total
        } else {
            layoutHeight = portTitleTopPadding + titlePlaceable.height + contentPlaceable.height + actionsPlaceable.height + portActionsBottomPadding
        }
        return layout(dialogWidth, layoutHeight) { _ in
            if isLandscape {
                let contentHeight = landContentTopPadding + contentPlaceable.height + landContentActionsPadding + actionsPlaceable.height + landActionsBottomPadding
                let half = PixelGrid.halved(layoutHeight - contentHeight)
                let adjusted: CGFloat = layoutHeight >= landMaxDialogHeight ? 16 : 0
                titlePlaceable.place(x: landTitleTopPadding, y: landTitleTopPadding)
                let y = landContentTopPadding + half
                contentPlaceable.place(x: contentPadding, y: y)
                actionsPlaceable.place(x: contentPadding, y: y + contentPlaceable.height + landContentActionsPadding - adjusted + half)
            } else {
                titlePlaceable.place(x: landTitleTopPadding, y: portTitleTopPadding)
                let contentY = portTitleTopPadding + titlePlaceable.height
                contentPlaceable.place(x: PixelGrid.halved(dialogWidth - contentPlaceable.width), y: contentY)
                actionsPlaceable.place(x: PixelGrid.halved(dialogWidth - actionsPlaceable.width), y: contentY + contentPlaceable.height)
            }
        }
    }
}

private func VibrantTimePickerCustomLayout(actions: @escaping () -> Void, content: @escaping () -> Void) {
    Layout(content: {
        Box(Modifier.empty.layoutId("actions")) { actions() }
        Column(Modifier.empty.layoutId("timePickerContent")) { content() }
    }) { measurables, constraints in
        let contentMeasurable = measurables.first { $0.layoutId == AnyHashable("timePickerContent") }!
        let actionsMeasurable = measurables.first { $0.layoutId == AnyHashable("actions") }!
        let landContentTopPadding: CGFloat = 12, landContentActionsPadding: CGFloat = 24, landActionsBottomPadding: CGFloat = 12
        let portTitleTopPadding: CGFloat = 12, portActionsBottomPadding: CGFloat = 12, portContentActionsPadding: CGFloat = 12
        let contentPlaceable = contentMeasurable.measure(constraints.copy(minHeight: 0))
        let isLandscape = contentPlaceable.width > contentPlaceable.height && contentPlaceable.height >= PixelGrid.floor(clockDialMinContainerSize)
        let contentPadding: CGFloat = isLandscape ? 24 : 12
        let dialogWidth = contentPlaceable.width + contentPadding * 2
        let actionsPlaceable = actionsMeasurable.measure(constraints.copy(minWidth: 0, maxWidth: contentPlaceable.width, minHeight: 0))
        let layoutHeight: CGFloat
        if isLandscape {
            let total = contentPlaceable.height + actionsPlaceable.height + landActionsBottomPadding + landContentTopPadding + landContentActionsPadding
            layoutHeight = constraints.hasBoundedHeight ? constraints.maxH : total
        } else {
            layoutHeight = portTitleTopPadding + contentPlaceable.height + actionsPlaceable.height + portActionsBottomPadding + portContentActionsPadding
        }
        return layout(dialogWidth, layoutHeight) { _ in
            if isLandscape {
                let contentHeight = landContentTopPadding + contentPlaceable.height + landContentActionsPadding + actionsPlaceable.height + landActionsBottomPadding
                let y = landContentTopPadding + PixelGrid.halved(layoutHeight - contentHeight)
                contentPlaceable.place(x: contentPadding, y: y)
                actionsPlaceable.place(x: contentPadding, y: y + contentPlaceable.height + landContentActionsPadding)
            } else {
                contentPlaceable.place(x: PixelGrid.halved(dialogWidth - contentPlaceable.width), y: portTitleTopPadding)
                actionsPlaceable.place(x: PixelGrid.halved(dialogWidth - actionsPlaceable.width), y: portTitleTopPadding + contentPlaceable.height + portContentActionsPadding)
            }
        }
    }
}

public enum TimePickerDialogDefaults {
    public static var containerColor: Color { DialogTokens.containerColor(LocalMaterialColorScheme.current) }
    public static var shape: Shape { DialogTokens.containerShape(LocalMaterialShapes.current) }
    public static var vibrantContainerColor: Color { LocalMaterialColorScheme.current.surfaceContainer }
    public static var vibrantShape: Shape { LocalMaterialShapes.current.extraLarge }
    public static let MinHeightForTimePicker: CGFloat = 300

    public static func DisplayModeToggle(onDisplayModeChange: @escaping () -> Void, displayMode: TimePickerDisplayMode, modifier: Modifier = .empty,
                                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [SameClosure(f: onDisplayModeChange), displayMode, modifier]) {
            ModeButton(displayMode == .picker ? composeString("m3c_time_picker_toggle_keyboard", "Switch to text input mode") : composeString("m3c_time_picker_toggle_touch", "Switch to clock mode"), displayMode == .picker ? PickerIcons.keyboard : PickerIcons.schedule,
                       modifier, onDisplayModeChange, file, line, column)
        }
    }

    public static func ScrollDisplayModeToggle(onDisplayModeChange: @escaping () -> Void, displayMode: TimePickerDisplayMode, modifier: Modifier = .empty,
                                               file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [SameClosure(f: onDisplayModeChange), displayMode, modifier]) {
            ModeButton(displayMode == .scroll ? composeString("m3c_time_picker_toggle_keyboard", "Switch to text input mode") : composeString("m3c_time_picker_toggle_scroll", "Switch to scroll mode"), displayMode == .scroll ? PickerIcons.keyboard : PickerIcons.swipeVertical,
                       modifier, onDisplayModeChange, file, line, column)
        }
    }

    private static func ModeButton(_ description: String, _ icon: ImageVector, _ modifier: Modifier, _ onClick: @escaping () -> Void, _ file: StaticString, _ line: UInt, _ column: UInt) {
        TooltipBox(positionProvider: TooltipDefaults.rememberTooltipPositionProvider(.above, file: file, line: line, column: column),
                   tooltip: { $0.PlainTooltipInternal(description) }, state: rememberTooltipState(file: file, line: line, column: column), file: file, line: line, column: column) {
            IconButton(onClick: onClick, modifier: modifier) {
                Icon(imageVector: icon, contentDescription: description, tint: LocalMaterialColorScheme.current.onSurfaceVariant)
            }
        }
    }

    public static func Title(displayMode: TimePickerDisplayMode, modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
        restartable(siteKey(file, line, column), [displayMode, modifier]) {
            let title: String
            switch displayMode {
            case .picker: title = composeString("m3c_time_picker_dialog_title", "Select Time")
            case .input: title = composeString("m3c_time_input_dialog_title", "Enter Time")
            case .scroll: title = composeString("m3c_time_scroll_dialog_title", "Select Time")
            }
            Text(title, modifier: modifier.padding(bottom: 20), style: LocalMaterialTypography.current.labelMedium, file: file, line: line, column: column)
        }
    }
}

public enum TimePickerDisplayMode: Int, Hashable {
    case picker = 0, input = 1, scroll = 2
    public static let Picker = TimePickerDisplayMode.picker, Input = TimePickerDisplayMode.input, Scroll = TimePickerDisplayMode.scroll
}

extension TimePickerDisplayMode: CustomStringConvertible {
    public var description: String {
        switch self { case .picker: "Picker"; case .input: "Input"; case .scroll: "Scroll" }
    }
}
#endif
