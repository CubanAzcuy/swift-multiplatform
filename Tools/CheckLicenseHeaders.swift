// License header checker for the AOSP-derived modules.
//
// Usage (from the package root):
//   swift Tools/CheckLicenseHeaders.swift             # check: list files missing the header, count ZeroKit mentions
//   swift Tools/CheckLicenseHeaders.swift --apply-core
//        # add the header to `SwiftMultiplatformRuntime` and `SwiftMultiplatform/animation` files that lack it
//
// Scanned: Sources/SwiftMultiplatformRuntime/** and Sources/SwiftMultiplatform/{ui,animation}/**.
// `cupertino/` and `foundation/` are original works (UIKit look and feel) and are not scanned here.
//
// Also verifies that no "ZeroKit" string appears anywhere under Sources/ (the codebase must not credit
// or mention it; see NOTICE).
import Foundation

let header = """
/*
 * Copyright 2026 The Android Open Source Project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
"""

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let scanRoots = ["Sources/SwiftMultiplatformRuntime", "Sources/SwiftMultiplatform/ui", "Sources/SwiftMultiplatform/animation"]
// --apply-core only stamps the fully translated modules; `ui/` stays check-only.
let applyRoots: Set<String> = ["Sources/SwiftMultiplatformRuntime", "Sources/SwiftMultiplatform/animation"]
let apply = CommandLine.arguments.contains("--apply-core")

func rel(_ url: URL) -> String { String(url.path.dropFirst(root.path.count + 1)) }

func swiftFiles(_ relRoot: String) -> [(url: URL, root: String)] {
    let dir = root.appendingPathComponent(relRoot)
    guard let enum_ = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil) else { return [] }
    var out: [(URL, String)] = []
    for case let url as URL in enum_ where url.pathExtension == "swift" {
        out.append((url, relRoot))
    }
    return out.sorted { $0.0.path < $1.0.path }
}

var missing: [(url: URL, root: String)] = []
var scanned = 0
for relRoot in scanRoots {
    for file in swiftFiles(relRoot) {
        scanned += 1
        let text = try String(contentsOf: file.url, encoding: .utf8)
        // Any of Apache's notices counts, the long one translated files carry too; only a file with none is stamped.
        let top = text.prefix(1200)
        if top.contains("SPDX-License-Identifier: Apache-2.0") || top.contains("Licensed under the Apache License") { continue }
        missing.append(file)
        guard apply, applyRoots.contains(file.root) else { continue }
        try (header + "\n" + text).write(to: file.url, atomically: true, encoding: .utf8)
    }
}

var zeroKit: [String] = []
let sourcesDir = root.appendingPathComponent("Sources")
if let enum_ = FileManager.default.enumerator(at: sourcesDir, includingPropertiesForKeys: nil) {
    for case let url as URL in enum_ where url.pathExtension == "swift" {
        let text = try String(contentsOf: url, encoding: .utf8)
        if text.contains("ZeroKit") { zeroKit.append(rel(url)) }
    }
}

if scanned == 0 { print("ERROR: no files scanned; run from the package root"); exit(1) }
print("Scanned \(scanned) files in \(scanRoots.joined(separator: ", "))")
if missing.isEmpty {
    print("License headers: OK")
} else if apply {
    let applied = missing.filter { applyRoots.contains($0.root) }
    print("Added headers to \(applied.count) files.")
    let left = missing.filter { !applyRoots.contains($0.root) }
    if !left.isEmpty {
        print("Still missing in check-only roots (\(left.count)):")
        for f in left { print("  \(rel(f.url))") }
    }
} else {
    print("Missing headers (\(missing.count)):")
    for f in missing { print("  \(rel(f.url))") }
}
if zeroKit.isEmpty {
    print("ZeroKit mentions in Sources/: 0")
} else {
    print("ERROR: ZeroKit mentioned in \(zeroKit.count) file(s):")
    for f in zeroKit { print("  \(f)") }
    exit(1)
}
if !missing.isEmpty && !apply { exit(1) }
