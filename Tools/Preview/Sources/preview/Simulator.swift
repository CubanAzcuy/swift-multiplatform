import Foundation

/// An existing iOS simulator. Nothing here creates, clones, erases or deletes one.
struct Simulator {
    let id, name: String
    let booted: Bool

    static func all() throws -> [Simulator] {
        let json = try checked(["xcrun", "simctl", "list", "devices", "available", "-j"], errors: false)
        guard let data = json.data(using: .utf8), let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let runtimes = root["devices"] as? [String: [[String: Any]]] else { throw Failure(message: "Could not read the list of simulators") }
        // Newest system first: a dictionary's order changes from run to run, and so would the device a name picks.
        return runtimes.filter { $0.key.contains("SimRuntime.iOS") }
            .sorted { $0.key.compare($1.key, options: .numeric) == .orderedDescending }.flatMap(\.value).compactMap { d in
            guard let id = d["udid"] as? String, let name = d["name"] as? String else { return nil }
            return Simulator(id: id, name: name, booted: d["state"] as? String == "Booted")
        }
    }

    /// The named one, or the only one running.
    static func find(_ wanted: String?) throws -> Simulator {
        let devices = try all()
        if let wanted {
            let found = devices.filter { $0.id == wanted || $0.name == wanted }
            guard let one = found.first(where: \.booted) ?? found.first else { throw Failure(message: "No iOS simulator \"\(wanted)\"") }
            return one
        }
        let running = devices.filter(\.booted)
        guard running.count == 1 else {
            let names = running.map(\.name).joined(separator: ", ")
            throw Failure(message: running.isEmpty ? "No simulator is running. Name one with --device." : "Several simulators are running (\(names)). Name one with --device.")
        }
        return running[0]
    }

    func boot() throws {
        if !booted { print("Starting the simulator \(name)...") }
        try checked(["xcrun", "simctl", "bootstatus", id, "-b"])
    }
}
