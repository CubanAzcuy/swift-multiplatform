// SPDX-License-Identifier: Apache-2.0
// Drag and drop in a Linux window: one of the app's own by mouse and by finger, and what another app lets go here.
#if os(Linux)
import XCTest
import SwiftMultiplatformRuntime
@testable import SwiftMultiplatform

final class LinuxDragTests: XCTestCase {
    private final class Target: DragAndDropTarget {
        var said: [String] = [], text: String?, uris: [String] = [], own: Any?
        func onStarted(_ event: DragAndDropEvent) { said.append("started") }
        func onEntered(_ event: DragAndDropEvent) { said.append("entered") }
        func onExited(_ event: DragAndDropEvent) { said.append("exited") }
        func onEnded(_ event: DragAndDropEvent) { said.append("ended") }
        func onDrop(_ event: DragAndDropEvent) -> Bool {
            said.append("drop"); text = event.clipData?.items.first?.text; uris = event.clipData?.items.compactMap(\.uri) ?? []; own = event.localState
            return true
        }
    }
    /// A source in the upper half and a target in the lower one.
    @MainActor private func page(_ target: Target, takes mime: String = "text/plain", clicks: @escaping () -> Void = {}) -> Windowed {
        let w = Windowed {
            Column {
                // Not on the source itself: a clickable takes the press before the drag's detector, as in Compose.
                Box(Modifier.empty.size(400, 100).dragAndDropSource(drawDragDecoration: { $0.drawRect(.red) }) { _ in .text("hello", localObject: 7) })
                Box(Modifier.empty.size(400, 200).clickable { clicks() })
                Box(Modifier.empty.size(400, 100).dragAndDropTarget(shouldStartDragAndDrop: { $0.mimeTypes().contains(mime) }, target: target))
            }
        }
        // SkiaDrawingTests has the picture; here it only has to be made.
        SkiaPlayer.connect()
        w.host.settle()
        return w
    }

    func testTheMouseCarriesATextToItsTarget() {
        MainActor.assumeIsolated {
            let target = Target()
            var clicks = 0
            let w = page(target) { clicks += 1 }
            defer { w.host.close() }
            w.send(.move(x: 50, y: 50, buttons: 0, meta: 0, time: w.host.now), .button(down: true, x: 50, y: 50, buttons: 1, meta: 0, time: w.host.now))
            for y in stride(from: 60 as Float, through: 200, by: 20) { w.send(.move(x: 50, y: y, buttons: 1, meta: 0, time: w.host.now)) }
            XCTAssertTrue(w.input.isDragging)
            XCTAssertNotNil(w.window.picture)
            XCTAssertEqual(w.window.pictureAt.y, 200)
            XCTAssertEqual(target.said, ["started"])
            w.send(.move(x: 60, y: 350, buttons: 1, meta: 0, time: w.host.now), .move(x: 60, y: 200, buttons: 1, meta: 0, time: w.host.now))
            XCTAssertEqual(target.said, ["started", "entered", "exited"])
            w.send(.move(x: 60, y: 350, buttons: 1, meta: 0, time: w.host.now), .button(down: false, x: 60, y: 350, buttons: 0, meta: 0, time: w.host.now))
            XCTAssertEqual(target.said, ["started", "entered", "exited", "entered", "drop", "ended"])
            XCTAssertEqual(target.text, "hello")
            XCTAssertEqual(target.own as? Int, 7)
            XCTAssertFalse(w.input.isDragging)
            XCTAssertNil(w.window.picture)
            XCTAssertEqual(clicks, 0, "a drag over it is no click")
            w.click(50, 200)
            XCTAssertEqual(clicks, 1, "the mouse works as before")
        }
    }

    func testEscapeAndAnEmptyPlaceDropNothing() {
        MainActor.assumeIsolated {
            for escape in [true, false] {
                let target = Target(), w = page(target)
                defer { w.host.close() }
                w.send(.move(x: 50, y: 50, buttons: 0, meta: 0, time: w.host.now), .button(down: true, x: 50, y: 50, buttons: 1, meta: 0, time: w.host.now))
                for y in stride(from: 60 as Float, through: escape ? 350 : 200, by: 10) { w.send(.move(x: 50, y: y, buttons: 1, meta: 0, time: w.host.now)) }
                if escape { w.send(.key(down: true, code: 111, meta: 0, unicode: 0)) }
                w.send(.button(down: false, x: 50, y: escape ? 350 : 200, buttons: 0, meta: 0, time: w.host.now))
                XCTAssertFalse(target.said.contains("drop"))
                XCTAssertEqual(target.said.last, "ended")
                XCTAssertFalse(w.input.isDragging)
            }
        }
    }

    func testAFingerCarriesAfterALongPress() {
        MainActor.assumeIsolated {
            let target = Target(), w = page(target)
            defer { w.host.close() }
            w.input.handle(.finger(.down, id: 3, x: 50, y: 50, pressure: 1, time: w.host.now))
            w.host.advance(700)
            XCTAssertTrue(w.input.isDragging)
            for y in stride(from: 60 as Float, through: 350, by: 10) { w.send(.finger(.move, id: 3, x: 50, y: y, pressure: 1, time: w.host.now)) }
            w.send(.finger(.up, id: 3, x: 50, y: 350, pressure: 0, time: w.host.now))
            XCTAssertEqual(target.said, ["started", "entered", "drop", "ended"])
            XCTAssertEqual(target.text, "hello")
        }
    }

    func testAnotherAppsFilesAndText() {
        MainActor.assumeIsolated {
            let files = Target(), w = page(files, takes: "text/uri-list")
            w.send(.dropped(files: ["/home/me/a b.txt", "/tmp/ü"], text: nil, x: 50, y: 350))
            XCTAssertEqual(files.said, ["started", "entered", "drop", "ended"])
            XCTAssertEqual(files.uris, ["file:///home/me/a%20b.txt", "file:///tmp/%C3%BC"])
            XCTAssertNil(files.own)
            w.send(.dropped(files: [], text: "words", x: 50, y: 350))
            XCTAssertEqual(files.said.count, 4, "it takes no text")
            w.host.close()
            let text = Target(), v = page(text)
            v.send(.dropped(files: [], text: "words", x: 50, y: 150))
            XCTAssertFalse(text.said.contains("drop"), "beside the target")
            v.send(.dropped(files: [], text: "words", x: 50, y: 350))
            XCTAssertEqual(text.text, "words")
            v.host.close()
        }
    }
}
#endif
