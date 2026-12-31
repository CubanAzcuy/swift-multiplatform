/*
 * Copyright 2025 The Android Open Source Project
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
// Modified for SwiftMultiplatform: translated to Swift, in points. foundation/Scrollbar.swift is the desktop's draggable bar.
#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
import SwiftMultiplatformRuntime
import SwiftMultiplatform

public enum NonInteractiveScrollbarDefaults {
    public static let ThumbOpacity: Float = 0.7
    public static let ThumbFadeDurationMillis = 250
    public static let ThumbFadeDelayMillis = 400
    public static var thumbColor: Color { LocalMaterialColorScheme.current.outline.copy(alpha: ThumbOpacity) }
    public static let Thickness: Dp = 4
    public static let ThumbMinLength: Dp = 24
    public static let ThumbMaxLengthFraction: Float = 0.9
    public static let MainAxisTrackInset: Dp = 2
    public static let CrossAxisTrackInset: Dp = 0
}

public extension Modifier {
    /// A scroll bar that only shows where the content is; it cannot be dragged.
    __consuming func nonInteractiveScrollbar(_ state: ScrollIndicatorState, orientation: Orientation, thumbColor: Color? = nil,
                                 trackColor: Color = .clear, thickness: Dp = NonInteractiveScrollbarDefaults.Thickness,
                                 thumbMinLength: Dp = NonInteractiveScrollbarDefaults.ThumbMinLength,
                                 thumbMaxLengthFraction: Float = NonInteractiveScrollbarDefaults.ThumbMaxLengthFraction,
                                 isFadeEnabled: Bool = true,
                                 fadeDurationMillis: Int = NonInteractiveScrollbarDefaults.ThumbFadeDurationMillis,
                                 fadeDelayMillis: Int = NonInteractiveScrollbarDefaults.ThumbFadeDelayMillis,
                                 mainAxisTrackInset: Dp = NonInteractiveScrollbarDefaults.MainAxisTrackInset,
                                 crossAxisTrackInset: Dp = NonInteractiveScrollbarDefaults.CrossAxisTrackInset) -> Modifier {
        precondition(thumbMaxLengthFraction >= 0 && thumbMaxLengthFraction <= 1, "thumbMaxLengthFraction must be between 0f and 1f")
        return then(NonInteractiveScrollbarElement(
            state: state, orientation: orientation, thumbColor: thumbColor ?? NonInteractiveScrollbarDefaults.thumbColor,
            trackColor: trackColor, thickness: thickness, thumbMinLength: thumbMinLength, thumbMaxLengthFraction: CGFloat(thumbMaxLengthFraction),
            isFadeEnabled: isFadeEnabled, fadeDurationMillis: fadeDurationMillis, fadeDelayMillis: fadeDelayMillis,
            mainAxisTrackInset: mainAxisTrackInset, crossAxisTrackInset: crossAxisTrackInset))
    }
}

struct NonInteractiveScrollbarElement: ModifierNodeElement {
    let state: ScrollIndicatorState
    let orientation: Orientation
    let thumbColor, trackColor: Color
    let thickness, thumbMinLength: Dp
    let thumbMaxLengthFraction: CGFloat
    let isFadeEnabled: Bool
    let fadeDurationMillis, fadeDelayMillis: Int
    let mainAxisTrackInset, crossAxisTrackInset: Dp

    static func == (a: Self, b: Self) -> Bool {
        sameState(a.state, b.state) && a.orientation == b.orientation && a.thumbColor == b.thumbColor && a.trackColor == b.trackColor
            && a.thickness == b.thickness && a.thumbMinLength == b.thumbMinLength && a.thumbMaxLengthFraction == b.thumbMaxLengthFraction
            && a.isFadeEnabled == b.isFadeEnabled && a.fadeDurationMillis == b.fadeDurationMillis && a.fadeDelayMillis == b.fadeDelayMillis
            && a.mainAxisTrackInset == b.mainAxisTrackInset && a.crossAxisTrackInset == b.crossAxisTrackInset
    }
    /// An app's own state is compared only if it is Equatable; the others update the node every time.
    private static func sameState(_ a: any ScrollIndicatorState, _ b: any ScrollIndicatorState) -> Bool {
        func same<T: Equatable>(_ x: T) -> Bool { (b as? T) == x }
        guard let x = a as? any Equatable else { return false }
        return same(x)
    }
    func create() -> NonInteractiveScrollbarNode { NonInteractiveScrollbarNode(self) }
    func update(_ node: NonInteractiveScrollbarNode) { node.element = self; node.invalidateDraw() }

    /// The track and the thumb in a box of `size`; nil when there is nothing to scroll or no room.
    func geometry(_ size: CGSize, _ layoutDirection: LayoutDirection, offset: CGFloat, contentSize: CGFloat,
                  viewportSize: CGFloat) -> (track: CGRect, thumb: CGRect)? {
        if contentSize <= viewportSize || viewportSize == 0 || contentSize == 0 { return nil }
        let vertical = orientation == .vertical
        let trackLength = (vertical ? size.height : size.width) - 2 * mainAxisTrackInset
        if trackLength <= 0 || trackLength < thumbMinLength { return nil }
        let thumbLength = min(max(trackLength * viewportSize / contentSize, thumbMinLength),
                              max(trackLength * thumbMaxLengthFraction, thumbMinLength))
        let maxOffset = contentSize - viewportSize
        let thumbOffset = maxOffset > 0 ? offset / maxOffset * (trackLength - thumbLength) : 0
        if vertical {
            let x = layoutDirection == .ltr ? size.width - crossAxisTrackInset - thickness : crossAxisTrackInset
            return (CGRect(x: x, y: mainAxisTrackInset, width: thickness, height: trackLength),
                    CGRect(x: x, y: mainAxisTrackInset + thumbOffset, width: thickness, height: thumbLength))
        }
        let y = size.height - crossAxisTrackInset - thickness
        let x = layoutDirection == .ltr ? mainAxisTrackInset + thumbOffset : size.width - mainAxisTrackInset - thumbLength - thumbOffset
        return (CGRect(x: mainAxisTrackInset, y: y, width: trackLength, height: thickness),
                CGRect(x: x, y: y, width: thumbLength, height: thickness))
    }
}

final class NonInteractiveScrollbarNode: ModifierNode, DrawModifierNode, ObserverModifierNode {
    var element: NonInteractiveScrollbarElement
    private let alpha: Animatable<Float>
    private var lastOffset: CGFloat = 0
    private var fadeJob: Task<Void, Never>?
    private var fading = false
    private var lastScroll = ContinuousClock.now

    init(_ element: NonInteractiveScrollbarElement) {
        self.element = element
        alpha = Animatable(element.isFadeEnabled ? Float(0) : 1, converter: .float, clock: nil)
    }
    override func onAttach() { lastOffset = element.state.scrollOffset }
    override func onDetach() { fadeJob?.cancel(); fadeJob = nil; fading = false }
    func onObservedReadsChanged() { invalidateDraw() }

    func draw(_ scope: ContentDrawScope) {
        scope.drawContent()
        let state = element.state
        var offset: CGFloat = 0, content: CGFloat = 0, viewport: CGFloat = 0, shown: Float = 0
        // Lazy layouts scroll by placing again, which doesn't draw again here: observe what is read.
        observeReads { offset = state.scrollOffset; content = state.contentSize; viewport = state.viewportSize; shown = alpha.value }
        if content <= viewport || viewport == 0 { return }
        if element.isFadeEnabled && offset != lastOffset {
            lastOffset = offset
            lastScroll = ContinuousClock.now
            if alpha.targetValue == 0 || !fading { show() }
        }
        let a = element.isFadeEnabled ? shown : 1
        let thumb = element.thumbColor.copy(alpha: element.thumbColor.alpha * a)
        let track = element.trackColor.copy(alpha: element.trackColor.alpha * a)
        if thumb.alpha <= 0 && track.alpha <= 0 { return }
        guard let g = element.geometry(scope.size, layoutDirection, offset: offset, contentSize: content, viewportSize: viewport) else { return }
        if track.alpha > 0 { scope.drawRect(track, topLeft: g.track.origin, size: g.track.size) }
        if thumb.alpha > 0 { scope.drawRoundRect(thumb, topLeft: g.thumb.origin, size: g.thumb.size, cornerRadius: element.thickness / 2) }
    }

    /// Shows the bar at once, and fades it out when nothing has scrolled for the delay.
    private func show() {
        fadeJob?.cancel()
        fading = true
        fadeJob = coroutineScope.launch { [weak self] in
            guard let self else { return }
            alpha.snapTo(1)
            // The delay starts again at every scroll: it ends that long after the last.
            while true {
                let left = lastScroll + .milliseconds(max(element.fadeDelayMillis, 0)) - ContinuousClock.now
                if left <= .zero { break }
                try? await Task.sleep(for: left)
                if Task.isCancelled { return }
            }
            await alpha.animateTo(0, animationSpec: tween(durationMillis: element.fadeDurationMillis))
            if !Task.isCancelled { fading = false }
        }
    }
}
#endif
