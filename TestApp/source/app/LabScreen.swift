import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

/// One test page per feature, in the Mac app's order; the ones after `effects` are Android's own.
enum LabScreen: String, CaseIterable {
    case basics, markdown, complex, demo, skipping, keys, lazy, lazylayouts, effects, animation, material, expressive, bars, appbars, navigation, navdisplay, search, dropdowns, pickers, tabs, chips, rows, inputs, groups, progress, actions, toolbars, menus, sliders, scrollends, flingtaps, carousels, details, images, netimages, database, nativeviews, haze, glass, focus, back, sheets, tooltips, shadows, haptics, fields, inputextras, selection, pieces, windows, controls, a11y, device, services, storage, adaptive, video, videolist, fluent
#if os(Linux)
    case linuxstyles
#endif

    /// The pages in the menu. Linux has no native views to show yet.
    static var listed: [LabScreen] {
        #if os(Linux)
        allCases.filter { $0 != .nativeviews }
        #else
        allCases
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
        case .material: return "Material 3"
        case .expressive: return "Material 3 Expressive"
        case .bars: return "Scaffold & bars"
        case .appbars: return "App bars"
        case .navigation: return "Rails & drawers"
        case .navdisplay: return "Navigation"
        case .pickers: return "Date & time pickers"
        case .search: return "Search bars"
        case .dropdowns: return "Dropdown text fields"
        case .tabs: return "Tabs & snackbars"
        case .chips: return "Sliders & chips"
        case .rows: return "List items"
        case .inputs: return "Material text fields"
        case .groups: return "Toggles, groups & menus"
        case .progress: return "Progress, loading & shapes"
        case .actions: return "Split buttons & FAB menu"
        case .toolbars: return "Floating toolbars"
        case .menus: return "New-style menus"
        case .sliders: return "Sliders"
        case .scrollends: return "Scroll ends"
        case .flingtaps: return "Taps after a fling"
        case .carousels: return "Carousels & swipe"
        case .details: return "Material details"
        case .images: return "Images"
        case .netimages: return "Network images"
        case .database: return "Database"
        case .video: return "Video"
        case .videolist: return "Video list"
        case .fluent: return "Fluent (Windows)"
#if os(Linux)
        case .linuxstyles: return "Linux styles"
#endif
        case .nativeviews: return "Android views"
        case .haze: return "Blur (Haze)"
        case .glass: return "Glass"
        case .focus: return "Keyboard & focus"
        case .back: return "Back gesture"
        case .sheets: return "Bottom sheets"
        case .tooltips: return "Tooltips"
        case .shadows: return "Shadow & elevation"
        case .haptics: return "Haptics"
        case .fields: return "Text fields"
        case .inputextras: return "Login, mouse, fonts, pen"
        case .selection: return "Select text"
        case .pieces: return "Small pieces"
        case .windows: return "Popups & dialogs"
        case .controls: return "Accessibility"
        case .a11y: return "Accessibility cases"
        case .device: return "Device & touch"
        case .services: return "Phone services"
        case .storage: return "Storage and network"
        case .adaptive: return "Adaptive layouts"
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
        case .material: return { MaterialScreen() }
        case .expressive: return { ExpressiveScreen() }
        case .bars: return { BarsScreen() }
        case .appbars: return { AppBarsScreen() }
        case .navigation: return { NavigationScreen() }
        case .navdisplay: return { NavDisplayScreen() }
        case .pickers: return { PickersScreen() }
        case .search: return { SearchScreen() }
        case .dropdowns: return { DropdownsScreen() }
        case .tabs: return { TabsScreen() }
        case .chips: return { ChipsScreen() }
        case .rows: return { RowsScreen() }
        case .inputs: return { InputsScreen() }
        case .groups: return { GroupsScreen() }
        case .progress: return { ProgressScreen() }
        case .actions: return { ActionsScreen() }
        case .toolbars: return { ToolbarScreen() }
        case .menus: return { MenusScreen() }
        case .sliders: return { SlidersScreen() }
        case .scrollends: return { ScrollEndsScreen() }
        case .flingtaps: return { FlingTapsScreen() }
        case .carousels: return { CarouselScreen() }
        case .details: return { DetailsScreen() }
        case .images: return { ImagesScreen() }
        case .netimages: return { NetworkImagesScreen() }
        case .database: return { DatabaseScreen() }
        case .video: return { VideoScreen() }
        case .videolist: return { VideoListScreen() }
        case .fluent: return { FluentScreen() }
#if os(Linux)
        case .linuxstyles: return { LinuxStylesScreen() }
#endif
        case .nativeviews: return { NativeViewsScreen() }
        case .haze: return { HazeScreen() }
        case .glass: return { GlassScreen() }
        case .focus: return { FocusScreen() }
        case .back: return { BackScreen() }
        case .sheets: return { SheetsScreen() }
        case .tooltips: return { TooltipsScreen() }
        case .shadows: return { ShadowScreen() }
        case .haptics: return { HapticsScreen() }
        case .fields: return { FieldsScreen() }
        case .inputextras: return { InputExtrasScreen() }
        case .selection: return { SelectionScreen() }
        case .pieces: return { PiecesScreen() }
        case .windows: return { WindowsScreen() }
        case .controls: return { ControlsScreen() }
        case .a11y: return { A11yScreen() }
        case .device: return { DeviceScreen() }
        case .services: return { PhoneServicesScreen() }
        case .storage: return { StorageNetworkScreen() }
        case .adaptive: return { AdaptiveScreen() }
        }
    }
}
