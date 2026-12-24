#if canImport(UIKit)
import UIKit
#endif
import MetalCompose

/// The building blocks of a screen in one scrolling page: text, image, buttons, layout, list rows.
/// The whole page is a LazyColumn because that is currently the only scroll container
/// (there is no Modifier.verticalScroll yet).
@Composable
func BasicsScreen() {
    Recompositions.track("BasicsScreen")
    let clicks = remember { mutableStateOf(0) }
    let liked = remember { mutableStateOf(false) }
    let listState = rememberLazyListState()
    ScrollStress(listState)

    LazyColumn(Modifier.fillMaxSize(), state: listState, spacing: 16,
               contentPadding: EdgeInsets(horizontal: pagePadding, vertical: min(20, pagePadding))) { scope in
        scope.item(key: "title", contentType: "section") {
            ScreenHeader(title: "Screen basics", subtitle: "Text, image, buttons, layout and a scrolling list.")
        }

        scope.item(key: "note", contentType: "note") {
            // rememberTextFieldState is saveable: typed text survives this item scrolling off screen.
            let note = rememberTextFieldState("")
            // Test hook: MC_NOTE edits the state like typing would (only the field recomposes).
            LaunchedEffect("note") { _ in
                if let t = ProcessInfo.processInfo.environment["MC_NOTE"], note.text.isEmpty {
                    try? await Task.sleep(nanoseconds: 800_000_000)
                    note.setTextAndPlaceCursorAtEnd(t)
                }
            }
            BasicTextField(state: note, modifier: Modifier.fillMaxWidth().semantics { $0.contentDescription = "note field" },
                           textStyle: TextStyle(color: LocalColorScheme.current.label, fontSize: 17.sp), lineLimits: .singleLine,
                           decorator: { inner in
                               Box(Modifier.fillMaxWidth().background(.cardHigh, shape: Shape.rounded(10)).padding(12)) {
                                   if note.text.isEmpty { Text("Note (kept when scrolled away)", color: Color(0.5, 0.5, 0.55)) }
                                   inner()
                               }
                           })
        }

        scope.item(key: "text", contentType: "section") {
            Section(title: "Text") {
                Text("Large title", size: 32, role: .semibold)
                Text("Headline (semibold 20)", size: 20, role: .semibold)
                Text("Body text, regular 17", size: 17)
                Text("Medium weight caption", size: 14, role: .medium, color: .secondaryText)
                Text("let mono = \"monospaced\"", size: 14, role: .mono, color: .ink(.green))
                Text("Coloured text", size: 17, color: .blue)
            }
        }

        scope.item(key: "image", contentType: "section") {
            Section(title: "Image") {
                ImagePlaceholder()
                Text("No Image composable exists yet: this is drawn with Boxes.", size: 13, color: .secondaryText)
            }
        }

        scope.item(key: "buttons", contentType: "section") {
            Section(title: "Buttons") {
                FlowRow(horizontalArrangement: .spacedBy(10), verticalArrangement: .spacedBy(10)) {
                    Button("Clicked \(clicks.value)×") { clicks.value += 1 }
                    Button("Reset", enabled: clicks.value > 0) { clicks.value = 0 }
                    Button("Disabled", enabled: false) {}
                }
                Row(Modifier.fillMaxWidth().background(liked.value ? .both(Color(1, 0.87, 0.89), Color(0.35, 0.1, 0.15)) : .cardHigh, cornerRadius: 12)
                        .clickable { liked.value.toggle() }
                        .padding(14), spacing: 10) {
                    Text(liked.value ? "♥" : "♡", size: 20, color: liked.value ? Color(1, 0.3, 0.4) : .both(Color(0.1, 0.1, 0.11), .gray))      // a thin outline
                    Text("Any element can be clickable (tap me)", modifier: Modifier.weight(1), size: 16)
                    Text(liked.value ? "liked" : "", size: 14, color: .secondaryText)
                }
            }
        }

        scope.item(key: "layout", contentType: "section") {
            Section(title: "Layout: Row / Column / Box / weight / Spacer") {
                Row(Modifier.fillMaxWidth(), spacing: 8) {
                    Box(Modifier.weight(1).height(44).background(.blue, cornerRadius: 8), contentAlignment: .center) {
                        Text("weight 1", size: 14)
                    }
                    Box(Modifier.weight(2).height(44).background(.fill(.green), cornerRadius: 8), contentAlignment: .center) {
                        Text("weight 2", size: 14)
                    }
                    Box(Modifier.size(44, 44).background(.fill(.gray), cornerRadius: 22), contentAlignment: .center) {
                        Text("44", size: 13)
                    }
                }
                Box(Modifier.fillMaxWidth().height(90).background(.cardHigh, cornerRadius: 10)) {
                    Box(Modifier.fillMaxSize(), contentAlignment: .topStart) { Text("topStart", modifier: Modifier.padding(8), size: 13) }
                    Box(Modifier.fillMaxSize(), contentAlignment: .center) { Text("center", size: 13) }
                    Box(Modifier.fillMaxSize(), contentAlignment: .bottomEnd) { Text("bottomEnd", modifier: Modifier.padding(8), size: 13) }
                }
            }
        }

        scope.item(key: "list-title", contentType: "section") {
            Text("Scrolling list (100 rows) · first visible: \(listState.firstVisibleItemIndex)",
                 size: 18, role: .semibold)
        }
        scope.items(count: 100, key: { "row\($0)" }, contentType: { _ in "row" }) { i in
            ContactRow(index: i)
        }
    }
}

/// Inline (not restartable), like Column: content lambdas don't go through @Composable memoization.
func Section(title: String, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
             content: () -> Void) {
    Column(Modifier.fillMaxWidth().background(.card, cornerRadius: 14).padding(16), spacing: 10,
           file: file, line: line, column: column) {
        Text(title.uppercased(), size: 12, role: .semibold, color: .secondaryText)
        content()
    }
}

@Composable
func ImagePlaceholder() {
    // A "landscape photo": sky, sun, two hills.
    Box(Modifier.fillMaxWidth().height(160).background(Color(0.35, 0.6, 0.95), cornerRadius: 12)) {
        Box(Modifier.fillMaxSize().padding(24), contentAlignment: .topStart) {
            Box(Modifier.size(44, 44).background(Color(1, 0.85, 0.3), cornerRadius: 22))
        }
        Box(Modifier.fillMaxSize(), contentAlignment: .bottomEnd) {
            Box(Modifier.width(260).height(70).background(Color(0.2, 0.55, 0.3), cornerRadius: 35))
        }
        Box(Modifier.fillMaxSize(), contentAlignment: Alignment(.start, .bottom)) {
            Box(Modifier.width(320).height(50).background(Color(0.15, 0.45, 0.25), cornerRadius: 12))
        }
    }
}

@Composable
func ContactRow(index: Int) {
    let selected = rememberSaveable { mutableStateOf(false) }
    let names = ["Ada", "Grace", "Linus", "Margaret", "Alan", "Barbara", "Ken", "Dennis"]
    let name = names[index % names.count]
    Row(Modifier.fillMaxWidth().background(selected.value ? .both(Color(0.8, 0.89, 1), Color(0.1, 0.25, 0.45)) : .card, cornerRadius: 12)
            .clickable { selected.value.toggle() }
            .padding(12), spacing: 12) {
        Box(Modifier.size(40, 40).background(Color(Float(index % 5) * 0.15 + 0.2, 0.4, 0.7), cornerRadius: 20),
            contentAlignment: .center) {
            Text(String(name.prefix(1)), size: 18, role: .semibold)
        }
        Column(Modifier.weight(1), spacing: 2) {
            Text("\(name) #\(index)", size: 16, role: .medium)
            Text(selected.value ? "selected — tap to deselect" : "tap to select", size: 13, color: .secondaryText)
        }
        Text("›", size: 22, color: .secondaryText)
    }
}
