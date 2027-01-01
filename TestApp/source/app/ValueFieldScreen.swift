import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// 5551234567 is shown as (555) 123-4567; the app and the keyboard only see the digits.
private struct PhoneNumber: VisualTransformation {
    private static let at = [1, 2, 3, 6, 7, 8, 10, 11, 12, 13, 14]
    func filter(_ text: AnnotatedString) -> TransformedText {
        var out = ""
        for (i, c) in text.text.enumerated() {
            if i == 0 { out += "(" }
            if i == 3 { out += ") " }
            if i == 6 { out += "-" }
            out.append(c)
        }
        let n = text.length, shown = out.utf16.count
        return TransformedText(AnnotatedString(out), Mapping(count: n, shown: shown))
    }
    private struct Mapping: OffsetMapping {
        let count: Int, shown: Int
        func originalToTransformed(_ offset: Int) -> Int { offset >= count ? shown : offset <= 10 ? PhoneNumber.at[offset] : offset + 4 }
        func transformedToOriginal(_ offset: Int) -> Int { min(count, offset <= 14 ? PhoneNumber.at.prefix(count).filter { $0 < offset }.count : offset - 4) }
    }
}

/// Fields that keep their text as a value. Under each: what the app holds.
@Composable
public func ValueFieldScreen() {
    let phone = remember { mutableStateOf(TextFieldValue(text: "")) }
    let styled = remember { mutableStateOf(TextFieldValue(annotatedString: buildAnnotatedString { b in
        b.withStyle(SpanStyle(color: Color(0xFFD50000))) { $0.append("Red") }
        b.append(" and ")
        b.withStyle(SpanStyle(color: Color(0xFF2962FF))) { $0.append("blue") }
    }, selection: TextRange(0))) }
    MaterialTheme {
        Surface(Modifier.empty.fillMaxSize()) {
            Column(Modifier.empty.padding(12), spacing: 10) {
                TextField(value: phone.value, onValueChange: { phone.value = $0 }, modifier: Modifier.empty.fillMaxWidth(),
                          label: { SwiftMultiplatformMaterial3.Text("Phone") }, visualTransformation: PhoneNumber(), keyboardOptions: KeyboardOptions(keyboardType: .phone))
                SwiftMultiplatformMaterial3.Text("App: '\(phone.value.text)' cursor \(phone.value.selection.start)-\(phone.value.selection.end)")
                OutlinedTextField(value: styled.value, onValueChange: { styled.value = $0 }, modifier: Modifier.empty.fillMaxWidth(), label: { SwiftMultiplatformMaterial3.Text("Red and blue words") })
                SwiftMultiplatformMaterial3.Text("App: '\(styled.value.text)' colours \(styled.value.annotatedString.spanStyles.count)")
            }
        }
    }
}
