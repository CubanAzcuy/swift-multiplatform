// SPDX-License-Identifier: Apache-2.0
// The desktop's settings from what the portal and the desktop's own files answer.
#if os(Linux)
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformMaterial3

final class LinuxDesktopTests: XCTestCase {
    private func portal(_ answers: [String: String]) -> (String, String) -> String { { _, key in answers[key] ?? "" } }

    func testGnomeSettings() {
        let s = LinuxDesktop.settings(.gnome, portal: portal([
            "accent-color": "variant variant struct { double 0.2 double 0.5 double 0.9 }",
            "contrast": "variant variant uint32 1", "text-scaling-factor": "variant variant double 1.25",
            "font-name": "variant variant Cantarell 11"]), kdeglobals: nil, cinnamon: { _ in "" })
        XCTAssertEqual(s, .init(accent: [0.2, 0.5, 0.9], highContrast: true, fontScale: 1.25, fontName: "Cantarell 11"))
    }
    func testKdeFontIsNameAndScale() {
        let text = "[General]\nfont=Noto Sans,12,-1,5,400,0\nfixed=Hack,10\n[WM]\nactiveFont=Other,20\n"
        let s = LinuxDesktop.settings(.kde, portal: portal([:]), kdeglobals: text, cinnamon: { _ in "" })
        XCTAssertEqual(s.fontName, "Noto Sans 12")
        XCTAssertEqual(s.fontScale ?? 0, 1.2, accuracy: 0.001)
        XCTAssertNil(LinuxDesktop.kdeFont("[WM]\nfont=Other,20\n"))
        XCTAssertNil(LinuxDesktop.kdeFont("[General]\nfont=,10\n"))
    }
    /// Cinnamon's own settings come before the portal's, which may answer with GNOME's defaults.
    func testCinnamonSettings() {
        let own = ["font-name": "'Ubuntu 10'\n", "text-scaling-factor": "1.5\n"]
        let s = LinuxDesktop.settings(.cinnamon, portal: portal(["font-name": "variant variant Cantarell 11"]), kdeglobals: nil,
                                      cinnamon: { own[$0] ?? "" })
        XCTAssertEqual(s.fontName, "Ubuntu 10")
        XCTAssertEqual(s.fontScale, 1.5)
    }
    func testFamilyOfAFontName() {
        XCTAssertEqual(LinuxDesktop.family("Cantarell 11"), "Cantarell")
        XCTAssertEqual(LinuxDesktop.family("Ubuntu Medium 10"), "Ubuntu")
        XCTAssertEqual(LinuxDesktop.family("Source Sans 3 10"), "Source Sans 3")
        XCTAssertEqual(LinuxDesktop.family("Noto Sans, Bold Italic 9.5"), "Noto Sans")
        XCTAssertNil(LinuxDesktop.family("11"))
    }
    /// The dynamic schemes are made from the desktop's accent, and are the baseline's without one.
    func testDynamicColorSchemeFollowsTheAccent() {
        let baseline = dynamicLightColorScheme().primary
        defer { LinuxDesktop.shared.apply(.init()) }
        LinuxDesktop.shared.apply(.init(accent: [0.9, 0.2, 0.1]))
        let red = dynamicLightColorScheme().primary, dark = dynamicDarkColorScheme().primary
        XCTAssertNotEqual(red, baseline)
        XCTAssertNotEqual(red, dark)
        XCTAssertGreaterThan(Cam.fromInt(red.toArgb()).chroma, 20)
        XCTAssertLessThan(abs(Cam.fromInt(red.toArgb()).hue - Cam.fromInt(Color(Float(0.9), Float(0.2), Float(0.1)).toArgb()).hue), 5)
        LinuxDesktop.shared.apply(.init(accent: [0.5, 0.5, 0.5]))
        XCTAssertLessThan(Cam.fromInt(dynamicLightColorScheme().primary.toArgb()).chroma, 8, "a grey accent stays grey")
        LinuxDesktop.shared.apply(.init())
        XCTAssertEqual(dynamicLightColorScheme().primary, baseline)
    }

    func testFileFilterPatterns() {
        XCTAssertEqual(LinuxFileFilter("Pictures", ["png", "*.jpg", ".tar.gz"]).pattern, "png;jpg;tar.gz")
        XCTAssertEqual(LinuxFileFilter("All", ["png", "*"]).pattern, "*")
        XCTAssertEqual(LinuxFileFilter("Bad", ["a;b", "c d", ""]).pattern, "*")
    }
    /// Without a window there is no dialog, and the app hears it.
    func testFileDialogWithoutAWindow() {
        let before = LinuxDesktop.chooser
        defer { LinuxDesktop.chooser = before }
        LinuxDesktop.chooser = nil
        var answers: [[String]?] = [], asked: [LinuxFileRequest] = []
        LinuxDesktop.shared.openFiles { answers.append($0) }
        XCTAssertEqual(answers, [nil])
        LinuxDesktop.chooser = { request, result in asked.append(request); result([]) }
        LinuxDesktop.shared.saveFile(startingAt: "/tmp/a.txt") { answers.append($0) }
        LinuxDesktop.shared.chooseFolder(multiple: true) { answers.append($0) }
        XCTAssertEqual(asked, [.init(kind: .save, location: "/tmp/a.txt"), .init(kind: .folder, multiple: true)])
        XCTAssertEqual(answers, [nil, [], []])
    }
    /// The texts are GVariant strings, whatever is in them, and no shell reads them.
    func testNotificationArguments() {
        XCTAssertEqual(LinuxDesktop.variantText("it's $(x) \\ \n\u{1}"), "'it\\'s $(x) \\\\ \\n\\u0001'")
        let call = LinuxDesktop.addNotification("mail", "New", "Two")
        XCTAssertEqual(call.first, "gdbus")
        XCTAssertEqual(Array(call.suffix(3)), ["org.freedesktop.portal.Notification.AddNotification", "'mail'", "{'title': <'New'>, 'body': <'Two'>}"])
    }
    func testRunningAProgram() {
        XCTAssertTrue(LinuxDesktop.run(["true"]))
        XCTAssertFalse(LinuxDesktop.run(["false"]))
        XCTAssertFalse(LinuxDesktop.run(["no-such-program-here"]))
    }
}
#endif
