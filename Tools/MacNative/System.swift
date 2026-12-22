// Run: swiftc -O System.swift -o /tmp/system && /tmp/system   (text styles, semantic colours, metrics; opens no window)
import AppKit
func hex(_ c: NSColor, _ a: NSAppearance) -> String {
    var s = ""
    a.performAsCurrentDrawingAppearance {
        if let k = c.usingColorSpace(.sRGB) {
            s = String(format: "%.0f,%.0f,%.0f a%.3f", k.redComponent*255, k.greenComponent*255, k.blueComponent*255, k.alphaComponent)
        } else { s = "n/a (pattern)" }
    }
    return s
}
let app = NSApplication.shared; app.setActivationPolicy(.prohibited)
let names: [(String, NSColor)] = [
 ("labelColor",.labelColor),("secondaryLabelColor",.secondaryLabelColor),("tertiaryLabelColor",.tertiaryLabelColor),("quaternaryLabelColor",.quaternaryLabelColor),("quinaryLabel",.quinaryLabel),
 ("textColor",.textColor),("placeholderTextColor",.placeholderTextColor),("selectedTextColor",.selectedTextColor),("textBackgroundColor",.textBackgroundColor),("selectedTextBackgroundColor",.selectedTextBackgroundColor),
 ("keyboardFocusIndicatorColor",.keyboardFocusIndicatorColor),("controlAccentColor",.controlAccentColor),("controlColor",.controlColor),("controlTextColor",.controlTextColor),("disabledControlTextColor",.disabledControlTextColor),
 ("controlBackgroundColor",.controlBackgroundColor),("windowBackgroundColor",.windowBackgroundColor),("underPageBackgroundColor",.underPageBackgroundColor),("windowFrameTextColor",.windowFrameTextColor),
 ("selectedContentBackgroundColor",.selectedContentBackgroundColor),("unemphasizedSelectedContentBackgroundColor",.unemphasizedSelectedContentBackgroundColor),("selectedControlColor",.selectedControlColor),("selectedControlTextColor",.selectedControlTextColor),
 ("alternateSelectedControlTextColor",.alternateSelectedControlTextColor),("unemphasizedSelectedTextBackgroundColor",.unemphasizedSelectedTextBackgroundColor),("findHighlightColor",.findHighlightColor),
 ("separatorColor",.separatorColor),("gridColor",.gridColor),("headerTextColor",.headerTextColor),("linkColor",.linkColor),
 ("systemFill",.systemFill),("secondarySystemFill",.secondarySystemFill),("tertiarySystemFill",.tertiarySystemFill),("quaternarySystemFill",.quaternarySystemFill),("quinarySystemFill",.quinarySystemFill),
 ("systemRed",.systemRed),("systemOrange",.systemOrange),("systemYellow",.systemYellow),("systemGreen",.systemGreen),("systemMint",.systemMint),("systemTeal",.systemTeal),("systemCyan",.systemCyan),("systemBlue",.systemBlue),("systemIndigo",.systemIndigo),("systemPurple",.systemPurple),("systemPink",.systemPink),("systemBrown",.systemBrown),("systemGray",.systemGray)]
let ap: [(String, NSAppearance.Name)] = [("light",.aqua),("dark",.darkAqua),("lightHC",.accessibilityHighContrastAqua),("darkHC",.accessibilityHighContrastDarkAqua)]
print("| colour | light | dark | light HC | dark HC |\n|---|---|---|---|---|")
for (n,c) in names { print("| \(n) | " + ap.map { hex(c, NSAppearance(named: $0.1)!) }.joined(separator: " | ") + " |") }
for (i,c) in NSColor.alternatingContentBackgroundColors.enumerated() { print("| alternatingContentBackground[\(i)] | " + ap.map { hex(c, NSAppearance(named: $0.1)!) }.joined(separator: " | ") + " |") }
print("\n| style | size | weight trait | font | line height |\n|---|---|---|---|---|")
let styles: [(String, NSFont.TextStyle)] = [("largeTitle",.largeTitle),("title1",.title1),("title2",.title2),("title3",.title3),("headline",.headline),("subheadline",.subheadline),("body",.body),("callout",.callout),("footnote",.footnote),("caption1",.caption1),("caption2",.caption2)]
let lm = NSLayoutManager()
for (n,s) in styles { let f = NSFont.preferredFont(forTextStyle: s)
  let w = (f.fontDescriptor.object(forKey: .traits) as? [NSFontDescriptor.TraitKey: Any])?[.weight] as? CGFloat ?? -9
  print("| \(n) | \(f.pointSize) | \(String(format: "%.2f", w)) | \(f.fontName) | \(lm.defaultLineHeight(for: f)) |") }
print("\nsystemFontSize \(NSFont.systemFontSize) small \(NSFont.smallSystemFontSize) label \(NSFont.labelFontSize)")
for (n,s) in [("mini",NSControl.ControlSize.mini),("small",.small),("regular",.regular),("large",.large)] { print("systemFontSize(for: \(n)) = \(NSFont.systemFontSize(for: s))") }
if #available(macOS 26, *) { print("systemFontSize(for: extraLarge) = \(NSFont.systemFontSize(for: .extraLarge))") }
let m = NSMenu(); m.addItem(withTitle: "Item", action: nil, keyEquivalent: ""); let s1 = m.size; m.addItem(withTitle: "Item", action: nil, keyEquivalent: ""); let s2 = m.size
m.addItem(.separator()); let s3 = m.size
print("menu 1 item \(s1), 2 items \(s2), +separator \(s3); menuFont \(NSFont.menuFont(ofSize: 0).pointSize); menuBarThickness \(NSStatusBar.system.thickness)")
print("scroller width regular legacy \(NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)) overlay \(NSScroller.scrollerWidth(for: .regular, scrollerStyle: .overlay)); small legacy \(NSScroller.scrollerWidth(for: .small, scrollerStyle: .legacy)) overlay \(NSScroller.scrollerWidth(for: .small, scrollerStyle: .overlay)); preferred \(NSScroller.preferredScrollerStyle == .legacy ? "legacy" : "overlay")")
let style: NSWindow.StyleMask = [.titled,.closable,.miniaturizable,.resizable]
let c = NSRect(x: 0, y: 0, width: 400, height: 300)
print("titled window frame-content height \(NSWindow.frameRect(forContentRect: c, styleMask: style).height - 300)")
let w = NSWindow(contentRect: c, styleMask: style, backing: .buffered, defer: true)
for (n,t) in [("unified",NSWindow.ToolbarStyle.unified),("unifiedCompact",.unifiedCompact),("expanded",.expanded),("preference",.preference)] {
  let tb = NSToolbar(identifier: n); final class D: NSObject, NSToolbarDelegate {
    func toolbar(_ t: NSToolbar, itemForItemIdentifier i: NSToolbarItem.Identifier, willBeInsertedIntoToolbar f: Bool) -> NSToolbarItem? { let it = NSToolbarItem(itemIdentifier: i); it.label = "Add"; it.image = NSImage(systemSymbolName: "plus", accessibilityDescription: nil); it.isBordered = true; return it }
    func toolbarDefaultItemIdentifiers(_ t: NSToolbar) -> [NSToolbarItem.Identifier] { [.init("a")] }
    func toolbarAllowedItemIdentifiers(_ t: NSToolbar) -> [NSToolbarItem.Identifier] { [.init("a")] } }
  let d = D(); tb.delegate = d; w.toolbar = tb; w.toolbarStyle = t; w.layoutIfNeeded()
  print("toolbar \(n): top chrome height \(w.frame.height - w.contentLayoutRect.height)"); w.toolbar = nil; _ = d }
let cur = NSApp.effectiveAppearance.name.rawValue
print("system appearance \(cur); accent \(hex(.controlAccentColor, NSAppearance(named: .aqua)!)); highContrast \(NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast); reduceTransparency \(NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency); defaults AppleAccentColor=\(UserDefaults.standard.object(forKey: "AppleAccentColor") ?? "unset")")
