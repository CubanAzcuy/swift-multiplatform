// Fixture: nothing here is reported.
@Composable
public func Card(title: String, modifier: Modifier = .empty, subtitle: String? = nil, content: @escaping () -> Void) {
    if subtitle == nil {
        Box(modifier) { content() }
    } else {
        Column(modifier) {
            Text(title)
            content()
        }
    }
}

@Composable
public func Switched(mode: Int, modifier: Modifier = .empty) {
    switch mode {
    case 0:
        Text("zero", modifier: modifier)
    default:
        Text("other", modifier: modifier)
    }
}

@Composable
public func EarlyReturn(empty: Bool, modifier: Modifier = .empty) {
    if empty {
        Spacer(modifier)
        return
    }
    Box(modifier)
}

@Composable
public func Themed(modifier: Modifier = .empty) {
    CupertinoTheme {
        Box(modifier)
    }
}

@Composable
public func Effects(open: Bool) {
    LaunchedEffect(open) { print(open) }
    if open { ConfirmDialog(onDismiss: {}) }
}

@Composable
private func RowParts(_ scope: RowScope) {
    Text("a")
    Text("b")
}

// composelint:ignore ModifierMissing
@Composable
public func Ignored() {
    Text("a")
}

@Composable private func lowerIgnored() {} // composelint:ignore ComposableNaming
