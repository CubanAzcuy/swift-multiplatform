import XCTest

/// iPad: the test list stays, and no part of the screen goes black, through rotations, edge swipes and scrolling.
final class BlackAreaUITests: XCTestCase {
    func testRotateAndSwipe() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad)
        continueAfterFailure = true
        for screen in ["cupertino", "bars"] {
            let app = XCUIApplication()
            app.launchEnvironment = ["MC_SCREEN": screen, "MC_LIGHT": "1", "MC_NOPANEL": "1"]
            XCUIDevice.shared.orientation = .portrait
            app.launch()
            sleep(2)
            check(app, "\(screen) start")
            for (i, o) in [UIDeviceOrientation.landscapeLeft, .portrait, .landscapeRight, .portrait].enumerated() {
                XCUIDevice.shared.orientation = o
                app.swipeUp(velocity: .fast)                         // still turning
                check(app, "\(screen) turn \(i)")
                let w = app.windows.firstMatch
                // Swipes that used to close the list: from the left edge, and leftward over the list.
                w.coordinate(withNormalizedOffset: CGVector(dx: 0.005, dy: 0.5)).press(forDuration: 0.02, thenDragTo: w.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
                w.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.6)).press(forDuration: 0.02, thenDragTo: w.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.6)))
                app.swipeDown(velocity: .fast)
                check(app, "\(screen) swipes \(i)")
            }
        }
    }

    /// The keyboard comes and goes: nothing black is left where it was.
    func testTheKeyboard() throws {
        let app = XCUIApplication()
        app.launchEnvironment = ["MC_SCREEN": "input", "MC_LIGHT": "1", "MC_NOPANEL": "1"]
        app.launch()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        check(app, "keyboard before", list: pad)
        for i in 0..<2 {
            field.tap()
            try XCTSkipUnless(app.keyboards.firstMatch.waitForExistence(timeout: 5), "the simulator uses the Mac's keyboard")
            sleep(1)
            check(app, "keyboard \(i)", list: pad)
            app.typeText("a\n")
            if app.keyboards.firstMatch.exists { app.swipeDown(velocity: .fast) }
            sleep(1)
            check(app, "keyboard closed \(i)", list: pad)
        }
    }

    private func check(_ app: XCUIApplication, _ name: String, list: Bool = true) {
        let shot = XCUIScreen.main.screenshot()
        let a = XCTAttachment(screenshot: shot); a.name = name.replacingOccurrences(of: " ", with: "-"); a.lifetime = .keepAlways; add(a)
        if list { XCTAssertTrue(app.staticTexts["Tests"].firstMatch.isHittable, "\(name): the list is gone") }
        guard let img = shot.image.cgImage else { return XCTFail("no pixels") }
        let w = 160, h = 160
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let c = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
        let black = stride(from: 0, to: px.count, by: 4).filter { max(px[$0], px[$0 + 1], px[$0 + 2]) < 8 }.count
        XCTAssertLessThan(Double(black) / Double(w * h), 0.06, "\(name): part of the screen is black")
        let dark = { (x: Int, y: Int) in max(px[(y * w + x) * 4], px[(y * w + x) * 4 + 1], px[(y * w + x) * 4 + 2]) < 8 }
        XCTAssertFalse((0 ..< h).contains { y in (0 ..< w).allSatisfy { dark($0, y) } }, "\(name): a black band across")
        XCTAssertFalse((0 ..< w).contains { x in (0 ..< h).allSatisfy { dark(x, $0) } }, "\(name): a black band down")
    }
}
