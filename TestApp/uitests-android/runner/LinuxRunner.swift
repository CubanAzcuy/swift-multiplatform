// Runs the tests that generate.py listed on Linux: a line for each on standard output. run-linux.sh starts it again after a test that ends it.
//   UiTests [--after Class.test] [Class or Class.test ...]
#if os(Linux)
import Glibc
import XCTest
@testable import SwiftMultiplatform
@testable import SwiftMultiplatformMaterial3

@main
struct LinuxRunner {
    static func main() {
        setvbuf(stdout, nil, _IOLBF, 0)
        // As the phone the numbers of these tests were written on.
        ComposeUiTest.hostDensity = 3
        var wanted = Array(CommandLine.arguments.dropFirst()), after: String?
        if wanted.first == "--after", wanted.count > 1 { after = wanted[1]; wanted.removeFirst(2) }
        var queue = allUiTests.filter { t in wanted.isEmpty || wanted.contains(t.suite) || wanted.contains(t.id) }
        if let after, let i = queue.firstIndex(where: { $0.id == after }) { queue.removeFirst(i + 1) }
        for t in queue { run(t) }
        print("MCTEST DONE")
    }

    private static func run(_ t: UiTest) {
        if let why = t.skip { print("MCTEST SKIP \(t.id) \(why)"); return }
        print("MCTEST RUN \(t.id)")
        XCTestFailures = []
        alarm(300)       // a test that hangs ends the program, and is told apart by that; a small virtual machine needs its time
        let start = CACurrentMediaTime()
        var skip: XCTSkip?
        do { try t.run!() } catch let e as XCTSkip { skip = e } catch { XCTestFailures.append("threw \(error)") }
        alarm(0)
        let ms = Int((CACurrentMediaTime() - start) * 1000)
        ComposeUiTest.makeHost = nil
        if !XCTestFailures.isEmpty {
            for m in XCTestFailures.prefix(8) { print("MCTEST WHY \(t.id) \(m.split(separator: "\n", omittingEmptySubsequences: false).joined(separator: " | "))") }
            print("MCTEST FAIL \(t.id) \(ms)ms")
        } else if let skip { print("MCTEST SKIP \(t.id) XCTSkip \(skip.message)") } else { print("MCTEST PASS \(t.id) \(ms)ms") }
    }
}
#endif
