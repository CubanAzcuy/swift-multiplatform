import XCTest
import UIKit

/// Reads layout metrics of real UIKit components (iOS simulator) for the Cupertino components.
/// Prints `NATIVE_METRIC <name> <value>` lines.
@MainActor
final class NativeMetricsProbeTests: XCTestCase, UITableViewDataSource {
    private var window: UIWindow!
    override func setUp() {
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
        window.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
    }
    override func tearDown() { window.isHidden = true; window = nil }

    func m(_ name: String, _ v: Any) { print("NATIVE_METRIC \(name) \(v)") }
    func font(_ f: UIFont?) -> String {
        guard let f else { return "nil" }
        let w = (f.fontDescriptor.object(forKey: .traits) as? [UIFontDescriptor.TraitKey: Any])?[.weight] ?? "?"
        return "\(f.pointSize)pt w=\(w) \(f.fontName)"
    }
    func tree(_ v: UIView, _ d: Int = 0, max: Int = 6) {
        guard d <= max else { return }
        print("NATIVE_TREE " + String(repeating: "  ", count: d) + "\(type(of: v)) \(v.frame) r=\(v.layer.cornerRadius) a=\(v.alpha) bg=\(v.backgroundColor.map { "\($0)" } ?? "-")" + ((v as? UILabel).map { " text='\($0.text ?? "")' \(font($0.font)) color=\($0.textColor!)" } ?? ""))
        for s in v.subviews { tree(s, d + 1, max: max) }
    }

    func numberOfSections(in tableView: UITableView) -> Int { 2 }
    func tableView(_ t: UITableView, numberOfRowsInSection s: Int) -> Int { 3 }
    func tableView(_ t: UITableView, titleForHeaderInSection s: Int) -> String? { "Header" }
    func tableView(_ t: UITableView, titleForFooterInSection s: Int) -> String? { "Footer text" }
    func tableView(_ t: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let c = UITableViewCell(style: .value1, reuseIdentifier: nil)
        var cfg = c.defaultContentConfiguration(); cfg.text = "Row \(ip.row)"; cfg.secondaryText = "Detail"
        if ip.row == 1 { cfg.image = UIImage(systemName: "star") }
        c.contentConfiguration = cfg
        c.accessoryType = ip.row == 0 ? .disclosureIndicator : .none
        return c
    }

    func testInsetGroupedTable() {
        let t = UITableView(frame: window.bounds, style: .insetGrouped)
        t.dataSource = self
        window.rootViewController!.view.addSubview(t)
        t.reloadData(); t.layoutIfNeeded()
        m("table.rowHeight", t.rectForRow(at: IndexPath(row: 0, section: 0)).height)
        XCTAssertGreaterThan(t.rectForRow(at: IndexPath(row: 0, section: 0)).height, 20)
        m("table.estimatedRowHeight", t.estimatedRowHeight)
        m("table.separatorInset", t.separatorInset)
        m("table.layoutMargins", t.layoutMargins)
        m("table.section0.header", t.rectForHeader(inSection: 0))
        m("table.section0", t.rect(forSection: 0))
        m("table.section1.header", t.rectForHeader(inSection: 1))
        m("table.footer0", t.rectForFooter(inSection: 0))
        for r in 0..<3 {
            if let c = t.cellForRow(at: IndexPath(row: r, section: 0)) {
                m("table.cell\(r).frame", c.frame)
                m("table.cell\(r).separatorInset", c.separatorInset)
                m("table.cell\(r).layoutMargins", c.layoutMargins)
                tree(c, 0, max: 4)
            }
        }
        if let h = t.headerView(forSection: 0) { tree(h, 0, max: 3) }
        if let f = t.footerView(forSection: 0) { tree(f, 0, max: 3) }
        // Section background corner radius.
        func all(_ v: UIView) -> [UIView] { [v] + v.subviews.flatMap(all) }
        for v in all(t) where v.layer.cornerRadius > 0 { m("table.rounded \(type(of: v))", "\(v.frame) r=\(v.layer.cornerRadius) curve=\(v.layer.cornerCurve.rawValue)") }
        m("color.groupedBg", UIColor.systemGroupedBackground.resolvedColor(with: t.traitCollection))
        m("color.cellBg", UIColor.secondarySystemGroupedBackground.resolvedColor(with: t.traitCollection))
        m("color.separator", UIColor.separator.resolvedColor(with: t.traitCollection))
        m("color.highlight", UIColor.systemGray4.resolvedColor(with: t.traitCollection))
    }

    func testNavigationBar() {
        let root = UIViewController(); root.title = "Settings"; root.view.backgroundColor = .systemBackground
        let sv = UIScrollView(frame: root.view.bounds); sv.contentSize = CGSize(width: 10, height: 3000)
        root.view.addSubview(sv)
        let nav = UINavigationController(rootViewController: root)
        nav.navigationBar.prefersLargeTitles = true
        window.rootViewController = nav
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        m("nav.large.frame", nav.navigationBar.frame)
        m("nav.safeTop", window.safeAreaInsets)
        tree(nav.navigationBar, 0, max: 7)
        let next = UIViewController(); next.title = "Detail"; next.view.backgroundColor = .systemBackground
        next.navigationItem.largeTitleDisplayMode = .never
        nav.pushViewController(next, animated: false)
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        m("nav.inline.frame", nav.navigationBar.frame)
        XCTAssertGreaterThan(nav.navigationBar.frame.height, 30)
        tree(nav.navigationBar, 0, max: 7)
    }

    func testTabBar() {
        let tc = UITabBarController()
        tc.viewControllers = ["Home", "Search", "Profile"].enumerated().map { i, n in
            let v = UIViewController(); v.tabBarItem = UITabBarItem(title: n, image: UIImage(systemName: ["house", "magnifyingglass", "person"][i]), tag: i); return v
        }
        window.rootViewController = tc
        window.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        m("tab.frame", tc.tabBar.frame)
        XCTAssertGreaterThan(tc.tabBar.frame.height, 30)
        tree(tc.tabBar, 0, max: 8)
    }

    func testAlertLayout() {
        let a = UIAlertController(title: "Title", message: "A message that is a little longer.", preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Cancel", style: .cancel)); a.addAction(UIAlertAction(title: "OK", style: .default))
        window.rootViewController!.present(a, animated: false)
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        tree(a.view, 0, max: 12)
        XCTAssertGreaterThan(a.view.bounds.height, 0)
        a.dismiss(animated: false)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    }

    /// Which alerts have their text in the middle: the frame, weight and alignment of every text.
    func testAlertTexts() {
        let long = "Do you want to remove this film from every one of your lists?", field: (UITextField) -> Void = { $0.placeholder = "Name" }
        let cases: [(String, String?, String?, Int, Bool)] = [
            ("title", "Sure?", nil, 2, false), ("long title", long, nil, 2, false), ("message", nil, "Sure?", 2, false), ("both", "Sure?", "Really?", 2, false),
            ("both long", long, long, 2, false), ("title, one button", "Sure?", nil, 1, false), ("title, three buttons", "Sure?", nil, 3, false),
            ("title and field", "Sure?", nil, 2, true), ("both and field", "Sure?", "Really?", 2, true), ("empty message", "Sure?", "", 2, false)]
        for (name, title, message, buttons, hasField) in cases {
            let a = UIAlertController(title: title, message: message, preferredStyle: .alert)
            for b in 0..<buttons { a.addAction(UIAlertAction(title: "B\(b)", style: b == 0 ? .cancel : .default)) }
            if hasField { a.addTextField(configurationHandler: field) }
            window.rootViewController!.present(a, animated: false)
            RunLoop.main.run(until: Date().addingTimeInterval(0.5))
            var views: [UIView] = [a.view], labels: [UILabel] = []
            while let v = views.popLast() { if let l = v as? UILabel { labels.append(l) }; views += v.subviews }
            let texts = labels.filter { !($0.text ?? "").isEmpty }.sorted { $0.convert(CGPoint.zero, to: a.view).y < $1.convert(CGPoint.zero, to: a.view).y }
            XCTAssertFalse(texts.isEmpty, name)
            for l in texts { print("ALERT|\(name)|\(a.view.bounds.size)|\(l.text!.prefix(9))|\(l.convert(l.bounds, to: a.view))|\(l.textAlignment.rawValue)|\(font(l.font))|\(l.textColor.resolvedColor(with: l.traitCollection))") }
            a.dismiss(animated: false)
            RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        }
    }

    /// On which side UIKit has the vertical bar in a right-to-left view.
    func testScrollBarSide() throws {
        for rtl in [false, true] {
            let s = UIScrollView(frame: CGRect(x: 40, y: 40, width: 300, height: 300))
            s.semanticContentAttribute = rtl ? .forceRightToLeft : .forceLeftToRight; s.contentSize = CGSize(width: 300, height: 2000)
            window.rootViewController!.view.addSubview(s); s.layoutIfNeeded(); s.flashScrollIndicators()
            s.contentOffset.y = 100; RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            let bar = try XCTUnwrap(s.subviews.first { "\(type(of: $0))".contains("ScrollIndicator") && $0.frame.height > $0.frame.width })
            print("BAR|rtl \(rtl)|\(bar.frame)|insets \(s.verticalScrollIndicatorInsets)")
            XCTAssertEqual(bar.frame.midX < 150, rtl, "the bar stands at the end of the line")
            s.removeFromSuperview()
        }
    }

    func testControls() {
        let host = window.rootViewController!.view!
        let seg = UISegmentedControl(items: ["One", "Two", "Three"]); seg.selectedSegmentIndex = 0
        let slider = UISlider(frame: CGRect(x: 20, y: 100, width: 300, height: 34)); slider.value = 0.5
        let stepper = UIStepper(); stepper.frame.origin = CGPoint(x: 20, y: 200)
        let progress = UIProgressView(frame: CGRect(x: 20, y: 300, width: 300, height: 4)); progress.progress = 0.5
        let page = UIPageControl(); page.numberOfPages = 5; page.frame = CGRect(x: 20, y: 400, width: 300, height: 26)
        let search = UISearchBar(frame: CGRect(x: 0, y: 500, width: 402, height: 56))
        let field = UITextField(frame: CGRect(x: 20, y: 600, width: 300, height: 34)); field.borderStyle = .roundedRect
        for v in [seg, slider, stepper, progress, page, search, field] as [UIView] { host.addSubview(v) }
        seg.frame = CGRect(x: 20, y: 20, width: 300, height: 32)
        host.layoutIfNeeded()
        for v in [seg, slider, stepper, progress, page, search, field] as [UIView] { XCTAssertGreaterThan(v.bounds.height, 0, "\(type(of: v))") }
        for (n, v) in [("segmented", seg), ("slider", slider), ("stepper", stepper), ("progress", progress), ("page", page), ("search", search), ("field", field)] as [(String, UIView)] {
            print("NATIVE_TREE == \(n)"); tree(v, 0, max: 7)
        }
        m("segmented.font", font((seg.titleTextAttributes(for: .normal)?[.font] as? UIFont)))
        m("slider.trackRect", slider.trackRect(forBounds: slider.bounds))
        m("slider.thumbRect", slider.thumbRect(forBounds: slider.bounds, trackRect: slider.trackRect(forBounds: slider.bounds), value: 0.5))
        m("textfield.font", font(field.font))
    }
}
