/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */

// On Apple platforms the runtime can end up in an app twice (Xcode links a package's target statically into two images). Each
// copy then has a composition of its own, and the first composable that crosses over fails as if nothing were composing.
#if canImport(ObjectiveC)
import Darwin
import MachO
import ObjectiveC

private final class RuntimeCopyMarker {}

enum LoadedCopies {
    /// What to say when the runtime is loaded more than once, else nil. Looked up once.
    static let message: String? = {
        _ = RuntimeCopyMarker.self
        let images = runtimeImages()
        guard images.count > 1 else { return nil }
        return "SwiftMultiplatform: SwiftMultiplatformRuntime is loaded \(images.count) times (in \(images.joined(separator: " and "))). "
            + "What one copy composes the others do not see. Link the library through one package product that holds "
            + "everything the app uses (docs/multiplatform/APP_FOLDERS.md)."
    }()

    /// The names of the images of the app that hold the runtime.
    static func runtimeImages() -> [String] {
        var found: [String] = []
        for index in 0..<_dyld_image_count() {
            guard let path = _dyld_get_image_name(index) else { continue }
            // The system's images, and a simulator's, never hold it.
            if strncmp(path, "/System/", 8) == 0 || strncmp(path, "/usr/", 5) == 0 || strstr(path, "/RuntimeRoot/") != nil { continue }
            var count: UInt32 = 0
            guard let names = objc_copyClassNamesForImage(path, &count) else { continue }
            defer { free(UnsafeMutableRawPointer(mutating: names)) }
            if (0..<Int(count)).contains(where: { strstr(names[$0], "SwiftMultiplatformRuntime") != nil && strstr(names[$0], "RuntimeCopyMarker") != nil }) {
                found.append(String(cString: path).split(separator: "/").last.map(String.init) ?? "")
            }
        }
        return found
    }
}
#endif

/// Said once, when the first composition is set up.
func checkForSecondCopy() {
    #if canImport(ObjectiveC)
    if let message = LoadedCopies.message { print(message) }
    #endif
}

func outsideCompositionMessage(_ function: StaticString) -> String {
    #if canImport(ObjectiveC)
    if let message = LoadedCopies.message { return message }
    #endif
    return "\(function) must be called during composition"
}
