import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Accessibility cases for TalkBack. Each one says what should be spoken.
@Composable
func A11yScreen() {
    let tab = rememberSaveable { mutableStateOf(0) }
    Column(Modifier.empty.fillMaxSize().padding(horizontal: pagePadding, vertical: 8), spacing: 8) {
        Row(Modifier.empty.horizontalScroll(rememberScrollState()), spacing: 6) {
            for (i, name) in ["Basics", "Actions", "Values", "Order", "Text"].enumerated() {
                FilterChip(selected: tab.value == i, onClick: { tab.value = i }, label: { SwiftMultiplatform.Text(name) })
            }
        }
        Column(Modifier.empty.fillMaxWidth().weight(1).verticalScroll(rememberScrollState()), spacing: 10) {
            switch tab.value {
            case 0: A11yBasics()
            case 1: A11yActions()
            case 2: A11yValues()
            case 3: A11yOrder()
            default: A11yText()
            }
        }
    }
}

/// A heading and what TalkBack should say below it.
@Composable
private func Case(_ title: String, _ speak: String) {
    Column(spacing: 2) {
        SwiftMultiplatform.Text(title, modifier: Modifier.empty.semantics { $0.heading() })
        Text("Speaks: " + speak, size: 12, color: MaterialThemeValues.colorScheme.onSurfaceVariant)
    }
}

@Composable
private func A11yBasics() {
    let wifi = rememberSaveable { mutableStateOf(false) }, taps = rememberSaveable { mutableStateOf(0) }
    Case("Heading", "\"Heading, heading\". The headings menu jumps between these titles.")
    Case("Switch row", "one stop: \"Off, Wi-Fi, Switch\". Double tap: \"On\".")
    Row(Modifier.empty.toggleable(value: wifi.value, role: .switch) { wifi.value = $0 }.fillMaxWidth().heightIn(min: 56), verticalAlignment: .center) {
        SwiftMultiplatform.Text("Wi-Fi", modifier: Modifier.empty.weight(1))
        Switch(checked: wifi.value, onCheckedChange: nil)
    }
    Case("Card with a button", "two stops: the card \"Trip to Oslo, 3 nights\", then \"Share, button\".")
    Card(onClick: { taps.value += 1 }, modifier: Modifier.empty.fillMaxWidth()) {
        Column(Modifier.empty.padding(12), spacing: 4) {
            SwiftMultiplatform.Text("Trip to Oslo")
            SwiftMultiplatform.Text("3 nights, opened \(taps.value)")
            SwiftMultiplatform.Button(onClick: {}) { SwiftMultiplatform.Text("Share") }
        }
    }
    Case("State description", "\"Half charged, Battery\".")
    Box(Modifier.empty.semantics(mergeDescendants: true) { $0.stateDescription = "Half charged" }.fillMaxWidth().padding(vertical: 8)) { SwiftMultiplatform.Text("Battery") }
    Case("Small icon, 48 dp target", "\"Favourite, button\". The focus box is 48 dp though the icon is 18.")
    Icon(imageVector: LabIcons.heart, contentDescription: "Favourite", modifier: Modifier.empty.padding(16).clickable(role: .button) {}.size(18))
    Case("Decoration", "only \"Real content\". The stars are skipped.")
    SwiftMultiplatform.Text("* * * * *", modifier: Modifier.empty.semantics { $0.hideFromAccessibility() })
    SwiftMultiplatform.Text("Real content")
}

@Composable
private func A11yActions() {
    let mail = rememberSaveable { mutableStateOf("Unread") }, open = rememberSaveable { mutableStateOf(false) }, asking = remember { mutableStateOf(false) }
    Case("Custom actions", "\"Unread, Invoice from Ada\", actions available. The actions menu has Archive and Delete.")
    Box(Modifier.empty.clickable { mail.value = "Read" }.semantics { s in
        s.stateDescription = mail.value
        s.customActions = [CustomAccessibilityAction(label: "Archive") { mail.value = "Archived"; return true },
                           CustomAccessibilityAction(label: "Delete") { mail.value = "Deleted"; return true }]
    }.fillMaxWidth().heightIn(min: 56), contentAlignment: .centerStart) { SwiftMultiplatform.Text(mail.value == "Deleted" ? "The mail is gone" : "Invoice from Ada") }
    SwiftMultiplatform.Button(onClick: { mail.value = "Unread" }) { SwiftMultiplatform.Text("Bring the mail back") }
    Case("Expand and collapse", "\"Details\", with Expand (then Collapse) in the actions menu.")
    Box(Modifier.empty.clickable { open.value.toggle() }.semantics { s in
        if open.value { s.collapse { open.value = false; return true } } else { s.expand { open.value = true; return true } }
    }.fillMaxWidth().heightIn(min: 48), contentAlignment: .centerStart) { SwiftMultiplatform.Text("Details") }
    if open.value { SwiftMultiplatform.Text("Ships in two days.") }
    Case("Dialog", "on opening, \"Dialog\" and then its title. Swiping stays inside it.")
    SwiftMultiplatform.Button(onClick: { asking.value = true }) { SwiftMultiplatform.Text("Open dialog") }
    if asking.value {
        AlertDialog(onDismissRequest: { asking.value = false },
                    confirmButton: { TextButton(onClick: { asking.value = false }) { SwiftMultiplatform.Text("OK") } },
                    title: { SwiftMultiplatform.Text("Delete draft?") }, text: { SwiftMultiplatform.Text("It can't be undone.") })
    }
}

@Composable
private func A11yValues() {
    let volume = rememberSaveable { mutableStateOf(Float(0.4)) }, guests = rememberSaveable { mutableStateOf(2) }
    let count = rememberSaveable { mutableStateOf(0) }, mail = rememberSaveable { mutableStateOf("ada") }
    let bad = !mail.value.contains("@")
    Case("Slider", "\"Volume\", its value and \"slider\". Volume keys change it.")
    Slider(value: volume.value, onValueChange: { volume.value = $0 }, modifier: Modifier.empty.fillMaxWidth().semantics { $0.contentDescription = "Volume" })
    Case("Stepper", "\"2 guests\", a slider from 1 to 6. Volume keys step it.")
    Row(spacing: 12, verticalAlignment: .center) {
        Box(Modifier.empty.semantics(mergeDescendants: true) { s in
            s.stateDescription = "\(guests.value) guests"
            s.progressBarRangeInfo = ProgressBarRangeInfo(Float(guests.value), 1...6, steps: 4)
            s.setProgress { guests.value = min(max(Int($0.rounded()), 1), 6); return true }
        }.padding(12)) { SwiftMultiplatform.Text("Guests: \(guests.value)") }
        SwiftMultiplatform.Button(onClick: { guests.value = max(guests.value - 1, 1) }) { SwiftMultiplatform.Text("Less") }
        SwiftMultiplatform.Button(onClick: { guests.value = min(guests.value + 1, 6) }) { SwiftMultiplatform.Text("More") }
    }
    Case("Live region", "after Add, \"Added 1\" without moving the focus.")
    Row(spacing: 12, verticalAlignment: .center) {
        SwiftMultiplatform.Text("Added \(count.value)", modifier: Modifier.empty.semantics { $0.liveRegion = .polite })
        SwiftMultiplatform.Button(onClick: { count.value += 1 }) { SwiftMultiplatform.Text("Add") }
    }
    Case("Error", "the field, its label and \"Invalid input\" or the error while there is no @.")
    OutlinedTextField(value: mail.value, onValueChange: { mail.value = $0 }, modifier: Modifier.empty.fillMaxWidth(),
                      label: { SwiftMultiplatform.Text("Email") }, supportingText: { SwiftMultiplatform.Text(bad ? "An address needs an @" : "Looks right") },
                      isError: bad, singleLine: true)
}

@Composable
private func A11yOrder() {
    let pager = rememberPagerState(pageCount: { 3 })
    Case("Conversation cell", "one stop in the order circle, title, body, number; \"Reply, button\" is another.")
    Row(Modifier.empty.clickable {}.fillMaxWidth().padding(vertical: 8), spacing: 12, verticalAlignment: .center) {
        Box(Modifier.empty.size(40).clip(.rounded(20)).background(MaterialThemeValues.colorScheme.primaryContainer), contentAlignment: .center) { SwiftMultiplatform.Text("AL") }
        Column(Modifier.empty.weight(1)) { SwiftMultiplatform.Text("Ada Lovelace"); SwiftMultiplatform.Text("See you on Friday") }
        SwiftMultiplatform.Text("3")
        SwiftMultiplatform.Button(onClick: {}) { SwiftMultiplatform.Text("Reply") }
    }
    Case("Traversal order", "\"One, Two, Three\", then \"Left top, Left bottom, Right top, Right bottom\".")
    Column(Modifier.empty.semantics { $0.isTraversalGroup = true }.fillMaxWidth()) {
        SwiftMultiplatform.Text("Three", modifier: Modifier.empty.semantics { $0.traversalIndex = 3 })
        SwiftMultiplatform.Text("One", modifier: Modifier.empty.semantics { $0.traversalIndex = 1 })
        SwiftMultiplatform.Text("Two", modifier: Modifier.empty.semantics { $0.traversalIndex = 2 })
    }
    Row(Modifier.empty.fillMaxWidth()) {
        for side in ["Left", "Right"] {
            Column(Modifier.empty.weight(1).semantics { $0.isTraversalGroup = true }) {
                SwiftMultiplatform.Text("\(side) top"); SwiftMultiplatform.Text("\(side) bottom")
            }
        }
    }
    Case("Grid", "\"in grid\" or the row and column count on entering it.")
    LazyVerticalGrid(columns: .Fixed(3), Modifier.empty.fillMaxWidth().height(120)) { g in
        g.items(count: 18) { i in SwiftMultiplatform.Text("Cell \(i + 1)", modifier: Modifier.empty.padding(12)) }
    }
    Case("Pager", "\"Page 1\". The actions or scroll gestures move a whole page.")
    HorizontalPager(state: pager, Modifier.empty.fillMaxWidth().height(64)) { i in
        Box(Modifier.empty.fillMaxSize().background(MaterialThemeValues.colorScheme.surfaceContainerHigh), contentAlignment: .center) { SwiftMultiplatform.Text("Page \(i + 1)") }
    }
}

@Composable
private func A11yText() {
    let opened = remember { mutableStateOf("none") }
    let password = remember { mutableStateOf("secret") }
    Case("Two links", "the sentence, then TalkBack's links menu lists \"terms\" and \"privacy\".")
    SwiftMultiplatform.Text(buildAnnotatedString { b in
        b.append("Read the ")
        b.withLink(.Url("https://example.com/terms")) { $0.append("terms") }
        b.append(" and ")
        b.withLink(.Clickable("privacy", linkInteractionListener: { _ in opened.value = "privacy" })) { $0.append("privacy") }
        b.append(" first.")
    })
    SwiftMultiplatform.Text("Opened here: \(opened.value)")
    Case("Password", "\"Password\", and dots rather than the letters.")
    OutlinedTextField(value: password.value, onValueChange: { password.value = $0 }, modifier: Modifier.empty.fillMaxWidth(),
                      label: { SwiftMultiplatform.Text("Password") }, visualTransformation: PasswordVisualTransformation(), singleLine: true)
    Case("Text at 200 %", "both lines in full, wrapped and not cut off. (Sizes are doubled here; the system font size setting scales them again.)")
    Text("A title at twice the size", size: 32)
    Text("Body text at twice the size still wraps onto as many lines as it needs.", size: 28)
}
