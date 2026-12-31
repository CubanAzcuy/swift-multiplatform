// Draws a screen offscreen on Linux and writes it as a PNG.
#if os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

let arguments = CommandLine.arguments
guard arguments.count == 6, let width = Double(arguments[2]), let height = Double(arguments[3]), let density = Double(arguments[4]) else {
    print("linux-shot <screen> <width dp> <height dp> <density> <out.png>\nscreens: \(screens.map(\.name).joined(separator: " "))")
    exit(2)
}
guard let found = screens.first(where: { $0.name == arguments[1] }) else { print("no screen \(arguments[1])"); exit(2) }
MainActor.assumeIsolated {
    let host = SkiaHost(width: width, height: height, density: density) { found.content() }
    host.advance(1000)
    if !host.save(png: arguments[5]) { print("can't write \(arguments[5])"); exit(1) }
    host.close()
}
#endif
