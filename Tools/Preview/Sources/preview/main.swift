import Foundation
import PreviewCore

let usage = """
usage: preview once <file.swift> --out <folder> [options]     draw the previews of a file once
       preview watch <file.swift> [--out <folder>] [options]  draw them again after every save
       preview build [options]                                build the preview program again (after changing the library or your modules)
       preview stop [options]                                 close the preview program

options:
  --device <name or id>   the simulator (or SM_PREVIEW_DEVICE); without it the one that is running
  --size <width>x<height> the screen of previews that name none, in points (402x874)
  --package <folder>      the Swift Multiplatform package
  --build-dir <folder>    where the preview program is built (<package>/.build/preview, or SM_PREVIEW_BUILD_DIR)
  --module-path <folder>  folder with .swiftmodule files of already built modules (repeat)
  --import <module>       import it into the file (repeat)
  --link <file.o|lib.a>   code of those modules, built for the simulator, put into the preview program (repeat)
"""

struct Failure: Error { let message: String }

do { try run(Array(CommandLine.arguments.dropFirst())) }
catch let e as Failure { FileHandle.standardError.write(Data((e.message + "\n").utf8)); exit(1) }
catch { FileHandle.standardError.write(Data("\(error)\n".utf8)); exit(1) }

func run(_ arguments: [String]) throws {
    let options: Options
    do { options = try Options.parse(arguments, environment: ProcessInfo.processInfo.environment) }
    catch let e as Options.Invalid { throw Failure(message: e.message + "\n\n" + usage) }
    let builder = try Builder(options)
    // Neither of these needs a simulator: with none there is nothing to stop.
    if options.command == .build || options.command == .stop {
        if let device = try? Simulator.find(options.device) { try Session(options, builder: builder, device: device).stop() }
        if options.command == .build { try builder.build() }
        return
    }
    let device = try Simulator.find(options.device)
    let session = try Session(options, builder: builder, device: device)
    switch options.command {
    case .build, .stop:
        break
    case .once:
        if !builder.isBuilt { try builder.build() }
        let response = try session.draw(reset: true)
        session.print(response)
    case .watch:
        if !builder.isBuilt { try builder.build() }
        try session.watch()
    }
}
