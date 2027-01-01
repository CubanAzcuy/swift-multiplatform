import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime
#if HAS_DATABASE
import GRDBSq
import GRDBSqState
import GRDB

/// GRDBSq: SQLite through GRDB, queries from the `.sq` and `.sqm` files in the Database folder, and lists that
/// follow the database. Rows are in the app's database folder, so they are still there after a restart.
private final class Notes: Sendable {
    let pool: DatabasePool
    let path: String

    init() throws {
        path = try PlatformStoragePaths.databaseURL(appName: "TestApp", fileName: "notes.sqlite").path
        pool = try makeDatabasePool(at: path)
        // A new database starts at version 1, so that the move to 2 can be tried; later starts leave it where it is.
        let applied = try version()
        try migrate(to: max(applied, 1))
    }

    func version() throws -> Int {
        try pool.read { try DatabaseMigrator.appliedCount($0) }
    }

    func migrate(to version: Int) throws {
        let steps = GeneratedMigrations.all.filter { $0.version <= version }
        try MigrationRunner.makeMigrator(migrations: steps).migrate(pool)
    }

    func insert(_ count: Int) async throws -> Int {
        let words = ["apple", "banana", "cherry", "date", "elder", "fig", "grape", "kiwi", "lemon", "mango"]
        let clock = ContinuousClock(), start = clock.now
        try await pool.write { db in
            let statement = try db.cachedStatement(sql: "INSERT INTO note (title) VALUES (?)")
            for i in 0..<count { try statement.execute(arguments: ["\(words[i % words.count]) \(words[(i / 10) % words.count]) \(i)"]) }
        }
        let took = start.duration(to: clock.now).components
        return Int(took.seconds * 1000 + took.attoseconds / 1_000_000_000_000_000)
    }
}

private extension DatabaseMigrator {
    static func appliedCount(_ db: Database) throws -> Int {
        try db.tableExists("grdb_migrations") ? Int.fetchOne(db, sql: "SELECT COUNT(*) FROM grdb_migrations") ?? 0 : 0
    }
}

private struct Note: FetchableRecord, Equatable, Sendable {
    let id: Int64, title: String, starred: Int64
    init(row: Row) throws { id = row["id"]; title = row["title"]; starred = row["starred"] }
}

private func notes<R>(_ query: SQLQuery<R>) -> SQLQuery<Note> { SQLQuery<Note>(sql: query.sql, arguments: query.arguments) }

@Composable
func DatabaseScreen() {
    // Opened and migrated away from the main thread; nothing is shown until it is there.
    let opened = remember { mutableStateOf(Result<Notes, Error>?.none) }
    LaunchedEffect(true) { _ in opened.value = await Task.detached { Result { try Notes() } }.value }
    switch opened.value {
    case .success(let db)?: NotesList(db)
    case .failure(let error)?: SwiftMultiplatformMaterial3.Text("The database did not open: \(error)", modifier: Modifier.empty.padding(pagePadding))
    case nil: SwiftMultiplatformMaterial3.Text("Opening the database", modifier: Modifier.empty.padding(pagePadding))
    }
}

@Composable
private func NotesList(_ db: Notes) {
    let version = remember { mutableStateOf((try? db.version()) ?? 0) }
    let text = remember { mutableStateOf("") }
    let status = remember { mutableStateOf("") }
    let shown = remember { mutableStateOf([Note]()) }
    let formats = remember { mutableStateOf([String]()) }
    let starred = version.value >= 2
    let pattern = FTS5Pattern(matchingAllPrefixesIn: text.value)?.rawPattern
    let query: SQLQuery<Note> = if let pattern {
        starred ? notes(NoteQueries.searchStarred(pattern: pattern)) : notes(NoteQueries.search(pattern: pattern))
    } else {
        starred ? notes(NoteQueries.newestStarred()) : notes(NoteQueries.newest())
    }
    // The last list shown stands in while a new search is read.
    let rows = collectAsRetainedStateWithLifecycle(query: query, in: db.pool, initial: shown.value)
    let count = collectOneAsRetainedStateWithLifecycle(query: NoteQueries.count(), in: db.pool)
    let list = rows.value
    SideEffect { shown.value = list }
    let scope = rememberCoroutineScope()
    // Writes go through GRDB's asynchronous `write`: a tap never waits for the disk.
    let attempt: (@escaping @MainActor () async throws -> Void) -> Void = { work in
        _ = scope.launch { do { try await work() } catch { status.value = "\(error)" } }
    }

    Column(Modifier.empty.fillMaxSize().padding(horizontal: pagePadding), verticalArrangement: .spacedBy(8)) {
        SwiftMultiplatformMaterial3.OutlinedTextField(value: text.value, onValueChange: { text.value = $0 }, modifier: Modifier.empty.fillMaxWidth(),
            label: { SwiftMultiplatformMaterial3.Text("Search, or a new note") }, singleLine: true)
        Row(horizontalArrangement: .spacedBy(8)) {
            SwiftMultiplatformMaterial3.Button(onClick: {
                attempt {
                    let title = text.value.isEmpty ? "note \((count.value?.count ?? 0) + 1)" : text.value
                    try await db.pool.write { try NoteQueries.add($0, title: title) }
                    text.value = ""
                }
            }) { SwiftMultiplatformMaterial3.Text("Add") }
            SwiftMultiplatformMaterial3.FilledTonalButton(onClick: {
                attempt { status.value = "10 000 rows in one transaction: \(try await db.insert(10_000)) ms" }
            }) { SwiftMultiplatformMaterial3.Text("Add 10 000") }
            SwiftMultiplatformMaterial3.OutlinedButton(onClick: {
                attempt {
                    version.value = try await Task.detached { try db.migrate(to: 2); return try db.version() }.value
                    status.value = "Migrated: a star for every note"
                }
            }, enabled: !starred) { SwiftMultiplatformMaterial3.Text("Migrate to 2") }
        }
        SwiftMultiplatformMaterial3.TextButton(onClick: { formats.value = formats.value.isEmpty ? formatLines() : [] }) {
            SwiftMultiplatformMaterial3.Text(formats.value.isEmpty ? "Formats" : "Hide formats")
        }
        for line in formats.value { SwiftMultiplatformMaterial3.Text(line, style: MaterialThemeValues.typography.bodySmall) }
        SwiftMultiplatformMaterial3.Text("\(count.value?.count ?? 0) rows, version \(version.value). \(status.value)", style: MaterialThemeValues.typography.bodySmall)
        LazyColumn(Modifier.empty.fillMaxSize()) { l in
            l.items(count: list.count, key: { list[$0].id }) { i in
                let note = list[i]
                Row(Modifier.empty.fillMaxWidth().padding(vertical: 4), verticalAlignment: .center) {
                    SwiftMultiplatformMaterial3.Text(note.title, modifier: Modifier.empty.weight(1))
                    if starred {
                        SwiftMultiplatformMaterial3.TextButton(onClick: { attempt { let id = note.id; try await db.pool.write { try NoteQueries.toggleStar($0, id: id) } } }) {
                            SwiftMultiplatformMaterial3.Text(note.starred != 0 ? "★" : "☆")
                        }
                    }
                    SwiftMultiplatformMaterial3.TextButton(onClick: { attempt { let id = note.id; try await db.pool.write { try NoteQueries.remove($0, id: id) } } }) {
                        SwiftMultiplatformMaterial3.Text("Delete")
                    }
                }
            }
        }
    }
}
#else
@Composable
func DatabaseScreen() {
    SwiftMultiplatformMaterial3.Text("Put the GRDBSq package next to the SwiftMultiplatform folder and build again.", modifier: Modifier.empty.padding(pagePadding))
}
#endif
