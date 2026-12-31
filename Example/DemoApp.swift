import UIKit
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3

// Add the SwiftMultiplatform package to an iOS 17+ app target, drop this file in, run on a device.

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    // The scene life cycle: an app built with the iOS 27 SDK doesn't launch without it.
    func application(_ app: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: nil, sessionRole: session.role)
        c.delegateClass = SceneDelegate.self
        return c
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let vc = UIViewController()
        vc.view = ComposeView(frame: windowScene.coordinateSpace.bounds) { DemoScreen() }
        window = UIWindow(windowScene: windowScene)
        window?.rootViewController = vc
        window?.makeKeyAndVisible()
    }
}

struct Message: Equatable {
    let id: Int
    let text: String
    let isMine: Bool
}

@Composable
func DemoScreen() {
    let count = remember { mutableStateOf(0) }
    let messages = remember { mutableStateOf((0..<1_000).map { Message(id: $0, text: "Message #\($0)", isMine: $0 % 3 == 0) }) }
    let listState = rememberLazyListState()

    Column(.fillMaxSize().background(Theme.colors.groupedBackground).padding(horizontal: 16, vertical: 56), spacing: 12) {
        Text("SwiftMultiplatform", style: Theme.typography.largeTitle, role: .semibold)
        CounterCard(count: count.value, onIncrement: { count.value += 1 })
        Row(spacing: 8) {
            Button("Shuffle", style: .tinted) { messages.value.shuffle() }
            Button("Top", style: .gray) { listState.scrollToItem(0) }
            FirstVisibleLabel(state: listState)
        }
        // Keyed by id (position survives shuffles), typed by sender (recycled slots stay compatible).
        // Each row is its own layer: scrolling moves layers, it doesn't re-record them.
        LazyColumn(.fillMaxWidth().weight(1).clip(.rounded(12)), state: listState, spacing: 8) { scope in
            scope.items(messages.value, key: { $0.id }, contentType: { $0.isMine ? "mine" : "theirs" }) { message in
                MessageRow(message: message)
            }
        }
    }
}

@Composable
func CounterCard(count: Int, onIncrement: @escaping () -> Void) {
    let progress = animateFloatState(Float(count % 10) / 9)
    let colors = Theme.colors
    Column(.fillMaxWidth().shadow(6, shape: .rounded(14)).background(colors.secondaryGroupedBackground, shape: .rounded(14)).padding(16),
           spacing: 10) {
        Row(.fillMaxWidth()) {
            Text("Count: \(count)", modifier: .weight(1), style: Theme.typography.title3)
            Button("+1", onClick: onIncrement)
        }
        // drawBehind: a progress track drawn in the draw phase (no child nodes).
        Canvas(.fillMaxWidth().height(6)) { scope in
            scope.drawRoundRect(colors.fill, cornerRadius: 3)
            scope.drawRoundRect(.horizontalGradient([colors.tint, colors.purple]),
                                size: CGSize(width: scope.size.width * CGFloat(progress.value), height: scope.size.height),
                                cornerRadius: 3)
        }
    }
}

/// Reads LazyListState.firstVisibleItemIndex: only this scope recomposes while scrolling.
@Composable
func FirstVisibleLabel(state: LazyListState) {
    Text("first: \(state.firstVisibleItemIndex)", style: Theme.typography.footnote, color: Theme.colors.secondaryLabel)
}

@Composable
func MessageRow(message: Message) {
    // rememberSaveable: survives the row scrolling away and coming back (per-key saved state).
    let selected = rememberSaveable { mutableStateOf(false) }
    let colors = Theme.colors
    let bubble = message.isMine ? colors.tint : colors.secondaryGroupedBackground
    // graphicsLayer lambda reads the animated state: the scale animates in the draw phase only
    // (no recomposition, layout or re-recording per frame).
    let scale = animateFloatState(selected.value ? 0.97 : 1, stiffness: 600, dampingRatio: 0.7)
    Column(.fillMaxWidth()
            .graphicsLayer { $0.scaleX = CGFloat(scale.value); $0.scaleY = CGFloat(scale.value) }
            .background(bubble, shape: .rounded(12))
            .border(selected.value ? 2 : 0, colors.orange, shape: .rounded(12))
            .clickable { selected.value.toggle() }
            .padding(12), spacing: 4) {
        Text(message.text, color: message.isMine ? colors.onTint : colors.label)
        if selected.value {
            Text("Selected · id \(message.id)", style: Theme.typography.footnote,
                 color: message.isMine ? colors.onTint.copy(alpha: 0.8) : colors.secondaryLabel)
        }
    }
}
