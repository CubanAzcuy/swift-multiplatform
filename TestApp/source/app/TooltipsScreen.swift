import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Tooltips: hold a button, or put the mouse or the keyboard's focus on it.
@Composable
func TooltipsScreen() {
    let rich = rememberTooltipState(isPersistent: true), scope = rememberCoroutineScope()
    Column(Modifier.empty.fillMaxSize().padding(horizontal: pagePadding, vertical: 8), spacing: 20) {
        SwiftMultiplatformMaterial3.Text("Hold a button. The tooltip goes away 1.5 seconds later, or when you let go.")
        Row(spacing: 12) {
            for (i, side) in [TooltipAnchorPosition.above, .below, .start, .end].enumerated() {
                key(i) {
                    TooltipBox(positionProvider: TooltipDefaults.rememberTooltipPositionProvider(side, spacingBetweenTooltipAndAnchor: 12), tooltip: { t in
                        t.PlainTooltip(caretShape: TooltipDefaults.caretShape()) { SwiftMultiplatformMaterial3.Text(["Above it", "Below it", "Before it", "After it"][i]) }
                    }, state: rememberTooltipState()) {
                        FilledIconButton(onClick: {}) { Icon(imageVector: [LabIcons.home, LabIcons.heart, LabIcons.add, LabIcons.check][i], contentDescription: ["Home", "Like", "Add", "Done"][i]) }
                    }
                }
            }
        }
        SwiftMultiplatformMaterial3.Text("This one has more to say and stays until you tap outside or press its button.")
        TooltipBox(positionProvider: TooltipDefaults.rememberTooltipPositionProvider(.below, spacingBetweenTooltipAndAnchor: 12), tooltip: { t in
            t.RichTooltip(title: { SwiftMultiplatformMaterial3.Text("Rich tooltip") }, action: { SwiftMultiplatformMaterial3.TextButton(onClick: { rich.dismiss() }) { SwiftMultiplatformMaterial3.Text("Got it") } }, caretShape: TooltipDefaults.caretShape()) {
                SwiftMultiplatformMaterial3.Text("With a title, a few lines of text about the button it belongs to, and something to press.")
            }
        }, state: rich, hasAction: true) {
            SwiftMultiplatformMaterial3.Button(onClick: { scope.launch { await rich.show() } }) { SwiftMultiplatformMaterial3.Text("Tell me more") }
        }
    }
}
