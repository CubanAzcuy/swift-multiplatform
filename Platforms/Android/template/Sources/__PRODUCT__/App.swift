import MetalCompose
import MetalComposeRuntime

/// Android calls this when the app starts.
@_cdecl("compose_main")
public func composeMain() {
    ComposeApp.setContent { App() }
}

@Composable
func App() {
    let count = rememberSaveable { mutableStateOf(0) }, colors = LocalColorScheme.current
    Column(Modifier.empty.fillMaxSize().background(colors.background).safeDrawingPadding().padding(24), verticalArrangement: .spacedBy(16)) {
        BasicText("__NAME__", style: TextStyle(size: 32).copy(fontWeight: .bold, color: colors.label))
        BasicText("Swift, drawn by Android's own renderer.", style: TextStyle(size: 16).copy(color: colors.secondaryLabel))
        Box(Modifier.empty.clip(.rounded(24)).background(Color(0xFF6650A4)).clickable {
            count.value += 1
            print("Tapped \(count.value) times")
        }.padding(horizontal: 24, vertical: 14)) {
            BasicText("Tapped \(count.value) times", style: TextStyle(size: 16).copy(color: Color(0xFFFFFFFF)))
        }
    }
}
