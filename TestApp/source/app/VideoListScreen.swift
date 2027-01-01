import SwiftMultiplatformFoundation
import SwiftMultiplatformVideo
#if os(Linux)
import SwiftMultiplatformVideoMpv
#endif
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

private struct Feed { let source: MediaSource, name: String }
private let clips = ["Zoom", "Cells", "Colours", "Test card"]
/// 60 rows. Four clips, each row from a place of its own, so every row is a video of its own to the player.
private let feed = (0..<60).map { i in Feed(source: MediaSource("asset:list\(i % 4 + 1).mp4", startPositionMs: Int64(i / 4 % 6) * 900), name: clips[i % 4]) }

/// The picture of each row, which goes from its row to the open page and back: the same player and the same surface in both.
private final class Pictures {
    private var known: [Int: MovableContent<(VideoPlayerPool, MutableState<Int>, Bool)>] = [:]
    func of(_ i: Int) -> MovableContent<(VideoPlayerPool, MutableState<Int>, Bool)> {
        if let m = known[i] { return m }
        let m = movableContentOf { (pool: VideoPlayerPool, loud: MutableState<Int>, isOpen: Bool) in picture(i, pool, loud, isOpen: isOpen) }
        known[i] = m
        return m
    }
}

/// Videos that play in a list. The rows share a few players (VideoPlayerPool): a row that leaves hands its player to the one that comes.
/// A tap opens a row: its picture grows into a page of its own, and goes back into the row with Back.
@Composable
func VideoListScreen() {
    let columns = rememberSaveable { mutableStateOf(1) }, limit = rememberSaveable { mutableStateOf(6) }, loud = remember { mutableStateOf(-1) }
    let pool = rememberVideoPlayerPool(limit: limit.value), pictures = remember { Pictures() }
    let open = rememberSaveable { mutableStateOf(-1) }, last = rememberSaveable { mutableStateOf(-1) }      // `last` is what the page shows while it leaves
    BackHandler(enabled: open.value >= 0) { open.value = -1 }
    SharedTransitionLayout(Modifier.empty.fillMaxSize()) { scope in
        Column(Modifier.empty.fillMaxSize()) {
            Row(Modifier.empty.fillMaxWidth().padding(horizontal: pagePadding, vertical: 4), spacing: 8, verticalAlignment: .center) {
                for n in 1...3 { key(n) { FilterChip(selected: columns.value == n, onClick: { columns.value = n; limit.value = n == 1 ? 6 : 12; loud.value = -1 }, label: { SwiftMultiplatformMaterial3.Text(n == 1 ? "List" : "\(n) columns") }) } }
            }
            Row(Modifier.empty.fillMaxWidth().padding(horizontal: pagePadding), spacing: 8, verticalAlignment: .center) {
                for n in [4, 6, 12] { key(n) { FilterChip(selected: limit.value == n, onClick: { limit.value = n; loud.value = -1 }, label: { SwiftMultiplatformMaterial3.Text("\(n) players") }) } }
                playing(pool)
            }
            LazyVerticalGrid(columns: .fixed(columns.value), Modifier.empty.fillMaxSize().testTag("videos"),
                             contentPadding: EdgeInsets(left: pagePadding, top: 8, right: pagePadding, bottom: 24),
                             verticalArrangement: .spacedBy(12), horizontalArrangement: .spacedBy(12)) {
                $0.items(count: feed.count, key: { $0 }) { i in
                    row(i, pool, loud, open, pictures, scope, details: columns.value == 1) { last.value = i; open.value = i }
                }
            }
        }
        AnimatedVisibility(open.value >= 0, modifier: Modifier.empty.fillMaxSize(), enter: fadeIn(), exit: fadeOut()) { visibility in
            if last.value >= 0 { page(last.value, pool, loud, open, pictures, scope, visibility) }
        }
    }
}

/// Changes with every row that comes or goes, so it reads the number by itself.
@Composable
private func playing(_ pool: VideoPlayerPool) {
    Text("\(pool.live.value) playing", size: 13, color: MaterialThemeValues.colorScheme.onSurfaceVariant, maxLines: 1)
}

@Composable
private func picture(_ i: Int, _ pool: VideoPlayerPool, _ loud: MutableState<Int>, isOpen: Bool) {
    PooledVideo(feed[i].source, pool: pool, modifier: Modifier.empty.fillMaxSize(), muted: !isOpen && loud.value != i, placeholder: {
        // More videos in view than players: this one gets the next that is free.
        Box(Modifier.empty.fillMaxSize(), contentAlignment: .center) {
            Text("waiting for a player", modifier: Modifier.empty.background(Color(0, 0, 0, 0.55), shape: .rounded(10)).padding(horizontal: 8, vertical: 3), size: 12, color: Color(1, 1, 1))
        }
    }, overlay: { player in if isOpen { PlayerControls(engine: player, modifier: Modifier.empty.fillMaxSize()) } })
}

/// The label turns one row's sound on, and the last one's off.
@Composable
private func row(_ i: Int, _ pool: VideoPlayerPool, _ loud: MutableState<Int>, _ open: MutableState<Int>, _ pictures: Pictures,
                 _ scope: SharedTransitionScope, details: Bool, onOpen: @escaping () -> Void) {
    let c = MaterialThemeValues.colorScheme, isLoud = loud.value == i, isHere = open.value != i
    Column(Modifier.empty.fillMaxWidth(), spacing: 6) {
        Box(Modifier.empty.fillMaxWidth().aspectRatio(16.0 / 9.0).background(c.surfaceContainerHighest).clickable { onOpen() }) {
            Box(Modifier.empty.sharedElementWithCallerManagedVisibility(scope.rememberSharedContentState(key: i), visible: isHere).fillMaxSize()) {
                if isHere { pictures.of(i)((pool, loud, false)) }
            }
            Text(isLoud ? "\(i + 1)  sound on" : "\(i + 1)",
                 modifier: Modifier.empty.align(.topEnd).padding(8).background(Color(0, 0, 0, 0.55), shape: .rounded(10)).clickable { loud.value = isLoud ? -1 : i }.padding(horizontal: 8, vertical: 3),
                 size: 12, color: Color(1, 1, 1))
        }
        if details {
            SwiftMultiplatformMaterial3.Text("\(feed[i].name), number \(i + 1)")
            Text("Tap it to open it, its number for sound.", size: 12, color: c.onSurfaceVariant)
        }
    }
}

/// The page of one video: the picture that was in the row, with controls. What is beside it fades.
@Composable
private func page(_ i: Int, _ pool: VideoPlayerPool, _ loud: MutableState<Int>, _ open: MutableState<Int>, _ pictures: Pictures,
                  _ scope: SharedTransitionScope, _ visibility: AnimatedVisibilityScope) {
    Surface(Modifier.empty.fillMaxSize()) {
        Column(Modifier.empty.fillMaxSize().testTag("open video"), spacing: 12) {
            Box(Modifier.empty.sharedElement(scope.rememberSharedContentState(key: i), animatedVisibilityScope: visibility).fillMaxWidth().aspectRatio(16.0 / 9.0)) {
                if open.value == i { pictures.of(i)((pool, loud, true)) }
            }
            Column(Modifier.empty.fillMaxWidth().padding(horizontal: pagePadding), spacing: 8) {
                SwiftMultiplatformMaterial3.Text("Open: \(feed[i].name), number \(i + 1)")
                SwiftMultiplatformMaterial3.Button(onClick: { open.value = -1 }) { SwiftMultiplatformMaterial3.Text("Back to the list") }
            }
        }
    }
}
