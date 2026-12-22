import UIKit
import SwiftUI
import WebKit

/// Apple's scrolling containers side by side (`MC_NATIVE=scrollkinds`), to see whether they slow down alike. Every frame's offsets go to
/// Documents/scroll-kinds.txt: seconds, then one column per container in `names` order.
final class ScrollKindsController: UIViewController, UITableViewDataSource, UICollectionViewDataSource {
    static let names = ["scroll", "table", "collection", "List", "ScrollView", "web"]
    private var columns: [UIView] = []
    private var lines: [String] = []
    private var link: CADisplayLink?
    private var hosts: [UIViewController] = []
    private static let rows = 250

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        let scroll = UIScrollView()
        for i in 0..<Self.rows {
            let l = UILabel(frame: CGRect(x: 8, y: CGFloat(i) * 52, width: 100, height: 52)); l.text = "Row \(i)"; scroll.addSubview(l)
        }
        scroll.contentSize = CGSize(width: 100, height: CGFloat(Self.rows) * 52)
        let table = UITableView()
        table.rowHeight = 52; table.dataSource = self
        table.register(UITableViewCell.self, forCellReuseIdentifier: "c")
        let collection = UICollectionView(frame: .zero, collectionViewLayout: UICollectionViewCompositionalLayout.list(using: .init(appearance: .plain)))
        collection.dataSource = self
        collection.register(UICollectionViewListCell.self, forCellWithReuseIdentifier: "c")
        let list = UIHostingController(rootView: SwiftUI.List(0..<Self.rows, id: \.self) { SwiftUI.Text("Row \($0)") })
        let stack = UIHostingController(rootView: SwiftUI.ScrollView { SwiftUI.LazyVStack { SwiftUI.ForEach(0..<Self.rows, id: \.self) { SwiftUI.Text("Row \($0)").frame(height: 52) } } })
        hosts = [list, stack]
        hosts.forEach(addChild)
        let web = WKWebView()
        web.loadHTMLString("<meta name=viewport content='width=device-width'>" + (0..<Self.rows).map { "<div style='height:52px'>Row \($0)</div>" }.joined(), baseURL: nil)
        columns = [scroll, table, collection, list.view, stack.view, web]
        columns.forEach(view.addSubview)
        hosts.forEach { $0.didMove(toParent: self) }
        let l = CADisplayLink(target: self, selector: #selector(frame(_:)))
        l.add(to: .main, forMode: .common)
        link = l
        let secs = ProcessInfo.processInfo.environment["MC_TRACE_SECS"].flatMap(Double.init) ?? 40
        DispatchQueue.main.asyncAfter(deadline: .now() + secs) { [weak self] in self?.save() }
    }
    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let w = view.bounds.width / CGFloat(columns.count)
        for (i, c) in columns.enumerated() { c.frame = CGRect(x: CGFloat(i) * w, y: 0, width: w - 1, height: view.bounds.height) }
    }
    private func scrollView(in v: UIView) -> UIScrollView? {
        if let s = v as? UIScrollView { return s }
        for c in v.subviews { if let s = scrollView(in: c) { return s } }
        return nil
    }
    @objc private func frame(_ l: CADisplayLink) {
        lines.append(String(format: "%.4f ", l.timestamp) + columns.map { String(format: "%.2f", scrollView(in: $0)?.contentOffset.y ?? .nan) }.joined(separator: " "))
    }
    private func save() {
        link?.invalidate(); link = nil
        let head = zip(Self.names, columns).map { n, c in "# \(n) \(scrollView(in: c).map { "\(type(of: $0)) rate \($0.decelerationRate.rawValue)" } ?? "none")" }
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("scroll-kinds.txt")
        try? (head + lines).joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
    }
    func tableView(_ t: UITableView, numberOfRowsInSection s: Int) -> Int { Self.rows }
    func tableView(_ t: UITableView, cellForRowAt i: IndexPath) -> UITableViewCell {
        let c = t.dequeueReusableCell(withIdentifier: "c", for: i); c.textLabel?.text = "Row \(i.row)"; return c
    }
    func collectionView(_ c: UICollectionView, numberOfItemsInSection s: Int) -> Int { Self.rows }
    func collectionView(_ c: UICollectionView, cellForItemAt i: IndexPath) -> UICollectionViewCell {
        let cell = c.dequeueReusableCell(withReuseIdentifier: "c", for: i) as! UICollectionViewListCell
        var t = cell.defaultContentConfiguration(); t.text = "Row \(i.item)"; cell.contentConfiguration = t
        return cell
    }
}
