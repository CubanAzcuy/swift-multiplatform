import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime
import SwiftMultiplatformFoundation

/// Text fields of every kind the typing test uses. Fields.kt is the same screen in Jetpack Compose.
@Composable
func Fields() {
    let name = rememberTextFieldState("Hello brave new world"), notes = rememberTextFieldState("Line one\nA longer second line that wraps around at the edge of the field 👋 done, isn't it?\n\nLast")
    let number = rememberTextFieldState(""), secret = rememberTextFieldState("secret")
    let style = TextStyle(size: 18).copy(color: ink)
    let box: (String, TextFieldState) -> TextFieldDecorator = { hint, s in { inner in
        Box(Modifier.empty.fillMaxWidth().border(1, Color(0xFF79747E)).padding(12)) {
            if s.text.isEmpty { BasicText(hint, style: TextStyle(size: 18).copy(color: Color(0xFF79747E))) }
            inner()
        }
    } }
    Column(Modifier.empty.fillMaxSize().background(.white).padding(16), spacing: 16) {
        BasicTextField(state: name, modifier: Modifier.empty.fillMaxWidth(), textStyle: style,
                       keyboardOptions: KeyboardOptions(capitalization: .words, imeAction: .next), lineLimits: .SingleLine, decorator: box("Name", name))
        BasicTextField(state: notes, modifier: Modifier.empty.fillMaxWidth(), textStyle: style, decorator: box("Notes", notes))
        BasicTextField(state: number, modifier: Modifier.empty.fillMaxWidth(), inputTransformation: InputTransformations.maxLength(6), textStyle: style,
                       keyboardOptions: KeyboardOptions(keyboardType: .number, imeAction: .done), lineLimits: .SingleLine, decorator: box("Number", number))
        BasicSecureTextField(state: secret, modifier: Modifier.empty.fillMaxWidth(), textStyle: style, decorator: box("Password", secret))
    }
}
