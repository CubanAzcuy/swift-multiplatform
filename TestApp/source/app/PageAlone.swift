import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformRuntime

/// One page of the lab without its bars, for a script that opens them all (Tools: pages.sh).
@Composable
public func PageAlone(_ name: String) {
    let screen = LabScreen(rawValue: name) ?? .basics
    MaterialTheme {
        Surface(Modifier.empty.fillMaxSize()) { screen.content() }
    }
}
