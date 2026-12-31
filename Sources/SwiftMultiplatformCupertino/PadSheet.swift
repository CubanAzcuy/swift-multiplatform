#if canImport(UIKit)
import UIKit
import SwiftMultiplatform

// `Sheet` in a wide window of an iPad: a card in the middle, measured on SwiftUI's (iPadOS 26.5) at 1180x820 and 820x1180.

/// SwiftUI's `.presentationSizing(_:)`, only used where the sheet is a card. `.automatic` is `.form`.
public enum PresentationSizing: Equatable { case automatic, form, page, fitted }

enum PadSheetLook {
    static let form = CGSize(width: 580, height: 650), pageWidth: CGFloat = 936
    /// The medium detent, 364 pt high in both orientations.
    static let medium: CGFloat = 364
    /// The card's middle stands 5 pt above the window's.
    static let lift: CGFloat = 5, radius: CGFloat = 32.5
    /// A fitted sheet is 10 pt higher than its content (a 300x200 frame gives 300x210).
    static let fittedExtra: CGFloat = 10
    static func surface(_ dark: Bool) -> Color { dark ? Color(18 / 255, 18 / 255, 18 / 255) : Color(244 / 255, 244 / 255, 244 / 255) }

    /// Width, the height of its largest detent and its bottom edge. A page sheet as wide as the window is attached to the bottom.
    static func frame(_ sizing: PresentationSizing, window: CGSize, topInset: CGFloat, fitted: CGSize) -> (width: CGFloat, height: CGFloat, bottom: CGFloat) {
        let room = window.height - topInset
        func centred(_ w: CGFloat, _ h: CGFloat) -> (width: CGFloat, height: CGFloat, bottom: CGFloat) {
            (min(w, window.width), min(h, room), (window.height + min(h, room)) / 2 - lift)
        }
        switch sizing {
        case .automatic, .form: return centred(form.width, form.height)
        case .fitted: return centred(fitted.width, fitted.height > 0 ? fitted.height + fittedExtra : 0)
        case .page:
            // 1180x820: 936x726, 42 from the top. 820x1180: the whole width, from 42 down.
            if window.width <= pageWidth { return (window.width, window.height - 42, window.height) }
            return (pageWidth, window.height - 94, window.height - 52)
        }
    }
}

extension SheetState {
    var padFrame: (width: CGFloat, height: CGFloat, bottom: CGFloat) {
        PadSheetLook.frame(sizing ?? .form, window: CGSize(width: width, height: containerHeight), topInset: topInset, fitted: fitted.value)
    }
    var padHeights: [CGFloat] {
        let full = padFrame.height
        if sizing == .fitted { return [full] }
        return detents.map(padHeight).sorted()
    }
    func padHeight(_ d: SheetDetent) -> CGFloat {
        let full = padFrame.height
        switch d {
        case .medium: return min(full, PadSheetLook.medium)
        case .large: return full
        case .fraction(let f): return min(full, full * f)
        case .height(let h): return min(full, h)
        }
    }
    /// 0: glass at a detent below the full card, 1: the full card.
    var padSolidity: CGFloat {
        let full = padFrame.height, least = min(minHeight, PadSheetLook.medium)
        if height >= full - 0.5 { return 1 }
        return max(0, min(1, (height - least) / max(1, full - least)))
    }
    /// Where the card stands: below its smallest detent it slides out of the window as a whole.
    var padCard: CGRect {
        let f = padFrame, least = max(1, minHeight), h = max(height, least)
        let slide = max(0, least - height) * (containerHeight - f.bottom + least) / least
        return CGRect(x: (width - f.width) / 2, y: f.bottom - h + slide, width: f.width, height: h)
    }
}

func PadSheetCard(_ state: SheetState, grabber: Bool, dark: Bool, contrast: Float, safeBottom: CGFloat, dismiss: @escaping () -> Void, content: @escaping () -> Void) {
    let fitting = state.sizing == .fitted
    // A page sheet that reaches the bottom keeps its content above the home indicator.
    // A form sheet is a narrow window of its own, as on iOS (horizontalSizeClass is compact there): split views and tabs inside take
    // their iPhone form. A page sheet is wide enough to stay regular.
    var configuration = LocalConfiguration.current
    if state.sizing != .page { configuration.horizontalSizeClass = .compact }
    let bottomRoom = state.sizing == .page && CGFloat(LocalConfiguration.current.screenWidthDp) <= PadSheetLook.pageWidth ? safeBottom : 0
    Box(Modifier.fillMaxSize().layout { measurable, constraints in
        if fitting {
            let p = measurable.measure(Constraints(minW: 0, maxW: constraints.maxW, minH: 0, maxH: max(0, constraints.maxH - state.topInset - PadSheetLook.fittedExtra)))
            let size = CGSize(width: p.width, height: p.height)
            if state.fitted.value != size { state.fitted.value = size }
            let card = state.padCard
            // Nothing to show before the size is known.
            return layout(constraints.maxW, constraints.maxH) { _ in p.place(x: card.minX, y: state.height > 0 ? card.minY + PadSheetLook.fittedExtra / 2 : constraints.maxH) }
        }
        let card = state.padCard
        let p = measurable.measure(.fixed(width: card.width, height: card.height))
        return layout(constraints.maxW, constraints.maxH) { _ in p.place(x: card.minX, y: card.minY) }
    }) {
        Box((fitting ? Modifier.empty : Modifier.fillMaxSize())
                .drawBehind { s in
                    // A fitted card reaches past its content above and below.
                    let extra = fitting ? PadSheetLook.fittedExtra : 0
                    let origin = CGPoint(x: 0, y: -extra / 2), size = CGSize(width: s.size.width, height: s.size.height + extra)
                    let solid = Float(state.padSolidity)
                    // A page sheet attached to the bottom is opaque.
                    let attached = state.sizing == .page && state.padFrame.bottom == state.containerHeight
                    let surface = attached ? (dark ? Color(28 / 255, 28 / 255, 30 / 255) : Color(1, 1, 1)) : PadSheetLook.surface(dark).copy(alpha: 0.97)
                    var g = GlassSpec(rect: CGRect(origin: origin, size: size), radii: SIMD4(repeating: Float(state.corner ?? PadSheetLook.radius)), cornerStyle: 0, blur: 3.5, refraction: 14 * CGFloat(1 - solid), bezel: 16,
                                      tint: lerp(dark ? Color(0.165, 0.165, 0.17, 0.78) : Color(0.975, 0.975, 0.975, 0.78), surface, solid), saturation: 1.35,
                                      highlight: (dark ? 0.2 : 0.16) * (1 - solid), dispersion: 0, dark: dark, highContrast: contrast, rimWidth: 1)
                    // Measured: a wide soft shadow around the full card, a small one under it at a smaller detent.
                    g.shadow = 0.1 + ((dark ? 0.3 : 0.18) - 0.1) * solid; g.shadowRadius = 12 + 48 * CGFloat(solid); g.shadowOffset = 6 * CGFloat(1 - solid)
                    if let color = state.background {
                        g.tint = color.copy(alpha: 0)
                        s.drawGlass(g, topLeft: origin, size: size)
                        s.drawRoundRect(color, topLeft: origin, size: size, cornerRadius: state.corner ?? PadSheetLook.radius)
                    } else {
                        s.drawGlass(g, topLeft: origin, size: size)
                    }
                }
                .graphicsLayer { $0.clip = !fitting; $0.shape = .rounded(state.corner ?? PadSheetLook.radius) }   // a plain arc, not a continuous corner (measured)
                .onTap { _ in }
                .pointerInput("sheet-drag") { s in
                    try await s.detectDragGestures(onDragStart: { _ in state.beginDrag() },
                                                   onDragEnd: { state.endDrag(velocity: state.dragVelocity) },
                                                   onDragCancel: { state.endDrag(velocity: 0) }) { change, delta in
                        change.consume()
                        state.drag(by: delta.y)
                    }
                }
                .nestedScroll(state.connection)
                .semantics { $0.paneTitle = "Sheet" }, contentAlignment: .center) {
            ElevatedSurface {
                CompositionLocalProvider(LocalDismiss.provides(rememberDismissAction(dismiss)), LocalStatusBarCleared.provides(true),
                                         LocalSheet.provides(state), LocalSheetBarInset.provides(10), LocalConfiguration.provides(configuration)) {
                    Box((fitting ? Modifier.empty : Modifier.fillMaxSize()).padding(bottom: bottomRoom)) { content() }
                }
            }
            if grabber {
                Box(Modifier.align(.topCenter).padding(top: 4.5).size(36, 5)
                        .background(LocalColorScheme.current.tertiaryLabel.copy(alpha: 0.345), cornerRadius: 2.5)) {}
            }
        }
    }
}
#endif
