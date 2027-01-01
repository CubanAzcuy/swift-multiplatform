import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// SelectionContainer: long press a word and drag, double and triple tap, handles, the floating menu, DisableSelection, a lazy list
/// and its own colours. A mouse drags by character, double and triple clicks, and shift-clicks; a keyboard has Ctrl+A, Ctrl+C, Escape.
@Composable
func SelectionScreen() {
    let clipboard = LocalClipboardManager.current
    let held = rememberSaveable { mutableStateOf("Copy something, then press the button") }
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal: pagePadding, vertical: 8), spacing: 12) {
        SelectionContainer {
            Column(spacing: 12) {
                SwiftMultiplatformMaterial3.Text("A long press selects a word with a tick of the motor, and dragging on takes more words, also from the next text. "
                    + "Each handle can then be dragged by itself, and they can cross. A tap elsewhere in the container clears the selection. "
                    + "This paragraph is long so that a line can be followed from one end to the other and back again with the magnifier over it.\n"
                    + "A second paragraph, for the triple tap.")
                SwiftMultiplatformMaterial3.Text(selectionSample())
                SwiftMultiplatformMaterial3.Text("مرحبا بالعالم. هذا نص عربي يقرأ من اليمين إلى اليسار لتجربة المقابض.")
                DisableSelection {
                    SwiftMultiplatformMaterial3.Text("This part is inside DisableSelection: it can't be selected and is not copied.")
                }
                SwiftMultiplatformMaterial3.Text("The last text of the first container.")
            }
        }
        Button(onClick: { held.value = clipboard.getText() ?? "(empty)" }) { SwiftMultiplatformMaterial3.Text("Show the clipboard") }
        SwiftMultiplatformMaterial3.Text(held.value)
        SwiftMultiplatformMaterial3.Text("A lazy list in a container: select, scroll the row out of sight, scroll back")
        SelectionContainer(Modifier.empty.height(280)) {
            LazyColumn(Modifier.empty.fillMaxWidth()) { list in
                list.items(Array(0..<60)) { i in
                    SwiftMultiplatformMaterial3.Text("Row \(i): words to select in a lazy list", modifier: Modifier.empty.padding(vertical: 6))
                }
            }
        }
        SwiftMultiplatformMaterial3.Text("Its own TextSelectionColors")
        CompositionLocalProvider(LocalTextSelectionColors.provides(TextSelectionColors(handleColor: Color(0xFFD81B60), backgroundColor: Color(0xFFD81B60).copy(alpha: 0.3)))) {
            SelectionContainer {
                Column(spacing: 4) {
                    SwiftMultiplatformMaterial3.Text("Pink handles and a pink highlight.")
                    SwiftMultiplatformMaterial3.Text("Only this container changes.")
                }
            }
        }
        Spacer(Modifier.empty.height(400))
    }
}

private func selectionSample() -> AnnotatedString {
    buildAnnotatedString { b in
        b.append("Some of this is ")
        b.withStyle(SpanStyle(fontWeight: .bold)) { $0.append("bold") }
        b.append(", and this is ")
        b.withLink(.Url("https://developer.android.com", styles: TextLinkStyles(style: SpanStyle(textDecoration: .underline)))) { $0.append("a link") }
        b.append(" that a tap opens and a long press selects.")
    }
}
