import Foundation
import PreviewCore

/// The preview program in one simulator, and the folder the tool talks to it through.
final class Session {
    let options: Options
    let builder: Builder
    let device: Simulator
    let folder: URL
    private var count = 0

    init(_ options: Options, builder: Builder, device: Simulator) throws {
        self.options = options; self.builder = builder; self.device = device
        folder = builder.directory.appendingPathComponent("session-\(device.id)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        sweep()
    }

    /// What a tool stopped with Control-C left behind: the requests, answers, libraries and source copies of processes that are gone.
    private func sweep() {
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] {
            // `source-<pid>`, or a name with `SMPreview_<time>_<pid>_<count>` in it.
            let owner: Substring?
            if name.hasPrefix("source-") { owner = name.dropFirst("source-".count) }
            else if let at = name.range(of: "SMPreview_") { owner = name[at.upperBound...].split(separator: "_").dropFirst().first }
            else { continue }
            guard let owner, let pid = pid_t(owner), kill(pid, 0) != 0, errno == ESRCH else { continue }
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }

    private var hostFile: URL { folder.appendingPathComponent("host.json") }
    private var hostStamp: URL { folder.appendingPathComponent("host.stamp") }

    /// The running preview program's process: a simulator's processes are the Mac's.
    private var runningHost: pid_t? {
        guard let data = try? Data(contentsOf: hostFile), let info = try? JSONSerialization.jsonObject(with: data) as? [String: Int],
              let pid = info["pid"], kill(pid_t(pid), 0) == 0,
              (try? String(contentsOf: hostStamp, encoding: .utf8)) == builder.stamp else { return nil }
        return pid_t(pid)
    }

    private func launch() throws {
        try device.boot()
        try? FileManager.default.removeItem(at: hostFile)
        try checked(["xcrun", "simctl", "install", device.id, builder.app.path])
        try checked(["xcrun", "simctl", "launch", "--terminate-running-process", device.id, Builder.bundleID, "-smWork", folder.path])
        try builder.stamp.write(to: hostStamp, atomically: true, encoding: .utf8)
        let end = Date().addingTimeInterval(60)
        while runningHost == nil {
            if Date() > end { throw Failure(message: "The preview program did not start in \(device.name)") }
            usleep(50_000)
        }
    }

    func stop() {
        _ = try? shell(["xcrun", "simctl", "terminate", device.id, Builder.bundleID])
        try? FileManager.default.removeItem(at: hostFile)
    }

    /// Compiles the file as it is now and has the preview program draw it. Throws with the compiler's messages, before anything is changed.
    func draw(reset: Bool) throws -> (response: Response, compileMs: Double) {
        count += 1
        let unique = "SMPreview_\(Int(Date().timeIntervalSince1970 * 1000))_\(getpid())_\(count)"
        let library = folder.appendingPathComponent("\(unique).dylib")
        let start = Date()
        // Once loaded (or refused) the file isn't needed: the program keeps its mapping. Otherwise every save would leave one behind.
        defer { try? FileManager.default.removeItem(at: library) }
        try builder.compile(options.file!, into: library, symbol: "sm_entry_\(unique)", unique: unique, folder: folder)
        let compileMs = Date().timeIntervalSince(start) * 1000

        var reset = reset
        if runningHost == nil { try launch(); reset = true }
        let out = options.out ?? folder.appendingPathComponent("pictures").path
        let request = Request(id: unique, source: options.file!, library: library.path, symbol: "sm_entry_\(unique)", out: out,
                              reset: reset, width: options.width, height: options.height)
        let requestFile = folder.appendingPathComponent("request-\(unique).json")
        let answer = folder.appendingPathComponent("response-\(unique).json")
        try JSONEncoder().encode(request).write(to: requestFile, options: .atomic)
        let sent = Date()
        var woken = false
        while true {
            if let data = try? Data(contentsOf: answer), let response = try? JSONDecoder().decode(Response.self, from: data) {
                try? FileManager.default.removeItem(at: answer)
                if let error = response.error { throw Failure(message: "\(options.file!): error: \(error)") }
                return (response, compileMs)
            }
            if runningHost == nil {
                try? FileManager.default.removeItem(at: requestFile)
                throw Failure(message: "\(options.file!): error: the preview program stopped while drawing. A crash in the preview's code does that; "
                              + "see the crash report in Console. It starts again with the next change.")
            }
            let waited = Date().timeIntervalSince(sent)
            // Another app may have come to the front and ours was suspended: launching a running app brings it back as it is.
            if waited > 3, !woken, FileManager.default.fileExists(atPath: requestFile.path) {
                woken = true
                try checked(["xcrun", "simctl", "launch", device.id, Builder.bundleID, "-smWork", folder.path])
            }
            if waited > 60 {
                stop()
                throw Failure(message: "\(options.file!): error: no picture after 60 s. Does a preview loop without end?")
            }
            usleep(10_000)
        }
    }

    func print(_ result: (response: Response, compileMs: Double), saved: Date? = nil) {
        for p in result.response.pictures { Swift.print("\(p.png)  \(p.width)x\(p.height)") }
        var timing = String(format: "%d previews: compile %.0f ms, load %.0f ms, draw %.0f ms", result.response.pictures.count,
                            result.compileMs, result.response.loadMs, result.response.drawMs)
        if let saved { timing += String(format: "; %.0f ms from save to pictures", Date().timeIntervalSince(saved) * 1000) }
        Swift.print(timing)
        fflush(stdout)
    }

    /// Draws after every change of the file's content, until interrupted.
    func watch() throws {
        let file = options.file!
        var last: String?
        var drawn: Set<String> = []
        var first = true
        Swift.print("Watching \(file). Pictures: \(options.out ?? folder.appendingPathComponent("pictures").path). Stop with Control-C.")
        while true {
            // An editor may replace the file: between the two steps of that it can't be read.
            if let text = try? String(contentsOfFile: file, encoding: .utf8), text != last {
                last = text
                let saved = first ? nil : (try? FileManager.default.attributesOfItem(atPath: file))?[.modificationDate] as? Date
                do {
                    let result = try draw(reset: first)
                    first = false
                    let pictures = Set(result.response.pictures.map(\.png))
                    for gone in drawn.subtracting(pictures) { try? FileManager.default.removeItem(atPath: gone) }
                    drawn = pictures
                    print(result, saved: saved)
                } catch let e as Failure {
                    // The pictures of the last good version stay.
                    Swift.print(e.message)
                    fflush(stdout)
                }
            }
            usleep(50_000)
        }
    }
}
