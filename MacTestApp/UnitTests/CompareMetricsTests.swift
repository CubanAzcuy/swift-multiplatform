import XCTest
import UIKit
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformLab

/// T06 component metrics parity, against the iOS 26.5 simulator measurements (NativeMetricsProbeTests):
/// Button heights/weights, UIStepper's hugging 94×32 control, UIPageControl's 7.5 pt dots at a 17.67 pt
/// pitch and the 34 pt rounded-rect text field.
@MainActor
final class CompareMetricsTests: XCTestCase {

    // MARK: - Helpers

    private struct Bitmap { let data: [UInt8]; let w: Int, h: Int; let scale: CGFloat }
    private struct TestError: Error {}

    /// The node's rendered pixels as one RGBA buffer (premultiplied, device pixels).
    private func bitmap(_ img: UIImage) throws -> Bitmap {
        guard let cg = img.cgImage else { throw TestError() }
        let w = cg.width, h = cg.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        return Bitmap(data: data, w: w, h: h, scale: img.scale)
    }

    private func lum(_ b: Bitmap, _ x: Int, _ y: Int) -> CGFloat {
        let i = (y * b.w + x) * 4
        return (CGFloat(b.data[i]) + CGFloat(b.data[i + 1]) + CGFloat(b.data[i + 2])) / 3 / 255
    }

    /// Rasterizes `view` over a solid white backdrop so dark ink runs are read cleanly.
    private func rasterize(_ view: UIView) -> UIImage {
        view.sizeToFit()
        let size = view.frame.size
        let fmt = UIGraphicsImageRendererFormat(); fmt.scale = 3
        return UIGraphicsImageRenderer(size: size, format: fmt).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            view.layer.render(in: ctx.cgContext)
        }
    }

    /// The horizontal ink runs (dots) along the row with the most ink: centers and widths in points.
    private func dots(_ img: UIImage, inkThreshold: CGFloat = 0.9) throws -> (centers: [CGFloat], diameters: [CGFloat]) {
        let b = try bitmap(img)
        // Row with the most dark pixels = through the dot centers.
        var bestRow = 0, best = 0
        for y in 0..<b.h {
            var n = 0
            for x in 0..<b.w where lum(b, x, y) < inkThreshold { n += 1 }
            if n > best { best = n; bestRow = y }
        }
        var runs: [(sum: CGFloat, n: Int, from: Int, to: Int)] = []
        var start = -1
        for x in 0...b.w {
            let ink = x < b.w && lum(b, x, bestRow) < inkThreshold
            if ink && start < 0 { start = x }
            if !ink && start >= 0 {
                var sum: CGFloat = 0, n = 0
                for i in start..<x { sum += CGFloat(i) + 0.5; n += 1 }
                runs.append((sum / CGFloat(n), n, start, x)); start = -1
            }
        }
        XCTAssertGreaterThanOrEqual(runs.count, 3, "expected dots, found \(runs.count) runs")
        let centers = runs.map { $0.sum / CGFloat(b.scale) }
        let diameters = runs.map { CGFloat($0.n) / CGFloat(b.scale) }
        return (centers, diameters)
    }

    /// Ink (non-white pixel) area of an image — a proxy for label stroke weight.
    private func inkArea(_ img: UIImage) throws -> Int {
        let b = try bitmap(img)
        var n = 0
        for y in 0..<b.h { for x in 0..<b.w where lum(b, x, y) < 0.85 { n += 1 } }
        return n
    }

    // MARK: - 1. Button: height vs UIButton(configuration: .filled()), weight regular / cancel semibold

    func testFilledButtonHeightMatchesNative() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("UIKit draws the Mac's controls here")
        #endif
        try runComposeUiTest(size: CGSize(width: 240, height: 200)) { t in
            try t.setContent {
                Column(Modifier.background(Color(1, 1, 1)), spacing: 12, horizontalAlignment: .start) {
                    Button("Continue", modifier: Modifier.testTag("continue")) {}
                    Button("Cancel", modifier: Modifier.testTag("cancel"), role: .cancel) {}
                }
            }
            let ours = try t.onNodeWithTag("continue").fetchSemanticsNode().boundsInRoot
            var cfg = UIButton.Configuration.filled()
            cfg.title = "Continue"
            let native = UIButton(configuration: cfg)
            let nativeHeight = native.intrinsicContentSize.height
            XCTAssertEqual(ours.height, nativeHeight, accuracy: 0.5,
                           "our filled button is \(ours.height) pt, UIKit .filled() is \(nativeHeight) pt")
            // And the cancel button is the same height as the plain one.
            let cancel = try t.onNodeWithTag("cancel").fetchSemanticsNode().boundsInRoot
            XCTAssertEqual(cancel.height, ours.height, accuracy: 0.5)
        }
    }

    func testButtonLabelWeightMatchesUIKit() throws {
        // Same title, no decoration: cancel renders semibold, the default renders regular. Same text, so
        // the semibold label must lay down visibly more ink than the regular one.
        try runComposeUiTest(size: CGSize(width: 240, height: 200)) { t in
            try t.setContent {
                Column(Modifier.background(Color(1, 1, 1)), spacing: 12, horizontalAlignment: .start) {
                    Button("Cancel", modifier: Modifier.testTag("regular"), style: .plain) {}
                    Button("Cancel", modifier: Modifier.testTag("semibold"), style: .plain, role: .cancel) {}
                }
            }
            let regular = try inkArea(t.onNodeWithTag("regular").captureToImage())
            let semibold = try inkArea(t.onNodeWithTag("semibold").captureToImage())
            XCTAssertGreaterThan(regular, 0, "no label ink at all")
            XCTAssertGreaterThan(CGFloat(semibold), CGFloat(regular) * 1.02,
                                 "cancel must be semibold: \(semibold) px vs regular \(regular) px")
        }
    }

    // MARK: - 2. Stepper: empty title hugs 94×32, labeled fills the row

    func testEmptyTitleStepperHugsControlSize() throws {
        let count = mutableStateOf(3)
        try runComposeUiTest(size: CGSize(width: 300, height: 160)) { t in
            try t.setContent {
                Column(Modifier.fillMaxWidth().background(Color(1, 1, 1)), spacing: 12, horizontalAlignment: .start) {
                    Stepper("", value: count, in: 0...10, modifier: Modifier.testTag("empty"))
                    Stepper("Quantity", value: count, in: 0...10, modifier: Modifier.testTag("labeled"))
                }
            }
            let empty = try t.onNodeWithTag("empty").fetchSemanticsNode().boundsInRoot
            XCTAssertEqual(empty.width, 94, accuracy: 1, "empty title must hug UIStepper's 94 pt intrinsic width")
            XCTAssertEqual(empty.height, 32, accuracy: 1)
            let labeled = try t.onNodeWithTag("labeled").fetchSemanticsNode().boundsInRoot
            XCTAssertEqual(labeled.width, 300, accuracy: 1, "labeled stepper fills the row")
            XCTAssertEqual(labeled.height, 32, accuracy: 1)
        }
    }

    // MARK: - 3. PageControl: 108.33 × 25.67 bounds, 7.5 pt dots at a 17.67 pt pitch

    func testPageControlMatchesNativeDots() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("UIKit draws the Mac's controls here")
        #endif
        let page = mutableStateOf(2)
        var nativeImage = UIImage()
        try runComposeUiTest(size: CGSize(width: 200, height: 60)) { t in
            try t.setContent {
                Box(Modifier.background(Color(1, 1, 1)).testTag("host")) {
                    PageControl(numberOfPages: 5, currentPage: page, modifier: Modifier.testTag("dots"),
                                currentPageIndicatorTint: Color(0, 0, 0),
                                pageIndicatorTint: Color(0, 0, 0).copy(alpha: 0.22))
                }
            }
            let control = try t.onNodeWithTag("dots").fetchSemanticsNode().boundsInRoot
            // UIKit's own page control, rasterized at 1 pt = 1 px.
            let native = UIPageControl()
            native.numberOfPages = 5
            native.currentPage = 2
            native.currentPageIndicatorTintColor = .black
            native.pageIndicatorTintColor = UIColor.black.withAlphaComponent(0.22)
            nativeImage = rasterize(native)

            // Bounds vs the measured NATIVE_SIZE pageControl (108.33, 25.67).
            XCTAssertEqual(control.width, 108.33, accuracy: 0.5)
            XCTAssertEqual(control.height, 25.67, accuracy: 0.5)

            let nativeDots = try dots(nativeImage)
            let ours = try dots(t.onNodeWithTag("host").captureToImage())
            XCTAssertEqual(ours.centers.count, nativeDots.centers.count, "dot count")
            XCTAssertEqual(ours.centers.count, 5)
            // Center-to-center pitch and dot diameter, within 1 px of the native rasterization.
            for i in 1..<min(ours.centers.count, nativeDots.centers.count) {
                let ourPitch = ours.centers[i] - ours.centers[i - 1]
                let nativePitch = nativeDots.centers[i] - nativeDots.centers[i - 1]
                XCTAssertEqual(ourPitch, nativePitch, accuracy: 1, "dot pitch dot \(i)")
            }
            for i in 0..<min(ours.diameters.count, nativeDots.diameters.count) {
                XCTAssertEqual(ours.diameters[i], nativeDots.diameters[i], accuracy: 1, "dot \(i) diameter")
                XCTAssertLessThan(ours.diameters[i], 9.0, "dots must not be full-bleed 9.67 pt slots")
            }
        }
    }

    // MARK: - 4. TextField .roundedBorder: 34 pt like UITextField(roundedRect)

    func testRoundedBorderTextFieldHeight() throws {
        #if targetEnvironment(macCatalyst)
        throw XCTSkip("UIKit draws the Mac's controls here")
        #endif
        let text = mutableStateOf("")
        try runComposeUiTest(size: CGSize(width: 300, height: 120)) { t in
            try t.setContent {
                Column(Modifier.fillMaxWidth().background(Color(1, 1, 1))) {
                    TextField("Name", text: text, style: .roundedBorder, modifier: Modifier.testTag("field"))
                }
            }
            let ours = try t.onNodeWithTag("field").fetchSemanticsNode().boundsInRoot
            XCTAssertEqual(ours.height, 34, accuracy: 0.5, "roundedBorder text field must be 34 pt tall")
            let native = UITextField(frame: .zero)
            native.borderStyle = .roundedRect
            XCTAssertEqual(ours.height, native.intrinsicContentSize.height, accuracy: 0.5,
                           "ours \(ours.height) vs UITextField \(native.intrinsicContentSize.height)")
        }
    }

    /// Writes pictures to look at, and checks nothing: only on request.
    func testCaptureBoardVisualEvidence() throws {
        guard let dir = ProcessInfo.processInfo.environment["MC_SHOTS"] else { throw XCTSkip("pictures only on request (MC_SHOTS)") }
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let count = mutableStateOf(3)
        let page = mutableStateOf(2)
        let txtDark = mutableStateOf("Hello iOS 26")
        let txtLight = mutableStateOf("Dynamic Type SF Pro")

        try runComposeUiTest(size: CGSize(width: 440, height: 300)) { t in
            try t.setContent {
                CompositionLocalProvider(LocalColorScheme.provides(.dark)) {
                    Column(Modifier.testTag("shot_dark").fillMaxSize().background(Color(0.08, 0.09, 0.14)).padding(20), spacing: 14) {
                        Text("Liquid Glass & Controls (Dark)", style: LocalTypography.current.headline, color: .white)
                        Row(spacing: 12, verticalAlignment: .center) {
                            Button("Glass", style: .glass) {}
                            Button("Prominent", style: .glassProminent) {}
                            Button("Continue", style: .filled) {}
                        }
                        Row(spacing: 16, verticalAlignment: .center) {
                            Switch(checked: true, onCheckedChange: { _ in })
                            Stepper("", value: count, in: 0...10)
                            ActivityIndicator()
                        }
                        PageControl(numberOfPages: 5, currentPage: page)
                        TextField("Rounded border", text: txtDark, style: .roundedBorder)
                    }
                }
            }
            try t.waitForIdle()
            let img = try t.onNodeWithTag("shot_dark").captureToImage()
            if let data = img.pngData() {
                try data.write(to: URL(fileURLWithPath: "\(dir)/dark_controls_glass.png"))
            }
        }

        try runComposeUiTest(size: CGSize(width: 440, height: 300)) { t in
            try t.setContent {
                CompositionLocalProvider(LocalColorScheme.provides(.light)) {
                    Column(Modifier.testTag("shot_light").fillMaxSize().background(Color(0.95, 0.95, 0.97)).padding(20), spacing: 14) {
                        Text("Compare Metrics & Typography (Light)", style: LocalTypography.current.headline)
                        Row(spacing: 12, verticalAlignment: .center) {
                            Button("Glass", style: .glass) {}
                            Button("Prominent", style: .glassProminent) {}
                            Button("Continue", style: .filled) {}
                        }
                        Row(spacing: 16, verticalAlignment: .center) {
                            Switch(checked: true, onCheckedChange: { _ in })
                            Stepper("", value: count, in: 0...10)
                            ActivityIndicator()
                        }
                        PageControl(numberOfPages: 5, currentPage: page)
                        TextField("Rounded border", text: txtLight, style: .roundedBorder)
                    }
                }
            }
            try t.waitForIdle()
            let img = try t.onNodeWithTag("shot_light").captureToImage()
            if let data = img.pngData() {
                try data.write(to: URL(fileURLWithPath: "\(dir)/light_controls_metrics.png"))
            }
        }

        // Capture iOS 26 Settings 1:1 (Dark & Light) + Segmented / Slider / Disabled Switch + NavBar
        let sliderVal = mutableStateOf(0.62)
        let segIdx = mutableStateOf(1)
        try runComposeUiTest(size: CGSize(width: 430, height: 640)) { t in
            try t.setContent {
                Box(Modifier.testTag("shot_settings").fillMaxSize()) {
                    CupertinoScreen()
                }
            }
            try t.waitForIdle()
            if let data = try t.onNodeWithTag("shot_settings").captureToImage().pngData() {
                try data.write(to: URL(fileURLWithPath: "\(dir)/settings_ios26_light.png"))
            }
        }

        try runComposeUiTest(size: CGSize(width: 440, height: 340)) { t in
            try t.setContent {
                CompositionLocalProvider(LocalColorScheme.provides(.dark)) {
                    Column(Modifier.testTag("shot_wave2").fillMaxSize().background(Color(0.07, 0.08, 0.12)).padding(20), spacing: 16) {
                        Text("Slider, Segmented & Disabled Switch (Dark)", style: LocalTypography.current.headline, color: .white)
                        SegmentedControl(selection: segIdx, segments: ["Day", "Week", "Month", "Year"])
                        Slider(value: sliderVal, in: 0...1)
                        Row(spacing: 16, verticalAlignment: .center) {
                            Text("Disabled Off/On:", style: LocalTypography.current.subheadline, color: Color(0.75, 0.75, 0.78))
                            Switch(checked: false, onCheckedChange: nil)
                            Switch(checked: true, onCheckedChange: nil)
                        }
                        ProgressView("Downloading", value: 0.68, total: 1.0)
                    }
                }
            }
            try t.waitForIdle()
            if let data = try t.onNodeWithTag("shot_wave2").captureToImage().pngData() {
                try data.write(to: URL(fileURLWithPath: "\(dir)/wave2_controls_dark.png"))
            }
        }
    }
}