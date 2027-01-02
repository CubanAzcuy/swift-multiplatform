// Fixture: in a file that imports SwiftUI, a loop needs key only around a composable.
import SwiftUI

@Composable private func Pages() {
    Column {
        for i in 0..<3 {
            SwiftUI.Text("a")
        }
        for i in 0..<3 {
            PageRow(i)
        }
    }
}

@Composable private func PageRow(_ i: Int) {
    Text("a")
}
