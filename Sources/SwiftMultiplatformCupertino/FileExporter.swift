#if canImport(UIKit) && !os(tvOS)
import UIKit
import UniformTypeIdentifiers
import SwiftMultiplatform

/// SwiftUI's `.fileExporter(isPresented:document:contentType:defaultFilename:onCompletion:)`: the system's "Save to Files". `document` is asked
/// for its contents when the panel opens; `onCompletion` isn't called when the user cancels.
public func FileExporter(isPresented: some BindingConvertible<Bool>, contentType: UTType, defaultFilename: String = "Document",
                         file: StaticString = #fileID, line: UInt = #line, column: UInt = #column,
                         document: @escaping () throws -> Data, onCompletion: @escaping (Result<URL, Error>) -> Void = { _ in }) {
    let b = isPresented.binding, delegate = remember(file: file, line: line, column: column) { ExportDelegate() }
    delegate.done = { result in b.wrappedValue = false; if let result { onCompletion(result) } }
    LaunchedEffect(b.wrappedValue, file: file, line: line, column: column) { _ in
        guard b.value else { delegate.panel?.dismiss(animated: true); delegate.panel = nil; return }     // false from code closes it
        do {
            let url = try ExportDelegate.write(document(), name: defaultFilename, type: contentType)
            let vc = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
            vc.delegate = delegate
            delegate.file = url
            delegate.panel = vc
            guard let presenter = topPresenter() else { delegate.done?(nil); delegate.removeCopy(); return }
            presenter.present(vc, animated: true)
        } catch { delegate.done?(.failure(error)) }
    }
}

final class ExportDelegate: NSObject, UIDocumentPickerDelegate {
    var done: ((Result<URL, Error>?) -> Void)?
    /// The copy the panel exports from; the panel has copied it (`asCopy`) by the time it reports back.
    var file: URL?
    weak var panel: UIDocumentPickerViewController?
    func removeCopy() {
        if let file { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        file = nil
    }
    /// A copy in a folder of its own, so that it has the name the user is offered.
    static func write(_ data: Data, name: String, type: UTType) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let plain = folder.appendingPathComponent(name.replacingOccurrences(of: "/", with: ":"))
        let url = plain.pathExtension.isEmpty ? plain.appendingPathExtension(for: type) : plain
        try data.write(to: url)
        return url
    }
    func documentPicker(_: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { panel = nil; removeCopy(); done?(urls.first.map { .success($0) }) }
    func documentPickerWasCancelled(_: UIDocumentPickerViewController) { panel = nil; removeCopy(); done?(nil) }
}
#endif
