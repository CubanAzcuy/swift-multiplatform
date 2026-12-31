// SPDX-License-Identifier: Apache-2.0
// The desktop's file dialogs. The window has SDL show them (SwiftMultiplatformSkia/window.cpp), which asks the file chooser
// portal (org.freedesktop.portal.FileChooser) and starts zenity where there is none. The portal's answer is a signal sent to
// whoever asked, so the short programs the settings are read with can't get it.
#if os(Linux)

/// A kind of file the dialog offers, such as LinuxFileFilter("Pictures", ["png", "jpg"]).
public struct LinuxFileFilter: Equatable, Sendable {
    public var name: String, extensions: [String]
    public init(_ name: String, _ extensions: [String]) { self.name = name; self.extensions = extensions }
    /// "png;jpg" as SDL takes it, or "*" for any file. It takes letters, digits, "-", "_" and "."; other names are left out.
    var pattern: String {
        if extensions.contains("*") { return "*" }
        let names = extensions.map { String($0.drop { $0 == "*" || $0 == "." }) }.filter { name in
            !name.isEmpty && name.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" || $0 == ".") }
        }
        return names.isEmpty ? "*" : names.joined(separator: ";")
    }
}

struct LinuxFileRequest: Equatable {
    enum Kind: Int32 { case open = 0, save, folder }
    var kind: Kind, multiple = false, filters: [LinuxFileFilter] = []
    /// The folder or file the dialog starts at.
    var location: String?
}

/// Call these on the main thread. `result` is called there later: with the chosen paths, with none when the user closed the
/// dialog, or with nil when no dialog could be shown (no window, or neither the portal nor zenity).
extension LinuxDesktop {
    /// The open window's way to show a dialog.
    nonisolated(unsafe) static var chooser: ((LinuxFileRequest, @escaping ([String]?) -> Void) -> Void)?

    public func openFiles(filters: [LinuxFileFilter] = [], multiple: Bool = false, startingAt location: String? = nil,
                          result: @escaping ([String]?) -> Void) {
        choose(LinuxFileRequest(kind: .open, multiple: multiple, filters: filters, location: location), result)
    }
    /// `startingAt` with a file's name at its end proposes that name.
    public func saveFile(filters: [LinuxFileFilter] = [], startingAt location: String? = nil, result: @escaping ([String]?) -> Void) {
        choose(LinuxFileRequest(kind: .save, filters: filters, location: location), result)
    }
    public func chooseFolder(multiple: Bool = false, startingAt location: String? = nil, result: @escaping ([String]?) -> Void) {
        choose(LinuxFileRequest(kind: .folder, multiple: multiple, location: location), result)
    }
    private func choose(_ request: LinuxFileRequest, _ result: @escaping ([String]?) -> Void) {
        if let chooser = Self.chooser { chooser(request, result) } else { result(nil) }
    }
}
#endif
