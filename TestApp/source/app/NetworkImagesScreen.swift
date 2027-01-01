import SwiftMultiplatform
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime
#if canImport(TileUI)
import TileUI
import TileCore

/// Tile, the image loader: pictures from the internet in every format, shrinking, caches, transformations, errors and a long list.
@Composable
func NetworkImagesScreen() {
    let notes = remember { mutableStateOf([String]()) }
    let round = remember { mutableStateOf(0) }
    let note: (String, AsyncImageLoadState) -> Void = { name, s in
        switch s {
        case .success(let r): notes.value = [name + ": \(r.image.width) × \(r.image.height), " + from(r.dataSource)] + notes.value.prefix(7)
        case .error(let r): notes.value = [name + ": \(r.error)"] + notes.value.prefix(7)
        default: break
        }
    }
    let grey = ColorPainter(MaterialThemeValues.colorScheme.surfaceContainerHighest), red = ColorPainter(MaterialThemeValues.colorScheme.errorContainer)
    LazyColumn(Modifier.empty.fillMaxSize().padding(horizontal: pagePadding), verticalArrangement: .spacedBy(10)) { list in
        list.item {
            FlowRow(horizontalArrangement: .spacedBy(8)) {
                SwiftMultiplatformMaterial3.Button(onClick: { round.value += 1 }) { SwiftMultiplatformMaterial3.Text("Load again") }
                SwiftMultiplatformMaterial3.Button(onClick: { SingletonImageLoader.get().memoryCache?.clear(); round.value += 1 }) { SwiftMultiplatformMaterial3.Text("Forget memory") }
                SwiftMultiplatformMaterial3.Button(onClick: { let l = SingletonImageLoader.get(); l.memoryCache?.clear(); try? l.diskCache?.clear(); round.value += 1 }) { SwiftMultiplatformMaterial3.Text("Forget all") }
            }
        }
        list.item { SwiftMultiplatformMaterial3.Text(notes.value.isEmpty ? "Loading" : notes.value.joined(separator: "\n"), style: MaterialThemeValues.typography.bodySmall, minLines: 8) }
        list.item {
            key(round.value) {
                Column(Modifier.empty.fillMaxWidth(), spacing: 10) {
                    SwiftMultiplatformMaterial3.Text("JPEG, WebP, PNG and a turning GIF")
                    Row(spacing: 8) {
                        for (i, p) in samples.enumerated() {
                            key(i) {
                                AsyncImage(urlString: p.url, contentDescription: p.name, modifier: Modifier.empty.size(76).clip(.rounded(12)), placeholder: grey, error: red,
                                           onState: { note(p.name, $0) }, contentScale: i == 2 ? .fit : .crop, crossfadeMillis: 300)
                            }
                        }
                    }
                    SwiftMultiplatformMaterial3.Text("A photo of 2500 × 1667, as wide as the page. Its height comes with the picture")
                    AsyncImage(urlString: "https://picsum.photos/id/10/2500/1667", contentDescription: "A lake in a forest", modifier: Modifier.empty.fillMaxWidth(),
                               onState: { note("Large photo", $0) }, contentScale: .fillWidth)
                    SwiftMultiplatformMaterial3.Text("Round, rounded, blurred, and an address that doesn't exist")
                    Row(spacing: 8) {
                        for (i, t) in ([CircleCropTransformation(), RoundedCornersTransformation(radius: 60), BoxBlurTransformation(radius: 8)] as [any Transformation]).enumerated() {
                            key(i) {
                                AsyncImage(request: ImageRequest(urlString: samples[0].url).transformations([t]), contentDescription: nil, modifier: Modifier.empty.size(76), placeholder: grey, error: red,
                                           onState: { note("Changed \(i + 1)", $0) }, contentScale: .crop)
                            }
                        }
                        AsyncImage(urlString: "https://www.gstatic.com/webp/gallery/none.jpg", contentDescription: "Missing", modifier: Modifier.empty.size(76), placeholder: grey, error: red,
                                   onState: { note("Missing", $0) })
                    }
                    SwiftMultiplatformMaterial3.Text("Sixty photos")
                }
            }
        }
        list.items(count: 20) { row in
            Row(spacing: 8) {
                for c in 0..<3 {
                    key(c) {
                        AsyncImage(urlString: "https://picsum.photos/id/\(20 + row * 3 + c)/400/400", contentDescription: "Photo \(row * 3 + c + 1)",
                                   modifier: Modifier.empty.weight(1).aspectRatio(1).clip(.rounded(8)), placeholder: grey, error: red, contentScale: .crop, crossfadeMillis: 200)
                    }
                }
            }
        }
    }
}

private let samples: [(name: String, url: String)] = [
    ("JPEG", "https://www.gstatic.com/webp/gallery/1.jpg"), ("WebP", "https://www.gstatic.com/webp/gallery/4.webp"),
    ("PNG", "https://www.gstatic.com/webp/gallery3/1.png"), ("GIF", "https://upload.wikimedia.org/wikipedia/commons/2/2c/Rotating_earth_%28large%29.gif"),
]
private func from(_ s: TileCore.DataSource) -> String {
    switch s { case .memoryCache: "from memory"; case .memory: "given"; case .disk: "by way of the disk"; case .network: "from the network" }
}
#else
@Composable
func NetworkImagesScreen() {
    SwiftMultiplatformMaterial3.Text("Put the Tile package next to the SwiftMultiplatform folder and build again.", modifier: Modifier.empty.padding(pagePadding))
}
#endif
