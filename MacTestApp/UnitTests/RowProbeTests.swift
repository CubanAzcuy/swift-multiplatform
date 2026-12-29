#if canImport(UIKit) && !os(tvOS) && !targetEnvironment(macCatalyst)
import SwiftUI
import UIKit
import XCTest

final class RowProbeTests: XCTestCase {
    @MainActor func testRows() throws {
        struct Page: View {
            @State var on = false; @State var v = 0.5; @State var seg = 0; @State var n = 0; @State var t = ""; @State var d = Date(timeIntervalSince1970: 0)
            var body: some View {
                List {
                    Text("one line")
                    Text("two\nlines")
                    Text("three\nlines\nhere")
                    Button("Plain") {}
                    Button("Bordered") {}.buttonStyle(.bordered)
                    Button("Large") {}.buttonStyle(.bordered).controlSize(.large)
                    Picker("", selection: $seg) { Text("One").tag(0); Text("Two").tag(1) }.pickerStyle(.segmented)
                    Group {
                        Slider(value: $v); Stepper("Steps", value: $n); Toggle("Toggle", isOn: $on); TextField("Name", text: $t); DatePicker("Date", selection: $d); ProgressView()
                        Text("two\nlines").font(.caption)
                    }
                    ForEach([20, 30, 40, 60, 100], id: \.self) { h in Color.red.frame(width: 50, height: CGFloat(h)) }
                }
            }
        }
        let names = "text1 text2 text3 plain bordered large segmented slider stepper toggle field date progress caption2 h20 h30 h40 h60 h100".split(separator: " ")
        for (size, name) in [(UIContentSizeCategory.extraSmall, "XS"), (.large, "L"), (.extraExtraExtraLarge, "XXXL"), (.accessibilityMedium, "AX1")] {
            for plain in [false, true] {
                let host = plain ? UIHostingController(rootView: AnyView(Page().listStyle(.plain))) : UIHostingController(rootView: AnyView(Page()))
                let w = UIWindow(windowScene: UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first!)
                w.traitOverrides.preferredContentSizeCategory = size
                w.frame = CGRect(x: 0, y: 0, width: 390, height: 2400); w.rootViewController = host; w.isHidden = false
                w.layoutIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.5))
                var all: [UIView] = [w], cv: UICollectionView?
                while let x = all.popLast() { if let c = x as? UICollectionView { cv = c; break }; all += x.subviews }
                let c = try XCTUnwrap(cv)
                let heights = (0 ..< c.numberOfItems(inSection: 0)).map { c.layoutAttributesForItem(at: IndexPath(item: $0, section: 0))?.frame.height ?? -1 }
                print("ROWS|\(UIDevice.current.userInterfaceIdiom.rawValue)|\(name)|\(plain ? "plain" : "grouped")|" + heights.enumerated().map { "\($0.offset < names.count ? String(names[$0.offset]) : "?") \((Double($0.element) * 100).rounded() / 100)" }.joined(separator: ", "))
                w.isHidden = true
            }
        }
    }
}
#endif
