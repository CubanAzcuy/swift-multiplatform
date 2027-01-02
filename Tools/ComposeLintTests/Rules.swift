// Fixture: one case for each rule. Not compiled; run.sh compares the findings with expected.txt.
public let LocalAccent = compositionLocalOf { 0 }
let LocalAllowed = staticCompositionLocalOf { 0 }

@Composable
public func NoModifier(title: String) {
    Text(title)
}

@Composable
private func NoDefault(modifier: Modifier) {
    Box(modifier)
}

@Composable private func ChildModifier(modifier: Modifier = .empty) {
    Column {
        Text("a", modifier: modifier.padding(4))
    }
}

@Composable private func TwoUses(modifier: Modifier = .empty) {
    Column(modifier) {
        Box(modifier)
    }
}

@Composable private func BadName(style: Modifier = .empty) {
    Box(style)
}

@Composable private func BadOrder(title: String = "", count: Int, modifier: Modifier = .empty) {
    Box(modifier)
}

@Composable private func TwoElements() {
    Text("a")
    Text("b")
}

@Composable private func emitsAndReturns() -> Int {
    Text("a")
    return 1
}

@Composable private func Mutates(items: inout [Int]) {
}

@Preview
@Composable
public func CardPreview() {
    Text("a")
}

@Composable private func lowerUnit() {}
