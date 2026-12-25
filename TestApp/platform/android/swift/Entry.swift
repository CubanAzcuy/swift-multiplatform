import SwiftMultiplatform
import SharedApp

/// Android calls this when the app starts.
@_cdecl("compose_main")
public func composeMain() {
    ComposeApp.setContent { App() }
    ComposeApp.setContent("left") { OneOfTwo("Left") }
    ComposeApp.setContent("right") { OneOfTwo("Right") }
    ComposeApp.setContent("shaders") { ShaderScreen() }
    ComposeApp.setContent("values") { ValueFieldScreen() }
    ComposeApp.setContent("textcache:shared") { TextCacheScreen(false) }
    ComposeApp.setContent("textcache:own") { TextCacheScreen(true) }
    for name in pageNames { ComposeApp.setContent("page:" + name) { PageAlone(name) } }
}
