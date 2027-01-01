import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Material's tabs with their moving line, badges, and messages at the bottom that wait for each other.
@Composable
func TabsScreen() {
    let main = rememberSaveable { mutableStateOf(0) }, sub = rememberSaveable { mutableStateOf(0) }, many = rememberSaveable { mutableStateOf(0) }, unread = rememberSaveable { mutableStateOf(3) }
    let host = remember { SnackbarHostState() }, scope = rememberCoroutineScope()
    let answer = remember { mutableStateOf("Nothing asked yet") }
    let mains = [("Home", LabIcons.home), ("Liked", LabIcons.heart), ("New", LabIcons.add)]
    Scaffold(snackbarHost: { SnackbarHost(host) }, contentWindowInsets: .zero) { padding in
        Column(Modifier.empty.fillMaxSize().padding(padding), spacing: 12) {
            PrimaryTabRow(selectedTabIndex: main.value) {
                for i in mains.indices {
                    Tab(selected: main.value == i, onClick: { main.value = i }, text: { SwiftMultiplatformMaterial3.Text(mains[i].0) }, icon: {
                        BadgedBox(badge: { if i == 1, unread.value > 0 { Badge { SwiftMultiplatformMaterial3.Text("\(unread.value)") } } else if i == 2 { Badge() } }) { Icon(imageVector: mains[i].1, contentDescription: nil) }
                    })
                }
            }
            SecondaryTabRow(selectedTabIndex: sub.value) { for (i, t) in ["All", "Unread", "Sent"].enumerated() { Tab(selected: sub.value == i, onClick: { sub.value = i }, text: { SwiftMultiplatformMaterial3.Text(t) }) } }
            PrimaryScrollableTabRow(selectedTabIndex: many.value) { for i in 0..<12 { Tab(selected: many.value == i, onClick: { many.value = i }, text: { SwiftMultiplatformMaterial3.Text(i % 3 == 1 ? "A longer tab \(i + 1)" : "Tab \(i + 1)") }) } }
            Column(Modifier.empty.padding(horizontal: pagePadding), spacing: 8) {
                Button(onClick: { unread.value += 1; scope.launch { await host.showSnackbar("Message \(unread.value) arrived") } }) { SwiftMultiplatformMaterial3.Text("Message") }
                FilledTonalButton(onClick: {
                    scope.launch { answer.value = await host.showSnackbar("One message was deleted", actionLabel: "Undo", withDismissAction: true) == .actionPerformed ? "It was undone" : "It was closed" }
                }) { SwiftMultiplatformMaterial3.Text("Message with an action") }
                Text(answer.value)
            }
        }
    }
}
