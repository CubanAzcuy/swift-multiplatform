// Fixture: what counts as the default Modifier, and state made outside remember.
@Composable private func EmptyDefault(modifier: Modifier = .empty) { Box(modifier) }
@Composable private func LongDefault(modifier: Modifier = Modifier.empty) { Box(modifier) }
@Composable private func InitDefault(modifier: Modifier = Modifier()) { Box(modifier) }
@Composable private func FillDefault(modifier: Modifier = .fill) { Box(modifier) }

@Composable private func StateHolder() {
    let kept = remember { mutableStateOf(0) }
    var plain = 0
    let lost = mutableStateOf(0)
    let derived = derivedStateOf { kept.value + 1 }
}
