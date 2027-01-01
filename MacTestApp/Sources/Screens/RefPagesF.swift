import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftUI
import UIKit

// The keyboard and scrolling, the back button's history, subtitles, a bar that hides, find and replace, fields in alerts: Apple's and ours.
// `NavExtrasUITests` moves the finger. `MotionLog` writes Documents/motion.txt: time, finger, keyboard's top, bar's middle and alpha, list offset.

#if os(iOS) && !targetEnvironment(macCatalyst)
@MainActor final class MotionLog: NSObject, UIGestureRecognizerDelegate {
    static let shared = MotionLog()
    private var link: CADisplayLink?, last = "", finger: CGFloat = -1, start = CACurrentMediaTime()
    private weak var root: UIView?
    var ours: (() -> String)?
    final class Touch: UIGestureRecognizer {
        override func touchesBegan(_ t: Set<UITouch>, with e: UIEvent) { MotionLog.shared.finger = t.first!.location(in: nil).y }
        override func touchesMoved(_ t: Set<UITouch>, with e: UIEvent) { MotionLog.shared.finger = t.first!.location(in: nil).y }
        override func touchesEnded(_ t: Set<UITouch>, with e: UIEvent) { MotionLog.shared.finger = -1; state = .failed }
        override func touchesCancelled(_ t: Set<UITouch>, with e: UIEvent) { MotionLog.shared.finger = -1; state = .failed }
    }
    func begin(_ v: UIView) {
        root = v
        let g = Touch(); g.cancelsTouchesInView = false; g.delegate = self; v.addGestureRecognizer(g)
        _ = v.keyboardLayoutGuide.layoutFrame
        link = CADisplayLink(target: self, selector: #selector(tick)); link?.add(to: .main, forMode: .common)
    }
    func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith o: UIGestureRecognizer) -> Bool { true }
    static func find<T: UIView>(_ v: UIView, _: T.Type) -> T? { v as? T ?? v.subviews.lazy.compactMap { find($0, T.self) }.first }
    @objc private func tick() {
        guard let root else { return }
        var s = "\(Int(finger)) kb \(Int(root.keyboardLayoutGuide.layoutFrame.minY))"
        if let ours { s += " " + ours() } else {
            if let bar = Self.find(root, UINavigationBar.self) { let l = bar.layer.presentation() ?? bar.layer; s += String(format: " bar %.1f %.2f %d", l.position.y, l.opacity, bar.isHidden || bar.superview == nil ? 1 : 0) }
            if let list = Self.find(root, UIScrollView.self) { let l = list.layer.presentation() ?? list.layer; s += String(format: " list %.1f inset %.1f", l.bounds.minY, list.adjustedContentInset.top) }
        }
        guard s != last else { return }
        last = s
        // Appended: writing the whole log again would cost more each frame, in the motion being recorded.
        try? file?.write(contentsOf: Data((String(format: "%.0f ", (CACurrentMediaTime() - start) * 1000) + s + "\n").utf8))
    }
    private lazy var file: FileHandle? = {
        let url = URL.documentsDirectory.appending(path: "motion.txt")
        _ = FileManager.default.createFile(atPath: url.path, contents: nil)
        return try? FileHandle(forWritingTo: url)
    }()
}

@available(iOS 26, *)
extension IPadPages {
    final class Logged<V: SwiftUI.View>: UIHostingController<V> {
        override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated); MotionLog.shared.begin(view) }
    }

    struct NKeyboard: SwiftUI.View {
        let kind: String, mode: String
        @SwiftUI.State private var text = "Some text"
        @SwiftUI.FocusState private var on: Bool
        var field: some SwiftUI.View { SwiftUI.TextField("Name", text: $text).focused($on).onAppear { on = true } }
        @ViewBuilder var rows: some SwiftUI.View { ForEach(0..<40, id: \.self) { SwiftUI.Text("Row \($0)").padding(.vertical, kind == "scroll" ? 10 : 0) } }
        var dismiss: SwiftUI.ScrollDismissesKeyboardMode { switch mode { case "now": .immediately; case "with": .interactively; case "never": .never; default: .automatic } }
        var body: some SwiftUI.View {
            Group {
                switch kind {
                case "form": SwiftUI.Form { field; rows }
                case "scroll": SwiftUI.ScrollView { SwiftUI.VStack { field.textFieldStyle(.roundedBorder).padding(); rows } }
                case "editor": SwiftUI.TextEditor(text: $text).focused($on).onAppear { text = (0..<80).map { "Line \($0)" }.joined(separator: "\n"); on = true }
                default: SwiftUI.List { field; rows }
                }
            }.scrollDismissesKeyboard(dismiss)
        }
    }

    struct NSubtitle: SwiftUI.View {
        let large: Bool, under: Bool
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.List(0..<40, id: \.self) { SwiftUI.Text("Row \($0)") }
                    .navigationTitle("Inbox").navigationSubtitle(under ? "Updated just now" : "").navigationBarTitleDisplayMode(large ? .large : .inline)
            }
        }
    }

    struct NHistory: SwiftUI.View {
        @SwiftUI.State private var path = [1, 2, 3]
        func page(_ i: Int) -> some SwiftUI.View { SwiftUI.List(0..<10, id: \.self) { SwiftUI.Text("Row \($0)") }.navigationTitle(["Library", "Albums", "Summer", "Song"][i]).navigationBarTitleDisplayMode(.inline) }
        var body: some SwiftUI.View { SwiftUI.NavigationStack(path: $path) { page(0).navigationDestination(for: Int.self) { page($0) } } }
    }

    final class NHide: UITableViewController {
        override func viewDidLoad() { super.viewDidLoad(); title = "Feed"; navigationItem.largeTitleDisplayMode = .never; tableView.register(UITableViewCell.self, forCellReuseIdentifier: "c")
            navigationItem.rightBarButtonItem = UIBarButtonItem(systemItem: .add) }
        override func viewDidAppear(_ a: Bool) { super.viewDidAppear(a); navigationController?.hidesBarsOnSwipe = true; MotionLog.shared.begin(navigationController!.view) }
        override func tableView(_ t: UITableView, numberOfRowsInSection s: Int) -> Int { 60 }
        override func tableView(_ t: UITableView, cellForRowAt i: IndexPath) -> UITableViewCell { let c = t.dequeueReusableCell(withIdentifier: "c", for: i); c.textLabel?.text = "Row \(i.row)"; return c }
    }

    struct NAlert: SwiftUI.View {
        let fields: Int, buttons: Int
        @SwiftUI.State private var shown = false
        @SwiftUI.State private var name = ""
        @SwiftUI.State private var secret = "abc"
        var body: some SwiftUI.View {
            SwiftUI.List { SwiftUI.Button("Open") { shown = true }; ForEach(0..<20, id: \.self) { SwiftUI.Text("Row \($0)") } }
                .alert("Sign in", isPresented: $shown) {
                    if fields > 0 { SwiftUI.TextField("Name", text: $name) }
                    if fields > 1 { SwiftUI.SecureField("Password", text: $secret) }
                    SwiftUI.Button("Cancel", role: .cancel) {}
                    SwiftUI.Button("OK") {}
                    if buttons > 2 { SwiftUI.Button("Other") {} }
                } message: { SwiftUI.Text("Enter your details.") }
        }
    }

    static let findText = (0..<30).map { "Line \($0): the cat sat on the mat." }.joined(separator: "\n")
    struct NFind: SwiftUI.View {
        @SwiftUI.State private var text = findText
        @SwiftUI.State private var shown = false
        var body: some SwiftUI.View {
            SwiftUI.NavigationStack {
                SwiftUI.TextEditor(text: $text).findNavigator(isPresented: $shown).navigationTitle("Notes").navigationBarTitleDisplayMode(.inline)
                    .toolbar { SwiftUI.Button("Find", systemImage: "magnifyingglass") { shown.toggle() } }
            }
        }
    }

    static func OurKeyboard(_ kind: String, _ mode: String) {
        let text = remember { mutableStateOf(kind == "editor" ? (0..<80).map { "Line \($0)" }.joined(separator: "\n") : "Some text") }
        let m: SwiftMultiplatform.ScrollDismissesKeyboardMode = switch mode { case "now": .immediately; case "with": .interactively; case "never": .never; default: .automatic }
        func field() { SwiftMultiplatformCupertino.TextField("Name", text: text, style: kind == "scroll" ? .roundedBorder : .automatic) }
        func rows() { for i in 0..<40 { if kind == "scroll" { Box(Modifier.padding(vertical: 10)) { SwiftMultiplatformCupertino.Text("Row \(i)") } } else { SwiftMultiplatformCupertino.ListRow(title: "Row \(i)") } } }
        let insets = WindowInsets.ime
        let state = rememberScrollState()
        MotionLog.shared.ours = { "ime \(Int(insets.bottom)) list \(Int(state.value))" }
        Box(Modifier.fillMaxSize().scrollDismissesKeyboard(m)) {
            switch kind {
            case "form": SwiftMultiplatformCupertino.Form(state: state) { SwiftMultiplatformCupertino.Section { field(); rows() } }
            case "scroll": SwiftMultiplatformCupertino.ScrollView(state: state) { Box(Modifier.padding(16)) { field() }; rows() }
            case "editor": SwiftMultiplatformCupertino.ScrollView(state: state) { SwiftMultiplatformCupertino.TextEditor(text: text) }
            default: SwiftMultiplatformCupertino.List(state: state) { SwiftMultiplatformCupertino.Section { field(); rows() } }
            }
        }
    }
    static var ourPages = 0
    static func OurHistory(_ i: Int) {
        NavigationTitle(["Library", "Albums", "Summer", "Song"][i], displayMode: .inline)
        let nav = LocalNavigationController.current
        LaunchedEffect(0) { _ in if i < 3, i == ourPages { ourPages += 1; nav?.push(animated: false) { OurHistory(i + 1) } } }
        SwiftMultiplatformCupertino.List { SwiftMultiplatformCupertino.Section { for r in 0..<10 { SwiftMultiplatformCupertino.ListRow(title: "Row \(r)") } } }
    }
    static func OurFind() {
        let text = remember { mutableStateOf(findText) }, shown = remember { mutableStateOf(false) }
        SwiftMultiplatformCupertino.NavigationStack {
            NavigationTitle("Notes", displayMode: .inline)
            ToolbarItems(trailing: { ToolbarButton("Find", systemImage: "magnifyingglass") { shown.value.toggle() } })
            SwiftMultiplatformCupertino.ScrollView { SwiftMultiplatformCupertino.TextEditor(text: text, findNavigator: shown.binding) }
        }
    }
    static func OurAlert(_ fields: Int, _ buttons: Int) {
        let shown = remember { mutableStateOf(false) }, name = remember { mutableStateOf("") }, secret = remember { mutableStateOf("abc") }
        SwiftMultiplatformCupertino.List { SwiftMultiplatformCupertino.Section { SwiftMultiplatformCupertino.ListRow(title: "Open", onClick: { shown.value = true }); for r in 0..<20 { SwiftMultiplatformCupertino.ListRow(title: "Row \(r)") } } }
        let all = [AlertTextField("Name", text: name), AlertTextField("Password", text: secret, isSecure: true)]
        SwiftMultiplatformCupertino.Alert("Sign in", isPresented: shown, message: "Enter your details.",
                           actions: [.cancel(), AlertAction("OK")] + (buttons > 2 ? [AlertAction("Other")] : []), textFields: Array(all.prefix(fields)))
    }
    static func oursF(_ p: [String]) -> UIViewController? {
        let c: UIViewController
        switch p[1] {
        case "kb": c = ours { OurKeyboard(p[2], p[3]) }
        case "subtitle": c = ours { SwiftMultiplatformCupertino.NavigationStack {
            NavigationTitle("Inbox", displayMode: p[2] == "large" ? .large : .inline); if p.count == 3 { NavigationSubtitle("Updated just now") }
            SwiftMultiplatformCupertino.List { SwiftMultiplatformCupertino.Section { for r in 0..<40 { SwiftMultiplatformCupertino.ListRow(title: "Row \(r)") } } } } }
        case "history": c = ours { SwiftMultiplatformCupertino.NavigationStack { OurHistory(0) } }
        case "hide": c = ours { SwiftMultiplatformCupertino.NavigationStack {
            NavigationTitle("Feed", displayMode: .inline); NavigationBarHidesOnSwipe()
            let state = rememberScrollState()
            ToolbarItems(trailing: { Box(Modifier.onGloballyPositioned { let y = $0.boundsInRoot.midY; MotionLog.shared.ours = { "bar \(Int(y)) list \(Int(state.value))" } }) { ToolbarButton("Add", systemImage: "plus") {} } })
            SwiftMultiplatformCupertino.List(style: .plain, state: state) { for r in 0..<60 { SwiftMultiplatformCupertino.ListRow(title: "Row \(r)") } } } }
        case "alertfield": c = ours { OurAlert(Int(p[2])!, Int(p[3])!) }
        case "find": c = ours { OurFind() }
        default: return nil
        }
        if p[1] == "kb" || p[1] == "hide" { DispatchQueue.main.asyncAfter(deadline: .now() + 1) { MotionLog.shared.begin(c.view) } }
        return c
    }

    /// Test pages only: shows the on-screen keyboard although the simulator has the Mac's.
    static func onScreenKeyboard() {
        let sel = NSSelectorFromString("setHardwareLayout:")
        for m in UITextInputMode.activeInputModes where m.responds(to: sel) { m.perform(sel, with: nil) }
    }

    static func pageF(_ page: String) -> UIViewController? {
        if page.contains("-kb-") || page.contains("alertfield") { onScreenKeyboard() }
        let p = page.split(separator: "-").map(String.init)
        if p.count > 1, p[0] == "ours" { return oursF(p) }
        guard p.count > 1, p[0] == "native" else { return nil }
        switch p[1] {
        case "kb": return Logged(rootView: NKeyboard(kind: p[2], mode: p[3]))
        case "subtitle": return UIHostingController(rootView: NSubtitle(large: p[2] == "large", under: p.count == 3))
        case "history":
            guard p.count > 2 else { return UIHostingController(rootView: NHistory()) }
            let nav = UINavigationController()
            nav.setViewControllers(["Library", "Albums", "Summer", "Song"].map { let c = UITableViewController(); c.title = $0; c.navigationItem.largeTitleDisplayMode = .never; return c }, animated: false)
            return nav
        case "hide": return UINavigationController(rootViewController: NHide())
        case "alertfield": return UIHostingController(rootView: NAlert(fields: Int(p[2])!, buttons: Int(p[3])!))
        case "find": return UIHostingController(rootView: NFind())
        default: return nil
        }
    }
}
#endif
