// The command line of a Linux app, until there is a window: compose-linux draws its screens with it.
#if os(Linux)
import ComposeFoundation
#if canImport(Glibc)
import Glibc
#endif

public enum ComposeLinux {
    /// Where the app's assets folder is: beside the launcher of a package, else in the folder it was started in.
    public static var assets: String { getenv("COMPOSE_ASSETS").map { String(cString: $0) } ?? "assets" }

    /// `screens` lists them, `shot <screen> <width dp> <height dp> <density> <out.png>` draws one, and
    /// `bench <screen> <seconds>` composes and draws it again and again, for a profiler. Without arguments the first
    /// screen is drawn to <screen>.png.
    /// Call it from the main thread, as main.swift does.
    public static func main(screens: [(name: String, content: () -> Void)]) {
#if canImport(ComposeSkia)
        MainActor.assumeIsolated { command(screens) }
#else
        print("This was built without Skia. Get it with Platforms/Linux/get-skia.sh and build with compose-linux.")
        exit(1)
#endif
    }
#if canImport(ComposeSkia)
    @MainActor
    private static func command(_ screens: [(name: String, content: () -> Void)]) {
        let a = Array(CommandLine.arguments.dropFirst())
        func screen(_ name: String) -> () -> Void {
            guard let s = screens.first(where: { $0.name == name }) else { print("no screen \(name)"); exit(2) }
            return s.content
        }
        func draw(_ name: String, _ width: Double, _ height: Double, _ density: Double, to path: String?) {
            let host = SkiaHost(width: width, height: height, density: density, content: screen(name))
            host.advance(1000)
            if let path, !host.save(png: path) { print("can't write \(path)"); exit(1) }
            host.close()
        }
        switch a.first {
        case nil:
            guard let first = screens.first?.name else { print("This app lists no screens."); exit(2) }
            draw(first, 393, 852, 2, to: "\(first).png")
            print("There is no window yet. The screen \(first) is drawn in \(first).png")
        case "screens": for s in screens { print(s.name) }
        case "shot" where a.count == 6:
            guard let w = Double(a[2]), let h = Double(a[3]), let d = Double(a[4]) else { print("shot <screen> <width> <height> <density> <out.png>"); exit(2) }
            draw(a[1], w, h, d, to: a[5])
        case "bench" where a.count == 3:
            guard let seconds = Int(a[2]) else { print("bench <screen> <seconds>"); exit(2) }
            var times = 0
            let end = time(nil) + seconds
            while time(nil) < end { draw(a[1], 393, 852, 2, to: nil); times += 1 }
            print("Composed and drew \(a[1]) \(times) times")
        default: print("screens | shot <screen> <width> <height> <density> <out.png> | bench <screen> <seconds>"); exit(2)
        }
    }
#endif
}
#endif
