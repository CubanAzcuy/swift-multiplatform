import ComposeFoundation
import MetalCompose
import MetalComposeRuntime

/// Material's text fields: labels that move out of the way, errors, help and passwords.
@Composable
func InputsScreen() {
    let name = rememberSaveable { mutableStateOf("") }, mail = rememberSaveable { mutableStateOf("") }, price = rememberSaveable { mutableStateOf("") }, note = rememberSaveable { mutableStateOf("") }
    let secret = remember { TextFieldState() }, search = remember { TextFieldState() }
    let wrong = !mail.value.isEmpty && !mail.value.contains("@")
    let wide = Modifier.empty.fillMaxWidth()
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).imePadding().padding(horizontal: pagePadding, vertical: 8), spacing: 12) {
        MetalCompose.TextField(value: name.value, onValueChange: { name.value = $0 }, modifier: wide, label: { MetalCompose.Text("Name") }, placeholder: { MetalCompose.Text("First and last") }, singleLine: true)
        MetalCompose.OutlinedTextField(value: mail.value, onValueChange: { mail.value = $0 }, modifier: wide, label: { MetalCompose.Text("Email") },
                          leadingIcon: { Icon(imageVector: LabIcons.home, contentDescription: nil) }, supportingText: { MetalCompose.Text(wrong ? "An email address has an @" : "We never share it") }, isError: wrong,
                          keyboardOptions: KeyboardOptions(keyboardType: .email), singleLine: true)
        MetalCompose.OutlinedTextField(value: price.value, onValueChange: { price.value = $0 }, modifier: wide, label: { MetalCompose.Text("Weight") }, suffix: { MetalCompose.Text("kg") }, keyboardOptions: KeyboardOptions(keyboardType: .number), singleLine: true)
        OutlinedSecureTextField(state: secret, modifier: wide, label: { MetalCompose.Text("Password") })
        MetalCompose.TextField(state: search, modifier: wide, labelPosition: .above(), label: { MetalCompose.Text("Label above") }, placeholder: { MetalCompose.Text("Search") },
                  trailingIcon: { Icon(imageVector: LabIcons.heart, contentDescription: nil) }, lineLimits: .singleLine)
        MetalCompose.TextField(value: note.value, onValueChange: { note.value = $0 }, modifier: wide, label: { MetalCompose.Text("Notes") }, supportingText: { MetalCompose.Text("\(note.value.count) characters") }, minLines: 3)
    }
}
