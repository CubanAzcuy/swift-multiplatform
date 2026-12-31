/*
 * Copyright 2023 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

private let textFieldSpacing: CGFloat = 8

func DateRangeInputContent(selectedStartDateMillis: Int64?, selectedEndDateMillis: Int64?, onDatesSelectionChange: @escaping (Int64?, Int64?) -> Void, calendarModel: CalendarModel,
                           yearRange: ClosedRange<Int>, dateFormatter: DatePickerFormatter, selectableDates: SelectableDates, colors: DatePickerColors, focusRequester: FocusRequester?,
                           file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let dateInputFormat = calendarModel.getDateInputFormat()
    // Made again each time: a new formatter or other selectable dates are seen at once.
    let validator = DateInputValidator(yearRange: yearRange, selectableDates: selectableDates, dateInputFormat: dateInputFormat, dateFormatter: dateFormatter)
    validator.currentStartDateMillis = selectedStartDateMillis
    validator.currentEndDateMillis = selectedEndDateMillis
    Row(Modifier.empty.paddingRelative(inputTextFieldPadding), horizontalArrangement: .spacedBy(textFieldSpacing), file: file, line: line, column: column) {
        let pattern = dateInputFormat.patternWithDelimiters.uppercased()
        let startRangeText = composeString("m3c_date_range_picker_start_headline", "Start date")
        DateInputTextField(modifier: Modifier.empty.weight(0.5), calendarModel: calendarModel,
                           label: { Text(startRangeText, modifier: Modifier.empty.semantics { $0.contentDescription = "\(startRangeText), \(pattern)" }) },
                           placeholder: { Text(pattern, modifier: Modifier.empty.clearAndSetSemantics { _ in }) },
                           initialDateMillis: selectedStartDateMillis, onDateSelectionChange: { onDatesSelectionChange($0, selectedEndDateMillis) },
                           inputIdentifier: .startDateInput, dateInputValidator: validator, dateInputFormat: dateInputFormat, colors: colors, focusRequester: focusRequester)
        let endRangeText = composeString("m3c_date_range_picker_end_headline", "End date")
        DateInputTextField(modifier: Modifier.empty.weight(0.5), calendarModel: calendarModel,
                           label: { Text(endRangeText, modifier: Modifier.empty.semantics { $0.contentDescription = "\(endRangeText), \(pattern)" }) },
                           placeholder: { Text(pattern, modifier: Modifier.empty.clearAndSetSemantics { _ in }) },
                           initialDateMillis: selectedEndDateMillis, onDateSelectionChange: { onDatesSelectionChange(selectedStartDateMillis, $0) },
                           inputIdentifier: .endDateInput, dateInputValidator: validator, dateInputFormat: dateInputFormat, colors: colors, focusRequester: nil)
    }
}
#endif
