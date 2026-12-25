#if canImport(UIKit) && canImport(VisionKit) && !os(tvOS)
import UIKit
import VisionKit

// Live Text / Visual Look Up on Compose images (VisionKit ImageAnalysisInteraction). Compose has no counterpart
// (Android uses ML Kit in app code). The image draws through Metal as usual; a transparent native view over it
// carries the interaction, which draws its own highlights and text selection. It takes touches only on text and
// interactive items; everything else falls through to Compose.

/// The view that carries the ImageAnalysisInteraction.
@available(iOS 16.0, macCatalyst 17.0, *)
final class LiveTextOverlayView: UIView, ImageAnalysisInteractionDelegate {
    let interaction = ImageAnalysisInteraction()
    /// The image's rect in this view (unit coordinates), from ContentScale and Alignment.
    /// VisionKit is told: the image's rect arrives after the first analysis and changes with the size.
    var contentsRectUnit = CGRect(x: 0, y: 0, width: 1, height: 1) { didSet { if contentsRectUnit != oldValue { interaction.setContentsRectNeedsUpdate() } } }
    private var analyzed: ObjectIdentifier?
    private var task: Task<Void, Never>?
    /// Analysis finished (tests / diagnostics).
    private(set) var hasAnalysis = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        interaction.delegate = self
        interaction.preferredInteractionTypes = .automatic
        addInteraction(interaction)
    }
    required init?(coder: NSCoder) { fatalError() }

    func analyze(_ bitmap: ImageBitmap, types: ImageAnalyzer.AnalysisTypes) {
        let id = ObjectIdentifier(bitmap)
        guard analyzed != id else { return }
        analyzed = id
        task?.cancel()
        interaction.analysis = nil
        hasAnalysis = false
        guard ImageAnalyzer.isSupported else { return }
        let image = bitmap.cgImage
        task = Task { [weak self] in
            let config = ImageAnalyzer.Configuration(types)
            let analysis = try? await ImageAnalyzer().analyze(image, orientation: .up, configuration: config)
            guard let self, !Task.isCancelled, self.analyzed == id else { return }
            self.interaction.analysis = analysis
            self.hasAnalysis = analysis != nil
        }
    }

    func contentsRect(for interaction: ImageAnalysisInteraction) -> CGRect { contentsRectUnit }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard interaction.analysis != nil,
              interaction.hasActiveTextSelection || interaction.hasInteractiveItem(at: point)
        else { return nil }
        return super.hitTest(point, with: event)
    }

    deinit { task?.cancel() }
}

/// Unit rect of an image of `src` size drawn into `dst` with `contentScale` and `alignment`.
func imageContentsRect(src: CGSize, dst: CGSize, contentScale: ContentScale, alignment: Alignment, layoutDirection: LayoutDirection = .ltr) -> CGRect {
    guard src.width > 0, src.height > 0, dst.width > 0, dst.height > 0 else { return CGRect(x: 0, y: 0, width: 1, height: 1) }
    let f = contentScale.computeScaleFactor(src, dst)
    let size = CGSize(width: src.width * f.scaleX, height: src.height * f.scaleY)
    let origin = alignment.align(size, dst, layoutDirection)
    return CGRect(x: origin.x / dst.width, y: origin.y / dst.height, width: size.width / dst.width, height: size.height / dst.height)
}

/// `Image(bitmap:)` with Live Text and Visual Look Up (select / copy text, data detectors, subject lifting).
/// iOS 16+; elsewhere, or where analysis isn't supported, a plain Image.
public func LiveTextImage(bitmap: ImageBitmap, contentDescription: String?, modifier: Modifier = .empty,
                          alignment: Alignment = .center, contentScale: ContentScale = .fit,
                          analysisTypes: ImageAnalyzer.AnalysisTypes = [.text, .machineReadableCode, .visualLookUp],
                          file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    Box(modifier, file: file, line: line, column: column) {
        Image(bitmap: bitmap, contentDescription: contentDescription, modifier: Modifier.matchParentSize(),
              alignment: alignment, contentScale: contentScale, file: file, line: line, column: column &+ 1)
        if #available(iOS 16.0, macCatalyst 17.0, *) {
            let size = remember(file: file, line: line, column: column &+ 2) { mutableStateOf(CGSize.zero) }
            let dst = size.value                     // read in composition: a new size recomposes and updates
            let direction = LocalLayoutDirection.current
            UIKitView(factory: { LiveTextOverlayView() },
                      modifier: Modifier.matchParentSize().onSizeChanged { size.value = $0 },
                      update: { v in
                          v.contentsRectUnit = imageContentsRect(src: CGSize(width: bitmap.width, height: bitmap.height),
                                                                 dst: dst, contentScale: contentScale, alignment: alignment, layoutDirection: direction)
                          v.analyze(bitmap, types: analysisTypes)
                      }, file: file, line: line, column: column &+ 3)
        }
    }
}
#endif
