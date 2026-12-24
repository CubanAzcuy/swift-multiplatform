import SwiftMultiplatformLinuxStyles

/// The page in every look, dark and light, and with each popup open.
@MainActor public func styleScreens() -> [(name: String, content: () -> Void)] {
    var out: [(name: String, content: () -> Void)] = []
    for look in LinuxStyle.allCases {
        for dark in [false, true] {
            let name = "\(look.rawValue)-\(dark ? "dark" : "light")"
            for open in ["", "date", "time", "dropdown", "menu", "dialog", "focus"] {
                out.append((open.isEmpty ? name : name + "-" + open, { LinuxStylesScreen(look: look, dark: dark, open: open) }))
            }
        }
    }
    out.append(("auto", { LinuxStylesScreen() }))
    return out
}
