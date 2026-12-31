import UIKit
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// UIKit views inside Compose at every layer: behind Compose (split mode, Compose controls drawn over the
/// native view), on top (default), stacked by zIndex, inside a Popup, and scrolling with Compose.
/// `MC_INTEROP_POPUP=1` opens the popup at launch.
@Composable
func InteropLayersScreen() {
    let log: SnapshotStateList<String> = remember { mutableStateListOf() }
    let progress = remember { mutableStateOf(CGFloat(0.35)) }
    let aOnTop = remember { mutableStateOf(false) }
    let popup = remember { mutableStateOf(ProcessInfo.processInfo.environment["MC_INTEROP_POPUP"] != nil) }

    Column(Modifier.fillMaxSize().padding(24).verticalScroll(rememberScrollState()), spacing: 20) {
        ScreenHeader(title: "UIKit interop layers",
                     subtitle: "Native views behind Compose, on top, stacked by zIndex, inside a popup.")

        // 1. Behind: a native "video" surface with Compose controls drawn over it.
        Text("Behind Compose (placedAsOverlay: false)", size: 15, fontWeight: .semiBold)
        Box(Modifier.size(320, 180)) {
            UIKitView(factory: { NativeVideoView() }, modifier: Modifier.fillMaxSize(),
                      properties: UIKitInteropProperties(placedAsOverlay: false))
            // Compose controls above the native view.
            Box(Modifier.align(.center).size(56, 56).background(Color(1, 1, 1, 0.9), cornerRadius: 28)
                    .clickable { log.append("play tapped (Compose over native)") }) {
                Text("▶", modifier: Modifier.align(.center), size: 22, color: Color(0, 0, 0))
            }
            Box(Modifier.align(.topEnd).padding(10).background(Color(0.9, 0.1, 0.2), cornerRadius: 6).padding(horizontal: 8, vertical: 3)) {
                Text("LIVE", size: 12, fontWeight: .bold, color: Color(1, 1, 1))
            }
            Box(Modifier.align(.bottomStart).fillMaxWidth().padding(12).height(4).background(Color(1, 1, 1, 0.35), cornerRadius: 2)) {
                Box(Modifier.fillMaxHeight().fillMaxWidth(progress.value).background(Color(1, 1, 1), cornerRadius: 2)) {}
            }
        }
        Button("Seek +10%") { progress.value = min(1, progress.value + 0.1) }

        // 2. On top (default): the native view covers Compose content drawn after it.
        Text("On top (default)", size: 15, fontWeight: .semiBold)
        Box(Modifier.size(320, 100)) {
            UIKitView(factory: { NativeLabelView("Native on top: covers the Compose box") }, modifier: Modifier.size(220, 100))
            Box(Modifier.offset(x: 160, y: 20).size(140, 60).background(Color(0.3, 0.7, 0.3), cornerRadius: 10)) {
                Text("Compose (under)", modifier: Modifier.align(.bottomEnd).padding(6), size: 12, color: Color(1, 1, 1))
            }
        }

        // 3. Two native views stacked by zIndex.
        Text("Stacked by zIndex", size: 15, fontWeight: .semiBold)
        Box(Modifier.size(320, 130)) {
            UIKitView(factory: { NativeLabelView("A", color: .systemIndigo) },
                      modifier: Modifier.zIndex(aOnTop.value ? 1 : 0).size(160, 100))
            UIKitView(factory: { NativeLabelView("B", color: .systemOrange) },
                      modifier: Modifier.offset(x: 80, y: 30).size(160, 100))
        }
        Button(aOnTop.value ? "Put B on top" : "Put A on top") { aOnTop.value.toggle() }

        // 4. Native view inside a Popup (above the popup's Compose content).
        Text("Inside a Popup", size: 15, fontWeight: .semiBold)
        Box {
            Button(popup.value ? "Hide popup" : "Show popup") { popup.value.toggle() }
            if popup.value {
                Popup(alignment: .topStart, offset: CGPoint(x: 0, y: 48), onDismissRequest: { popup.value = false }) {
                    Column(Modifier.shadow(8, shape: RoundedCornerShape(12)).background(.both(Color(0.9, 0.9, 0.92), Color(0.15, 0.15, 0.17)), cornerRadius: 12).padding(14), spacing: 10) {
                        Text("Compose popup with a native UISwitch", color: LocalColorScheme.current.label)
                        UIKitView(factory: { () -> UISwitch in let s = UISwitch(); s.isOn = true; return s },
                                  modifier: Modifier.size(51, 31))
                    }
                }
            }
        }
        Column(spacing: 4) { for l in log.suffix(4) { Text(l, size: 12, color: .gray) } }
        Box(Modifier.height(200)) {}
    }
}

final class NativeVideoView: UIView {
    private let gradient = CAGradientLayer()
    private let label = UILabel()
    override init(frame: CGRect) {
        super.init(frame: frame)
        gradient.colors = [UIColor.systemTeal.cgColor, UIColor.systemPurple.cgColor]
        gradient.startPoint = CGPoint(x: 0, y: 0); gradient.endPoint = CGPoint(x: 1, y: 1)
        layer.addSublayer(gradient)
        layer.cornerRadius = 14; layer.masksToBounds = true
        label.text = "native UIView (video surface)"
        label.textColor = .white
        label.font = .systemFont(ofSize: 13, weight: .medium)
        addSubview(label)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() {
        super.layoutSubviews()
        gradient.frame = bounds
        label.frame = CGRect(x: 12, y: 10, width: bounds.width - 24, height: 18)
    }
}

final class NativeLabelView: UIView {
    init(_ text: String, color: UIColor = .systemTeal) {
        super.init(frame: .zero)
        backgroundColor = color
        layer.cornerRadius = 12
        let l = UILabel(); l.text = text; l.textColor = .white; l.numberOfLines = 2
        l.font = .systemFont(ofSize: 13, weight: .semibold)
        l.frame = CGRect(x: 12, y: 10, width: 200, height: 36)
        addSubview(l)
    }
    required init?(coder: NSCoder) { fatalError() }
}
