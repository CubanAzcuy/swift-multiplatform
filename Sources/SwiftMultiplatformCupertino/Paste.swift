#if canImport(UIKit) && !os(tvOS)
import UIKit
import UniformTypeIdentifiers
import SwiftMultiplatform

/// SwiftUI's `PasteButton`: the system's own control, because only that may read the clipboard without asking the user first.
public func PasteButton(supportedContentTypes: [UTType], labelStyle: LabelStyle = .titleAndIcon, borderShape: ButtonBorderShape = .automatic, tint: Color? = nil,
                        modifier: Modifier = .empty, file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                        payloadAction: @escaping ([NSItemProvider]) -> Void) {
    let color = (tint ?? currentTint).uiColor, capsule = borderShape == .capsule
    let size = remember(file: file, line: line, column: column) { mutableStateOf(CGSize.zero) }
    let set = { (v: PasteHost) in v.onSize = { if size.value != $0 { size.value = $0 } }; v.set(types: supportedContentTypes.map(\.identifier), style: labelStyle, capsule: capsule, tint: color, action: payloadAction) }
    UIKitView(factory: { let v = PasteHost(); set(v); return v }, modifier: size.value == .zero ? modifier : modifier.size(size.value.width, size.value.height), update: set, file: file, line: line, column: column)
}
/// `PasteButton(payloadType: String.self)`.
public func PasteButton(labelStyle: LabelStyle = .titleAndIcon, borderShape: ButtonBorderShape = .automatic, tint: Color? = nil, modifier: Modifier = .empty,
                        file: StaticString = #fileID, line: UInt = #line, column: UInt = #column, onPaste: @escaping ([String]) -> Void) {
    PasteButton(supportedContentTypes: [.plainText], labelStyle: labelStyle, borderShape: borderShape, tint: tint, modifier: modifier, file: file, line: line, column: column) { items in
        let group = DispatchGroup()
        nonisolated(unsafe) var out = [String?](repeating: nil, count: items.count)
        for (i, item) in items.enumerated() where item.canLoadObject(ofClass: NSString.self) {
            group.enter()
            _ = item.loadObject(ofClass: NSString.self) { s, _ in
                let text = s as? String
                DispatchQueue.main.async { out[i] = text; group.leave() }
            }
        }
        group.notify(queue: .main) { onPaste(out.compactMap { $0 }) }
    }
}

final class PasteHost: UIView {
    private var control: UIPasteControl?, look: [AnyHashable] = [], action: (([NSItemProvider]) -> Void)?
    func set(types: [String], style: LabelStyle, capsule: Bool, tint: UIColor, action: @escaping ([NSItemProvider]) -> Void) {
        self.action = action
        let next: [AnyHashable] = [types, style, capsule, tint]
        guard next != look else { return }
        look = next
        control?.removeFromSuperview()
        let c = UIPasteControl.Configuration()
        c.baseBackgroundColor = tint; c.baseForegroundColor = .white
        c.displayMode = style == .iconOnly ? .iconOnly : style == .titleOnly ? .labelOnly : .iconAndLabel
        if capsule { c.cornerStyle = .capsule } else { c.cornerStyle = .fixed; c.cornerRadius = 6 }
        let v = UIPasteControl(configuration: c)
        pasteConfiguration = UIPasteConfiguration(acceptableTypeIdentifiers: types)
        v.target = self
        addSubview(v); control = v
        measure()
    }
    override func paste(itemProviders: [NSItemProvider]) { action?(itemProviders) }
    /// Another process draws the control, and tells its size some frames after it came to a window.
    var onSize: ((CGSize) -> Void)?
    private var size = CGSize.zero, wait: Task<Void, Never>?
    private func measure() {
        wait?.cancel()
        guard window != nil else { return }
        wait = Task { @MainActor [weak self] in
            for _ in 0..<240 {
                guard let self, !Task.isCancelled, let c = self.control, self.window != nil else { return }
                // It only starts on its size when asked for one and laid out.
                c.sizeToFit(); c.setNeedsLayout(); c.layoutIfNeeded()
                let s = c.intrinsicContentSize
                if s.width > 0, s.height > 0 {
                    if s != self.size { self.size = s; self.invalidateIntrinsicContentSize(); self.onSize?(s) }
                    self.setNeedsLayout()
                    return
                }
                try? await Task.sleep(nanoseconds: 16_000_000)
            }
        }
    }
    override func didMoveToWindow() { super.didMoveToWindow(); measure() }
    override var intrinsicContentSize: CGSize { size }
    override func sizeThatFits(_: CGSize) -> CGSize { size }
    override func layoutSubviews() { super.layoutSubviews(); control?.frame = bounds }
}

/// SwiftUI's `MultiDatePicker(_:selection:in:)`: the system's calendar with any number of chosen days.
public func MultiDatePicker(_ title: String, selection: some BindingConvertible<Set<DateComponents>>, in range: Range<Date>? = nil, modifier: Modifier = .empty,
                            file: StaticString = #fileID, line: UInt = #line, column: UInt = #column) {
    let b = selection.binding, days = b.wrappedValue, tint = currentTint.uiColor
    UIKitView(factory: { MultiDateView() }, modifier: modifier.semantics { $0.contentDescription = title }, update: { v in v.set(days, range: range, tint: tint) { b.wrappedValue = $0 } },
              file: file, line: line, column: column)
}

final class MultiDateView: UICalendarView, UICalendarSelectionMultiDateDelegate {
    private var onChange: ((Set<DateComponents>) -> Void)?, chosen: UICalendarSelectionMultiDate!, range: Range<Date>?
    init() {
        super.init(frame: .zero)
        calendar = .current; locale = .current
        chosen = UICalendarSelectionMultiDate(delegate: self); selectionBehavior = chosen
    }
    required init?(coder: NSCoder) { fatalError() }
    func set(_ days: Set<DateComponents>, range: Range<Date>?, tint: UIColor, onChange: @escaping (Set<DateComponents>) -> Void) {
        self.onChange = onChange; tintColor = tint
        if range != self.range {
            self.range = range
            availableDateRange = range.map { DateInterval(start: $0.lowerBound, end: $0.upperBound) } ?? DateInterval(start: .distantPast, end: .distantFuture)
        }
        if Set(chosen.selectedDates.map(Self.day)) != Set(days.map(Self.day)) { chosen.setSelectedDates(Array(days), animated: window != nil) }
    }
    private static func day(_ d: DateComponents) -> [Int?] { [d.year, d.month, d.day] }
    func multiDateSelection(_ s: UICalendarSelectionMultiDate, didSelectDate d: DateComponents) { onChange?(Set(s.selectedDates)) }
    func multiDateSelection(_ s: UICalendarSelectionMultiDate, didDeselectDate d: DateComponents) { onChange?(Set(s.selectedDates)) }
}
#endif
