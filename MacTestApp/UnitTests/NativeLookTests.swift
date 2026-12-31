#if canImport(UIKit) && DEBUG   // @testable needs a testable (Debug) build
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// Ours and the system's control in one window under the same settings, compared pixel by pixel. No generous limits: the table
/// it prints is what differs, and `budgets` holds each case to the best it has reached.
/// `MC_SHOTS=<folder>` saves ours, the system's and the difference side by side. `MC_LOOK=<text>` runs only matching cases.
@MainActor
final class NativeLookTests: XCTestCase {
    struct Setting { let name: String; var enabled = true; let apply: (inout UITraitOverrides) -> Void }
    static let settings: [Setting] = [
        .init(name: "light") { $0.userInterfaceStyle = .light },
        .init(name: "dark") { $0.userInterfaceStyle = .dark },
        .init(name: "dark raised") { $0.userInterfaceStyle = .dark; $0.userInterfaceLevel = .elevated },
        .init(name: "contrast") { $0.accessibilityContrast = .high },
        .init(name: "dark contrast") { $0.userInterfaceStyle = .dark; $0.accessibilityContrast = .high },
        .init(name: "bold") { $0.legibilityWeight = .bold },
        .init(name: "text XS") { $0.preferredContentSizeCategory = .extraSmall },
        .init(name: "text XXXL") { $0.preferredContentSizeCategory = .extraExtraExtraLarge },
        .init(name: "text AX3") { $0.preferredContentSizeCategory = .accessibilityExtraLarge },
        .init(name: "right to left") { $0.layoutDirection = .rightToLeft },
        .init(name: "disabled", enabled: false) { _ in },
        .init(name: "dark disabled", enabled: false) { $0.userInterfaceStyle = .dark },
        .init(name: "text AX5") { $0.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge },
        .init(name: "text AX1") { $0.preferredContentSizeCategory = .accessibilityMedium },
    ]

    private static let wide = Modifier.width(260)
    static let ours: [(name: String, disables: Bool, draw: (Bool) -> Void)] = [
        ("switch on", true, { Switch(checked: true, onCheckedChange: $0 ? { _ in } : nil) }),
        ("switch off", true, { Switch(checked: false, onCheckedChange: $0 ? { _ in } : nil) }),
        ("slider", true, { Slider(value: .constant(0.3), in: 0...1, modifier: wide, enabled: $0) }),
        ("segments", true, { SegmentedControl(selection: .constant(1), segments: ["Day", "Week", "Month"], modifier: wide, enabled: $0) }),
        ("stepper", true, { Stepper("", value: .constant(3), in: 0...100, enabled: $0) }),
        ("stepper at the end", false, { Stepper("", value: .constant(3), in: 0...3, enabled: $0) }),
        ("button tinted", true, { Button("Continue", style: .tinted, enabled: $0) {} }),
        ("button plain", true, { Button("Continue", style: .borderless, enabled: $0) {} }),
        ("swiftui bordered", true, { Button("Continue", style: .bordered, enabled: $0) {} }),
        ("swiftui prominent", true, { Button("Continue", style: .borderedProminent, enabled: $0) {} }),
        ("swiftui prominent image", true, { Button("Continue", systemImage: "star.fill", style: .borderedProminent, enabled: $0) {} }),
        ("page control", false, { _ in PageControl(numberOfPages: 5, currentPage: .constant(2), currentPageIndicatorTint: LocalColorScheme.current.label,
                                                   pageIndicatorTint: LocalColorScheme.current.tertiaryLabel) }),
        ("progress", false, { _ in ProgressView(value: 0.4, modifier: wide) }),
        ("text field", true, { TextField("Name", text: .constant("Aa"), style: .roundedBorder, modifier: wide, enabled: $0) }),
        ("text field empty", true, { TextField("Name", text: .constant(""), style: .roundedBorder, modifier: wide, enabled: $0) }),
        ("label", false, { _ in Label("Favorites", systemImage: "star") }),
        ("labeled content", false, { _ in LabeledContent("Version", value: "26.5", modifier: wide) }),
        ("progress titled", false, { _ in ProgressView("Loading", value: 0.4, modifier: wide) }),
        ("toggle", true, { Toggle("Wi-Fi", isOn: .constant(true), modifier: wide, enabled: $0) }),
        ("group box", false, { _ in GroupBox("Title", modifier: wide) { Text("Some text") } }),
        ("disclosure", false, { _ in Column(wide) { DisclosureGroup("More", isExpanded: Binding<Bool>.constant(true)) { Text("Inside") }; Divider() } }),
        ("unavailable", false, { _ in ContentUnavailableView("No Mail", systemImage: "tray", description: "New mail will show up here.", modifier: Modifier.size(300, 262)) }),
        ("divider", false, { _ in Divider(wide) }),
        ("link", false, { _ in Link("Open site", destination: URL(string: "https://example.com")!) }),
        ("list", false, { _ in List {
            Section("Header", footer: "Footer text") {
                ListRow(title: "Plain")
                ListRow(title: "Value", value: "Detail")
            }
            Section { NavigationLink("Next") {} }
        } }),
        ("list controls", false, { _ in List {
            Section {
                Toggle("Wi-Fi", isOn: .constant(true))
                Button("Continue") {}
                TextField("Name", text: .constant(""))
                LabeledContent("Version", value: "26.5")
            }
        } }),
        ("list icons", false, { _ in List { Section { Label("Favorites", systemImage: "star"); Label("Mail", systemImage: "envelope.fill") } } }),
        ("list plain headers", false, { _ in List(style: .plain) {
            Section("First") { ListRow(title: "One"); ListRow(title: "Two") }
            Section("Second", footer: "Footer text") { ListRow(title: "Three") }
        } }),
        ("list plain", false, { _ in List(style: .plain) { ListRow(title: "One"); ListRow(title: "Two") } }),
        ("text large title", false, { _ in Text("Hamburg 123", style: LocalTypography.current.largeTitle) }),
        ("text title", false, { _ in Text("Hamburg 123", style: LocalTypography.current.title1) }),
        ("text title 2", false, { _ in Text("Hamburg 123", style: LocalTypography.current.title2) }),
        ("text title 3", false, { _ in Text("Hamburg 123", style: LocalTypography.current.title3) }),
        ("text headline", false, { _ in Text("Hamburg 123", style: LocalTypography.current.headline) }),
        ("text subheadline", false, { _ in Text("Hamburg 123", style: LocalTypography.current.subheadline) }),
        ("text body", false, { _ in Text("Hamburg 123", style: LocalTypography.current.body) }),
        ("text callout", false, { _ in Text("Hamburg 123", style: LocalTypography.current.callout) }),
        ("text footnote", false, { _ in Text("Hamburg 123", style: LocalTypography.current.footnote) }),
        ("text caption", false, { _ in Text("Hamburg 123", style: LocalTypography.current.caption1) }),
        ("text caption 2", false, { _ in Text("Hamburg 123", style: LocalTypography.current.caption2) }),
    ]

    /// Most ink pixels (percent) that may differ visibly, by case. Lower it when a case gets better.
    /// One per setting the case is drawn in, in the order of `settings`: the two disabled ones only where a case has them.
    static let budgets: [String: [Double]] = [
        "switch on": [5, 4, 4, 7, 4, 5, 5, 5, 5, 5, 2, 2, 5, 5],
        "switch off": [1, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        "slider": [2, 3, 3, 2, 22, 2, 2, 2, 2, 2, 2, 3, 2, 2],
        "segments": [5, 5, 5, 6, 5, 8, 5, 5, 5, 5, 5, 4, 5, 5],
        "stepper": [2, 3, 2, 3, 3, 4, 2, 2, 2, 2, 4, 4, 2, 2],
        "stepper at the end": [2, 2, 2, 3, 3, 3, 2, 2, 2, 2, 2, 2],
        "button tinted": [1, 2, 1, 1, 2, 1, 3, 1, 1, 2, 1, 1, 2, 2],
        "button plain": [1, 1, 1, 1, 1, 1, 1, 1, 1, 9, 1, 1, 1, 1],
        "swiftui bordered": [2, 2, 2, 2, 2, 3, 5, 2, 1, 1, 2, 2, 2, 2],
        "swiftui prominent": [3, 3, 3, 3, 3, 4, 6, 3, 2, 2, 2, 2, 3, 3],
        "swiftui prominent image": [5, 4, 4, 5, 4, 6, 6, 5, 3, 5, 3, 3, 3, 8],
        "page control": [10, 14, 14, 20, 20, 10, 9, 13, 13, 6, 13, 13],
        "progress": [2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2],
        "text field": [4, 4, 2, 4, 4, 4, 4, 3, 25, 3, 3, 3, 18, 3],
        "text field empty": [3, 3, 2, 3, 3, 3, 4, 2, 15, 3, 2, 2, 10, 16],
        "label": [1, 1, 1, 1, 1, 15, 22, 15, 31, 1, 31, 20],
        "labeled content": [1, 1, 1, 1, 1, 1, 1, 1, 1, 10, 46, 1],
        "progress titled": [2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2],
        "toggle": [5, 4, 4, 6, 4, 5, 5, 12, 3, 5, 2, 2, 3, 4],
        "group box": [1, 1, 1, 1, 1, 1, 2, 2, 3, 1, 3, 3],
        "disclosure": [5, 5, 5, 5, 5, 6, 38, 9, 8, 9, 3, 7],
        "unavailable": [13, 13, 13, 13, 13, 12, 27, 17, 18, 13, 15, 20],
        "divider": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        "link": [13, 13, 13, 13, 13, 5, 13, 1, 12, 14, 4, 1],
        "text large title": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        "text title": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        "text title 2": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        "text title 3": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        "text headline": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        "text subheadline": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        "text body": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        "text callout": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        // Bold: Apple's plain list ignores the setting here.
        "list": [0.5, 0.5, 0.5, 0.5, 0.5, 3.5, 0.5, 0.5, 1, 0.5, 1, 3],
        "list controls": [1, 1, 1, 1, 1, 2, 0.5, 1.5, 1.5, 1, 2, 3],
        "list icons": [1.5, 1.5, 1.5, 1.5, 1.5, 1.5, 1.5, 2, 2, 1.5, 2, 2],
        "list plain headers": [1, 1, 1, 1, 1, 40, 1, 1, 1, 1, 1, 1],
        "list plain": [1, 1, 1, 1, 1, 25, 1, 1, 1, 1, 1, 1],
        "text footnote": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        "text caption": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
        "text caption 2": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1],
    ]

    /// Where the size isn't compared: how far the slider's soft shadow counts as drawn is chance.
    static let otherSize: Set<String> = ["slider"]

    /// Looked at one by one on a 2x screen: the same picture with a line of text half a pixel away.
    static let atTwo: [String: Double] = ["label": 20.5, "page control": 25, "disclosure": 31, "unavailable": 40, "text field": 44]

    func testEveryControl() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("UIKit draws the Mac's controls here")
        #endif
        executionTimeAllowance = 1200          // about 500 pictures, 6 minutes on a busy M2
        let only = ProcessInfo.processInfo.environment["MC_LOOK"]
        ColorScheme.stepsTint = false          // the settings are traits of a view here: SwiftUI's own tint stays as it is
        defer { ColorScheme.stepsTint = true }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 360, height: 560)
        window.rootViewController = UIViewController()
        window.isHidden = false
        defer { window.isHidden = true }
        let root = window.rootViewController!.view!
        for (name, disables, draw) in Self.ours where only.map({ name.contains($0) }) ?? true {
            let drawn = Self.settings.filter { $0.enabled || disables }, limits = try XCTUnwrap(Self.budgets[name], name)
            XCTAssertEqual(limits.count, drawn.count, "\(name): a limit for each setting")
            for (s, budget) in zip(drawn, limits) {
                try autoreleasepool {
                    let box = UIView(frame: CGRect(x: 0, y: 0, width: 340, height: 560))
                    box.traitOverrides.userInterfaceStyle = .light
                    s.apply(&box.traitOverrides)
                    root.addSubview(box)
                    defer { box.removeFromSuperview() }
                    let area = CGRect(x: 0, y: 0, width: 340, height: 270)
                    let theirs = UIView(frame: area)
                    theirs.backgroundColor = .systemBackground
                    box.addSubview(theirs)
                    let control = try XCTUnwrap(NativeLook.control(name, enabled: s.enabled), name)
                    theirs.addSubview(control)
                    let view = try XCTUnwrap(ComposeView(frame: area.offsetBy(dx: 0, dy: 280)) {
                        Box(Modifier.fillMaxSize(), contentAlignment: .center) { draw(s.enabled) }
                    })
                    box.addSubview(view)
                    box.layoutIfNeeded()
                    // The settings must reach both, or the table says nothing.
                    for v in [control, view] as [UIView] {
                        XCTAssertEqual(v.traitCollection.userInterfaceStyle, s.name.hasPrefix("dark") ? .dark : .light, "\(name), \(s.name)")
                        XCTAssertEqual(v.traitCollection.accessibilityContrast == .high, s.name.hasSuffix("contrast"), "\(name), \(s.name)")
                        XCTAssertEqual(v.traitCollection.legibilityWeight == .bold, s.name == "bold", "\(name), \(s.name)")
                        XCTAssertEqual(v.traitCollection.layoutDirection == .rightToLeft, s.name == "right to left", "\(name), \(s.name)")
                    }
                    var size = control.tag == 1 ? CGSize(width: 260, height: control.sizeThatFits(CGSize(width: 260, height: 270)).height)
                                                : control.sizeThatFits(CGSize(width: 340, height: 270))
                    if size.height == 0 { size.height = control.bounds.height }
                    if name.hasPrefix("list") { size = area.size }
                    let k = window.screen.scale
                    let lead = ((area.width - size.width) / 2 * k).rounded() / k            // from the leading side, as ours
                    control.frame = CGRect(x: s.name == "right to left" ? area.width - size.width - lead : lead, y: ((area.height - size.height) / 2 * k).rounded() / k,
                                           width: size.width, height: size.height)
                    box.layoutIfNeeded()
                    RunLoop.main.run(until: Date().addingTimeInterval(0.03))
                    if name.hasPrefix("list"), let list = Self.scroller(in: control) {         // both start with their first header or row
                        let first = list.collectionViewLayout.layoutAttributesForElements(in: CGRect(x: 0, y: -100, width: 340, height: 400))?
                            .filter { $0.representedElementCategory != .decorationView && $0.frame.height > 0 }.map(\.frame.minY).min() ?? 0
                        list.contentInsetAdjustmentBehavior = .never
                        list.contentInset = UIEdgeInsets(top: -first, left: 0, bottom: 400, right: 0)
                        list.setContentOffset(CGPoint(x: 0, y: first), animated: false)
                        list.layoutIfNeeded()
                    }
                    let f = UIGraphicsImageRendererFormat(); f.scale = k; f.preferredRange = .standard; f.opaque = true
                    let native = UIGraphicsImageRenderer(size: area.size, format: f).image { _ in theirs.drawHierarchy(in: area, afterScreenUpdates: true) }
                    let mine = try XCTUnwrap(view.captureImage())
                    // The test places the system's control itself, so one pixel of the whole picture is its own rounding.
                    let theirsImage = try XCTUnwrap(native.cgImage)
                    var r = try Self.compare(mine, theirsImage, scale: k)
                    if r.differs > 1 {
                        for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)] where r.differs > 1 {
                            let moved = try Self.compare(mine, theirsImage, scale: k, shift: (dx, dy))
                            if moved.differs < r.differs { r = moved }
                        }
                    }
                    // Lines that wrap: Compose's text is as wide as it may be, SwiftUI's as its longest line. Only the letters are compared.
                    if name.hasPrefix("text "), !name.hasPrefix("text field"), abs(r.ours.minX - r.theirs.minX) > 1 {
                        let over = Int(((r.ours.minX - r.theirs.minX) * k).rounded())
                        for (dx, dy) in [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)] where r.differs > 1 {
                            let moved = try Self.compare(mine, theirsImage, scale: k, shift: (over + dx, dy))
                            if moved.differs < r.differs { r = moved }
                        }
                    }
                    // Without this a wide budget passes where neither draws (`differs` is then 100).
                    XCTAssertFalse(r.ours.isEmpty || r.theirs.isEmpty, "\(name), \(s.name): nothing drawn")
                    // A limit has to be wide where thin letters fall half a pixel elsewhere; the size may not differ all the same.
                    if !Self.otherSize.contains(name) {
                        XCTAssertEqual(r.ours.width, r.theirs.width, accuracy: 2, "\(name), \(s.name): width")
                        XCTAssertEqual(r.ours.height, r.theirs.height, accuracy: 2, "\(name), \(s.name): height")
                    }
                    // They were set on a 3x screen. On a 2x one half a pixel, where a text may round the other way, is more of it.
                    let limit = k < 3 ? max(budget * 1.5 + 10, Self.atTwo[name] ?? 0) : budget
                    print(String(format: "LOOK|%@|%@|%.1f|%.1f|%@|%@", name, s.name, r.differs, r.worst,
                                 Self.text(r.ours), Self.text(r.theirs)))
                    if let dir = ProcessInfo.processInfo.environment["MC_SHOTS"] {
                        try? r.picture.pngData()?.write(to: URL(fileURLWithPath: "\(dir)/\(name) - \(s.name).png"))
                    }
                    XCTAssertLessThanOrEqual(r.differs, limit, "\(name), \(s.name): see MC_SHOTS")
                }
            }
        }
    }
    static func scroller(in v: UIView) -> UICollectionView? {
        v as? UICollectionView ?? v.subviews.lazy.compactMap(scroller).first
    }
    static func text(_ r: CGRect) -> String { String(format: "%.1f×%.1f @%.1f,%.1f", r.width, r.height, r.minX, r.minY) }

    struct Result {
        /// Percent of the pixels that either draws and that differ by more than ΔE 4 (CIE76), and the 99th percentile ΔE.
        var differs, worst: Double
        /// Where each draws, points.
        var ours, theirs: CGRect
        var picture: UIImage
    }

    static func compare(_ a: CGImage, _ b: CGImage, scale: CGFloat, shift: (Int, Int) = (0, 0)) throws -> Result {
        let w = min(a.width, b.width), h = min(a.height, b.height)
        func pixels(_ i: CGImage, _ dx: Int = 0, _ dy: Int = 0) throws -> [UInt8] {
            var d = [UInt8](repeating: 0, count: w * h * 4)
            let c = try XCTUnwrap(CGContext(data: &d, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            c.interpolationQuality = .none
            // The edge a shift uncovers shows the picture unshifted (ground).
            if dx != 0 || dy != 0 { c.draw(i, in: CGRect(x: 0, y: h - i.height, width: i.width, height: i.height)) }
            c.draw(i, in: CGRect(x: dx, y: h - i.height + dy, width: i.width, height: i.height))
            return d
        }
        let p = try pixels(a), q = try pixels(b, shift.0, shift.1)
        let linear = (0..<256).map { v -> Double in let c = Double(v) / 255; return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        func lab(_ d: [UInt8], _ o: Int) -> SIMD3<Double> {
            let r = linear[Int(d[o])], g = linear[Int(d[o + 1])], b = linear[Int(d[o + 2])]
            func f(_ t: Double) -> Double { t > 0.008856 ? cbrt(t) : 7.787 * t + 16 / 116 }
            let x = f((0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047), y = f(0.2126 * r + 0.7152 * g + 0.0722 * b), z = f((0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883)
            return SIMD3(116 * y - 16, 500 * (x - y), 200 * (y - z))
        }
        func words(_ d: [UInt8], _ o: Int) -> UInt32 { UInt32(d[o]) | UInt32(d[o + 1]) << 8 | UInt32(d[o + 2]) << 16 }
        let groundA = words(p, 0), groundB = words(q, 0)   // most of the picture: skipped quickly
        var ink = 0, off: [Double] = []
        var diff = [UInt8](repeating: 255, count: w * h * 4)
        var boxes = [(w, h, -1, -1), (w, h, -1, -1)]
        // Runs of ground in both are skipped as a whole: most of the time went into looking at them pixel by pixel.
        let run = 32
        let rowA = [UInt8]((0..<run).flatMap { _ in p[0..<4] }), rowB = [UInt8]((0..<run).flatMap { _ in q[0..<4] })
        func isGround(_ o: Int, _ n: Int) -> Bool {
            p.withUnsafeBytes { memcmp($0.baseAddress! + o, rowA, n * 4) } == 0 && q.withUnsafeBytes { memcmp($0.baseAddress! + o, rowB, n * 4) } == 0
        }
        for y in 0..<h {
            for start in stride(from: 0, to: w, by: run) where !isGround((y * w + start) * 4, min(run, w - start)) {
              for x in start..<min(w, start + run) {
                let o = (y * w + x) * 4
                if words(p, o) == groundA && words(q, o) == groundB { continue }
                func drawn(_ d: [UInt8]) -> Bool { (0..<3).contains { abs(Int(d[o + $0]) - Int(d[$0])) > 3 } }
                let m = drawn(p), n = drawn(q)
                if m { let e = boxes[0]; boxes[0] = (min(e.0, x), min(e.1, y), max(e.2, x), max(e.3, y)) }
                if n { let e = boxes[1]; boxes[1] = (min(e.0, x), min(e.1, y), max(e.2, x), max(e.3, y)) }
                guard m || n else { continue }
                ink += 1
                var e = 0.0
                if p[o] != q[o] || p[o + 1] != q[o + 1] || p[o + 2] != q[o + 2] {
                    let v = lab(p, o) - lab(q, o); e = (v * v).sum().squareRoot()
                }
                off.append(e)
                let g = UInt8(max(0, 255 - e * 8)); diff[o + 1] = g; diff[o + 2] = g
              }
            }
        }
        func rect(_ e: (Int, Int, Int, Int)) -> CGRect {
            e.2 < 0 ? .zero : CGRect(x: CGFloat(e.0) / scale, y: CGFloat(e.1) / scale, width: CGFloat(e.2 - e.0 + 1) / scale, height: CGFloat(e.3 - e.1 + 1) / scale)
        }
        off.sort()
        func image(_ d: [UInt8]) -> UIImage {
            var d = d
            let c = CGContext(data: &d, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            return UIImage(cgImage: c.makeImage()!)
        }
        // Cropped to what either draws.
        let crop = CGRect(x: 0, y: 0, width: w, height: h).intersection(rect(boxes[0]).union(rect(boxes[1])).applying(.init(scaleX: scale, y: scale)).insetBy(dx: -8, dy: -8))
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let picture = UIGraphicsImageRenderer(size: CGSize(width: max(1, crop.width), height: max(1, crop.height * 3 + 8)), format: f).image { _ in
            for (i, d) in [p, q, diff].enumerated() {
                let c = image(d).cgImage!.cropping(to: crop)!
                UIImage(cgImage: c).draw(at: CGPoint(x: 0, y: CGFloat(i) * (crop.height + 4)))
            }
        }
        return Result(differs: ink == 0 ? 100 : Double(off.lazy.filter { $0 > 4 }.count) / Double(ink) * 100, worst: off.isEmpty ? 0 : off[Int(Double(off.count - 1) * 0.99)],
                      ours: rect(boxes[0]), theirs: rect(boxes[1]), picture: picture)
    }
}
#endif
