import MetalCompose
import SharedApp

// The window opens on the first screen; compose-linux draws all of them into pictures.
ComposeLinux.main(screens: [("app", { App() })])
