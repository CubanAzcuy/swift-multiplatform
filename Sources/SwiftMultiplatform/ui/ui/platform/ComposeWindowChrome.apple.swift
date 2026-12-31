#if canImport(UIKit)
import UIKit

#if targetEnvironment(macCatalyst)
/// A Mac window look on a `ComposeView` (cupertino/MacWindow.swift).
@MainActor package protocol ComposeWindowChrome: AnyObject {
    /// The view has come to `scene`: the observers, which the view removes when it leaves it.
    func attached(to scene: UIWindowScene?) -> [NSObjectProtocol]
    func detached()
    /// Called before the safe area is read: true while the content takes the title bar's place.
    func placeTitlebar() -> Bool
}
#endif
#endif
