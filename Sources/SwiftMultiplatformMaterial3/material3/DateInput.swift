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
// Modified for SwiftMultiplatform: translated to Swift. CalendarModel holds the locale.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

let inputTextFieldPadding = EdgeInsets(left: 24, top: 10, right: 24, bottom: 0)
private let inputTextNonErroneousBottomPadding: CGFloat = 16

func DateInputContent(selectedDateMillis: Int64?, onDateSelectionChange: @escaping (Int64?) -> Void, calendarModel: CalendarModel, yearRange: ClosedRange<Int>, dateFormatter: DatePickerFormatter,
                      selectableDates: SelectableDates, colors: DatePickerColors, focusRequester: FocusRequester?, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let dateInputFormat = calendarModel.getDateInputFormat()
    // Made again each time: a new formatter or other selectable dates are seen at once.
    let validator = DateInputValidator(yearRange: yearRange, selectableDates: selectableDates, dateInputFormat: dateInputFormat, dateFormatter: dateFormatter)
    let pattern = dateInputFormat.patternWithDelimiters.uppercased(), labelText = composeString("m3c_date_input_label", "Date")
    validator.currentStartDateMillis = selectedDateMillis
    DateInputTextField(modifier: Modifier.empty.fillMaxWidth().paddingRelative(inputTextFieldPadding), calendarModel: calendarModel,
                       label: { Text(labelText, modifier: Modifier.empty.semantics { $0.contentDescription = "\(labelText), \(pattern)" }) },
                       placeholder: { Text(pattern, modifier: Modifier.empty.clearAndSetSemantics { _ in }) },
                       initialDateMillis: selectedDateMillis, onDateSelectionChange: onDateSelectionChange, inputIdentifier: .singleDateInput, dateInputValidator: validator,
                       dateInputFormat: dateInputFormat, colors: colors, focusRequester: focusRequester, file: file, line: line, column: column)
}

func DateInputTextField(modifier: Modifier, calendarModel: CalendarModel, label: (() -> Void)?, placeholder: (() -> Void)?, initialDateMillis: Int64?,
                        onDateSelectionChange: @escaping (Int64?) -> Void, inputIdentifier: InputIdentifier, dateInputValidator: DateInputValidator, dateInputFormat: DateInputFormat,
                        colors: DatePickerColors, focusRequester: FocusRequester?, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let initialText = initialDateMillis.map { calendarModel.formatWithPattern($0, dateInputFormat.patternWithoutDelimiters) } ?? ""
    let state = rememberTextFieldState(initialText, file: file, line: line, column: column)
    var errorText = ""
    if state.text.utf16.count == dateInputFormat.patternWithoutDelimiters.count {
        errorText = dateInputValidator.validate(calendarModel.parse(state.text, dateInputFormat.patternWithoutDelimiters), inputIdentifier, calendarModel.locale)
    }
    // The transformation lives as long as the field, so it is handed what changes on every composition.
    let transformation = remember(dateInputFormat, calendarModel.locale, file: file, line: line, column: column) { DateInputTransformation(dateInputFormat: dateInputFormat, calendarModel: calendarModel) }
    transformation.validator = dateInputValidator; transformation.inputIdentifier = inputIdentifier; transformation.onDateSelectionChange = onDateSelectionChange
    let outputTransformation = remember(dateInputFormat, file: file, line: line, column: column) { DateOutputTransformation(dateInputFormat) }
    // The supporting text's padding above and below.
    let bottomPadding = errorText.isEmpty ? inputTextNonErroneousBottomPadding : inputTextNonErroneousBottomPadding - 4
    var fieldModifier = modifier.padding(bottom: bottomPadding).semantics { if !errorText.isEmpty { $0.error = errorText } }
    if let focusRequester { fieldModifier = fieldModifier.focusRequester(focusRequester) }
    OutlinedTextField(state: state, modifier: fieldModifier, label: label, placeholder: placeholder, supportingText: { if !errorText.isEmpty { Text(errorText) } },
                      isError: !errorText.isEmpty, inputTransformation: transformation, outputTransformation: outputTransformation,
                      keyboardOptions: KeyboardOptions(autoCorrectEnabled: false, keyboardType: .number, imeAction: .done), lineLimits: .singleLine,
                      colors: colors.dateTextFieldColors, file: file, line: line, column: column)
    // MotionTokens.DurationMedium2, so that the field is there.
    LaunchedEffect(0) { _ in
        if let focusRequester {
            try? await Task.sleep(nanoseconds: 300_000_000)
            if !Task.isCancelled { focusRequester.requestFocus() }
        }
    }
    LaunchedEffect(initialDateMillis) { _ in
        if let millis = initialDateMillis {
            let dateText = calendarModel.formatWithPattern(millis, dateInputFormat.patternWithoutDelimiters)
            if state.text != dateText { state.setTextAndPlaceCursorAtEnd(dateText) }
        }
    }
}

final class DateInputValidator {
    private let yearRange: ClosedRange<Int>, selectableDates: SelectableDates, dateInputFormat: DateInputFormat, dateFormatter: DatePickerFormatter
    var currentStartDateMillis: Int64?, currentEndDateMillis: Int64?

    init(yearRange: ClosedRange<Int>, selectableDates: SelectableDates, dateInputFormat: DateInputFormat, dateFormatter: DatePickerFormatter) {
        self.yearRange = yearRange; self.selectableDates = selectableDates; self.dateInputFormat = dateInputFormat; self.dateFormatter = dateFormatter
    }

    func validate(_ date: CalendarDate?, _ inputIdentifier: InputIdentifier, _ locale: CalendarLocale) -> String {
        guard let date else { return formatString(composeString("m3c_date_input_invalid_for_pattern", "Date does not match expected pattern: %1$s"), dateInputFormat.patternWithDelimiters.uppercased()) }
        if !yearRange.contains(date.year) { return formatString(composeString("m3c_date_input_invalid_year_range", "Date out of expected year range %1$s - %2$s"), yearRange.lowerBound.toLocalString(locale: locale), yearRange.upperBound.toLocalString(locale: locale)) }
        if !selectableDates.isSelectableYear(date.year) || !selectableDates.isSelectableDate(date.utcTimeMillis) {
            return formatString(composeString("m3c_date_input_invalid_not_allowed", "Date not allowed: %1$s"), dateFormatter.formatDate(dateMillis: date.utcTimeMillis, locale: locale))
        }
        if (inputIdentifier == .startDateInput && date.utcTimeMillis > (currentEndDateMillis ?? Int64.max))
            || (inputIdentifier == .endDateInput && date.utcTimeMillis < (currentStartDateMillis ?? Int64.min)) {
            return composeString("m3c_date_range_input_invalid_range_input", "Invalid date range input")
        }
        return ""
    }
}

enum InputIdentifier { case singleDateInput, startDateInput, endDateInput }

private final class DateInputTransformation: InputTransformation {
    private let dateInputFormat: DateInputFormat, calendarModel: CalendarModel
    var validator: DateInputValidator?
    var inputIdentifier = InputIdentifier.singleDateInput
    var onDateSelectionChange: (Int64?) -> Void = { _ in }

    init(dateInputFormat: DateInputFormat, calendarModel: CalendarModel) { self.dateInputFormat = dateInputFormat; self.calendarModel = calendarModel }

    func transformInput(original: TextFieldCharSequence, buffer: TextFieldBuffer) {
        let pattern = dateInputFormat.patternWithoutDelimiters, text = buffer.text
        if buffer.length > pattern.count || !text.unicodeScalars.allSatisfy({ $0.properties.generalCategory == .decimalNumber }) { buffer.revertAllChanges(); return }
        if text.utf16.count < pattern.count { onDateSelectionChange(nil); return }
        let parsed = calendarModel.parse(text, pattern)
        let error = validator?.validate(parsed, inputIdentifier, calendarModel.locale) ?? ""
        onDateSelectionChange(error.isEmpty ? parsed?.utcTimeMillis : nil)
    }
}

/// Shows the delimiters between the digits.
private final class DateOutputTransformation: OutputTransformation {
    private let first, second: Int
    private let delimiter: String
    init(_ format: DateInputFormat) {
        let chars = Array(format.patternWithDelimiters)
        first = chars.firstIndex(of: format.delimiter) ?? -1
        second = chars.lastIndex(of: format.delimiter) ?? -1
        delimiter = String(format.delimiter)
    }
    func transformOutput(_ buffer: TextFieldBuffer) {
        if first >= 0 && first <= buffer.length { buffer.insert(first, delimiter) }
        if second > first && second <= buffer.length { buffer.insert(second, delimiter) }
    }
}
#endif
