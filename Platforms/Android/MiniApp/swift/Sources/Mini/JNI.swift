import Android
import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// Which screen to show (MiniActivity.kt has the names).
nonisolated(unsafe) var screen: Int32 = 0

@_cdecl("compose_main")
public func composeMain() {
    ComposeApp.setContent {
        switch screen {
        case 1: Feed()
        case 2: Markdown()
        case 3: Controls()
        case 4: Fields()
        case 26: OpeningScreen()
        case 27: DashboardScreen(cards: 60, live: true, full: false)
        case 28: DashboardScreen(cards: 60, live: true, full: true)
        case 29: DashboardScreen(cards: 300, live: false, full: false)
        case 30: TvPage()
        default: App()
        }
    }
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
