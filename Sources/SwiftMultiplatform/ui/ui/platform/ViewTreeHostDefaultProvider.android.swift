/*
 * Copyright 2026 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift; the walk up the views is Bridge.viewTreeHostDefault.
#if canImport(UIKit)
import UIKit
import SwiftMultiplatformRuntime
#elseif os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
#endif
#if canImport(UIKit) || os(Android) || os(Linux)

#if os(Android)
/// The host defaults of a composition in a view: tags of the view or of a view above it.
struct ViewTreeHostDefaultProvider: HostDefaultProvider {
    let view: Int32

    func getHostDefault<K: HostDefaultKey>(_ key: K) -> K.Value {
        var found: JavaObject?
        if let key = key as? any ViewTreeHostDefaultKey {
            found = JavaObject.call("dev.swiftmultiplatform.Bridge", "viewTreeHostDefault", .int(view), .int(key.tagKey)).object
        }
        guard let value = found as? K.Value ?? (Optional<JavaObject>.none as Any) as? K.Value else {
            fatalError("No host default for \(key)")
        }
        return value
    }
}
#elseif os(Linux)
/// Linux has no views with tags above the composition, so every key has nothing.
struct ViewTreeHostDefaultProvider: HostDefaultProvider {
    let view: Int32

    func getHostDefault<K: HostDefaultKey>(_ key: K) -> K.Value {
        guard let value = (Optional<AnyObject>.none as Any) as? K.Value else { fatalError("No host default for \(key)") }
        return value
    }
}
#endif
#endif
