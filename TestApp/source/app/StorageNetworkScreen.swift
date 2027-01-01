#if os(Android)
import Android
#elseif os(Linux)
import Glibc
private let SOCK_STREAM = Int32(Glibc.SOCK_STREAM.rawValue)        // an enum there, a number on Android
#endif
import SwiftMultiplatformFoundation
import SwiftMultiplatformHttp
import SwiftMultiplatformStorage
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

private let appName = "dev.swiftmultiplatform.lab"
private let launches = intPreferencesKey("launches"), switchedOn = booleanPreferencesKey("on"), taps = intPreferencesKey("taps")

/// What this page keeps, opened once.
private final class Stored: @unchecked Sendable {
    static let shared = Stored()
    let folders = try? AppDirectories.standard(app: appName)
    let settings: PreferencesStore?
    let secrets = try? PlatformStorage.secrets(app: appName)
    private init() {
        settings = folders.flatMap { try? PreferencesStore.open($0.data + "/lab-settings") }
        if let settings { Task { try? await settings.edit { $0[launches] = ($0[launches] ?? 0) + 1 } } }     // once per process
    }
}

/// SwiftMultiplatformStorage and SwiftMultiplatformHttp on a phone.
@Composable
func StorageNetworkScreen() {
    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal: pagePadding, vertical: 8), spacing: 12) {
        SettingsCase()
        SecretCase()
        EncryptedFileCase()
        DownloadCase()
        Spacer(Modifier.empty.height(100))
    }
}

@Composable
private func SettingsCase() {
    let scope = rememberCoroutineScope()
    SwiftMultiplatformMaterial3.Text("1. Settings. Close the app from recents and open it again: the switch and the count stay, and starts goes up by one")
    if let store = Stored.shared.settings {
        let p = store.data
        SwiftMultiplatformMaterial3.Text("Starts: \(p[launches] ?? 0). Taps: \(p[taps] ?? 0)")
        Row(spacing: 16, verticalAlignment: .center) {
            Button(onClick: { scope.launch { try? await store.edit { $0[taps] = ($0[taps] ?? 0) + 1 } } }) { SwiftMultiplatformMaterial3.Text("Tap") }
            Switch(checked: p[switchedOn] ?? false, onCheckedChange: { on in scope.launch { try? await store.edit { $0[switchedOn] = on } } })
        }
    } else {
        SwiftMultiplatformMaterial3.Text("Settings could not be opened")
    }
}

@Composable
private func SecretCase() {
    let scope = rememberCoroutineScope()
    let shown = remember { mutableStateOf("Press Read") }
    SwiftMultiplatformMaterial3.Text("2. A secret in the Keystore. Save, restart the app, Read: the same number")
    Row(spacing: 8) {
        Button(onClick: { scope.launch { await secret(shown) { s in
            let number = String(Int.random(in: 100000 ... 999999))
            try await s.set(Array(number.utf8), for: "number")
            return "Saved \(number)"
        } } }) { SwiftMultiplatformMaterial3.Text("Save") }
        Button(onClick: { scope.launch { await secret(shown) { s in
            try await s.get("number").map { "Read \(String(decoding: $0, as: UTF8.self))" } ?? "Nothing saved"
        } } }) { SwiftMultiplatformMaterial3.Text("Read") }
        Button(onClick: { scope.launch { await secret(shown) { s in try await s.delete("number"); return "Deleted" } } }) { SwiftMultiplatformMaterial3.Text("Delete") }
    }
    SwiftMultiplatformMaterial3.Text(shown.value)
}

@MainActor private func secret(_ shown: MutableState<String>, _ work: (SecureStorage) async throws -> String) async {
    guard let s = Stored.shared.secrets else { shown.value = "No secure storage"; return }
    do { shown.value = try await work(s) } catch { shown.value = "Failed: \(error)" }
}

private let fileSize = 1_000_000
private func byte(_ i: Int) -> UInt8 { UInt8(truncatingIfNeeded: i &* 31 &+ i >> 8) }

@Composable
private func EncryptedFileCase() {
    let scope = rememberCoroutineScope()
    let shown = remember { mutableStateOf("Not run") }
    SwiftMultiplatformMaterial3.Text("3. An encrypted file of 1 MB: written, read from ten places, then one byte is changed. All lines should say OK")
    Button(onClick: { scope.launch {
        do { shown.value = try await Task.detached { try await encryptedFileCheck() }.value } catch { shown.value = "Failed: \(error)" }
    } }) { SwiftMultiplatformMaterial3.Text("Run") }
    SwiftMultiplatformMaterial3.Text(shown.value)
}

private func encryptedFileCheck() async throws -> String {
    guard let secrets = Stored.shared.secrets, let folders = Stored.shared.folders else { return "No storage" }
    let store = try await EncryptedFileStore(secrets: secrets), path = folders.cache + "/lab-encrypted"
    let plain = (0 ..< fileSize).map(byte)
    var from = ContinuousClock.now
    try store.write(plain, to: path)
    let wrote = ContinuousClock.now - from
    from = ContinuousClock.now
    let whole = try store.read(path) == plain
    let read = ContinuousClock.now - from
    let reader = try store.reader(path)
    var seeks = reader.size == fileSize
    for k in 0 ..< 10 {
        let at = k * 99_991 + 65_530
        seeks = try seeks && reader.read(at: min(at, fileSize), count: 20) == Array(plain.dropFirst(at).prefix(20))
    }
    var changed = try Files.read(path)
    changed[changed.count / 2] ^= 1
    try Files.write(changed, to: path)
    var caught = false
    do { _ = try store.read(path) } catch StorageError.tampered { caught = true }
    try Files.delete(path)
    func ok(_ b: Bool) -> String { b ? "OK" : "WRONG" }
    return "Whole file: \(ok(whole))\nSeeks: \(ok(seeks))\nChanged byte refused: \(ok(caught))\nWrite \(wrote), read \(read)"
}

@Composable
private func DownloadCase() {
    let scope = rememberCoroutineScope()
    let running = remember { mutableStateOf(Task<Void, Never>?.none) }
    let fraction = remember { mutableStateOf(Float(0)) }
    let shown = remember { mutableStateOf("Not started") }
    SwiftMultiplatformMaterial3.Text("4. A 4 MB download from a server inside the app, a few seconds long. Cancel stops it and leaves no file")
    Row(spacing: 8) {
        Button(onClick: {
            running.value?.cancel()
            running.value = scope.launch {
                do { shown.value = try await download(fraction) }
                catch is CancellationError { shown.value = "Cancelled; file left behind: \(downloadPath().map(Files.exists) ?? false)" }
                catch { shown.value = "Failed: \(error)" }
            }
        }) { SwiftMultiplatformMaterial3.Text("Download") }
        Button(onClick: { running.value?.cancel() }) { SwiftMultiplatformMaterial3.Text("Cancel") }
        Button(onClick: { scope.launch {
            do {
                let r = try await PlatformHttp().send(HttpRequest("https://example.com/"))
                shown.value = "example.com: \(r.status), \(r.body.count) bytes"
            } catch { shown.value = "Failed: \(error)" }
        } }) { SwiftMultiplatformMaterial3.Text("example.com") }
    }
    LinearProgressIndicator(progress: { fraction.value }, modifier: Modifier.empty.fillMaxWidth())
    SwiftMultiplatformMaterial3.Text(shown.value)
}

private func downloadPath() -> String? { Stored.shared.folders.map { $0.cache + "/lab-download" } }

@MainActor private func download(_ fraction: MutableState<Float>) async throws -> String {
    guard let path = downloadPath(), let port = SlowServer.port else { return "No server or folder" }
    try Files.delete(path)
    fraction.value = 0
    let r = try await PlatformHttp().download(HttpRequest("http://127.0.0.1:\(port)/"), to: path) { received, total in
        Task { @MainActor in fraction.value = Float(received) / Float(max(total ?? received, 1)) }
    }
    return "\(r.status): \(try Files.size(path)) bytes saved"
}

/// Answers every request with 4 MB, slowly. Only on this phone (127.0.0.1); see res/xml/local_server.xml.
private enum SlowServer {
    static let port: UInt16? = {
        signal(SIGPIPE, SIG_IGN)
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        var a = sockaddr_in()
        a.sin_family = sa_family_t(AF_INET)
        a.sin_addr.s_addr = inet_addr("127.0.0.1")
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        let ok = withUnsafeMutablePointer(to: &a) { p in
            p.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, length) == 0 && listen(fd, 4) == 0 && getsockname(fd, $0, &length) == 0 }
        }
        guard ok else { return nil }
        DispatchQueue(label: "lab.server").async {
            while true {
                let c = accept(fd, nil, nil)
                if c < 0 { continue }
                DispatchQueue(label: "lab.answer").async { answer(c) }
            }
        }
        return UInt16(bigEndian: a.sin_port)
    }()

    private static func answer(_ c: Int32) {
        defer { close(c) }
        var buffer = [UInt8](repeating: 0, count: 4096)
        _ = recv(c, &buffer, buffer.count, 0)
        let part = [UInt8](repeating: 7, count: 65536)
        func write(_ b: [UInt8]) -> Bool {
            b.withUnsafeBytes { p in
                var at = 0
                while at < p.count {
                    let n = send(c, p.baseAddress! + at, p.count - at, 0)
                    if n <= 0 { return false }
                    at += Int(n)
                }
                return true
            }
        }
        if !write(Array("HTTP/1.1 200 OK\r\nConnection: close\r\nContent-Length: \(64 * part.count)\r\n\r\n".utf8)) { return }
        for _ in 0 ..< 64 {
            if !write(part) { return }
            usleep(80_000)
        }
    }
}
