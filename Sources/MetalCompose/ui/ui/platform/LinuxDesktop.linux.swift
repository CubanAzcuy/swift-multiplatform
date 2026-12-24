// SPDX-License-Identifier: Apache-2.0
// The one place that knows the desktop the app runs on and its settings. UI reads it as state; themes build on it.
#if os(Linux)
import ComposeFoundation
import MetalComposeRuntime

public final class LinuxDesktop {
    public enum Kind: String { case gnome, kde, cosmic, cinnamon, other }
    public nonisolated(unsafe) static let shared = LinuxDesktop()
    public let kind: Kind
    private let dark = mutableStateOf(false), scale = mutableStateOf(Float(1))
    public var isDark: Bool { get { dark.value } set { if dark.value != newValue { dark.value = newValue } } }
    public var fontScale: Float { get { scale.value } set { if scale.value != newValue { scale.value = newValue } } }

    init(_ current: String = getenv("XDG_CURRENT_DESKTOP").map { String(cString: $0) } ?? "") {
        let names = current.uppercased().split(separator: ":").map { String($0) }
        kind = names.contains("GNOME") || names.contains("UBUNTU") ? .gnome : names.contains("KDE") ? .kde
            : names.contains("COSMIC") ? .cosmic : names.contains("X-CINNAMON") || names.contains("CINNAMON") ? .cinnamon : .other
    }
}
#endif
