import AppKit

/// Apple's own Mac controls for the page "Compose vs AppKit": plain AppKit, as SwiftUI is the iPad's inside a Catalyst app.
@objc(AppKitPageImpl) final class AppKitPageImpl: NSObject, AppKitPage {
    private var host: NSView?
    override init() { super.init() }
    func attach(page: String, frame: CGRect, dark: Bool) {
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.contentView != nil && $0.styleMask.contains(.titled) }), let content = window.contentView else { return }
        let view = host ?? (page == "lists" ? NativeLists() : NativeControls())
        view.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        if view.superview !== content { content.addSubview(view, positioned: .above, relativeTo: nil) }
        view.frame = content.isFlipped ? frame : CGRect(x: frame.minX, y: content.bounds.height - frame.maxY, width: frame.width, height: frame.height)
        if host == nil, let what = ProcessInfo.processInfo.environment["MC_MAC_PRESS"] { (view as? NativeControls)?.press(what) }
        if host == nil, let spots = ProcessInfo.processInfo.environment["MC_MAC_CLICKS"] { click(spots, in: window) }
        host = view
    }
    /// MC_MAC_CLICKS="x,y x,y": clicks at these points (from the window's top left), a second apart, with events of its own through AppKit.
    private func click(_ spots: String, in window: NSWindow) {
        for (i, s) in spots.split(separator: " ").enumerated() {
            let n = s.split(separator: ",").compactMap { Double($0) }
            guard n.count == 2 else { continue }
            for (type, late) in [(NSEvent.EventType.leftMouseDown, 0.0), (.leftMouseUp, 0.08)] {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2 + Double(i) + late) {
                    let p = NSPoint(x: n[0], y: (window.contentView?.bounds.height ?? 0) - n[1])
                    if let e = NSEvent.mouseEvent(with: type, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                                  context: nil, eventNumber: i, clickCount: 1, pressure: type == .leftMouseDown ? 1 : 0) { NSApp.postEvent(e, atStart: false) }
                }
            }
        }
    }
    func detach() { host?.removeFromSuperview(); host = nil }
}

/// Rows from the top, as our column beside it.
private class Page: NSView {
    override var isFlipped: Bool { true }
    let rows = NSStackView()
    init() {
        super.init(frame: .zero)
        rows.orientation = .vertical; rows.alignment = .leading; rows.spacing = 10
        rows.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rows)
        NSLayoutConstraint.activate([rows.topAnchor.constraint(equalTo: topAnchor), rows.leadingAnchor.constraint(equalTo: leadingAnchor), rows.widthAnchor.constraint(equalTo: widthAnchor)])
        fill()
    }
    required init?(coder: NSCoder) { fatalError() }
    func fill() {}
    func row(_ views: [NSView], spacing: CGFloat = 8, align: NSLayoutConstraint.Attribute = .centerY) {
        let r = NSStackView(views: views); r.orientation = .horizontal; r.spacing = spacing; r.alignment = align
        rows.addArrangedSubview(r)
    }
    func wide(_ v: NSView) { rows.addArrangedSubview(v); v.widthAnchor.constraint(equalTo: rows.widthAnchor).isActive = true }
}

private final class NativeControls: Page {
    private func button(_ size: NSControl.ControlSize = .regular, _ set: (NSButton) -> Void = { _ in }) -> NSButton {
        let b = NSButton(title: "Button", target: nil, action: nil); b.bezelStyle = .push; b.controlSize = size
        b.font = .systemFont(ofSize: NSFont.systemFontSize(for: size)); set(b); return b
    }
    private func check(_ on: Bool, _ enabled: Bool = true) -> NSButton {
        let b = NSButton(checkboxWithTitle: "Label", target: nil, action: nil); b.state = on ? .on : .off; b.isEnabled = enabled; return b
    }
    private func toggle(_ on: Bool, _ enabled: Bool = true) -> NSView {
        let s = NSSwitch(); s.state = on ? .on : .off; s.isEnabled = enabled
        let r = NSStackView(views: [NSTextField(labelWithString: "Label"), s]); r.spacing = 8; return r
    }
    @objc private func pick(_ sender: NSButton) {}      // one action in one view makes the radio buttons a group

    /// MC_MAC_PRESS=slider|switch|segments: goes through a slow press and drag with events of its own, to photograph the pressed look.
    func press(_ what: String) {
        func find<T: NSView>(_ v: NSView, _ type: T.Type) -> T? { v as? T ?? v.subviews.lazy.compactMap { find($0, type) }.first }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [self] in
            guard let v: NSView = what == "slider" ? find(self, NSSlider.self) : what == "switch" ? find(self, NSSwitch.self) : what == "segments" ? find(self, NSSegmentedControl.self) : find(self, NSButton.self),
                  let window else { return }
            let from: CGFloat = what == "slider" ? 0.6 : what == "switch" ? 0.7 : 0.5, to: CGFloat = what == "slider" ? 0.3 : what == "switch" ? 0.3 : 0.85
            func send(_ type: NSEvent.EventType, _ f: CGFloat) {
                let p = v.convert(NSPoint(x: v.bounds.width * f, y: v.bounds.midY), to: nil)
                if let e = NSEvent.mouseEvent(with: type, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                              context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1) { NSApp.postEvent(e, atStart: false) }
            }
            var step = 0
            let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { timer in
                if step == 0 { send(.leftMouseDown, from) }
                else if step > 120, step <= 180 { send(.leftMouseDragged, from + (to - from) * CGFloat(step - 120) / 60) }
                else if step == 300 { send(.leftMouseUp, to); timer.invalidate() }
                step += 1
            }
            RunLoop.main.add(timer, forMode: .common)
        }
    }

    override func fill() {
        row([button(), button { $0.keyEquivalent = "\r" }, button { $0.isBordered = false; $0.contentTintColor = .secondaryLabelColor }, button { $0.isBordered = false }])
        var second = [button { $0.isEnabled = false }, button { $0.bezelColor = .controlAccentColor; $0.isEnabled = false }]
        if #available(macOS 26, *) {
            second += [button { $0.bezelStyle = .glass }, button { $0.bezelStyle = .glass; $0.bezelColor = .controlAccentColor; $0.tintProminence = .primary }]
        }
        row(second)
        var sizes: [NSControl.ControlSize] = [.mini, .small, .large]
        if #available(macOS 26, *) { sizes.append(.extraLarge) }
        row(sizes.map { button($0) })
        let push = NSButton(title: "Label", target: nil, action: nil); push.bezelStyle = .push; push.setButtonType(.pushOnPushOff); push.state = .on
        row([check(true), check(false), check(true, false), push], spacing: 16)
        row([toggle(true), toggle(false), toggle(true, false)], spacing: 16)
        for enabled in [true, false] { let s = NSSlider(value: 0.6, minValue: 0, maxValue: 1, target: nil, action: nil); s.isEnabled = enabled; wide(s) }
        let stepper = NSStepper(); stepper.maxValue = 10; stepper.doubleValue = 3
        let popup = NSPopUpButton(); popup.addItems(withTitles: ["Apple", "Pear", "Plum"]); popup.selectItem(withTitle: "Pear")
        let menu = NSPopUpButton(frame: .zero, pullsDown: true); menu.addItems(withTitles: ["Menu", "One", "Two"])
        row([NSTextField(labelWithString: "Label"), stepper, NSTextField(labelWithString: "Pick"), popup, menu])
        let segments = NSSegmentedControl(labels: ["Apple", "Pear", "Plum"], trackingMode: .selectOne, target: nil, action: nil); segments.selectedSegment = 1
        row([NSTextField(labelWithString: "Pick"), segments])
        let radios = NSStackView(views: ["Apple", "Pear", "Plum"].map { name in
            let b = NSButton(radioButtonWithTitle: name, target: self, action: #selector(pick)); b.state = name == "Pear" ? .on : .off; return b
        })
        radios.orientation = .vertical; radios.alignment = .leading; radios.spacing = 6
        row([NSTextField(labelWithString: "Pick"), radios], align: .top)
        let text = NSTextField(string: "Text"), empty = NSTextField(string: ""), secret = NSSecureTextField(string: "Text"), search = NSSearchField()
        empty.placeholderString = "Name"; search.placeholderString = "Search"
        for f in [text, empty, secret] { f.bezelStyle = .roundedBezel; wide(f) }
        let bar = NSProgressIndicator(); bar.isIndeterminate = false; bar.minValue = 0; bar.maxValue = 1; bar.doubleValue = 0.6; wide(bar)
        let line = NSBox(); line.boxType = .separator; wide(line)
        wide(search)
    }
}

/// A list, a source list and a group box; the settings form in the middle of our page is SwiftUI's alone.
private final class NativeLists: Page {
    private var sources: [Rows] = []
    override func fill() {
        add([("Fruit", nil), ("Apple", ""), ("Pear", ""), ("Plum", ""), ("Nuts", nil), ("Almond", "")], selected: 2, style: .inset, height: 170)
        add([("Mail", nil), ("Inbox", "tray"), ("Sent", "paperplane"), ("Trash", "trash")], selected: 1, style: .sourceList, height: 130)
        let box = NSBox(); box.title = "Group"; box.contentView = NSStackView(views: [NSTextField(labelWithString: "Content")]); wide(box)
    }
    private func add(_ rows: [(String, String?)], selected: Int, style: NSTableView.Style, height: CGFloat) {
        let table = NSTableView(), source = Rows(rows); sources.append(source)
        table.style = style; table.headerView = nil; table.addTableColumn(NSTableColumn(identifier: .init("name")))
        table.dataSource = source; table.delegate = source; table.floatsGroupRows = false
        table.selectRowIndexes([selected], byExtendingSelection: false)
        let scroll = NSScrollView(); scroll.documentView = table; scroll.hasVerticalScroller = true; scroll.drawsBackground = style != .sourceList
        wide(scroll); scroll.heightAnchor.constraint(equalToConstant: height).isActive = true
    }
}

/// Titles with a symbol's name, or none for a section's header.
private final class Rows: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    let rows: [(String, String?)]
    init(_ rows: [(String, String?)]) { self.rows = rows }
    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }
    func tableView(_ tableView: NSTableView, isGroupRow row: Int) -> Bool { rows[row].1 == nil }
    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool { rows[row].1 != nil }
    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        let cell = NSTableCellView(), text = NSTextField(labelWithString: rows[row].0), line = NSStackView(views: [text])
        if let symbol = rows[row].1, !symbol.isEmpty, let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) {
            let icon = NSImageView(image: image); line.insertArrangedSubview(icon, at: 0); cell.imageView = icon
        }
        line.translatesAutoresizingMaskIntoConstraints = false; cell.addSubview(line); cell.textField = text
        NSLayoutConstraint.activate([line.leadingAnchor.constraint(equalTo: cell.leadingAnchor), line.centerYAnchor.constraint(equalTo: cell.centerYAnchor)])
        return cell
    }
}
