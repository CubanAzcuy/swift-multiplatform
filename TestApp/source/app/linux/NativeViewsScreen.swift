import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Linux has no views of its own to show yet.
@Composable
func NativeViewsScreen() {
    Text("There are no native views on Linux yet.", modifier: Modifier.empty.padding(24))
}
