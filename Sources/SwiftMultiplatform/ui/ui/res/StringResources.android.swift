#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation

/// Kotlin's Bridge.string. Set in ComposeView.jni.android.swift.
nonisolated(unsafe) var androidString: ((String) -> String?)?
/// One look-up for each name until the configuration changes.
nonisolated(unsafe) private var composeStrings: [String: String] = [:]

/// A label from Android's resources, in the user's language (Compose's `getString`).
func composeString(_ name: String, _ english: String) -> String {
    if let s = composeStrings[name] { return s }
    let s = androidString?(name) ?? english
    composeStrings[name] = s
    return s
}
func forgetComposeStrings() { composeStrings.removeAll() }
#endif
