import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftUI
import XCTest

// Previews in a file that imports SwiftUI too, as an app's do: `@Preview` is ours, `#Preview` is Xcode's.
@Preview(name: "Beside SwiftUI") @Composable private func besideSwiftUI() { SwiftMultiplatformCupertino.Text("Beside") }

// `#Preview` can't see the generated `__preview_` names itself, so a function of the file stands between.
private func besideSwiftUIInXcode() -> ComposePreview {
    ComposePreview {
        let preview = __preview_besideSwiftUI()
        PreviewHost(preview, preview.previews[0])
    }
}

#Preview("Ours in Xcode's") { besideSwiftUIInXcode() }

extension PreviewHostTests {
    @MainActor private func show(_ preview: ComposePreview, until done: () -> Bool) {
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.windowScene = UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene
        window.rootViewController = UIHostingController(rootView: preview)
        window.isHidden = false
        defer { window.isHidden = true }
        for _ in 0..<100 where !done() { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
    }

    @MainActor func testComposePreviewIsInInspectionMode() {
        var inspection: Bool?
        show(ComposePreview { inspection = LocalInspectionMode.current }) { inspection != nil }
        XCTAssertEqual(inspection, true)
        XCTAssertEqual(__preview_besideSwiftUI().previews.map(\.name), ["Beside SwiftUI"])
        _ = besideSwiftUIInXcode()
    }
}
