import ComposeFoundation
import MetalCompose
import MetalComposeRuntime

/// Autofill, mouse selection, font families, font scale and handwriting.
@Composable
func InputExtrasScreen() {
    let tab = rememberSaveable { mutableStateOf(0) }
    Column(Modifier.empty.fillMaxSize().padding(horizontal: pagePadding, vertical: 8), spacing: 8) {
        Row(spacing: 6) {
            for (i, name) in ["Login", "Mouse", "Fonts", "Pen"].enumerated() {
                FilterChip(selected: tab.value == i, onClick: { tab.value = i }, label: { MetalCompose.Text(name) })
            }
        }
        Column(Modifier.empty.fillMaxWidth().weight(1).verticalScroll(rememberScrollState()), spacing: 10) {
            switch tab.value {
            case 0: InputLogin()
            case 1: InputMouse()
            case 2: InputFonts()
            default: InputPen()
            }
        }
    }
}

@Composable
private func InputLogin() {
    let user = rememberSaveable { mutableStateOf("") }, password = rememberSaveable { mutableStateOf("") }
    let fresh = rememberSaveable { mutableStateOf("") }, mail = rememberSaveable { mutableStateOf("") }
    let saved = rememberSaveable { mutableStateOf(0) }
    let autofill = LocalAutofillManager.current
    OutlinedTextField(value: user.value, onValueChange: { user.value = $0 },
                      modifier: Modifier.empty.fillMaxWidth().semantics { $0.contentType = .Username },
                      label: { MetalCompose.Text("User name") }, singleLine: true)
    OutlinedTextField(value: password.value, onValueChange: { password.value = $0 },
                      modifier: Modifier.empty.fillMaxWidth().semantics { $0.contentType = .Password },
                      label: { MetalCompose.Text("Password") }, visualTransformation: PasswordVisualTransformation(), singleLine: true)
    OutlinedTextField(value: fresh.value, onValueChange: { fresh.value = $0 },
                      modifier: Modifier.empty.fillMaxWidth().semantics { $0.contentType = .NewPassword },
                      label: { MetalCompose.Text("New password") }, visualTransformation: PasswordVisualTransformation(), singleLine: true)
    OutlinedTextField(value: mail.value, onValueChange: { mail.value = $0 },
                      modifier: Modifier.empty.fillMaxWidth().semantics { $0.contentType = .EmailAddress },
                      label: { MetalCompose.Text("E-mail") }, singleLine: true)
    MetalCompose.Button(onClick: { autofill?.commit(); saved.value += 1 }) { MetalCompose.Text("Save") }
    MetalCompose.Text(saved.value == 0 ? "Needs an autofill service turned on in Android's settings." : "Committed \(saved.value) times.")
}

@Composable
private func InputMouse() {
    let notes = rememberSaveable { mutableStateOf("Click to place the cursor. Drag to select.\nDouble click takes a word, triple click a paragraph.\nShift and click extends. Right click opens the menu.") }
    MetalCompose.Text("With a mouse or trackpad. The wheel scrolls the list below; dragging it with the mouse does not.")
    OutlinedTextField(value: notes.value, onValueChange: { notes.value = $0 }, modifier: Modifier.empty.fillMaxWidth())
    Column(Modifier.empty.fillMaxWidth().height(160).verticalScroll(rememberScrollState()), spacing: 4) {
        for i in 1...20 { MetalCompose.Text("Row \(i)") }
    }
}

@Composable
private func InputFonts() {
    let words = rememberSaveable { mutableStateOf("Hamburgefontsiv 123") }
    for (name, family) in [("Serif", FontFamily.Serif), ("Monospace", FontFamily.Monospace), ("Cursive", FontFamily.Cursive)] {
        MetalCompose.Text("\(name): Hamburgefontsiv", style: TextStyle.Default.copy(fontFamily: family))
        OutlinedTextField(value: words.value, onValueChange: { words.value = $0 }, modifier: Modifier.empty.fillMaxWidth(),
                          textStyle: TextStyle.Default.copy(fontFamily: family), label: { MetalCompose.Text(name) }, singleLine: true)
    }
    let density = LocalDensity.current
    for scale in [CGFloat(1), 2] {
        CompositionLocalProvider(LocalDensity.provides(Density(density: density.density, fontScale: scale))) {
            MetalCompose.Text("Font scale \(Int(scale))")
            OutlinedTextField(value: words.value, onValueChange: { words.value = $0 }, modifier: Modifier.empty.fillMaxWidth(), singleLine: true)
        }
    }
}

@Composable
private func InputPen() {
    let text = rememberSaveable { mutableStateOf("") }
    MetalCompose.Text("Android 14 and a stylus: write on the field. The keyboard turns the writing into text.")
    OutlinedTextField(value: text.value, onValueChange: { text.value = $0 }, modifier: Modifier.empty.fillMaxWidth().heightIn(min: 120),
                      label: { MetalCompose.Text("Write here") })
}
