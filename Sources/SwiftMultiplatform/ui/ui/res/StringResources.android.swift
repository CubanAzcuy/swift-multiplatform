/*
 * Copyright 2019 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: translated to Swift. A resource goes by its name, as R is Kotlin's.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// The text of this name in the app's `res/values/strings.xml`, in the user's language, with `formatArgs` in its places. Without such a text the name itself.
public func stringResource(_ name: String, _ formatArgs: Any...) -> String { androidResource("string", name, formatArgs.map(argument)) ?? name }
/// The texts of a `string-array`.
public func stringArrayResource(_ name: String) -> [String] { androidResource("strings", name).map { $0.isEmpty ? [] : $0.components(separatedBy: "\u{1f}") } ?? [] }
/// The text of a `plurals` for `count` in the user's language.
public func pluralStringResource(_ name: String, _ count: Int, _ formatArgs: Any...) -> String { androidResource("plurals", name, ["\(count)"] + formatArgs.map(argument)) ?? name }

private func argument(_ a: Any) -> String {
    switch a {
    case let i as any BinaryInteger: return "i\(i)"
    case let f as Float: return "d\(f)"
    case let f as CGFloat: return "d\(Double(f))"
    case let f as Double: return "d\(f)"
    default: return "s" + "\(a)".replacingOccurrences(of: "\t", with: "\u{1e}")
    }
}

/// What Kotlin's Resources.android.kt answers. Read in composition it is read again when the language, the night or the size changes.
package func androidResource(_ kind: String, _ name: String, _ arguments: [String] = []) -> String? {
    if Composer.current != nil { _ = LocalConfiguration.current }
    return androidString?((["res:" + kind, name] + arguments).joined(separator: "\t"))
}


/// Kotlin's Bridge.string. Set in ComposeView.jni.android.swift.
package nonisolated(unsafe) var androidString: ((String) -> String?)?
/// One look-up for each name until the configuration changes.
nonisolated(unsafe) private var composeStrings: [String: String] = [:]

/// A label from Android's resources, in the user's language (Compose's `getString`).
package func composeString(_ name: String, _ english: String) -> String {
    if let s = composeStrings[name] { return s }
    let s = androidString?(name) ?? english
    composeStrings[name] = s
    return s
}
/// Android's colours by their framework names, kept until the configuration changes: a Material 3 theme asks for dozens in every composition.
package nonisolated(unsafe) var systemColors: [String: Color?] = [:]    // the UI thread's
package func forgetComposeStrings() { composeStrings.removeAll(); systemColors.removeAll() }
#endif
