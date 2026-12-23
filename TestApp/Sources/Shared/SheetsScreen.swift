import ComposeFoundation
import MetalCompose
import MetalComposeRuntime

/// Bottom sheets: one that stays and peeks out, and ones that open over everything.
@Composable
func SheetsScreen() {
    let open = remember { mutableStateOf(0) }, scaffold = rememberBottomSheetScaffoldState()
    let scope = rememberCoroutineScope()
    BottomSheetScaffold(sheetContent: {
        LazyColumn(Modifier.empty.fillMaxWidth().height(420)) { s in
            s.items(count: 30) { i in ListItem(headlineContent: { MetalCompose.Text("In the sheet: row \(i + 1)") }, colors: ListItemDefaults.colors(containerColor: Color(0, 0, 0, 0))) }
        }
    }, scaffoldState: scaffold, sheetPeekHeight: 96) { inner in
        Column(Modifier.empty.fillMaxSize().padding(inner).padding(horizontal: pagePadding, vertical: 8), spacing: 12) {
            MetalCompose.Text("Pull up the sheet below, or tap its handle. The list in it scrolls once it is open.")
            MetalCompose.Button(onClick: { scope.launch { await scaffold.bottomSheetState.expand() } }) { MetalCompose.Text("Open the one below") }
            MetalCompose.Button(onClick: { open.value = 1 }) { MetalCompose.Text("Short sheet") }
            MetalCompose.Button(onClick: { open.value = 2 }) { MetalCompose.Text("Long sheet with a list") }
            MetalCompose.Button(onClick: { open.value = 3 }) { MetalCompose.Text("Sheet with a text field") }
        }
    }
    if open.value != 0 {
        ModalBottomSheet(onDismissRequest: { open.value = 0 }) {
            switch open.value {
            case 1:
                Column(Modifier.empty.fillMaxWidth().padding(24), spacing: 12) {
                    MetalCompose.Text("Swipe down, tap outside or go back to close it.")
                    MetalCompose.Button(onClick: { open.value = 0 }) { MetalCompose.Text("Close at once") }
                }
            case 2:
                LazyColumn(Modifier.empty.fillMaxWidth()) { s in
                    s.items(count: 60) { i in ListItem(headlineContent: { MetalCompose.Text("Row \(i + 1)") }, colors: ListItemDefaults.colors(containerColor: Color(0, 0, 0, 0))) }
                }
            default: SheetForm()
            }
        }
    }
}

@Composable
private func SheetForm() {
    let text = rememberSaveable { mutableStateOf("") }
    Column(Modifier.empty.fillMaxWidth().padding(24), spacing: 12) {
        MetalCompose.TextField(value: text.value, onValueChange: { text.value = $0 }, modifier: Modifier.empty.fillMaxWidth(), label: { MetalCompose.Text("The sheet moves up with the keyboard") })
    }
}
