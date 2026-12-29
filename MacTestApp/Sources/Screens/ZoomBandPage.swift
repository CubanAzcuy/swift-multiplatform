#if canImport(UIKit) && !os(tvOS)
import UIKit

/// A UIScrollView that writes down what a pinch asked for and what it gave: `ZoomUITests.testNativeZoomBand`.
final class ZoomBandPage: UIViewController, UIScrollViewDelegate {
    private let start: CGFloat, scroll = UIScrollView(), inside = UIView(), log = UILabel()
    private var began: CGFloat = 1, pairs: [String] = []
    init(start: CGFloat) { self.start = start; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .white
        scroll.frame = view.bounds; scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        inside.frame = view.bounds; inside.backgroundColor = .systemTeal
        (scroll.minimumZoomScale, scroll.maximumZoomScale, scroll.delegate) = (1, 3, self)
        scroll.addSubview(inside); view.addSubview(scroll)
        log.frame = CGRect(x: 0, y: 60, width: view.bounds.width, height: 40); log.accessibilityIdentifier = "log"; log.text = "-"
        view.addSubview(log)
        scroll.zoomScale = start
    }
    func viewForZooming(in scrollView: UIScrollView) -> UIView? { inside }
    func scrollViewWillBeginZooming(_ scrollView: UIScrollView, with view: UIView?) { began = scrollView.zoomScale }
    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        guard let pinch = scrollView.pinchGestureRecognizer, pinch.state == .began || pinch.state == .changed else { return }
        pairs.append(String(format: "%.3f %.3f", began * pinch.scale, scrollView.zoomScale))
        log.text = pairs.joined(separator: ";")
    }
}
#endif
