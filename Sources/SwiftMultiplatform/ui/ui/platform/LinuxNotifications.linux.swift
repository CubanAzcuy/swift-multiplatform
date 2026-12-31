// SPDX-License-Identifier: Apache-2.0
// The desktop's notifications through the notification portal (org.freedesktop.portal.Notification), asked with gdbus, since
// dbus-send can't write the dictionary the call takes; notify-send where that fails. Nothing goes through a shell: the texts
// are the app's users'.
#if os(Linux)
import Dispatch

extension LinuxDesktop {
    /// One after the other, so that a withdrawal does not overtake what it withdraws.
    private static let notices = DispatchQueue(label: "swiftmultiplatform.notifications")

    /// Shows a notification. Another one with the same `id` takes its place.
    public func notify(id: String, title: String, body: String = "") {
        Self.notices.async {
            if !Self.run(Self.addNotification(id, title, body)) { _ = Self.run(["notify-send", "--", title, body]) }
        }
    }
    /// Takes back a notification shown through the portal.
    public func withdrawNotification(id: String) {
        Self.notices.async { _ = Self.run(Self.portalCall("RemoveNotification", [Self.variantText(id)])) }
    }

    static func portalCall(_ method: String, _ arguments: [String]) -> [String] {
        ["gdbus", "call", "--session", "--timeout", "2", "--dest", "org.freedesktop.portal.Desktop",
         "--object-path", "/org/freedesktop/portal/desktop", "--method", "org.freedesktop.portal.Notification." + method] + arguments
    }
    static func addNotification(_ id: String, _ title: String, _ body: String) -> [String] {
        portalCall("AddNotification", [variantText(id), "{'title': <\(variantText(title))>, 'body': <\(variantText(body))>}"])
    }
    /// A string as GVariant's text format writes it.
    static func variantText(_ s: String) -> String {
        var out = "'"
        for c in s.unicodeScalars {
            switch c {
            case "\\": out += "\\\\"
            case "'": out += "\\'"
            case "\n": out += "\\n"
            case "\t": out += "\\t"
            case _ where c.value < 32 || c.value == 127:
                let hex = String(c.value, radix: 16)
                out += "\\u" + String(repeating: "0", count: 4 - hex.count) + hex
            default: out.unicodeScalars.append(c)
            }
        }
        return out + "'"
    }
    /// True when the program ran and succeeded. It waits for it.
    static func run(_ arguments: [String]) -> Bool {
        var actions = posix_spawn_file_actions_t()
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_addopen(&actions, 1, "/dev/null", O_WRONLY, 0)
        posix_spawn_file_actions_addopen(&actions, 2, "/dev/null", O_WRONLY, 0)
        var argv: [UnsafeMutablePointer<CChar>?] = arguments.map { strdup($0) } + [nil]
        defer { argv.forEach { free($0) } }
        var pid = pid_t(), status: Int32 = 0
        guard posix_spawnp(&pid, argv[0]!, &actions, nil, &argv, environ) == 0 else { return false }
        return waitpid(pid, &status, 0) == pid && status == 0
    }
}
#endif
