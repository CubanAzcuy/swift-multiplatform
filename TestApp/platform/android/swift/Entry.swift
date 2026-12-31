import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SharedApp

/// Android calls this when the app starts.
@_cdecl("compose_main")
public func composeMain() {
    ComposeApp.setContent { App() }
    ComposeApp.setContent("left") { OneOfTwo("Left") }
    ComposeApp.setContent("right") { OneOfTwo("Right") }
    ComposeApp.setContent("shaders") { ShaderScreen() }
    ComposeApp.setContent("values") { ValueFieldScreen() }
    ComposeApp.setContent("html") { HtmlCasesScreen() }
    ComposeApp.setContent("animationdebug") { AnimationDebugScreen() }
    ComposeApp.setContent("googlewindows") { GoogleWindowsScreen() }
    ComposeApp.setContent("googlescroll") { GoogleScrollScreen() }
    ComposeApp.setContent("tracer") { TracerScreen() }
    for name in pageNames { ComposeApp.setContent("page:" + name) { PageAlone(name) } }
}
