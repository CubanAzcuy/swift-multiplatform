import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino

/// Drag and drop, received content and the clipboard, as Compose 1.13.1 has them. UIKit's sessions are played.
@MainActor
final class CompareDragTests: XCTestCase {
#if canImport(UIKit)
    class Session: NSObject, UIDragDropSession {
        var at = CGPoint.zero, items: [UIDragItem]
        init(_ providers: [NSItemProvider]) { items = providers.map(UIDragItem.init) }
        func location(in view: UIView) -> CGPoint { at }
        var allowsMoveOperation: Bool { true }
        var isRestrictedToDraggingApplication: Bool { false }
        func hasItemsConforming(toTypeIdentifiers t: [String]) -> Bool { items.contains { i in t.contains { i.itemProvider.hasItemConformingToTypeIdentifier($0) } } }
        func canLoadObjects(ofClass c: any NSItemProviderReading.Type) -> Bool { items.contains { $0.itemProvider.canLoadObject(ofClass: c) } }
    }
    final class Drop: Session, UIDropSession {
        var localDragSession: UIDragSession? { nil }
        var progressIndicatorStyle = UIDropSessionProgressIndicatorStyle.none
        func loadObjects(ofClass c: any NSItemProviderReading.Type, completion: @escaping ([any NSItemProviderReading]) -> Void) -> Progress { Progress() }
        let progress = Progress()
    }
    final class Drag: Session, UIDragSession { var localContext: Any? }
#endif

    final class Log: DragAndDropTarget {
        let name: String; let out: (String) -> Void
        init(_ n: String, _ o: @escaping (String) -> Void) { name = n; out = o }
        func onStarted(_ event: DragAndDropEvent) { out("\(name) started") }
        func onEntered(_ event: DragAndDropEvent) { out("\(name) entered") }
        func onMoved(_ event: DragAndDropEvent) { out("\(name) moved") }
        func onExited(_ event: DragAndDropEvent) { out("\(name) exited") }
        func onEnded(_ event: DragAndDropEvent) { out("\(name) ended") }
        func onDrop(_ event: DragAndDropEvent) -> Bool { out("\(name) drop"); return true }
    }
#if canImport(UIKit)
    private func run(_ content: @escaping () -> Void, _ check: (ComposeUiTest, UIKitDragAndDropManager) throws -> Void) throws {
        try runComposeUiTest(size: CGSize(width: 300, height: 400)) { t in
            try t.setContent { Box(Modifier.empty.fillMaxSize()) { content() } }
            try check(t, try XCTUnwrap(t.view?.uiKitDragAndDropManager))
        }
    }
#endif

    // DragAndDropNodeTest: a target in another.
#if canImport(UIKit)
    func testTheInnerTargetGetsTheDropAndTheOuterOneIsLeft() throws {
        var log: [String] = []
        let outer = Log("outer") { log.append($0) }, inner = Log("inner") { log.append($0) }, off = Log("off") { log.append($0) }
        try run({
            Box(Modifier.empty.size(200, 200).dragAndDropTarget(shouldStartDragAndDrop: { _ in true }, target: outer)) {
                Box(Modifier.empty.size(100, 100).dragAndDropTarget(shouldStartDragAndDrop: { _ in true }, target: inner)) {
                    Box(Modifier.empty.size(50, 50).dragAndDropTarget(shouldStartDragAndDrop: { _ in false }, target: off)) {}
                }
            }
        }) { _, m in
            let i = UIDropInteraction(delegate: m), s = Drop([NSItemProvider(object: "a" as NSString)])
            func move(_ x: CGFloat, _ y: CGFloat) -> UIDropOperation { s.at = CGPoint(x: x, y: y); return m.dropInteraction(i, sessionDidUpdate: s).operation }
            XCTAssertTrue(m.dropInteraction(i, canHandle: s))
            XCTAssertEqual(log, ["outer started", "inner started"]); log = []
            m.dropInteraction(i, sessionDidEnter: s)
            XCTAssertEqual(move(150, 150), .copy)
            XCTAssertEqual(log, ["outer entered", "outer moved"]); log = []
            XCTAssertEqual(move(150, 151), .copy)
            XCTAssertEqual(log, ["outer moved"]); log = []
            XCTAssertEqual(move(20, 20), .copy)
            XCTAssertEqual(log, ["inner entered", "inner moved", "outer exited"]); log = []
            XCTAssertEqual(move(150, 150), .copy)
            XCTAssertEqual(log, ["outer entered", "outer moved", "inner exited"]); log = []
            XCTAssertEqual(move(250, 250), .forbidden)
            XCTAssertEqual(log, ["outer exited"]); log = []
            _ = move(20, 20); log = []
            m.dropInteraction(i, performDrop: s)
            XCTAssertEqual(log, ["inner drop"]); log = []
            m.dropInteraction(i, sessionDidEnd: s)
            XCTAssertEqual(log, ["outer ended", "inner ended"]); log = []
            XCTAssertTrue(m.dropInteraction(i, canHandle: s), "and again")
            XCTAssertEqual(log, ["outer started", "inner started"])
        }
    }

    func testTheInnerSourceStartsWithAPictureOfItsOwn() throws {
        var at: CGPoint?, outer = 0
        try run({
            Box(Modifier.empty.dragAndDropSource { _ in outer += 1; return .text("outer") }.size(200, 200)) {
                Box(Modifier.empty.offset(x: 50, y: 60).dragAndDropSource(drawDragDecoration: { $0.drawRect(.red) }) { at = $0; return .text("inner") }.size(40, 40)) {}
            }
        }) { t, m in
            let i = UIDragInteraction(delegate: m), s = Drag([]); s.at = CGPoint(x: 60, y: 80)
            let items = m.dragInteraction(i, itemsForBeginning: s)
            XCTAssertEqual(items.first?.localObject as? String, "inner"); XCTAssertEqual(at, CGPoint(x: 10, y: 20)); XCTAssertEqual(outer, 0)
            let item = try XCTUnwrap(items.first), shown = try XCTUnwrap(m.dragInteraction(i, previewForLifting: item, session: s))
            XCTAssertEqual(shown.view.bounds.size, CGSize(width: 40, height: 40)); XCTAssertEqual(shown.target.center, CGPoint(x: 70, y: 80))
            let picture = try XCTUnwrap((shown.view as? UIImageView)?.image?.cgImage)
            var px = [UInt8](repeating: 0, count: 4)
            let c = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            c.draw(picture, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            XCTAssertGreaterThan(px[0], 200); XCTAssertLessThan(px[2], 90); XCTAssertEqual(px[3], 255)
            s.at = CGPoint(x: 150, y: 150)
            XCTAssertEqual(m.dragInteraction(i, itemsForBeginning: s).first?.localObject as? String, "outer")
            s.at = CGPoint(x: 250, y: 250)
            XCTAssertTrue(m.dragInteraction(i, itemsForBeginning: s).isEmpty)
        }
    }
#endif

    // ReceiveContentTest: the inner receiver first, the rest goes on; the outer one is entered once.
#if canImport(UIKit)
    func testReceiversShareWhatIsDropped() throws {
        final class R: ReceiveContentListener {
            let name: String, takes: MediaType; var log: [String] = []
            init(_ n: String, _ t: MediaType) { name = n; takes = t }
            func onDragStart() { log.append("start") }
            func onDragEnd() { log.append("end") }
            func onDragEnter() { log.append("enter") }
            func onDragExit() { log.append("exit") }
            func onReceive(_ c: TransferableContent) -> TransferableContent? {
                XCTAssertEqual(c.source, .dragAndDrop)
                log.append("\(c.clipEntry.itemProviders.count) \(c.hasMediaType(takes))")
                return c.consume { $0.hasItemConformingToTypeIdentifier(takes == .Image ? "public.image" : "public.text") }
            }
        }
        let outer = R("outer", .Text), inner = R("inner", .Image)
        try run({
            Box(Modifier.empty.contentReceiver(outer).size(200, 200)) { Box(Modifier.empty.contentReceiver(inner).size(100, 100)) {} }
        }) { _, m in
            let png = NSItemProvider(); png.registerDataRepresentation(forTypeIdentifier: "public.png", visibility: .all) { $0(Data(), nil); return nil }
            let i = UIDropInteraction(delegate: m), s = Drop([NSItemProvider(object: "a" as NSString), png])
            XCTAssertTrue(m.dropInteraction(i, canHandle: s))
            s.at = CGPoint(x: 150, y: 150); _ = m.dropInteraction(i, sessionDidUpdate: s)
            s.at = CGPoint(x: 20, y: 20); _ = m.dropInteraction(i, sessionDidUpdate: s)
            m.dropInteraction(i, performDrop: s); m.dropInteraction(i, sessionDidEnd: s)
            XCTAssertEqual(inner.log, ["start", "enter", "2 true", "end"])
            XCTAssertEqual(outer.log, ["start", "enter", "1 true", "end"])
        }
    }

    func testMediaTypes() {
        let c = TransferableContent(clipEntry: ClipEntry([]), clipMetadata: ClipMetadata(["public.png", "public.html"]), source: .clipboard)
        XCTAssertTrue(c.hasMediaType(.Image)); XCTAssertTrue(c.hasMediaType(.Text)); XCTAssertTrue(c.hasMediaType(.HtmlText)); XCTAssertTrue(c.hasMediaType(.All))
        XCTAssertFalse(c.hasMediaType(.PlainText)); XCTAssertFalse(c.hasMediaType(MediaType("video/*"))); XCTAssertTrue(c.hasMediaType(MediaType("image/png")))
        XCTAssertEqual(MediaType("image/*"), .Image)
    }
#endif

#if canImport(UIKit)
    /// A target that leaves during a drag is out of the session.
    func testARemovedTargetHearsNothingMore() throws {
        var log: [String] = []
        let shown = mutableStateOf(true), outer = Log("outer") { log.append($0) }, inner = Log("inner") { log.append($0) }
        try run({
            Box(Modifier.empty.size(200, 200).dragAndDropTarget(shouldStartDragAndDrop: { _ in true }, target: outer)) {
                if shown.value { Box(Modifier.empty.size(100, 100).dragAndDropTarget(shouldStartDragAndDrop: { _ in true }, target: inner)) {} }
            }
        }) { t, m in
            let i = UIDropInteraction(delegate: m), s = Drop([NSItemProvider(object: "a" as NSString)])
            func move(_ x: CGFloat, _ y: CGFloat) -> UIDropOperation { s.at = CGPoint(x: x, y: y); return m.dropInteraction(i, sessionDidUpdate: s).operation }
            XCTAssertTrue(m.dropInteraction(i, canHandle: s))
            m.dropInteraction(i, sessionDidEnter: s)
            _ = move(20, 20)
            shown.value = false
            try t.waitForIdle()
            log = []
            XCTAssertEqual(move(20, 21), .copy)
            _ = move(20, 22)
            m.dropInteraction(i, sessionDidEnd: s)
            XCTAssertFalse(log.contains { $0.hasPrefix("inner") }, "\(log)")
            XCTAssertTrue(log.contains("outer entered"), "\(log)")
        }
    }
#endif
}
