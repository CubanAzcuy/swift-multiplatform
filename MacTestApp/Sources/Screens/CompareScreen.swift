import UIKit
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// Compose (Cupertino) controls next to the real UIKit control, sharing one value where it makes sense, so
/// look, motion, haptics, glass and gesture feel can be compared directly. The left column is drawn by
/// SwiftMultiplatform; the right column is the system control hosted with UIKitView.
@Composable
func CompareScreen() {
    @Remembered var on = true
    @Remembered var volume = 0.4
    @Remembered var count = 3
    @Remembered var segment = 1
    @Remembered var page = 1
    @Remembered var text = ""
    @Remembered var date = Date(timeIntervalSince1970: 1_798_000_000)
    let paragraph = "Long-press a word, then drag the handles. Double-tap selects a word; triple-tap the paragraph."

    Column(Modifier.fillMaxSize().background(LocalColorScheme.current.groupedBackground)
            .imePadding()          // the keyboard shortens the page, so the field below it can be reached
            .verticalScroll(rememberScrollState())
            .windowInsetsPadding(WindowInsets.safeDrawing.only(.horizontal))
            .padding(horizontal: 20, vertical: 16), spacing: 4) {
        Text("Compose vs UIKit", style: LocalTypography.current.largeTitle)
        Text("Left: SwiftMultiplatform. Right: the system control. Values are shared.", size: 13,
             color: LocalColorScheme.current.secondaryLabel)
        Row(Modifier.fillMaxWidth().padding(top: 12, bottom: 4)) {
            Text("COMPOSE", modifier: Modifier.weight(1), size: 12, fontWeight: .semiBold, color: LocalColorScheme.current.secondaryLabel)
            Text("UIKIT", modifier: Modifier.weight(1), size: 12, fontWeight: .semiBold, color: LocalColorScheme.current.secondaryLabel)
        }

        CompareRow("Switch") {
            Switch(checked: on, onCheckedChange: { on = $0 })
        } native: {
            UIKitView(factory: { () -> UISwitch in
                let s = UISwitch()
                s.addAction(UIAction { [weak s] _ in if let s { on = s.isOn } }, for: .valueChanged)
                return s
            }, update: { s in if s.isOn != on { s.setOn(on, animated: s.window != nil) } })
        }

        CompareRow("Switch (disabled off)") {
            Switch(checked: false, onCheckedChange: nil)
        } native: {
            UIKitView(factory: { () -> UISwitch in
                let s = UISwitch()
                s.isOn = false
                s.isEnabled = false
                return s
            })
        }

        CompareRow("Switch (disabled on)") {
            Switch(checked: true, onCheckedChange: nil)
        } native: {
            UIKitView(factory: { () -> UISwitch in
                let s = UISwitch()
                s.isOn = true
                s.isEnabled = false
                return s
            })
        }

        CompareRow("Slider") {
            Slider(value: $volume)
        } native: {
            UIKitView(factory: { () -> UISlider in
                let s = UISlider()
                s.addAction(UIAction { [weak s] _ in if let s { volume = Double(s.value) } }, for: .valueChanged)
                return s
            }, modifier: Modifier.fillMaxWidth(), update: { s in if abs(Double(s.value) - volume) > 0.0001 { s.value = Float(volume) } })
        }

        CompareRow("Stepper  \(count)") {
            Stepper("", value: $count, in: 0...10)
        } native: {
            UIKitView(factory: { () -> UIStepper in
                let s = UIStepper()
                s.minimumValue = 0; s.maximumValue = 10
                s.addAction(UIAction { [weak s] _ in if let s { count = Int(s.value) } }, for: .valueChanged)
                return s
            }, update: { s in if Int(s.value) != count { s.value = Double(count) } })
        }

        CompareRow("Segmented control") {
            SegmentedControl(selection: $segment, segments: ["Day", "Week", "Month"])
        } native: {
            UIKitView(factory: { () -> UISegmentedControl in
                let s = UISegmentedControl(items: ["Day", "Week", "Month"])
                s.addAction(UIAction { [weak s] _ in if let s { segment = s.selectedSegmentIndex } }, for: .valueChanged)
                return s
            }, modifier: Modifier.fillMaxWidth(), update: { s in if s.selectedSegmentIndex != segment { s.selectedSegmentIndex = segment } })
        }

        CompareRow("Progress") {
            ProgressView(value: volume)
        } native: {
            UIKitView(factory: { () -> UIProgressView in UIProgressView(progressViewStyle: .default) }, modifier: Modifier.fillMaxWidth(),
                      update: { (p: UIProgressView) in p.progress = Float(volume) })
        }

        CompareRow("Page control") {
            PageControl(numberOfPages: 5, currentPage: $page)
        } native: {
            UIKitView(factory: { () -> UIPageControl in
                let p = UIPageControl()
                p.numberOfPages = 5
                p.addAction(UIAction { [weak p] _ in if let p { page = p.currentPage } }, for: .valueChanged)
                return p
            }, update: { p in if p.currentPage != page { p.currentPage = page } })
        }

        CompareRow("Activity indicator") {
            ActivityIndicator()
        } native: {
            UIKitView(factory: { () -> UIActivityIndicatorView in
                let a = UIActivityIndicatorView(style: .medium)
                a.startAnimating()
                return a
            })
        }

        CompareRow("Button") {
            Button("Continue") {}
        } native: {
            UIKitView(factory: { () -> UIButton in UIButton(configuration: .filled(), primaryAction: UIAction(title: "Continue") { _ in }) })
        }

        CompareRow("Button (glass)") {
            Button("Glass", style: .glass) {}
        } native: {
            UIKitView(factory: { () -> UIButton in
                if #available(iOS 26.0, *) { return UIButton(configuration: .glass(), primaryAction: UIAction(title: "Glass") { _ in }) }
                return UIButton(configuration: .gray(), primaryAction: UIAction(title: "Glass") { _ in })
            })
        }

        CompareRow("Date picker (both native-hosted)") {
            DatePicker("", selection: $date, displayedComponents: [.date])
        } native: {
            UIKitView(factory: { () -> UIDatePicker in
                let p = UIDatePicker()
                p.preferredDatePickerStyle = .compact
                p.datePickerMode = .date
                p.addAction(UIAction { [weak p] _ in if let p { date = p.date } }, for: .valueChanged)
                return p
            }, update: { p in if abs(p.date.timeIntervalSince(date)) > 0.5 { p.date = date } })
        }

        CompareRow("Text field") {
            TextField("Name", text: $text, style: .roundedBorder)
        } native: {
            UIKitView(factory: { () -> UITextField in
                let f = UITextField()
                f.placeholder = "Name"
                f.borderStyle = .roundedRect
                f.addAction(UIAction { [weak f] _ in if let f { text = f.text ?? "" } }, for: .editingChanged)
                return f
            }, modifier: Modifier.fillMaxWidth().height(36), update: { f in if f.text != text { f.text = text } })
        }

        CompareRow("Selectable text") {
            Box(Modifier.fillMaxWidth().height(92), contentAlignment: .topStart) {
                SelectionContainer { Text(paragraph) }
            }
        } native: {
            UIKitView(factory: { () -> UITextView in
                let v = UITextView()
                v.text = paragraph
                v.font = .preferredFont(forTextStyle: .body)
                v.isEditable = false
                v.isScrollEnabled = false
                v.backgroundColor = .clear
                v.textContainerInset = .zero
                v.textContainer.lineFragmentPadding = 0
                return v
            }, modifier: Modifier.fillMaxWidth().height(92))
        }
        ShadowCheck()
        Box(Modifier.height(80)) {}
    }
}

/// Elevation and glass over a surface you choose: a black page swallows a black shadow, so pick a lighter one (or tap the
/// half-filled circle in the navigation bar for light mode).
@Composable
func ShadowCheck() {
    @Remembered var surface = 1
    let colors = LocalColorScheme.current
    func plain(_ v: Float) -> Brush { .linearGradient([Color(v, v, v), Color(v, v, v)]) }
    let fills: [Brush] = [plain(0), plain(0.45), plain(1),
                          .linearGradient([Color(1, 0.45, 0.2), Color(0.9, 0.2, 0.6), Color(0.2, 0.5, 1)])]
    Column(Modifier.fillMaxWidth().padding(top: 24).semantics(mergeDescendants: false) { $0.testTag = "shadows" }, spacing: 10) {
        Text("Shadows and glass over a surface", size: 13, color: colors.secondaryLabel)
        SegmentedControl(selection: $surface, segments: ["Black", "Gray", "White", "Colour"])
        Column(Modifier.fillMaxWidth().background(fills[surface], shape: .continuous(16)).padding(24), spacing: 28) {
            Row(Modifier.fillMaxWidth(), horizontalArrangement: .spaceBetween) {
                for elevation: CGFloat in [2, 6, 12, 24] {
                    Box(Modifier.size(56).shadow(elevation, shape: .continuous(14))
                            .background(colors.secondaryGroupedBackground, shape: .continuous(14)), contentAlignment: .center) {
                        Text("\(Int(elevation))", size: 15, color: colors.label)
                    }
                }
            }
            Row(Modifier.fillMaxWidth(), verticalAlignment: .center) {
                Box(Modifier.weight(1)) { Button("Compose", style: .glass) {} }
                Box(Modifier.weight(1)) {
                    UIKitView(factory: { () -> UIButton in
                        var c = UIButton.Configuration.bordered()
                        if #available(iOS 26.0, *) { c = .glass() }
                        c.title = "UIKit"
                        return UIButton(configuration: c)
                    })
                }
            }
        }
    }
}

/// One comparison: title, then the Compose control (left) and the UIKit control (right).
@Composable
func CompareRow(_ title: String, compose: @escaping () -> Void, native: @escaping () -> Void) {
    let colors = LocalColorScheme.current
    Column(Modifier.fillMaxWidth().padding(top: 14), spacing: 6) {
        Text(title, size: 13, color: colors.secondaryLabel)
        Row(Modifier.fillMaxWidth().background(colors.secondaryGroupedBackground, shape: .continuous(16))
                .padding(horizontal: 14, vertical: 12), spacing: 16, verticalAlignment: .center) {
            Box(Modifier.weight(1).semantics(mergeDescendants: false) { $0.testTag = "compose:\(title)" },
                contentAlignment: .centerStart) { compose() }
            Box(Modifier.width(1).height(28).background(colors.separator)) {}
            Box(Modifier.weight(1).semantics(mergeDescendants: false) { $0.testTag = "uikit:\(title)" },
                contentAlignment: .centerStart) { native() }
        }
    }
}
