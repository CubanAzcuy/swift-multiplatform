#if canImport(UIKit) && DEBUG && !targetEnvironment(macCatalyst)
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformCupertino
@testable import SwiftMultiplatformMaterial3

/// What a text field is to VoiceOver and XCUITest, as SwiftUI's fields are (`FieldUITests` types into them).
@MainActor
final class FieldAccessibilityTests: XCTestCase {
    func testFieldElements() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 360, height: 600)
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let view = try XCTUnwrap(ComposeView(frame: window.bounds) {
            Column {
                TextField("Name", text: .constant(""), style: .roundedBorder, modifier: Modifier.testTag("name"))
                TextField("Greeting", text: .constant("Hello"), style: .roundedBorder)
            }
        })
        window.rootViewController!.view.addSubview(view)
        func run() { RunLoop.main.run(until: Date().addingTimeInterval(0.3)); _ = view.captureImage() }
        run()
        var elements = try XCTUnwrap(view.accessibilityElements as? [NSObject])
        XCTAssertEqual(elements.map { $0.accessibilityLabel }, ["Name", "Greeting"], "the drawn text and placeholder are not elements")
        XCTAssertEqual(elements.map { $0.accessibilityValue }, [nil, "Hello"])
        let name = try XCTUnwrap(view.semanticsNode(withTag: "name"))
        XCTAssertTrue(name.config.requestFocus?.action?() ?? false)
        run()
        elements = try XCTUnwrap(view.accessibilityElements as? [NSObject])
        let host = try XCTUnwrap(elements.first as? TextInputHostView, "the focused field is the view that types into it")
        XCTAssertTrue(host.isFirstResponder)
        XCTAssertTrue(host.isAccessibilityElement)
        XCTAssertEqual(host.accessibilityLabel, "Name")
        view.focusOwner.clearFocus(force: true)
        run()
        elements = try XCTUnwrap(view.accessibilityElements as? [NSObject])
        XCTAssertEqual(elements.map { $0.accessibilityLabel }, ["Name", "Greeting"], "the drawn fields are back")
        XCTAssertFalse(elements.first is TextInputHostView)
    }

    /// TtsAnnotation: a text read as part of a button is spelled out too, not only a text by itself.
    func testAMergedTextKeepsItsSpokenForm() throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 360, height: 600)
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        defer { window.isHidden = true }
        let builder = AnnotatedString.Builder("Code ")
        builder.pushTtsAnnotation(VerbatimTtsAnnotation("1 2")); builder.append("12"); builder.pop()
        let code = builder.toAnnotatedString()
        let view = try XCTUnwrap(ComposeView(frame: window.bounds) {
            Column(Modifier.clickable {}) {
                Text("Call")
                Text(code)
            }
        })
        window.rootViewController!.view.addSubview(view)
        RunLoop.main.run(until: Date().addingTimeInterval(0.3)); _ = view.captureImage()
        let element = try XCTUnwrap((view.accessibilityElements as? [NSObject])?.first)
        let label = try XCTUnwrap(element.accessibilityAttributedLabel)
        XCTAssertEqual(label.string, "Call, Code 1 2")
        XCTAssertNotNil(label.attribute(.accessibilitySpeechSpellOut, at: 11, effectiveRange: nil))
        XCTAssertNil(label.attribute(.accessibilitySpeechSpellOut, at: 0, effectiveRange: nil))
    }
}
#endif
