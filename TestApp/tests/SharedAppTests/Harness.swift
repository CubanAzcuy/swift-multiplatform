import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime
import XCTest
@testable import SharedApp

/// Where pictures go, to be looked at: SHOTS, or nowhere.
let shots = getenv("SHOTS").map { String(cString: $0) }

/// A page inside the themes the app puts around it.
@MainActor
func host(_ screen: LabScreen, light: Bool, width: Double, height: Double, density: Double = 1) -> SkiaHost {
    let h = SkiaHost(width: width, height: height, density: density) {
        MaterialTheme(colorScheme: light ? lightColorScheme() : darkColorScheme()) {
            CompositionLocalProvider(LocalColorScheme.provides(light ? .light : .dark)) {
                Surface(Modifier.empty.fillMaxSize()) { screen.content() }
            }
        }
    }
    h.isNight = !light
    h.advance(600)
    return h
}

extension SkiaHost {
    /// Taps the middle of the first text that reads `text`.
    @MainActor func tap(text: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let found = texts().first(where: { $0.text == text }) else {
            XCTFail("no text \"\(text)\" among \(texts().map(\.text).prefix(40))", file: file, line: line)
            return
        }
        tap(x: found.frame.midX, y: found.frame.midY)
    }
}
