#if os(Android) || os(Linux)
import SwiftMultiplatformFoundation
#else
import Foundation
#endif
import SwiftMultiplatformPlatformBridge
import SwiftMultiplatformLocation
import SwiftMultiplatformBluetooth
import SwiftMultiplatformCapture
import SwiftMultiplatform
import SwiftMultiplatformMaterial3
#if !os(Android) && !os(Linux)
import SwiftMultiplatformCupertino
#endif
import SwiftMultiplatformRuntime

/// One button for each of the platform bridge's services, and a line that says what came back.
@Composable
func PhoneServicesScreen() {
    let result = rememberSaveable { mutableStateOf("Nothing yet") }
    let bridge = PlatformBridge.shared
    let failed: (PlatformError) -> Void = { result.value = "\($0.code) \($0.message)" }
    let camera = rememberPermissionState(.camera) { result.value = "Camera: \($0.rawValue)" }
    let notifications = rememberPermissionState(.notifications) { result.value = "Notifications: \($0.rawValue)" }
    let photo = rememberPlatformLauncher(ActivityResultContracts.PickVisualMedia(), onError: failed) { uri in
        guard let uri else { result.value = "No photo chosen"; return }
        Task { @MainActor in
            result.value = await outcome("Photo") {
                let document = try await bridge.readDocument(uri, maxBytes: 16)
                return "\(document.name), \(document.size) bytes"
            }
        }
    }
    let photos = rememberPlatformLauncher(ActivityResultContracts.PickMultipleVisualMedia(maxItems: 5), onError: failed) {
        result.value = "\($0.count) photos chosen"
    }
    let open = rememberPlatformLauncher(ActivityResultContracts.OpenDocument(), onError: failed) { uri in
        guard let uri else { result.value = "No document chosen"; return }
        Task { @MainActor in
            result.value = await outcome("Document") {
                let document = try await bridge.readDocument(uri, maxBytes: 200)
                return "\(document.name): \(String(decoding: document.bytes.prefix(60), as: UTF8.self))"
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
    let picture = rememberPlatformLauncher(ActivityResultContracts.TakePicture(), onError: failed) { written in
        _ = Task<Void, Never> { @MainActor in result.value = written ? await outcome("picture") { try await kindAndSize(taken.value) } : "No picture" }
    }
    let film = rememberPlatformLauncher(ActivityResultContracts.CaptureVideo(), onError: failed) { written in
        _ = Task<Void, Never> { @MainActor in result.value = written ? await outcome("film") { try await kindAndSize(taken.value) } : "No film" }
    }
    NotificationTapEffect { result.value = "Notification \($0) was tapped" }
    let connectivity = rememberConnectivity()
    let awake = rememberSaveable { mutableStateOf(false) }
    if awake.value { KeepScreenOn() }

    Column(Modifier.empty.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal: pagePadding, vertical: 8), spacing: 8) {
        #if os(Android) || os(Linux)
        SwiftMultiplatformMaterial3.Text(result.value, color: MaterialThemeValues.colorScheme.primary)
        #if os(Linux)
        SwiftMultiplatformMaterial3.Text("Linux has none of the phone's services yet: these buttons do nothing or say so.")
        #endif
        #else
        SwiftMultiplatformMaterial3.Text(result.value, color: Color.blue)
        #endif
        let network = connectivity.map { $0.isConnected ? ($0.isMetered ? "connected, metered" : "connected") : "no network" }
        SwiftMultiplatformMaterial3.Text("Network: \(network ?? "unknown")")
        ServiceButton("Camera permission (\(camera.status?.rawValue ?? "unknown"))") { camera.launchPermissionRequest() }
        ServiceButton("Notification permission (\(notifications.status?.rawValue ?? "unknown"))") { notifications.launchPermissionRequest() }
        ServiceButton("Microphone permission (\(microphone.status?.rawValue ?? "unknown"))") { microphone.launchPermissionRequest() }
        ServiceButton("Photo library permission (\(library.status?.rawValue ?? "unknown"))") { library.launchPermissionRequest() }
        ServiceButton("Location permission (\(location.status?.rawValue ?? "unknown"))") { location.launchPermissionRequest() }
        ServiceButton("Location always (\(always.status?.rawValue ?? "unknown"))") { always.launchPermissionRequest() }
        ServiceButton("Bluetooth permission (\(bluetooth.status?.rawValue ?? "unknown"))") { bluetooth.launchPermissionRequest() }
        CameraButton("Take a picture", result) { taken.value = try await bridge.createFile("picture.jpg"); picture.launch(taken.value) }
        CameraButton("Record a film", result) { taken.value = try await bridge.createFile("film.mov"); film.launch(taken.value) }
        ServiceButton("App settings") { camera.openAppSettings() }
        ServiceButton("Pick a photo") { photo.launch(.imageOnly) }
        ServiceButton("Pick up to five") { photos.launch(.imageAndVideo) }
        ServiceButton("Open a text file") { open.launch(["text/*"]) }
        ServiceButton("Save a new file") { create.launch("compose.txt") }
        CallButton("Share", "Share", result) { try await bridge.share(text: "Hello from Compose Lab", subject: "Hello") }
        CallButton("Open a link", "Link", result) { try await bridge.openLink("https://developer.android.com") }
        CallButton("Post a notification", "Notification", result) {
            try await bridge.createNotificationChannel(id: "lab", name: "Compose Lab")
            try await bridge.postNotification(id: 1, channel: "lab", title: "Compose Lab", text: "A tap brings the app back")
        }
        CallButton("Notification in 10 seconds", "Scheduled", result) {
            try await bridge.createNotificationChannel(id: "lab", name: "Compose Lab")
            try await bridge.postNotification(id: 2, channel: "lab", title: "Compose Lab", text: "Ten seconds later", delaySeconds: 10)
        }
        CallButton("Cancel the notification", "Cancel", result) { try await bridge.cancelNotification(id: 1) }
        ServiceButton(awake.value ? "Let the screen turn off" : "Keep the screen on") { awake.value.toggle() }
    }
}

@Composable
private func ServiceButton(_ label: String, onClick: @escaping () -> Void) {
    // Material on Android and Linux, Cupertino on Apple's platforms.
    #if os(Android) || os(Linux)
    SwiftMultiplatformMaterial3.FilledTonalButton(onClick: onClick) { SwiftMultiplatformMaterial3.Text(label) }
    #else
    SwiftMultiplatformCupertino.Button(label, style: .bordered, onClick: onClick)
    #endif
}

/// A button for one call to the phone. What comes of it goes into `result`.
@Composable
private func CallButton(_ label: String, _ what: String, _ result: MutableState<String>, _ call: @escaping @MainActor () async throws -> Void) {
    ServiceButton(label) {
        Task { @MainActor in
            result.value = "\(what): …"
            result.value = await outcome(what) { try await call(); return "done" }
        }
    }
}

/// Opens the camera, whose own callback says what came of it: only a file that couldn't be made is told here.
@Composable
private func CameraButton(_ label: String, _ result: MutableState<String>, _ open: @escaping @MainActor () async throws -> Void) {
    ServiceButton(label) {
        Task { @MainActor in
            do { try await open() } catch { result.value = "Camera: \(error)" }
        }
    }
}

/// What came of a call, as a line to show.
@MainActor
private func outcome(_ what: String, _ call: @MainActor () async throws -> String) async -> String {
    do { return "\(what): \(try await call())" }
    catch let error as PlatformError { return "\(what): \(error.code) \(error.message)" }
    catch { return "\(what): \(error)" }
}

@MainActor
private func kindAndSize(_ uri: String) async throws -> String {
    let document = try await PlatformBridge.shared.readDocument(uri, maxBytes: 16)
    return "\(document.mimeType), \(document.size) bytes"
}
