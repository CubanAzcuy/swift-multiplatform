#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif
import SwiftMultiplatformPlatformBridge
import SwiftMultiplatform
import SwiftMultiplatformRuntime

/// One button for each of the platform bridge's services, and a line that says what came back.
@Composable
func PhoneServicesScreen() {
    let result = rememberSaveable { mutableStateOf("Nothing yet") }
    let bridge = PlatformBridge.shared
    /// Runs a call and shows how it went.
    func run(_ what: String, _ call: @escaping @MainActor () async throws -> Void) {
        Task { @MainActor in
            let waiting = "\(what): …"
            result.value = waiting
            // A call that says something itself keeps its line.
            do { try await call(); if result.value == waiting { result.value = "\(what): done" } }
            catch let error as PlatformError { result.value = "\(what): \(error.code) \(error.message)" }
            catch { result.value = "\(what): \(error)" }
        }
    }
    let failed: (PlatformError) -> Void = { result.value = "\($0.code) \($0.message)" }
    let camera = rememberPermissionState(.camera) { result.value = "Camera: \($0.rawValue)" }
    let notifications = rememberPermissionState(.notifications) { result.value = "Notifications: \($0.rawValue)" }
    let photo = rememberPlatformLauncher(ActivityResultContracts.PickVisualMedia(), onError: failed) { uri in
        guard let uri else { result.value = "No photo chosen"; return }
        run("Photo") {
            let document = try await bridge.readDocument(uri, maxBytes: 16)
            result.value = "Photo: \(document.name), \(document.size) bytes"
        }
    }
    let photos = rememberPlatformLauncher(ActivityResultContracts.PickMultipleVisualMedia(maxItems: 5), onError: failed) {
        result.value = "\($0.count) photos chosen"
    }
    let open = rememberPlatformLauncher(ActivityResultContracts.OpenDocument(), onError: failed) { uri in
        guard let uri else { result.value = "No document chosen"; return }
        Task { @MainActor in
            if let document = try? await bridge.readDocument(uri, maxBytes: 200) {
                result.value = "\(document.name): \(String(decoding: document.bytes.prefix(60), as: UTF8.self))"
            }
        }
    }
    let create = rememberPlatformLauncher(ActivityResultContracts.CreateDocument(mimeType: "text/plain"), onError: failed) { uri in
        guard let uri else { result.value = "Nothing saved"; return }
        Task { @MainActor in
            do { try await bridge.writeDocument(uri, Array("Written by Compose Lab.\n".utf8)); result.value = "Saved" }
            catch { result.value = "Save: \(error)" }
        }
    }
    let microphone = rememberPermissionState(.microphone) { result.value = "Microphone: \($0.rawValue)" }
    let library = rememberPermissionState(.photosRead) { result.value = "Photo library: \($0.rawValue)" }
    let location = rememberPermissionState(.locationWhenInUse) { result.value = "Location: \($0.rawValue)" }
    let always = rememberPermissionState(.locationAlways) { result.value = "Location always: \($0.rawValue)" }
    let bluetooth = rememberPermissionState(.bluetooth) { result.value = "Bluetooth: \($0.rawValue)" }
    let taken = rememberSaveable { mutableStateOf("") }
    let show: (String, Bool) -> Void = { what, written in
        guard written else { result.value = "No \(what)"; return }
        run(what) {
            let document = try await bridge.readDocument(taken.value, maxBytes: 16)
            result.value = "\(what): \(document.mimeType), \(document.size) bytes"
        }
    }
    let picture = rememberPlatformLauncher(ActivityResultContracts.TakePicture(), onError: failed) { show("picture", $0) }
    let film = rememberPlatformLauncher(ActivityResultContracts.CaptureVideo(), onError: failed) { show("film", $0) }
    NotificationTapEffect { result.value = "Notification \($0) was tapped" }
    let connectivity = rememberConnectivity()
    let awake = rememberSaveable { mutableStateOf(false) }
    if awake.value { KeepScreenOn() }

    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal: pagePadding, vertical: 8), spacing: 8) {
        #if os(Android) || os(Linux)
        SwiftMultiplatform.Text(result.value, color: MaterialThemeValues.colorScheme.primary)
        #else
        SwiftMultiplatform.Text(result.value, color: Color.blue)
        #endif
        let network = connectivity.map { $0.isConnected ? ($0.isMetered ? "connected, metered" : "connected") : "no network" }
        SwiftMultiplatform.Text("Network: \(network ?? "unknown")")
        ServiceButton("Camera permission (\(camera.status?.rawValue ?? "unknown"))") { camera.launchPermissionRequest() }
        ServiceButton("Notification permission (\(notifications.status?.rawValue ?? "unknown"))") { notifications.launchPermissionRequest() }
        ServiceButton("Microphone permission (\(microphone.status?.rawValue ?? "unknown"))") { microphone.launchPermissionRequest() }
        ServiceButton("Photo library permission (\(library.status?.rawValue ?? "unknown"))") { library.launchPermissionRequest() }
        ServiceButton("Location permission (\(location.status?.rawValue ?? "unknown"))") { location.launchPermissionRequest() }
        ServiceButton("Location always (\(always.status?.rawValue ?? "unknown"))") { always.launchPermissionRequest() }
        ServiceButton("Bluetooth permission (\(bluetooth.status?.rawValue ?? "unknown"))") { bluetooth.launchPermissionRequest() }
        ServiceButton("Take a picture") {
            run("Camera") { taken.value = try await bridge.createFile("picture.jpg"); picture.launch(taken.value) }
        }
        ServiceButton("Record a film") {
            run("Camera") { taken.value = try await bridge.createFile("film.mov"); film.launch(taken.value) }
        }
        ServiceButton("App settings") { camera.openAppSettings() }
        ServiceButton("Pick a photo") { photo.launch(.imageOnly) }
        ServiceButton("Pick up to five") { photos.launch(.imageAndVideo) }
        ServiceButton("Open a text file") { open.launch(["text/*"]) }
        ServiceButton("Save a new file") { create.launch("compose.txt") }
        ServiceButton("Share") { run("Share") { try await bridge.share(text: "Hello from Compose Lab", subject: "Hello") } }
        ServiceButton("Open a link") { run("Link") { try await bridge.openLink("https://developer.android.com") } }
        ServiceButton("Post a notification") {
            run("Notification") {
                try await bridge.createNotificationChannel(id: "lab", name: "Compose Lab")
                try await bridge.postNotification(id: 1, channel: "lab", title: "Compose Lab", text: "A tap brings the app back")
            }
        }
        ServiceButton("Notification in 10 seconds") {
            run("Scheduled") {
                try await bridge.createNotificationChannel(id: "lab", name: "Compose Lab")
                try await bridge.postNotification(id: 2, channel: "lab", title: "Compose Lab", text: "Ten seconds later", delaySeconds: 10)
            }
        }
        ServiceButton("Cancel the notification") { run("Cancel") { try await bridge.cancelNotification(id: 1) } }
        ServiceButton(awake.value ? "Let the screen turn off" : "Keep the screen on") { awake.value.toggle() }
    }
}

@Composable
private func ServiceButton(_ label: String, onClick: @escaping () -> Void) {
    // Material on Android and Linux, Cupertino on Apple's platforms.
    #if os(Android) || os(Linux)
    SwiftMultiplatform.FilledTonalButton(onClick: onClick) { SwiftMultiplatform.Text(label) }
    #else
    SwiftMultiplatform.Button(label, style: .bordered, onClick: onClick)
    #endif
}
