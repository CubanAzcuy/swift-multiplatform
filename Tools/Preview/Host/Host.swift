// The preview program: stays open in a simulator, loads the small libraries the tool compiles and writes a picture of each preview.
// Built by `preview build` together with the package's object files, whose symbols it exports to what it loads.
import SwiftMultiplatform
import SwiftMultiplatformRuntime
import UIKit

// As in Sources/PreviewCore/Messages.swift.
struct Request: Codable {
    var id, source, library, symbol, out: String
    var reset: Bool
    var width, height: Double
}

struct Response: Codable {
    struct Picture: Codable {
        var function, name, png: String
        var width, height: Int
    }
    var id: String
    var error: String?
    var pictures: [Picture] = []
    var loadMs: Double = 0, drawMs: Double = 0
}

struct HostError: Error { let message: String }

/// One preview on screen, kept between reloads so that what `remember` holds stays.
final class Slot {
    var definition: PreviewDefinition
    var settings: PreviewSettings
    let parameter: Int
    var size = CGSize.zero
    let test: ComposeUiTest
    /// The view size the composition was made for.
    let viewSize: CGSize

    init(_ definition: PreviewDefinition, _ settings: PreviewSettings, _ parameter: Int, viewSize: CGSize) throws {
        self.definition = definition; self.settings = settings; self.parameter = parameter; self.viewSize = viewSize
        test = ComposeUiTest(size: viewSize)
        test.mainClock.autoAdvance = false      // an endless animation must not keep the picture from being taken
        try test.setContent { [unowned self] in
            // Without `showBackground` the picture still needs a background that the preview's text can be read on.
            let backdrop = self.settings.environment.isNightMode == true ? Color(0, 0, 0) : Color(1, 1, 1)
            Box(Modifier.background(backdrop).onSizeChanged { [unowned self] in self.size = $0 }) {
                PreviewHost(self.definition, self.settings, self.parameter)
            }
        }
    }

    func dispose() {
        test.view?.disposeComposition()
        test.view?.removeFromSuperview()
    }
}

final class Previews {
    let folder: URL
    /// By source file, then by function, preview and value.
    private var slots: [String: [String: Slot]] = [:]
    private var busy = false

    init(folder: URL) { self.folder = folder }

    func poll() {
        // Drawing turns the run loop, which would call this again.
        guard !busy else { return }
        // One file per request: two tools (two watched files) may ask at once.
        guard let name = (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.sorted()
                .first(where: { $0.hasPrefix("request-") && $0.hasSuffix(".json") }) else { return }
        let file = folder.appendingPathComponent(name)
        guard let data = try? Data(contentsOf: file) else { return }
        try? FileManager.default.removeItem(at: file)
        guard let request = try? JSONDecoder().decode(Request.self, from: data) else { return }
        busy = true
        defer { busy = false }
        var response = Response(id: request.id)
        do { try handle(request, &response) }
        catch let e as HostError { response.error = e.message }
        catch { response.error = "\(error)" }
        try? JSONEncoder().encode(response).write(to: folder.appendingPathComponent("response-\(request.id).json"), options: .atomic)
    }

    private func handle(_ request: Request, _ response: inout Response) throws {
        let start = CACurrentMediaTime()
        guard let handle = dlopen(request.library, RTLD_NOW | RTLD_LOCAL) else {
            throw HostError(message: "Could not load the compiled file: \(String(cString: dlerror()))")
        }
        guard let symbol = dlsym(handle, request.symbol) else { throw HostError(message: "The compiled file has no entry \(request.symbol)") }
        let entry = unsafeBitCast(symbol, to: (@convention(c) () -> UnsafeMutableRawPointer).self)
        let pointer = entry().assumingMemoryBound(to: [PreviewDefinition].self)
        let definitions = pointer.move()
        pointer.deallocate()
        let loaded = CACurrentMediaTime()
        response.loadMs = (loaded - start) * 1000

        var old = slots[request.source] ?? [:]
        if request.reset { old.values.forEach { $0.dispose() }; old = [:] }
        var kept: [String: Slot] = [:]
        var order: [(key: String, name: String, file: String)] = []
        var seen: [String: Int] = [:]
        for definition in definitions {
            // Two types may each have a function of one name: a number from the second on keeps their slots and pictures apart.
            let nth = seen[definition.function, default: 0]; seen[definition.function] = nth + 1
            let id = nth == 0 ? definition.function : "\(definition.function)-\(nth + 1)"
            for (index, settings) in definition.previews.enumerated() {
                for parameter in 0..<definition.parameterCount {
                    let key = "\(id)/\(index)/\(parameter)"
                    let environment = settings.environment
                    let size = CGSize(width: max(CGFloat(environment.screenWidthDp ?? Float(request.width)), 1),
                                      height: max(CGFloat(environment.screenHeightDp ?? Float(request.height)), 1))
                    if let slot = old[key], slot.viewSize == size, slot.settings.uiMode == settings.uiMode {
                        old[key] = nil
                        slot.definition = definition; slot.settings = settings
                        kept[key] = slot
                    } else {
                        let slot = try Slot(definition, settings, parameter, viewSize: size)
                        // The view's own background and system colours follow the preview's light or dark.
                        slot.test.view?.overrideUserInterfaceStyle = environment.isNightMode == true ? .dark : .light
                        kept[key] = slot
                    }
                    var label = settings.name
                    if let value = definition.parameterName(parameter) { label += label.isEmpty ? value : " \(value)" }
                    var fileName = "\(id)_\(index)"
                    if !label.isEmpty { fileName += "_" + label }
                    if definition.parameterCount > 1 { fileName += "_p\(parameter)" }
                    order.append((key, label, fileName.map { $0.isLetter || $0.isNumber || "-_.".contains($0) ? $0 : "-" }.reduce("") { $0 + String($1) } + ".png"))
                }
            }
        }
        old.values.forEach { $0.dispose() }
        slots[request.source] = kept
        // Runs every body again with the new code; what is remembered stays. New ones need it too: they were first composed before the test
        // host switched the view to drawing by hand, and some components (the spinner) use a UIKit view, which no picture shows, without that.
        HotReloader.hotReload()

        let out = URL(fileURLWithPath: request.out)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        for item in order {
            guard let slot = kept[item.key], let view = slot.test.view else { continue }
            try slot.test.waitForIdle()
            // A second of virtual time: effects run and animations that end have ended.
            slot.test.mainClock.advanceTimeBy(1000)
            try slot.test.waitForIdle()
            let size = slot.size.width >= 1 && slot.size.height >= 1 ? slot.size : slot.viewSize
            guard let image = view.captureImage(rect: CGRect(origin: .zero, size: size)),
                  let png = UIImage(cgImage: image).pngData() else {
                throw HostError(message: "Could not draw \(item.file)")
            }
            let url = out.appendingPathComponent(item.file)
            try png.write(to: url, options: .atomic)
            response.pictures.append(.init(function: String(item.key.prefix { $0 != "/" }), name: item.name, png: url.path,
                                           width: image.width, height: image.height))
        }
        response.drawMs = (CACurrentMediaTime() - loaded) * 1000
    }
}

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var previews: Previews?
    private var timer: Timer?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        let controller = UIViewController()
        let label = UILabel()
        label.text = "Preview program"
        label.textAlignment = .center
        controller.view = label
        controller.view.backgroundColor = .systemBackground
        window.rootViewController = controller
        window.makeKeyAndVisible()
        self.window = window

        guard let path = UserDefaults.standard.string(forKey: "smWork") else { return }
        let previews = Previews(folder: URL(fileURLWithPath: path))
        self.previews = previews
        timer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { _ in previews.poll() }
        // Tells the tool that requests will be read.
        let ready = ["pid": Int(getpid())]
        try? JSONEncoder().encode(ready).write(to: previews.folder.appendingPathComponent("host.json"), options: .atomic)
    }
}
