import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Bottom sheets: one that stays and peeks out, and ones that open over everything.
@Composable
func SheetsScreen() {
    let open = remember { mutableStateOf(0) }, scaffold = rememberBottomSheetScaffoldState()
    let scope = rememberCoroutineScope()
    BottomSheetScaffold(sheetContent: {
        LazyColumn(Modifier.empty.fillMaxWidth().height(420)) { s in
            s.items(count: 30) { i in ListItem(headlineContent: { SwiftMultiplatform.Text("In the sheet: row \(i + 1)") }, colors: ListItemDefaults.colors(containerColor: Color(0, 0, 0, 0))) }
        }
    }, scaffoldState: scaffold, sheetPeekHeight: 96) { inner in
        Column(Modifier.empty.fillMaxSize().padding(inner).padding(horizontal: pagePadding, vertical: 8), spacing: 12) {
            SwiftMultiplatform.Text("Pull up the sheet below, or tap its handle. The list in it scrolls once it is open.")
            SwiftMultiplatform.Button(onClick: { scope.launch { await scaffold.bottomSheetState.expand() } }) { SwiftMultiplatform.Text("Open the one below") }
            SwiftMultiplatform.Button(onClick: { open.value = 1 }) { SwiftMultiplatform.Text("Short sheet") }
            SwiftMultiplatform.Button(onClick: { open.value = 2 }) { SwiftMultiplatform.Text("Long sheet with a list") }
            SwiftMultiplatform.Button(onClick: { open.value = 3 }) { SwiftMultiplatform.Text("Sheet with a text field") }
        }
    }
    if open.value != 0 {
        ModalBottomSheet(onDismissRequest: { open.value = 0 }) {
            switch open.value {
            case 1:
                Column(Modifier.empty.fillMaxWidth().padding(24), spacing: 12) {
                    SwiftMultiplatform.Text("Swipe down, tap outside or go back to close it.")
                    SwiftMultiplatform.Button(onClick: { open.value = 0 }) { SwiftMultiplatform.Text("Close at once") }
                }
            case 2:
                LazyColumn(Modifier.empty.fillMaxWidth()) { s in
                    s.items(count: 60) { i in ListItem(headlineContent: { SwiftMultiplatform.Text("Row \(i + 1)") }, colors: ListItemDefaults.colors(containerColor: Color(0, 0, 0, 0))) }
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
        SwiftMultiplatform.TextField(value: text.value, onValueChange: { text.value = $0 }, modifier: Modifier.empty.fillMaxWidth(), label: { SwiftMultiplatform.Text("The sheet moves up with the keyboard") })
    }
}
