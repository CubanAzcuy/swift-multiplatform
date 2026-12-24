import MetalCompose
import SharedApp

// The window opens on the first screen, `window <page>` on that page; compose-linux draws all of them into pictures.
ComposeLinux.main(screens: [("app", { App() })] + pageNames.map { name in (name, { App(name) }) })
