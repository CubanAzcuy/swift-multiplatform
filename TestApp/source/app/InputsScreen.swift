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
        SwiftMultiplatformMaterial3.TextField(value: name.value, onValueChange: { name.value = $0 }, modifier: wide, label: { SwiftMultiplatformMaterial3.Text("Name") }, placeholder: { SwiftMultiplatformMaterial3.Text("First and last") }, singleLine: true)
        SwiftMultiplatformMaterial3.OutlinedTextField(value: mail.value, onValueChange: { mail.value = $0 }, modifier: wide, label: { SwiftMultiplatformMaterial3.Text("Email") },
                          leadingIcon: { Icon(imageVector: LabIcons.home, contentDescription: nil) }, supportingText: { SwiftMultiplatformMaterial3.Text(wrong ? "An email address has an @" : "We never share it") }, isError: wrong,
                          keyboardOptions: KeyboardOptions(keyboardType: .email), singleLine: true)
        SwiftMultiplatformMaterial3.OutlinedTextField(value: price.value, onValueChange: { price.value = $0 }, modifier: wide, label: { SwiftMultiplatformMaterial3.Text("Weight") }, suffix: { SwiftMultiplatformMaterial3.Text("kg") }, keyboardOptions: KeyboardOptions(keyboardType: .number), singleLine: true)
        OutlinedSecureTextField(state: secret, modifier: wide, label: { SwiftMultiplatformMaterial3.Text("Password") })
        SwiftMultiplatformMaterial3.TextField(state: search, modifier: wide, labelPosition: .above(), label: { SwiftMultiplatformMaterial3.Text("Label above") }, placeholder: { SwiftMultiplatformMaterial3.Text("Search") },
                  trailingIcon: { Icon(imageVector: LabIcons.heart, contentDescription: nil) }, lineLimits: .singleLine)
        SwiftMultiplatformMaterial3.TextField(value: note.value, onValueChange: { note.value = $0 }, modifier: wide, label: { SwiftMultiplatformMaterial3.Text("Notes") }, supportingText: { SwiftMultiplatformMaterial3.Text("\(note.value.count) characters") }, minLines: 3)
    }
}
