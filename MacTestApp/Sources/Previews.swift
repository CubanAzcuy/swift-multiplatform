import SwiftUI
import SwiftMultiplatform
import SwiftMultiplatformCupertino

// Xcode Previews of SwiftMultiplatform screens (Compose's @Preview): open this file and the canvas
// renders the composables through Metal.
#Preview("Basics") { ComposePreview { BasicsScreen() } }
#Preview("Animation, dark") { ComposePreview(colorScheme: .dark) { AnimationScreen() } }
