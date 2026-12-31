import UIKit
import SwiftMultiplatform
import SwiftMultiplatformCupertino

/// One test page per runtime/UI feature. Each switch builds a fresh ComposeView, so moving between
/// pages also exercises composition disposal (remembered observers forgotten, lazy items disposed).
enum LabScreen: String, CaseIterable {
    case basics, markdown, complex, demo, skipping, keys, lazy, lazylayouts, effects, animation, input, graphics, text, scrollmatch, interop, video, systemplayer, videogrid, cupertino, compare, glass, bars, mac, shadows, haptics, touch, accessibility, parts, navdisplay, phone

    /// The pages this platform's list shows. UIKit is the reference on iPhone and iPad (a Mac app stops on some of its controls), so no
    /// page about UIKit is listed on the Mac; there it is AppKit.
    static var listed: [LabScreen] {
        #if targetEnvironment(macCatalyst)
        return allCases.filter { ![.compare, .scrollmatch, .interop, .touch].contains($0) }
        #else
        return allCases.filter { $0 != .mac }
        #endif
    }

    var title: String {
        switch self {
        case .basics: return "Screen basics"
        case .markdown: return "Huge Markdown"
        case .complex: return "Complex dashboard"
        case .demo: return "Demo"
        case .skipping: return "Strong skipping"
        case .keys: return "Keys & moves"
        case .lazy: return "LazyColumn stress"
        case .lazylayouts: return "Lazy layouts"
        case .effects: return "Effects & lifecycle"
        case .animation: return "Animation"
        case .input: return "Input & layout"
        case .graphics: return "Graphics"
        case .text: return "Text"
        case .scrollmatch: return "Scroll vs UIScrollView"
        case .interop: return "UIKit interop layers"
        case .video: return "Video player"
        case .systemplayer: return "SwiftMultiplatformVideo"
        case .videogrid: return "Video grid"
        case .cupertino: return "Cupertino components"
        case .compare: return "Compose vs UIKit"
        case .glass: return "Liquid Glass"
        case .bars: return "iOS 26 bars"
        case .mac: return "Compose vs AppKit"
        case .shadows: return "Shadow and elevation"
        case .haptics: return "Haptics"
        case .touch: return "Touch"
        case .accessibility: return "Accessibility"
        case .parts: return "New parts"
        case .navdisplay: return "Navigation 3"
        case .phone: return "Phone services"
        }
    }

    var symbol: String {
        switch self {
        case .basics: return "square.grid.2x2"
        case .markdown: return "doc.richtext"
        case .complex: return "gauge.with.dots.needle.67percent"
        case .demo: return "sparkles"
        case .skipping: return "forward.end"
        case .keys: return "arrow.up.arrow.down"
        case .lazy: return "list.bullet"
        case .lazylayouts: return "square.grid.3x3"
        case .effects: return "bolt"
        case .animation: return "waveform.path"
        case .input: return "hand.tap"
        case .graphics: return "scribble.variable"
        case .text: return "textformat"
        case .scrollmatch: return "arrow.up.and.down.text.horizontal"
        case .interop: return "square.3.layers.3d"
        case .video: return "play.rectangle"
        case .systemplayer: return "lock.rectangle"
        case .videogrid: return "square.grid.3x2"
        case .cupertino: return "apple.logo"
        case .compare: return "rectangle.split.2x1"
        case .glass: return "circle.lefthalf.filled"
        case .bars: return "dock.rectangle"
        case .mac: return "macwindow"
        case .shadows: return "square.3.layers.3d.down.right"
        case .haptics: return "iphone.radiowaves.left.and.right"
        case .touch: return "hand.tap"
        case .accessibility: return "accessibility"
        case .parts: return "puzzlepiece"
        case .navdisplay: return "rectangle.stack"
        case .phone: return "camera.on.rectangle"
        }
    }

    var content: () -> Void {
        switch self {
        case .basics: return { BasicsScreen() }
        case .markdown: return { MarkdownScreen() }
        case .complex: return { ComplexScreen() }
        case .demo: return { DemoScreen() }
        case .skipping: return { SkippingScreen() }
        case .keys: return { KeysScreen() }
        case .lazy: return { LazyStressScreen() }
        case .lazylayouts: return { LazyLayoutsScreen() }
        case .effects: return { EffectsScreen() }
        case .animation: return { AnimationScreen() }
        case .input: return { InputScreen() }
        case .graphics: return { GraphicsScreen() }
        case .text: return { TextScreen() }
        case .scrollmatch: return { ScrollMatchScreen() }
        case .interop: return { InteropLayersScreen() }
        case .video: return { VideoPlayerScreen() }
        case .systemplayer: return { SystemPlayerScreen() }
        case .videogrid: return { VideoGridScreen() }
        case .cupertino: return { CupertinoScreen() }
        case .compare:
            #if targetEnvironment(macCatalyst)
            return { MacScreen() }
            #else
            return { CompareScreen() }
            #endif
        case .glass: return { GlassScreen() }
        case .bars: return { BarsScreen() }
        case .mac: return { MacScreen() }
        case .shadows: return { ShadowsScreen() }
        case .haptics: return { HapticsScreen() }
        case .touch: return { TouchScreen() }
        case .accessibility: return { AccessibilityScreen() }
        case .parts: return { PartsScreen() }
        case .navdisplay: return { NavDisplayScreen() }
        case .phone: return { PhoneServicesScreen() }
        }
    }
}
