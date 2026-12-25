// A Linux app's start: it opens the window, or draws its screens into pictures for compose-linux.
#if os(Linux)
import SwiftMultiplatformFoundation
#if canImport(SwiftMultiplatformSkia)
import SwiftMultiplatformSkia
#endif
#if canImport(Glibc)
import Glibc
#endif

public enum ComposeLinux {
    /// Where the app's assets folder is: beside the launcher of a package, else in the folder it was started in.
    public static var assets: String { getenv("COMPOSE_ASSETS").map { String(cString: $0) } ?? "assets" }

    /// Without arguments, or with `window [screen]`, the app's window opens on the first screen or the named one. `shot <screen> <width dp> <height dp> <density> <out.png>` draws one, and
    /// `bench <screen> <seconds>` composes and draws it again and again, for a profiler, and `screens` lists them.
    /// `icon` is a PNG; `state` places and sizes the window and follows it.
    /// Call it from the main thread, as main.swift does.
    public static func main(title: String? = nil, icon: String? = nil, state: WindowState = WindowState(),
                            screens: [(name: String, content: () -> Void)]) {
#if canImport(SwiftMultiplatformSkia)
        MainActor.assumeIsolated { command(screens, title: title, icon: icon, state: state) }
#else
        print("This was built without Skia. Get it with swift-multiplatform-tools/Linux/get-skia.sh and build with swift-multiplatform linux.")
        exit(1)
#endif
    }
#if canImport(SwiftMultiplatformSkia)
    @MainActor
    private static func command(_ screens: [(name: String, content: () -> Void)], title: String?, icon: String?, state: WindowState) {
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
        case nil, "window":
            guard let name = a.count > 1 ? a[1] : screens.first?.name else { print("This app lists no screens."); exit(2) }
            open(screen(name), title: title, icon: icon, state: state)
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
        default: print("window [screen] | screens | shot <screen> <width> <height> <density> <out.png> | bench <screen> <seconds>"); exit(2)
        }
    }
    /// The program's own name, for the title, the app id and where its state is kept.
    private static var program: String {
        CommandLine.arguments.first.flatMap { $0.split(separator: "/").last.map(String.init) } ?? "compose"
    }
    @MainActor
    private static func open(_ content: @escaping () -> Void, title: String?, icon: String?, state: WindowState) {
        let env = { (name: String) -> String? in getenv(name).map { String(cString: $0) }.flatMap { $0.isEmpty ? nil : $0 } }
        // $XDG_STATE_HOME/<app>/saved-state
        let base = env("XDG_STATE_HOME") ?? (env("HOME") ?? ".") + "/.local/state"
        let path = base + "/" + program
        var folder = path.hasPrefix("/") ? "" : "."   // without HOME a relative base stays relative
        for part in path.split(separator: "/") where part != "." { folder += "/" + part; mkdir(folder, 0o700) }
        guard let window = LinuxWindow(title: title ?? program, appId: program, state: state, savedState: folder + "/saved-state", content: content) else {
            print("No window: \(String(cString: cw_error()))")
            exit(1)
        }
        if let icon, !cw_set_icon(window.window, icon) { print("can't use the icon \(icon)") }
        print("Window open, drawn with \(cw_is_gpu(window.window) ? "OpenGL ES" : "the processor")")
        fflush(stdout)
        window.run()
    }
#endif
}
#endif
