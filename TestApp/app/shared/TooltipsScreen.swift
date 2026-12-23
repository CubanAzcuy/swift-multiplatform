import ComposeFoundation
import MetalCompose
import MetalComposeRuntime

/// Tooltips: hold a button, or put the mouse or the keyboard's focus on it.
@Composable
func TooltipsScreen() {
    let rich = rememberTooltipState(isPersistent: true), scope = rememberCoroutineScope()
    Column(Modifier.empty.fillMaxSize().padding(horizontal: pagePadding, vertical: 8), spacing: 20) {
        MetalCompose.Text("Hold a button. The tooltip goes away 1.5 seconds later, or when you let go.")
        Row(spacing: 12) {
            for (i, side) in [TooltipAnchorPosition.above, .below, .start, .end].enumerated() {
                key(i) {
                    TooltipBox(positionProvider: TooltipDefaults.rememberTooltipPositionProvider(side, spacingBetweenTooltipAndAnchor: 12), tooltip: { t in
                        t.PlainTooltip(caretShape: TooltipDefaults.caretShape()) { MetalCompose.Text(["Above it", "Below it", "Before it", "After it"][i]) }
                    }, state: rememberTooltipState()) {
                        FilledIconButton(onClick: {}) { Icon(imageVector: [LabIcons.home, LabIcons.heart, LabIcons.add, LabIcons.check][i], contentDescription: ["Home", "Like", "Add", "Done"][i]) }
                    }
                }
            }
        }
        MetalCompose.Text("This one has more to say and stays until you tap outside or press its button.")
        TooltipBox(positionProvider: TooltipDefaults.rememberTooltipPositionProvider(.below, spacingBetweenTooltipAndAnchor: 12), tooltip: { t in
            t.RichTooltip(title: { MetalCompose.Text("Rich tooltip") }, action: { MetalCompose.TextButton(onClick: { rich.dismiss() }) { MetalCompose.Text("Got it") } }, caretShape: TooltipDefaults.caretShape()) {
                MetalCompose.Text("With a title, a few lines of text about the button it belongs to, and something to press.")
            }
        }, state: rich, hasAction: true) {
            MetalCompose.Button(onClick: { scope.launch { await rich.show() } }) { MetalCompose.Text("Tell me more") }
        }
    }
}
