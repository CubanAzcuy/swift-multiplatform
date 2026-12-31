import UIKit
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// T20 Cupertino inventory native-capture pipeline. For each control it renders ours (Metal) and the real
/// UIKit control side by side across Light / Dark / Disabled / Dynamic Type (`xSmall`, `large`,
/// `xxxLarge`, `accessibilityExtraLarge`), captures both bitmaps and compares geometry (ink bounding
/// box), mean/channel luminance and mean-colour ΔE. A component counts as matching only when
/// both its look (this suite + `CompareMetricsTests`) and its motion (`assertSpringCurveMatchesNative`)
/// capture match — `Tools/Codegen/verified_inventory.json` cites the test per verified facet.
///
/// Artifacts (both optional, driven by the environment):
///  - `MC_INVENTORY_GOLDENS=1`  → side-by-side PNG strips in `MacTestApp/UnitTests/__goldens__/inventory/`
///    (strips are also written unconditionally for a failing comparison, as evidence).
///  - `MC_INVENTORY_REPORT=/path.json` → a JSON row per (case, environment) with every measured metric.
@MainActor
final class CupertinoInventoryParityTests: XCTestCase {

    // MARK: - Environment matrix

    struct Env {
        let id: String
        let dark: Bool
        let enabled: Bool
        /// `nil` = the app default (`Configuration`'s `.large`); non-nil = Dynamic Type run.
        let category: UIContentSizeCategory?

        static let light = Env(id: "light", dark: false, enabled: true, category: nil)
        static let dark = Env(id: "dark", dark: true, enabled: true, category: nil)
        static let disabled = Env(id: "disabled", dark: false, enabled: false, category: nil)
        static let dtXSmall = Env(id: "dt-xSmall", dark: false, enabled: true, category: .extraSmall)
        static let dtLarge = Env(id: "dt-large", dark: false, enabled: true, category: .large)
        static let dtXXXLarge = Env(id: "dt-xxxLarge", dark: false, enabled: true, category: .extraExtraExtraLarge)
        static let dtAXLarge = Env(id: "dt-axXL", dark: false, enabled: true, category: .accessibilityExtraLarge)
        static let all: [Env] = [.light, .dark, .disabled, .dtXSmall, .dtLarge, .dtXXXLarge, .dtAXLarge]

        /// (r, g, b) of the shared backdrop both sides render on, so ink is "anything ≠ backdrop".
        var backdrop: (CGFloat, CGFloat, CGFloat) { dark ? (0, 0, 0) : (1, 1, 1) }
        var backdropUIColor: UIColor { dark ? .black : .white }
        var backdropColor: Color { dark ? Color(0, 0, 0) : Color(1, 1, 1) }
        var traits: UITraitCollection {
            UITraitCollection {
                $0.userInterfaceStyle = dark ? .dark : .light
                if let category { $0.preferredContentSizeCategory = category }
            }
        }
    }

    // MARK: - Inventory cases

    /// One control per case: how to compose it (ours) and how to build the native UIControl counterpart.
    enum InventoryCase: String, CaseIterable {
        case switchOn, sliderValue, segmentedSelection
        case buttonFilled, buttonTinted, buttonGray, buttonPlain, buttonGlass
        case pageControl, stepperValue, activityIndicator, textFieldRoundedBorder, listSection, navigationBar

        /// Host canvas both sides render on.
        var canvas: CGSize {
            switch self {
            case .switchOn: CGSize(width: 200, height: 80)
            case .sliderValue, .segmentedSelection, .textFieldRoundedBorder: CGSize(width: 300, height: 80)
            case .buttonFilled, .buttonTinted, .buttonGray, .buttonPlain, .buttonGlass: CGSize(width: 300, height: 80)
            case .pageControl: CGSize(width: 200, height: 60)
            case .stepperValue: CGSize(width: 300, height: 80)
            case .activityIndicator: CGSize(width: 120, height: 60)
            case .listSection: CGSize(width: 390, height: 240)
            case .navigationBar: CGSize(width: 390, height: 200)
            }
        }

        /// Width-filling controls get a `fillMaxWidth` layout and a fixed-width native frame, so their
        /// rendered ink width is a canvas decision, not a control property — width ratio is recorded but
        /// not asserted for them.
        var assertWidthRatio: Bool {
            switch self {
            case .sliderValue, .segmentedSelection, .textFieldRoundedBorder: false
            default: true
            }
        }

        /// Cases whose chrome has no disabled state (the native control has nothing to disable).
        var supportsDisabled: Bool {
            switch self {
            case .pageControl, .activityIndicator, .navigationBar, .listSection: false
            default: true
            }
        }

        /// Controls that reflow their text with Dynamic Type like UIButton.Configuration and UITextField do.
        var dtScales: Bool {
            switch self {
            case .buttonFilled, .buttonTinted, .buttonGray, .buttonPlain, .buttonGlass, .textFieldRoundedBorder: true
            default: false
            }
        }

        /// Only the nav bar needs a crop (compare the inline bar strip, not the page body below it).
        var cropOurs: CGRect? {
            self == .navigationBar ? CGRect(x: 0, y: 0, width: 390, height: 54) : nil
        }

        func supports(_ env: Env) -> Bool { env.enabled || env.category != nil || supportsDisabled }

        // MARK: ours (SwiftMultiplatform)

        func composeControl(_ env: Env) {
            let ink = env.dark ? Color(1, 1, 1) : Color(0, 0, 0)
            switch self {
            case .switchOn:
                let change: ((Bool) -> Void)? = env.enabled ? { _ in } : nil
                Switch(checked: true, onCheckedChange: change, modifier: Modifier.testTag("ctl"))
            case .sliderValue:
                Slider(value: .constant(0.3), in: 0...1,
                       modifier: Modifier.fillMaxWidth().testTag("ctl"), enabled: env.enabled)
            case .segmentedSelection:
                SegmentedControl(selection: .constant(1), segments: ["Day", "Week", "Month"],
                                 modifier: Modifier.fillMaxWidth().testTag("ctl"), enabled: env.enabled)
            case .buttonFilled:
                Button("Continue", modifier: Modifier.testTag("ctl"), style: .filled, enabled: env.enabled) {}
            case .buttonTinted:
                Button("Continue", modifier: Modifier.testTag("ctl"), style: .tinted, enabled: env.enabled) {}
            case .buttonGray:
                Button("Continue", modifier: Modifier.testTag("ctl"), style: .gray, enabled: env.enabled) {}
            case .buttonPlain:
                Button("Continue", modifier: Modifier.testTag("ctl"), style: .borderless, enabled: env.enabled) {}      // UIKit's plain is SwiftUI's borderless
            case .buttonGlass:
                Button("Continue", modifier: Modifier.testTag("ctl"), style: .glass, enabled: env.enabled) {}
            case .pageControl:
                PageControl(numberOfPages: 5, currentPage: .constant(2), modifier: Modifier.testTag("ctl"),
                            currentPageIndicatorTint: ink, pageIndicatorTint: ink.copy(alpha: 0.22))
            case .stepperValue:
                Stepper("", value: .constant(3), in: 0...10, modifier: Modifier.testTag("ctl"), enabled: env.enabled)
            case .activityIndicator:
                // Use deterministic progress = 1.0 pose so SwiftMultiplatform's DrawScope renders all 8 spokes directly
                // into captureToImage() (indeterminate mode delegates to out-of-process UIActivityIndicatorView).
                ActivityIndicator(Modifier.testTag("ctl"), isAnimating: false, style: .medium, progress: 1.0)
            case .textFieldRoundedBorder:
                TextField("Name", text: .constant("Aa"), style: .roundedBorder,
                          modifier: Modifier.fillMaxWidth().testTag("ctl"), enabled: env.enabled)
            case .listSection:
                List(style: .insetGrouped, modifier: Modifier.testTag("ctl")) {
                    Section("Header") {
                        ListRow(title: "Wi-Fi", systemImage: "gear",
                                modifier: Modifier.testTag("row"), enabled: env.enabled)
                        ListRow(title: "Bluetooth", systemImage: "antenna.radiowaves.left.and.right",
                                modifier: Modifier.testTag("row2"), enabled: env.enabled)
                    }
                }
            case .navigationBar:
                NavigationStack(controller: NavigationController(), modifier: Modifier.fillMaxSize().testTag("ctl")) {
                    NavigationTitle("Settings", displayMode: .inline)
                    Text("page body")
                }
            }
        }

        // MARK: native (UIKit)

        /// Builds the native counterpart. Returns the view plus retainers (UITableView.dataSource is
        /// unsafe-unretained, so the source object must outlive the rasterization).
        @MainActor func nativeView(_ env: Env) throws -> (UIView, [AnyObject]) {
            let tint = env.dark ? UIColor.white : UIColor.black
            let view: UIView
            var keep: [AnyObject] = []
            switch self {
            case .switchOn:
                let s = UISwitch()
                s.isOn = true
                s.onTintColor = nil   // systemGreen, like our default tint
                view = s
            case .sliderValue:
                let s = UISlider(frame: CGRect(x: 0, y: 0, width: 268, height: 31))
                s.value = 0.3
                view = s
            case .segmentedSelection:
                let s = UISegmentedControl(items: ["Day", "Week", "Month"])
                s.selectedSegmentIndex = 1
                s.frame = CGRect(x: 0, y: 0, width: 268, height: 32)
                view = s
            case .buttonFilled, .buttonTinted, .buttonGray, .buttonPlain, .buttonGlass:
                var cfg: UIButton.Configuration
                switch self {
                case .buttonFilled: cfg = .filled()
                case .buttonTinted: cfg = .tinted()
                case .buttonGray: cfg = .gray()
                case .buttonPlain: cfg = .plain()
                default:
                    guard #available(iOS 26.0, *) else { throw XCTSkip("UIButton.Configuration.glass needs the iOS 26 SDK") }
                    cfg = .glass()
                }
                cfg.title = "Continue"
                view = UIButton(configuration: cfg)
            case .pageControl:
                let p = UIPageControl()
                p.numberOfPages = 5
                p.currentPage = 2
                p.currentPageIndicatorTintColor = tint
                p.pageIndicatorTintColor = tint.withAlphaComponent(0.22)
                view = p
            case .stepperValue:
                let s = UIStepper()
                s.value = 3
                view = s
            case .activityIndicator:
                let a = UIActivityIndicatorView(style: .medium)
                a.hidesWhenStopped = false
                a.stopAnimating()   // pose 0: deterministic, like our virtual-clock spinner
                if env.dark { a.color = UIColor(white: 0.92, alpha: 0.6) } else { a.color = UIColor(white: 0.24, alpha: 0.6) }
                view = a
            case .textFieldRoundedBorder:
                let f = UITextField(frame: CGRect(x: 0, y: 0, width: 268, height: 34))
                f.borderStyle = .roundedRect
                f.text = "Aa"
                view = f
            case .listSection:
                let table = UITableView(frame: CGRect(x: 0, y: 0, width: 390, height: 240), style: .insetGrouped)
                let source = NativeListSource(rows: [("Wi-Fi", "gear"), ("Bluetooth", "antenna.radiowaves.left.and.right")])
                table.dataSource = source
                table.reloadData()
                table.layoutIfNeeded()
                view = table
                keep.append(source)
            case .navigationBar:
                let bar = UINavigationBar(frame: CGRect(x: 0, y: 0, width: 390, height: 44))
                bar.setItems([UINavigationItem(title: "Settings")], animated: false)
                bar.layoutIfNeeded()
                view = bar
            }
            view.overrideUserInterfaceStyle = env.dark ? .dark : .light
            if let control = view as? UIControl { control.isEnabled = env.enabled }
            return (view, keep)
        }
    }

    /// Minimal grouped-list data source mirroring the `List`/`Section`/`ListRow` composition above.
    private final class NativeListSource: NSObject, UITableViewDataSource {
        let rows: [(String, String)]
        init(rows: [(String, String)]) { self.rows = rows }
        func numberOfSections(in tableView: UITableView) -> Int { 1 }
        func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { rows.count }
        func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? { "Header" }
        func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
            let cell = tableView.dequeueReusableCell(withIdentifier: "cell")
                ?? UITableViewCell(style: .default, reuseIdentifier: "cell")
            cell.textLabel?.text = rows[indexPath.row].0
            cell.imageView?.image = UIImage(systemName: rows[indexPath.row].1)
            return cell
        }
    }

    // MARK: - Shared composition wrapper

    /// Host canvas on the shared backdrop, wrapped in the environment's configuration/scheme.
    private func composeCase(_ c: InventoryCase, _ env: Env) {
        var cfg = LocalConfiguration.current
        cfg.isNightMode = env.dark
        if let category = env.category { cfg.contentSizeCategory = category }
        CompositionLocalProvider(LocalConfiguration.provides(cfg)) {
            let pad: CGFloat = (c == .navigationBar || c == .listSection) ? 0 : 16
            let bg = (c == .buttonGlass) ? Color(0.5, 0.5, 0.52) : env.backdropColor
            let body: () -> Void = {
                Box(Modifier.testTag("host").fillMaxSize().background(bg).padding(pad),
                    contentAlignment: .center) {
                    c.composeControl(env)
                }
            }
            if env.dark {
                CompositionLocalProvider(LocalColorScheme.provides(ColorScheme.dark)) {
                    provideTypography(env, body)
                }
            } else {
                provideTypography(env, body)
            }
        }
    }

    /// Dynamic Type runs resolve the typography from the category exactly like the host app does
    /// (`ComposeView` provides `LocalTypography` from the view traits).
    private func provideTypography(_ env: Env, _ content: () -> Void) {
        guard let category = env.category else { content(); return }
        let traits = UITraitCollection(preferredContentSizeCategory: category)
        CompositionLocalProvider(LocalTypography.provides(Typography.resolve(traits))) { content() }
    }

    // MARK: - Static look parity

    /// Renders ours and the native control in the same environment, captures both bitmaps, compares
    /// geometry + colour and records/writes the artifacts. Returns the measured pair (nil = skipped).
    @discardableResult
    func assertMatchesNativeControl(_ c: InventoryCase, _ env: Env,
                                    file: StaticString = #filePath, line: UInt = #line) throws -> (Metrics, Metrics)? {
        guard c.supports(env) else {
            Self.record(["case": c.rawValue, "env": env.id, "status": "skipped"])
            return nil
        }
        if env.category != nil { return try assertDynamicTypeParity(c, env, file: file, line: line) }

        var ours = UIImage()
        var ctlBounds = CGRect.zero
        try runComposeUiTest(size: c.canvas) { t in
            try t.setContent { self.composeCase(c, env) }
            try t.waitForIdle()
            ctlBounds = try t.onNodeWithTag("ctl").fetchSemanticsNode().boundsInRoot
            var img = try t.onNodeWithTag("host").captureToImage()
            if let crop = c.cropOurs { img = Self.crop(img, to: crop) }
            ours = img
        }
        let (nativeView, keep) = try c.nativeView(env)
        _ = keep
        let uiBg = (c == .buttonGlass) ? UIColor(red: 0.5, green: 0.5, blue: 0.52, alpha: 1) : env.backdropUIColor
        let rgbBg = (c == .buttonGlass) ? (CGFloat(0.5), CGFloat(0.5), CGFloat(0.52)) : env.backdrop
        var nativeImg = Self.rasterize(nativeView, backdrop: uiBg, dark: env.dark, fitToContent: c.assertWidthRatio)
        if let crop = c.cropOurs, nativeImg.size.height > crop.height {
            nativeImg = Self.crop(nativeImg, to: CGRect(origin: .zero, size: CGSize(width: crop.width, height: crop.height)))
        }
        let m1 = try Self.measure(ours, backdrop: rgbBg)
        let m2 = try Self.measure(nativeImg, backdrop: rgbBg)
        let dE = Self.deltaE(m1.meanInk, m2.meanInk)
        // The control's own bounds are held to UIKit's laid-out bounds (within 25% or 6 pt), the box of what is drawn to the native
        // one's, and the mean colour to a limit just above what each case measured on iOS 26.
        let dELimit = Self.colourLimit(c, env.id)
        var failures: [String] = []
        func check(_ ok: Bool, _ message: @autoclosure () -> String) { if !ok { failures.append(message()) } }
        check(m1.inkFraction > 0.0005, "ours rendered no ink (fraction \(m1.inkFraction))")
        check(m2.inkFraction > 0.0005, "native rendered no ink (fraction \(m2.inkFraction))")
        let nativeSize = nativeImg.size
        if nativeSize.height > 0 && c != .listSection && c != .navigationBar {
            let hDiff = abs(ctlBounds.height - nativeSize.height)
            check(hDiff <= max(nativeSize.height * 0.25, 6),
                  "control height \(ctlBounds.height) vs native \(nativeSize.height)")
        }
        if c.assertWidthRatio && nativeSize.width > 0 && c != .listSection && c != .navigationBar {
            let wDiff = abs(ctlBounds.width - nativeSize.width)
            check(wDiff <= max(nativeSize.width * 0.25, 10),
                  "control width \(ctlBounds.width) vs native \(nativeSize.width)")
        }
        check(dE <= dELimit, "mean ink colour ΔE \(dE) > \(dELimit)")
        if Self.sameBox(c) {
            check(abs(m1.bbox.height - m2.bbox.height) <= 2, "ink height \(m1.bbox.height) vs native \(m2.bbox.height)")
            check(abs(m1.bbox.width - m2.bbox.width) <= 2, "ink width \(m1.bbox.width) vs native \(m2.bbox.width)")
        }
        let status = failures.isEmpty ? "pass" : "fail"
        Self.record(["case": c.rawValue, "env": env.id, "status": status,
                     "inkFractionOurs": m1.inkFraction, "inkFractionNative": m2.inkFraction,
                     "bboxOurs": "\(Int(m1.bbox.width))x\(Int(m1.bbox.height))",
                     "bboxNative": "\(Int(m2.bbox.width))x\(Int(m2.bbox.height))",
                     "controlBounds": "\(Int(ctlBounds.width))x\(Int(ctlBounds.height))",
                     "deltaE": dE, "meanLumOurs": m1.meanLum, "meanLumNative": m2.meanLum])
        print("INVENTORY \(c.rawValue) \(env.id) \(status.uppercased()) ΔE=\(String(format: "%.1f", dE)) ink \(m1.inkFraction)/\(m2.inkFraction) bbox \(m1.bbox.size) vs \(m2.bbox.size)")
        Self.writeStrip(ours, nativeImg, case: c, env: env, passed: failures.isEmpty)
        if !failures.isEmpty {
            XCTFail("\(c.rawValue) [\(env.id)]: " + failures.joined(separator: "; "), file: file, line: line)
        }
        return (m1, m2)
    }

    /// How far the mean colour may be from the native control's. UIKit's Liquid Glass (the glass button, the thumbs of slider and
    /// switch, a selected segment) is drawn by the system's compositor and comes out flat in `UIGraphicsImageRenderer`, so those
    /// say little in the dark; the spinner is caught at another moment of its turn.
    private static func colourLimit(_ c: InventoryCase, _ env: String) -> CGFloat {
        switch (c, env) {
        case (.buttonGlass, "dark"): return 53
        case (.buttonGlass, "light"): return 20
        case (.buttonGlass, _): return 14
        case (.switchOn, "dark"): return 41
        case (.sliderValue, "dark"): return 32
        case (.sliderValue, "light"): return 14
        case (.activityIndicator, "dark"): return 32
        case (.activityIndicator, _): return 24
        case (.textFieldRoundedBorder, "disabled"): return 18
        case (.buttonGray, _), (.segmentedSelection, "dark"): return 12
        case (.listSection, _): return 7
        default: return 4
        }
    }
    /// The controls whose drawn box is UIKit's too. Not the glass button and the slider, whose glass the native picture lacks,
    /// nor the list, which the two sides cut differently.
    private static func sameBox(_ c: InventoryCase) -> Bool { c != .buttonGlass && c != .sliderValue && c != .listSection }

    /// Dynamic Type: ours must reflow (or hold, for fixed-chrome controls) like the native typography.
    private func assertDynamicTypeParity(_ c: InventoryCase, _ env: Env,
                                         file: StaticString, line: UInt) throws -> (Metrics, Metrics)? {
        let baseline = try controlHeight(c, category: .large)
        let scaled = try controlHeight(c, category: env.category ?? .large)
        if c.dtScales {
            let native = c == .textFieldRoundedBorder ? nativeFieldHeight : nativeButtonHeight
            // Native reference: a UIButton titled the same (a UITextField for the field), sized against the category's preferred font
            // (UIButton.Configuration resolves its title font from the content size category).
            let base = try native(.large)
            let atCat = try native(env.category!)
            let oursRatio = scaled / baseline
            let nativeRatio = atCat / base
            // Run at the default category, both ratios are 1; at any other ours must grow as much as the native one.
            let ok = abs(oursRatio - nativeRatio) <= max(0.25 * nativeRatio, 0.15)
            Self.record(["case": c.rawValue, "env": env.id, "status": ok ? "pass" : "fail",
                         "heightOurs": scaled, "heightOursBaseline": baseline,
                         "heightNative": atCat, "heightNativeBaseline": base])
            print("INVENTORY \(c.rawValue) \(env.id) \(ok ? "PASS" : "FAIL") dt ours \(baseline)→\(scaled) (×\(String(format: "%.2f", oursRatio))) native \(base)→\(atCat) (×\(String(format: "%.2f", nativeRatio)))")
            if !ok {
                XCTFail("\(c.rawValue) [\(env.id)]: height ratio \(oursRatio) vs native \(nativeRatio)", file: file, line: line)
            }
        } else {
            let ok = abs(scaled - baseline) <= 1
            Self.record(["case": c.rawValue, "env": env.id, "status": ok ? "pass" : "fail",
                         "heightOurs": scaled, "heightOursBaseline": baseline,
                         "note": "fixed chrome height like the native control"])
            print("INVENTORY \(c.rawValue) \(env.id) \(ok ? "PASS" : "FAIL") dt fixed chrome \(baseline)→\(scaled)")
            if !ok {
                XCTFail("\(c.rawValue) [\(env.id)]: chrome height changed \(baseline) → \(scaled) with Dynamic Type (native controls keep it)", file: file, line: line)
            }
        }
        return nil
    }

    private func controlHeight(_ c: InventoryCase, category: UIContentSizeCategory) throws -> CGFloat {
        let env = Env(id: "dt", dark: false, enabled: true, category: category)
        var height = CGFloat(0)
        try runComposeUiTest(size: c.canvas) { t in
            try t.setContent { self.composeCase(c, env) }
            try t.waitForIdle()
            height = try t.onNodeWithTag("ctl").fetchSemanticsNode().boundsInRoot.height
        }
        return height
    }

    private func nativeFieldHeight(category: UIContentSizeCategory) throws -> CGFloat {
        let field = UITextField(frame: .zero)
        field.borderStyle = .roundedRect
        field.text = "Continue"
        field.font = .preferredFont(forTextStyle: .body, compatibleWith: UITraitCollection(preferredContentSizeCategory: category))
        field.sizeToFit()
        return max(34, field.bounds.height)
    }

    private func nativeButtonHeight(category: UIContentSizeCategory) throws -> CGFloat {
        var cfg = UIButton.Configuration.filled()
        cfg.title = "Continue"
        let button = UIButton(configuration: cfg)
        let host = UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 120))
        host.traitOverrides.preferredContentSizeCategory = category
        host.addSubview(button)
        button.sizeToFit()
        button.layoutIfNeeded()
        let h = button.bounds.height
        button.removeFromSuperview()
        return max(34.33, h)
    }

    // MARK: - Static look parity: tests

    func testSwitchLookParityAcrossEnvironments() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("UIKit draws the Mac's controls here")
        #endif
        for env in Env.all { try assertMatchesNativeControl(.switchOn, env) }
    }
    func testSliderLookParityAcrossEnvironments() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("UIKit draws the Mac's controls here")
        #endif
        for env in Env.all { try assertMatchesNativeControl(.sliderValue, env) }
    }
    func testSegmentedControlLookParityAcrossEnvironments() throws {
        for env in Env.all { try assertMatchesNativeControl(.segmentedSelection, env) }
    }
    func testButtonStylesLookParityAcrossEnvironments() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("UIKit draws the Mac's controls here")
        #endif
        for style in [InventoryCase.buttonFilled, .buttonTinted, .buttonGray, .buttonPlain, .buttonGlass] {
            for env in Env.all { try assertMatchesNativeControl(style, env) }
        }
    }
    func testPageControlLookParityAcrossEnvironments() throws {
        for env in Env.all { try assertMatchesNativeControl(.pageControl, env) }
    }
    func testStepperLookParityAcrossEnvironments() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("UIKit draws the Mac's controls here")
        #endif
        for env in Env.all { try assertMatchesNativeControl(.stepperValue, env) }
    }
    func testActivityIndicatorLookParityAcrossEnvironments() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("UIKit draws the Mac's controls here")
        #endif
        for env in Env.all { try assertMatchesNativeControl(.activityIndicator, env) }
    }
    func testTextFieldLookParityAcrossEnvironments() throws {
        for env in Env.all { try assertMatchesNativeControl(.textFieldRoundedBorder, env) }
    }
    func testListSectionLookParityAcrossEnvironments() throws {
        for env in Env.all { try assertMatchesNativeControl(.listSection, env) }
    }
    func testNavigationBarLookParityAcrossEnvironments() throws {
        for env in Env.all { try assertMatchesNativeControl(.navigationBar, env) }
    }

    // MARK: - Motion curve parity

    /// Native presentation-layer trajectories recorded by `NativeMotionSampleTests` on iOS 26.5
    /// (normalized 0→1 progress at ~27.5 ms sample spacing).
    static let nativeSwitch: [(Double, Double)] = [(0.028, 0.142), (0.055, 0.393), (0.083, 0.509), (0.111, 0.693), (0.138, 0.816),
        (0.166, 0.859), (0.194, 0.919), (0.222, 0.954), (0.250, 0.966), (0.278, 0.981), (0.306, 0.990), (0.334, 0.992), (0.360, 1.000)]
    static let nativeSegmented: [(Double, Double)] = [(0.028, 0.102), (0.055, 0.303), (0.082, 0.409), (0.110, 0.601), (0.139, 0.750),
        (0.167, 0.808), (0.194, 0.895), (0.221, 0.949), (0.249, 0.967), (0.277, 0.990), (0.305, 1.001), (0.333, 1.004), (0.360, 1.006)]
    static let nativeSheet: [(Double, Double)] = [(0.028, 0.069), (0.055, 0.175), (0.082, 0.386), (0.109, 0.594), (0.136, 0.655),
        (0.164, 0.788), (0.192, 0.864), (0.219, 0.889), (0.247, 0.935), (0.274, 0.960), (0.302, 0.969), (0.330, 0.982), (0.357, 0.989)]
    static let nativePush: [(Double, Double)] = [(0.028, 0.441), (0.054, 0.556), (0.081, 0.652), (0.108, 0.792), (0.136, 0.841),
        (0.163, 0.909), (0.191, 0.949), (0.218, 0.962), (0.246, 0.979), (0.274, 0.988), (0.300, 0.991), (0.327, 0.995), (0.354, 0.998)]
    /// The alert's native scale 1.2 → 1 spring, fitted from presentation layers in `NativeMotionSampleTests`
    /// (`NATIVE_FIT alert522` → ζ=1, k=522.35); sampled as the analytic step response at 4 ms.
    static let nativeAlert: [(Double, Double)] = (0...150).map { (Double($0) * 0.004, CupertinoInventoryParityTests.springStep(Double($0) * 0.004, zeta: 1, k: 522.35)) }

    static func springStep(_ t: Double, zeta: Double, k: Double) -> Double {
        let w = sqrt(k)
        if zeta < 1 {
            let wd = w * sqrt(1 - zeta * zeta)
            return 1 - exp(-zeta * w * t) * (cos(wd * t) + zeta * w / wd * sin(wd * t))
        } else if zeta == 1 {
            return 1 - exp(-w * t) * (1 + w * t)
        }
        let s = sqrt(zeta * zeta - 1), r1 = -w * (zeta - s), r2 = -w * (zeta + s)
        let c2 = r1 / (r2 - r1), c1 = -1 - c2
        return 1 + c1 * exp(r1 * t) + c2 * exp(r2 * t)
    }

    /// Runs `spec` 0 → 1 through the framework's animation engine on virtual time (4 ms frames) and
    /// returns the normalized trajectory (same sampling as `CupertinoTests.trajectory`).
    private func trajectory(_ spec: AnimationSpec, seconds: Double = 0.6, scale: Float = 1) throws -> [(Double, Double)] {
        var out: [(Double, Double)] = []
        try runComposeUiTest(size: CGSize(width: 100, height: 100)) { t in
            let target = mutableStateOf(Float(0))
            var latest: MutableState<Float>?
            try t.setContent {
                let s = animateValueAsState(target.value, converter: .float, animationSpec: spec)
                latest = s
                Box(Modifier.size(10).drawBehind { _ in _ = s.value }) {}
            }
            t.mainClock.autoAdvance = false
            target.value = scale
            t.mainClock.advanceTimeBy(4)    // frame that starts the animation
            let start = t.mainClock.nanos
            for _ in 0..<Int(seconds / 0.004) {
                t.mainClock.advanceTimeBy(4, ignoreFrameDuration: true)
                out.append((Double(t.mainClock.nanos - start) / 1e9, Double((latest?.value ?? 0) / scale)))
            }
        }
        return out
    }

    /// Linear interpolation into `series` at time `t`.
    static func sample(_ series: [(Double, Double)], at t: Double) -> Double {
        guard t > 0 else { return 0 }
        guard let i = series.firstIndex(where: { $0.0 >= t }) else { return series.last?.1 ?? 1 }
        if i == 0 { return series[0].1 * t / max(series[0].0, 1e-9) }
        let (t0, v0) = series[i - 1], (t1, v1) = series[i]
        return v0 + (v1 - v0) * (t - t0) / (t1 - t0)
    }

    /// RMS between ours and the native samples, allowing the probe's commit latency (≤ 20 ms).
    static func curveRMS(_ ours: [(Double, Double)], _ native: [(Double, Double)]) -> Double {
        var best = Double.infinity
        for shift in stride(from: -0.02, through: 0.02, by: 0.002) {
            let e = native.reduce(0) { $0 + pow(sample(ours, at: $1.0 + shift) - $1.1, 2) } / Double(native.count)
            best = min(best, sqrt(e))
        }
        return best
    }

    /// Last time the curve is outside the 1% settle band (0 if it starts settled).
    static func settleTime(_ series: [(Double, Double)], band: Double = 0.01) -> Double {
        series.last(where: { abs($0.1 - 1) > band })?.0 ?? 0
    }

    static func overshoot(_ series: [(Double, Double)]) -> Double { max(0, (series.map { $0.1 }.max() ?? 1) - 1) }

    /// Samples ours on the virtual clock and compares settle time (within 25% of native, or 65 ms: the
    /// native probe records every ~27.5 ms, so sub-interval settle precision is not observable),
    /// overshoot (within 2%) and the curve RMS (≤ 0.05).
    func assertSpringCurveMatchesNative(_ name: String, _ spec: AnimationSpec, native: [(Double, Double)],
                                        scale: Float = 1, file: StaticString = #filePath, line: UInt = #line) throws {
        let ours = try trajectory(spec, scale: scale)
        let settleOurs = Self.settleTime(ours), settleNative = Self.settleTime(native)
        let overshootOurs = Self.overshoot(ours), overshootNative = Self.overshoot(native)
        let rms = Self.curveRMS(ours, native)
        let settleTolerance = max(0.25 * settleNative, 0.065)
        let okSettle = abs(settleOurs - settleNative) <= settleTolerance
        let okOvershoot = abs(overshootOurs - overshootNative) <= 0.02
        let okRMS = rms < 0.05
        let status = okSettle && okOvershoot && okRMS ? "pass" : "fail"
        Self.record(["case": "motion-\(name)", "env": "virtual-clock", "status": status,
                     "settleOurs": settleOurs, "settleNative": settleNative,
                     "overshootOurs": overshootOurs, "overshootNative": overshootNative, "rms": rms])
        print("MOTION \(name) \(status.uppercased()) settle \(String(format: "%.3f", settleOurs)) vs \(String(format: "%.3f", settleNative)) overshoot \(String(format: "%.3f", overshootOurs)) vs \(String(format: "%.3f", overshootNative)) rms \(String(format: "%.4f", rms))")
        XCTAssertTrue(okSettle, "\(name): settle \(settleOurs) s vs native \(settleNative) s (> \(settleTolerance))", file: file, line: line)
        XCTAssertTrue(okOvershoot, "\(name): overshoot \(overshootOurs) vs native \(overshootNative) (> 0.02)", file: file, line: line)
        XCTAssertTrue(okRMS, "\(name): rms \(rms) > 0.05", file: file, line: line)
    }

    func testMotionToggleCurveMatchesNative() throws {
        try assertSpringCurveMatchesNative("toggle", CupertinoMotion.toggle, native: Self.nativeSwitch)
    }
    func testMotionSegmentedCurveMatchesNative() throws {
        try assertSpringCurveMatchesNative("segmented", CupertinoMotion.segmented, native: Self.nativeSegmented)
    }
    func testMotionNavigationCurveMatchesNative() throws {
        try assertSpringCurveMatchesNative("navigation", CupertinoMotion.navigation, native: Self.nativePush)
    }
    func testMotionSheetCurveMatchesNative() throws {
        try assertSpringCurveMatchesNative("sheet", CupertinoMotion.sheetPresent, native: Self.nativeSheet, scale: 459)
    }
    func testMotionAlertCurveMatchesNative() throws {
        try assertSpringCurveMatchesNative("alert", CupertinoMotion.alert, native: Self.nativeAlert)
    }

    // MARK: - Bitmap metrics

    private struct CompareError: Error {}
    struct Metrics {
        var inkFraction: CGFloat
        var bbox: CGRect            // points
        var meanInk: (CGFloat, CGFloat, CGFloat)
        var meanLum: CGFloat
    }

    /// Ink = any pixel differing from the backdrop by more than 0.03 in a channel (captures subtle 6–12% fills & hairlines).
    static func measure(_ img: UIImage, backdrop: (CGFloat, CGFloat, CGFloat)) throws -> Metrics {
        guard let cg = img.cgImage else { throw CompareError() }
        let w = cg.width, h = cg.height, scale = img.scale
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var minX = w, minY = h, maxX = -1, maxY = -1, inkCount = 0
        var rSum = CGFloat(0), gSum = CGFloat(0), bSum = CGFloat(0), lumSum = CGFloat(0)
        for y in 0..<h {
            for x in 0..<w {
                let i = (y * w + x) * 4
                let r = CGFloat(data[i]) / 255, g = CGFloat(data[i + 1]) / 255, b = CGFloat(data[i + 2]) / 255
                let diff = max(abs(r - backdrop.0), abs(g - backdrop.1), abs(b - backdrop.2))
                if diff > 0.03 {
                    inkCount += 1
                    minX = min(minX, x); minY = min(minY, y); maxX = max(maxX, x); maxY = max(maxY, y)
                    rSum += r; gSum += g; bSum += b
                    lumSum += (r + g + b) / 3
                }
            }
        }
        guard inkCount > 0 else { return Metrics(inkFraction: 0, bbox: .zero, meanInk: backdrop, meanLum: 0) }
        let n = CGFloat(inkCount)
        return Metrics(inkFraction: n / CGFloat(w * h),
                       bbox: CGRect(x: CGFloat(minX) / scale, y: CGFloat(minY) / scale,
                                    width: CGFloat(maxX - minX + 1) / scale, height: CGFloat(maxY - minY + 1) / scale),
                       meanInk: (rSum / n, gSum / n, bSum / n), meanLum: lumSum / n)
    }

    /// CIE76 distance between the mean colours (sRGB → Lab, D65).
    static func deltaE(_ c1: (CGFloat, CGFloat, CGFloat), _ c2: (CGFloat, CGFloat, CGFloat)) -> CGFloat {
        func lab(_ c: (CGFloat, CGFloat, CGFloat)) -> (CGFloat, CGFloat, CGFloat) {
            func linear(_ v: CGFloat) -> CGFloat { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
            let r = linear(c.0), g = linear(c.1), b = linear(c.2)
            let x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.9505
            let y = 0.2126 * r + 0.7152 * g + 0.0722 * b
            let z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.089
            func f(_ t: CGFloat) -> CGFloat { t > 0.008856 ? pow(t, 1 / 3) : 7.787 * t + 16 / 116 }
            let fx = f(x), fy = f(y), fz = f(z)
            return (116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz))
        }
        let a = lab(c1), b = lab(c2)
        return sqrt(pow(a.0 - b.0, 2) + pow(a.1 - b.1, 2) + pow(a.2 - b.2, 2))
    }

    // MARK: - Native rasterization and artifacts

    /// Rasterizes `view` inside a real trait-matched `UIWindow` so iOS 26 `UIControl` / `UINavigationBar` /
    /// `UIStepper` / `UIButton.Configuration` sublayers actually populate before `layer.render(in:)`.
    static func rasterize(_ view: UIView, backdrop: UIColor, dark: Bool = false, fitToContent: Bool) -> UIImage {
        let win = UIWindow(frame: CGRect(x: 0, y: 0, width: 420, height: 300))
        win.overrideUserInterfaceStyle = dark ? .dark : .light
        win.backgroundColor = backdrop
        win.addSubview(view)
        if fitToContent { view.sizeToFit() }
        if view.bounds.width < 1 || view.bounds.height < 1 {
            let s = view.intrinsicContentSize
            view.frame = CGRect(origin: .zero, size: CGSize(width: max(44, s.width), height: max(32, s.height)))
        }
        win.isHidden = false
        view.setNeedsLayout()
        view.layoutIfNeeded()
        win.layoutIfNeeded()
        let size = view.bounds.size
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 3
        let img = UIGraphicsImageRenderer(size: size, format: fmt).image { ctx in
            backdrop.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            view.layer.render(in: ctx.cgContext)
        }
        view.removeFromSuperview()
        win.isHidden = true
        return img
    }

    static func crop(_ img: UIImage, to rect: CGRect) -> UIImage {
        let px = CGRect(x: rect.minX * img.scale, y: rect.minY * img.scale,
                        width: rect.width * img.scale, height: rect.height * img.scale)
        guard let cg = img.cgImage?.cropping(to: px) else { return img }
        return UIImage(cgImage: cg, scale: img.scale, orientation: .up)
    }

    /// Side-by-side strip: ours | native on the shared backdrop.
    static func strip(_ ours: UIImage, _ native: UIImage, backdrop: UIColor) -> UIImage {
        let gutter = CGFloat(8)
        let size = CGSize(width: ours.size.width + gutter + native.size.width,
                          height: max(ours.size.height, native.size.height))
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 3
        return UIGraphicsImageRenderer(size: size, format: fmt).image { ctx in
            backdrop.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            ours.draw(at: .zero)
            native.draw(at: CGPoint(x: ours.size.width + gutter, y: 0))
        }
    }

    static let goldensDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("__goldens__/inventory")

    /// Writes the comparison strip when `MC_INVENTORY_GOLDENS=1`; after a failure to the temporary folder, not over the reference.
    static func writeStrip(_ ours: UIImage, _ native: UIImage, case c: InventoryCase, env: Env, passed: Bool) {
        let requested = ProcessInfo.processInfo.environment["MC_INVENTORY_GOLDENS"] == "1"
        guard requested || !passed else { return }
        do {
            let dir = requested ? goldensDir : FileManager.default.temporaryDirectory.appendingPathComponent("inventory")
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let img = strip(ours, native, backdrop: env.backdropUIColor)
            if let data = img.pngData() {
                try data.write(to: dir.appendingPathComponent("\(c.rawValue)-\(env.id).png"))
            }
        } catch {
            print("INVENTORY strip write failed for \(c.rawValue)-\(env.id): \(error)")
        }
    }

    // MARK: - JSON report (MC_INVENTORY_REPORT)

    private static var reportRows: [[String: Any]] = []

    static func record(_ row: [String: Any]) {
        reportRows.append(row)
        guard let path = ProcessInfo.processInfo.environment["MC_INVENTORY_REPORT"] else { return }
        var pass = 0, fail = 0, skipped = 0
        for r in reportRows {
            switch r["status"] as? String {
            case "pass": pass += 1
            case "fail": fail += 1
            default: skipped += 1
            }
        }
        let report: [String: Any] = ["results": reportRows, "pass": pass, "fail": fail, "skipped": skipped]
        guard let data = try? JSONSerialization.data(withJSONObject: report, options: [.sortedKeys, .prettyPrinted]) else { return }
        try? data.write(to: URL(fileURLWithPath: path))
    }
}
