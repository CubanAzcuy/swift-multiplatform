import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Material's text fields: labels that move out of the way, errors, help and passwords.
@Composable
func InputsScreen() {
    let name = rememberSaveable { mutableStateOf("") }, mail = rememberSaveable { mutableStateOf("") }, price = rememberSaveable { mutableStateOf("") }, note = rememberSaveable { mutableStateOf("") }
    let secret = remember { TextFieldState() }, search = remember { TextFieldState() }
    let wrong = !mail.value.isEmpty && !mail.value.contains("@")
    let wide = Modifier.empty.fillMaxWidth()
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).imePadding().padding(horizontal: pagePadding, vertical: 8), spacing: 12) {
        SwiftMultiplatform.TextField(value: name.value, onValueChange: { name.value = $0 }, modifier: wide, label: { SwiftMultiplatform.Text("Name") }, placeholder: { SwiftMultiplatform.Text("First and last") }, singleLine: true)
        SwiftMultiplatform.OutlinedTextField(value: mail.value, onValueChange: { mail.value = $0 }, modifier: wide, label: { SwiftMultiplatform.Text("Email") },
                          leadingIcon: { Icon(imageVector: LabIcons.home, contentDescription: nil) }, supportingText: { SwiftMultiplatform.Text(wrong ? "An email address has an @" : "We never share it") }, isError: wrong,
                          keyboardOptions: KeyboardOptions(keyboardType: .email), singleLine: true)
        SwiftMultiplatform.OutlinedTextField(value: price.value, onValueChange: { price.value = $0 }, modifier: wide, label: { SwiftMultiplatform.Text("Weight") }, suffix: { SwiftMultiplatform.Text("kg") }, keyboardOptions: KeyboardOptions(keyboardType: .number), singleLine: true)
        OutlinedSecureTextField(state: secret, modifier: wide, label: { SwiftMultiplatform.Text("Password") })
        SwiftMultiplatform.TextField(state: search, modifier: wide, labelPosition: .above(), label: { SwiftMultiplatform.Text("Label above") }, placeholder: { SwiftMultiplatform.Text("Search") },
                  trailingIcon: { Icon(imageVector: LabIcons.heart, contentDescription: nil) }, lineLimits: .singleLine)
        SwiftMultiplatform.TextField(value: note.value, onValueChange: { note.value = $0 }, modifier: wide, label: { SwiftMultiplatform.Text("Notes") }, supportingText: { SwiftMultiplatform.Text("\(note.value.count) characters") }, minLines: 3)
    }
}
