#if canImport(UIKit)
import UIKit

/// Which platform's controls are drawn. The build decides: a Mac build gets `.mac`, an iPhone and iPad build `.iOS`.
/// `LocalControlLook` can say otherwise for a subtree (previews, tests, a Mac app that wants to look like its iPad version).
public enum ControlLook: Equatable {
    case iOS, mac, tv
    #if targetEnvironment(macCatalyst) || os(macOS)
    package static let platform = ControlLook.mac
    #elseif os(tvOS)
    package static let platform = ControlLook.tv
    #else
    package static let platform = ControlLook.iOS
    #endif
}
public let LocalControlLook = staticCompositionLocalOf { ControlLook.platform }
/// SwiftUI's `controlActiveState`: false in an inactive Mac window, where accent fills turn gray. nil follows the window.
public let LocalControlActive = compositionLocalOf { Optional<Bool>.none }

/// The Mac's look (cupertino/MacControls.swift adds its sizes and colors).
package enum Mac {
    package static var isOn: Bool { LocalControlLook.current == .mac }
    package static var isActive: Bool { LocalControlActive.current ?? LocalWindowInfo.current.isWindowFocused }
}

/// Apple TV's look (cupertino/TVControls.swift adds its sizes and colors).
package enum TV {
    package static var isOn: Bool { LocalControlLook.current == .tv }
}
#endif
