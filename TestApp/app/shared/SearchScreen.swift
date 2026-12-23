import ComposeFoundation
import MetalCompose
import MetalComposeRuntime

private let fruits = ["Apple", "Apricot", "Banana", "Blackberry", "Blueberry", "Cherry", "Coconut", "Fig", "Grape", "Kiwi", "Lemon", "Lime", "Mango", "Melon", "Orange", "Papaya", "Peach", "Pear", "Pineapple", "Plum", "Raspberry", "Strawberry"]

/// A bar with search over a list. Tap it to open it in each of the four ways.
@Composable
func SearchScreen() {
    let kinds = ["Whole screen", "Whole screen, contained", "Docked", "Docked with a gap"], kind = rememberSaveable { mutableStateOf(0) }, chosen = rememberSaveable { mutableStateOf("") }
    key(kind.value) {
        let text = rememberTextFieldState(), scope = rememberCoroutineScope()
        let state = kind.value == 1 ? rememberContainedSearchBarState() : kind.value == 3 ? rememberSearchBarWithGapState() : rememberSearchBarState()
        let behavior = SearchBarDefaults.enterAlwaysSearchBarScrollBehavior()
        let pick: (String) -> Void = { chosen.value = $0; text.setTextAndPlaceCursorAtEnd($0); scope.launch { await state.animateToCollapsed() } }
        let field: () -> Void = {
            SearchBarDefaults.InputField(textFieldState: text, searchBarState: state, onSearch: pick, placeholder: { MetalCompose.Text("Search fruit") }, leadingIcon: { Icon(imageVector: LabIcons.home, contentDescription: nil) },
                                         trailingIcon: { Icon(imageVector: LabIcons.heart, contentDescription: nil) })
        }
        let results: () -> Void = { FruitList(text.text, pick) }
        Scaffold(modifier: Modifier.empty.nestedScroll(behavior.nestedScrollConnection), topBar: {
            AppBarWithSearch(state: state, inputField: field, windowInsets: .zero, scrollBehavior: behavior)
            switch kind.value {
            case 0: ExpandedFullScreenSearchBar(state: state, inputField: field, content: results)
            case 1: ExpandedFullScreenContainedSearchBar(state: state, inputField: field, content: results)
            case 2: ExpandedDockedSearchBar(state: state, inputField: field, content: results)
            default: ExpandedDockedSearchBarWithGap(state: state, inputField: field, content: results)
            }
        }, contentWindowInsets: .zero) { padding in
            LazyColumn(Modifier.empty.fillMaxSize(), contentPadding: EdgeInsets(left: pagePadding, top: padding.top + 8, right: pagePadding, bottom: 8)) { l in
                l.items(count: kinds.count) { i in
                    Row(Modifier.empty.fillMaxWidth().clickable { kind.value = i }, verticalAlignment: .center) {
                        MetalCompose.RadioButton(selected: kind.value == i, onClick: { kind.value = i })
                        MetalCompose.Text(kinds[i])
                    }
                }
                l.item { MetalCompose.Text(chosen.value.isEmpty ? "Nothing chosen yet" : "You chose \(chosen.value)", modifier: Modifier.empty.padding(vertical: 12)) }
                l.items(count: 40) { i in MetalCompose.Text("Row \(i + 1)", modifier: Modifier.empty.fillMaxWidth().padding(vertical: 12)) }
            }
        }
    }
}

@Composable
private func FruitList(_ words: String, _ pick: @escaping (String) -> Void) {
    let found = fruits.filter { words.isEmpty || $0.lowercased().hasPrefix(words.lowercased()) }
    LazyColumn { l in
        l.items(count: found.count) { i in
            MetalCompose.ListItem(headlineContent: { MetalCompose.Text(found[i]) }, modifier: Modifier.empty.fillMaxWidth().clickable { pick(found[i]) }, colors: ListItemDefaults.colors(containerColor: .clear))
        }
    }
}

/// Text fields with a menu: one to choose from, one to type in, and one in Material's outlined style.
@Composable
func DropdownsScreen() {
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal: pagePadding, vertical: 8), spacing: 20) {
        MetalCompose.Text("Choose one")
        ChooseField(outlined: false)
        MetalCompose.Text("Type, or choose with the arrow")
        TypeField()
        MetalCompose.Text("Outlined")
        ChooseField(outlined: true)
    }
}

@Composable
private func ChooseField(outlined: Bool) {
    let open = remember { mutableStateOf(false) }, value = rememberSaveable { mutableStateOf(fruits[0]) }
    ExposedDropdownMenuBox(expanded: open.value, onExpandedChange: { open.value = $0 }) { box in
        if outlined {
            MetalCompose.OutlinedTextField(value: value.value, onValueChange: { _ in }, modifier: box.menuAnchor(.PrimaryNotEditable), readOnly: true, label: { MetalCompose.Text("Fruit") }, trailingIcon: { ExposedDropdownMenuDefaults.TrailingIcon(expanded: open.value) },
                                           singleLine: true, colors: ExposedDropdownMenuDefaults.outlinedTextFieldColors())
        } else {
            MetalCompose.TextField(value: value.value, onValueChange: { _ in }, modifier: box.menuAnchor(.PrimaryNotEditable), readOnly: true, label: { MetalCompose.Text("Fruit") }, trailingIcon: { ExposedDropdownMenuDefaults.TrailingIcon(expanded: open.value) },
                                   singleLine: true, colors: ExposedDropdownMenuDefaults.textFieldColors())
        }
        box.ExposedDropdownMenu(expanded: open.value, onDismissRequest: { open.value = false }) {
            for f in fruits.prefix(6) {
                key(f) { DropdownMenuItem(text: { MetalCompose.Text(f) }, onClick: { value.value = f; open.value = false }, contentPadding: ExposedDropdownMenuDefaults.ItemContentPadding) }
            }
        }
    }
}

@Composable
private func TypeField() {
    let open = remember { mutableStateOf(false) }, text = rememberTextFieldState(), found = fruits.filter { $0.lowercased().hasPrefix(text.text.lowercased()) }
    ExposedDropdownMenuBox(expanded: open.value && !found.isEmpty, onExpandedChange: { open.value = $0 }) { box in
        MetalCompose.TextField(state: text, modifier: box.menuAnchor(.PrimaryEditable), label: { MetalCompose.Text("Fruit") }, trailingIcon: { ExposedDropdownMenuDefaults.TrailingIcon(expanded: open.value, modifier: box.menuAnchor(.SecondaryEditable)) },
                               lineLimits: .singleLine, colors: ExposedDropdownMenuDefaults.textFieldColors())
        box.ExposedDropdownMenu(expanded: open.value && !found.isEmpty, onDismissRequest: { open.value = false }) {
            for f in found {
                key(f) { DropdownMenuItem(text: { MetalCompose.Text(f) }, onClick: { text.setTextAndPlaceCursorAtEnd(f); open.value = false }, contentPadding: ExposedDropdownMenuDefaults.ItemContentPadding) }
            }
        }
    }
}
