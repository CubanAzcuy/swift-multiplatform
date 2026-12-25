/*
 * Copyright 2020 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

// Modified for SwiftMultiplatform: DialogLayout's size and place and DialogWrapper's touch rules, for a dialog drawn in the same view.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime

/// Android's backgroundDimAmount.
let dialogDim: Float = 0.6
/// Kept from the window: Android's config_prefDialogWidth.
nonisolated(unsafe) var platformDialogWidth: CGFloat = 320

/// Centred between the system bars and above the keyboard, as wide as its content up to the platform's width.
func dialogWindow(_ properties: DialogProperties, _ content: () -> Void) {
    #if os(Android)
    // The dialog has a window of its own, with insets of its own.
    if let view = LocalView.current {
        return CompositionLocalProvider(LocalWindowInsetsHolder.provides(view.dialogInsets)) { dialogBox(properties, content) }
    }
    #endif
    dialogBox(properties, content)
}

private func dialogBox(_ properties: DialogProperties, _ content: () -> Void) {
    // The window's own motion moves this layer (WindowMotions).
    let window = Modifier.empty.graphicsLayer(GraphicsLayerScope()).fillMaxSize()
    Box(properties.decorFitsSystemWindows ? window.windowInsetsPadding(WindowInsets.systemBars.union(.ime)) : window) {
        // Android centres a window by whole pixels, rounding down.
        let centred = Modifier.empty.layout { content, c in
            let p = content.measure(Constraints(minW: 0, maxW: c.maxW, minH: 0, maxH: c.maxH)), s = PixelGrid.scale
            return layout(c.maxW, c.maxH) { _ in p.place(x: ((c.maxW - p.width) * s / 2 + 0.01).rounded(.down) / s, y: ((c.maxH - p.height) * s / 2 + 0.01).rounded(.down) / s) }
        }
        let sized = properties.usePlatformDefaultWidth ? centred.widthIn(max: platformDialogWidth) : centred
        Box(properties.windowShape.map { sized.clip($0) } ?? sized, content: content)
    }
}

extension ComposeView {
    /// A dialog's own window decides about the status bar's icons, and it asks for light ones.
    public var hasDialog: Bool { windowsArea == nil && overlayNodes.contains { if case .dialog = $0.overlay?.kind { true } else { false } } }
}

/// How Android's window manager shows and hides a dialog (Animation.Material.Dialog: popup_enter_material and popup_exit_material).
/// The dialog and what darkens the page behind it are one layer here.
final class WindowMotions {
    private static let standard = Easing(0.2, 0, 0, 1), standardAccelerate = Easing(0.3, 0, 1, 1)
    private static let enterMillis = 220.0, exitMillis = 150.0, enterFrom: CGFloat = 20, exitTo: CGFloat = -10
    private struct Motion { let node: LayoutNode; let layer: RenderNode; var start: Double? }
    private var entering: [Motion] = [], leaving: [Motion] = []
    private var seen: Set<ObjectIdentifier> = []

    private func isDialog(_ n: LayoutNode) -> Bool { if case .dialog = n.overlay?.kind { true } else { false } }
    private func show(_ m: Motion, alpha: CGFloat, y: CGFloat) {
        m.layer.props.alpha = alpha
        m.layer.children.first?.props.translationY = y
    }
    /// A dialog that left the composition stays for its way out. Called before its nodes are detached.
    func removed(_ nodes: [LayoutNode]) {
        guard !seen.isEmpty else { return }
        for n in nodes {
            var gone: [LayoutNode] = n.isOverlay ? [n] : []
            n.collectOverlays(into: &gone)
            for d in gone where isDialog(d) && seen.remove(ObjectIdentifier(d)) != nil {
                entering.removeAll { $0.node === d }
                if let l = d.isolationLayer, MotionDurationScale.scaleFactor > 0 { leaving.append(Motion(node: d, layer: l)) }
            }
        }
    }
    /// The layers of dialogs on their way out, after moving everything on by a frame. `moving`: another frame is needed.
    func step(_ overlays: [LayoutNode], _ millis: Double) -> (leaving: [RenderNode], moving: Bool) {
        let scale = Double(MotionDurationScale.scaleFactor)
        for d in overlays where isDialog(d) && seen.insert(ObjectIdentifier(d)).inserted {
            if scale > 0, let l = d.isolationLayer { entering.append(Motion(node: d, layer: l)) }
        }
        func run(_ list: inout [Motion], _ duration: Double, _ easing: Easing, _ apply: (Motion, CGFloat) -> Void) {
            for i in list.indices {
                let start = list[i].start ?? millis
                list[i].start = start
                let t = scale > 0 ? min(1, (millis - start) / (duration * scale)) : 1
                apply(list[i], CGFloat(easing.transform(Float(t))))
            }
            list.removeAll { millis - ($0.start ?? millis) >= duration * scale }
        }
        let had = !entering.isEmpty || !leaving.isEmpty
        run(&entering, Self.enterMillis, Self.standard) { show($0, alpha: $1, y: Self.enterFrom * (1 - $1)) }
        run(&leaving, Self.exitMillis, Self.standardAccelerate) { show($0, alpha: 1 - $1, y: Self.exitTo * $1) }
        return (leaving.map(\.layer), had)
    }
}

/// DialogWrapper.onTouchEvent: closes when a finger goes down and up again outside the content.
struct DialogTouches {
    private var isPressOutside = false
    mutating func touch(_ action: AndroidTouch, _ p: CGPoint, last: Bool, dialog: LayoutNode?) {
        guard let dialog, let spec = dialog.overlay, case .dialog = spec.kind else { isPressOutside = false; return }
        let inside = dialog.children.first?.children.first?.contentRect.contains(p) ?? false
        if spec.dismissOnClickOutside, !inside {
            if action == .down { isPressOutside = true }
            else if action == .up, last { if isPressOutside { spec.onDismissRequest?() }; isPressOutside = false }
            else if action == .cancel { isPressOutside = false }
        } else if action != .move { isPressOutside = false }
    }
}
#endif
