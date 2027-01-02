// Fixture: scroll reads and loops, in composition and in closures that run later.
@Composable private func Reads(state: LazyListState) {
    Column {
        let first = state.firstVisibleItemIndex
        Box(Modifier.clickable { print(state.firstVisibleItemIndex) }) {}
        Box(Modifier
            .semantics {
                print(state.firstVisibleItemScrollOffset)
            }) {}
        Button("Top", onClick: {
            print(state.firstVisibleItemIndex)
        })
        Canvas(Modifier.fillMaxSize()) {
            for i in 0..<3 {
                Rect(i)
            }
        }
        for i in 0..<3 {
            Text("a")
        }
    }
}
