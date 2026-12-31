import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import UIKit

struct City: Identifiable { let id: String; let people: Int; let land: String }

/// Mac: table, split view, inspector, dates and the small controls. The menu bar has a "Test" menu while this shows.
@Composable
func MacMorePage() {
    @Remembered var sort: [KeyPathComparator<City>] = [KeyPathComparator(\City.id)]
    @Remembered var picked: Set<String> = ["Oslo"]
    @Remembered var date = Date(timeIntervalSince1970: 1_700_000_000)
    @Remembered var text = "One"
    @Remembered var tokens = ["Red", "Green"]
    @Remembered var side = false
    @Remembered var stars = 3.0
    @Remembered var said = "Choose something in the menu bar's Test menu"
    CommandMenu("Test", items: [MenuItem("Say Hello", shortcut: KeyboardShortcut("y")) { said = "Hello" }, .divider,
                                MenuItem("Inspector", isChecked: side, shortcut: KeyboardShortcut("i", modifiers: [.command, .alternate])) { side.toggle() }])
    let cities = [City(id: "Rome", people: 2_750, land: "Italy"), City(id: "Oslo", people: 710, land: "Norway"), City(id: "Lima", people: 10_100, land: "Peru"), City(id: "Kyiv", people: 2_950, land: "Ukraine")]
    Inspector(isPresented: $side, content: {
        Column(Modifier.padding(20), spacing: 14) {
            Table(cities.sorted(using: sort), selection: $picked.binding, sortOrder: $sort.binding, modifier: Modifier.width(460).height(170)) {
                TableColumn("City", value: \.id)
                TableColumn("People", value: \.people, width: .fixed(80)) { Text("\($0.people)") }
                TableColumn("Country", value: \.land)
            }
            Box(Modifier.width(460).height(50)) {
                HSplitView([SplitPane { Box(Modifier.fillMaxSize().background(Color(0.5, 0.5, 0.5, 0.2))) {} }, SplitPane { Box(Modifier.fillMaxSize().background(Color(0, 0.5, 1, 0.2))) {} }])
            }
            DatePicker("Date", selection: $date)
            Row(spacing: 24) {
                DatePicker("", selection: $date, displayedComponents: .date, style: .graphical)
                Column(spacing: 12) {
                    ComboBox(text: $text, options: ["One", "Two"])
                    TokenField(tokens: $tokens, modifier: .width(180))
                    PathControl(URL(fileURLWithPath: "/System/Library/Fonts"))
                    LevelIndicator(value: 0.6, modifier: .width(140))
                    LevelIndicator(value: 3, in: 0...5, style: .discreteCapacity, modifier: .width(140))
                    LevelIndicator(value: stars, in: 0...5, style: .rating, onRate: { stars = $0 })
                    Row(spacing: 10, verticalAlignment: .center) {
                        Box(Modifier.help("Shows help")) { HelpLink { said = "Help" } }
                        Box(Modifier.help("A column on the right")) { Button("Inspector") { side.toggle() } }
                    }
                }
            }
            Text(said)
        }
    }, inspector: { Column(Modifier.padding(16), spacing: 8) { Text("Inspector"); Text(picked.sorted().joined(separator: ", ")) } })
}
