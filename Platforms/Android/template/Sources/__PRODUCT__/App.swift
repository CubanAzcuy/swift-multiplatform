import MetalCompose
import MetalComposeRuntime

/// Android calls this when the app starts.
@_cdecl("compose_main")
public func composeMain() {
    ComposeApp.setContent { App() }
}

@Composable
func App() {
    let count = remember { mutableStateOf(0) }
    Column(Modifier.empty.fillMaxSize().background(Color(0xFFFFFBFE)).padding(24), verticalArrangement: .spacedBy(16)) {
        Spacer(Modifier.empty.height(48))
        BasicText("__NAME__", style: TextStyle(size: 32).copy(fontWeight: .bold))
        BasicText("Swift, drawn by Android's own renderer.", style: TextStyle(size: 16))
        Box(Modifier.empty.clip(.rounded(24)).background(Color(0xFF6650A4)).clickable {
            count.value += 1
            print("Tapped \(count.value) times")
        }.padding(horizontal: 24, vertical: 14)) {
            BasicText("Tapped \(count.value) times", style: TextStyle(size: 16).copy(color: Color(0xFFFFFFFF)))
        }
    }
}
