import Android
import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformRuntime

/// Which screen to show: 0 the simple list, 1 the feed, 2 the markdown file, 3 the controls, 4 the text fields, 5 to 8 popups and dialogs, 9 Material text, 10 Material components.
nonisolated(unsafe) var screen: Int32 = 0

@_cdecl("compose_main")
public func composeMain() {
    ComposeApp.setContent { switch screen { case 1: Feed(); case 21: ActionsScreen(); case 22: ToolbarsScreen(); case 23: MenusScreen(); case 24: SlidersScreen(); case 25: ImagesScreen(); case 20: ProgressScreen(); case 2: Markdown(); case 3: Controls(); case 4: Fields(); case 9: TypeScreen(); case 10: MaterialScreen(); case 11: ShadowScreen(); case 12: ExpressiveScreen(); case 13: IconsScreen(); case 14: BarsScreen(); case 15: TabsScreen(); case 16: ChipsScreen(); case 17: RowsScreen(); case 18: InputsScreen(); case 19: GroupsScreen(); case 26: OpeningScreen(); case 27: DashboardScreen(cards: 60, live: true, full: false); case 28: DashboardScreen(cards: 60, live: true, full: true); case 29: DashboardScreen(cards: 300, live: false, full: false); case 5...: Windows(screen); default: App() } }
}

// What only this test app asks (MiniBridge in Kotlin).
@_cdecl("Java_dev_swiftcompose_mini_MiniBridge_screen")
public func setScreen(_ e: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass, _ s: jint) { screen = s }
@_cdecl("Java_dev_swiftcompose_mini_MiniBridge_rows")
public func rows(_ e: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass) -> jint { jint(rowBodies) }
@_cdecl("Java_dev_swiftcompose_mini_MiniBridge_document")
public func document(_ e: UnsafeMutablePointer<JNIEnv?>, _ cls: jclass, _ s: jstring) {
    let f = e.pointee!.pointee, n = f.GetStringLength!(e, s)
    let text = [UInt16](unsafeUninitializedCapacity: Int(n)) { b, c in f.GetStringRegion!(e, s, 0, n, b.baseAddress!); c = Int(n) }
    blocks = parseMarkdown(String(decoding: text, as: UTF16.self))
}
