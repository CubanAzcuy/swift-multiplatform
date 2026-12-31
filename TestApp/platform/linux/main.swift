import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SharedApp

// The window opens on the first screen, `window <page>` on that page; compose-linux draws all of them into pictures.
// A desktop window, wide enough for the list beside the page; on a smaller screen it is made to fit.
ComposeLinux.main(state: WindowState(size: CGSize(width: 1100, height: 760)),
                  screens: [("app", { App() })] + pageNames.map { name in (name, { App(name) }) })
