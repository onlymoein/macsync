import XCTest
@testable import MacSyncCore

final class DiskCleanupTests: XCTestCase {
    var root: URL!
    var home: URL { root.appendingPathComponent("home") }
    var trashFolder: URL { root.appendingPathComponent("FakeTrash") }
    let monthAgo = Date().addingTimeInterval(-60 * 86_400)

    override func setUpWithError() throws {
        // Resolved, so paths match what FileManager reports (/private/var, not /var).
        root = FileManager.default.temporaryDirectory.appendingPathComponent("disk-\(UUID().uuidString)").resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: trashFolder, withIntermediateDirectories: true)
        root = root.resolvingSymlinksInPath()
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: root) }

    func cleaner(installed: [(String, String)] = [], running: Set<String> = []) -> DiskCleaner {
        let env = MacSyncEnvironment(syncDirectory: root.appendingPathComponent("sync"), dataDirectory: root.appendingPathComponent("data"),
                                     machineID: "m", machineName: "M", dockFile: nil, brewPath: nil,
                                     applicationsDirectory: root.appendingPathComponent("Applications"), homeDirectory: home.path)
        var cleaner = DiskCleaner(env: env, runner: FakeRunner())
        var limits = DiskCleaner.Limits()
        limits.cache = 1; limits.leftover = 1; limits.largeFile = 50_000; limits.largeDownload = 50_000
        limits.installer = 1; limits.duplicate = 1
        cleaner.limits = limits
        cleaner.installedApps = { installed.map { (bundleID: $0.0, name: $0.1) } }
        cleaner.appExists = { _ in false }
        cleaner.isRunning = { running.contains($0) }
        cleaner.hasFullDiskAccess = { false }
        cleaner.measureUse = { _ in nil }
        let trash = trashFolder
        cleaner.trash = { url in
            try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent))
        }
        return cleaner
    }

    @discardableResult
    func file(_ path: String, _ text: String = "data", old: Bool = true) throws -> URL {
        let url = home.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
        if old { try age(url) }
        return url
    }

    /// Makes a file, and every folder above it inside home, look untouched for two months.
    func age(_ url: URL) throws {
        var current = url
        while current.path.hasPrefix(home.path + "/") {
            try FileManager.default.setAttributes([.modificationDate: monthAgo], ofItemAtPath: current.path)
            current = current.deletingLastPathComponent()
        }
    }

    func testFindsCachesAndDeveloperFilesButNotApplesOwn() throws {
        try file("Library/Developer/Xcode/DerivedData/App/build.o")
        try file("Library/Caches/com.here.app/cache.db")
        try file("Library/Caches/com.apple.Safari/cache.db")
        try file("Library/Caches/Homebrew/ffmpeg.tar.gz")
        let report = cleaner(installed: [("com.here.app", "Here")]).scan()

        XCTAssertEqual(report.items(.developer).map(\.name).sorted(), ["Homebrew downloads", "Xcode build files"])
        let caches = report.items(.cache)
        XCTAssertEqual(caches.map(\.name), ["Here"], "Apple's caches and Homebrew's (listed as developer files) stay out")
        XCTAssertEqual(caches.first?.safety, .safe)
        XCTAssertEqual(caches.first?.bundleID, "com.here.app")
        XCTAssertEqual(Set(report.safeItems.map(\.id)), Set((report.items(.developer) + caches).map(\.id)))
    }

    func testGroupsLeftoversOfADeletedAppAndLeavesInstalledAppsAlone() throws {
        try file("Library/Application Support/com.gone.app/state.json")
        try file("Library/Preferences/com.gone.app.plist")
        try file("Library/Caches/com.gone.app/blob")
        try file("Library/Saved Application State/com.gone.app.savedState/data.data")
        try file("Library/Application Support/com.here.app/state.json")
        try file("Library/Preferences/com.here.app.helper.plist")
        try file("Library/Application Support/OldTool/db.sqlite")
        try file("Library/Application Support/Here/db.sqlite")
        try file("Library/Application Support/MobileSync/Backup/x")
        try file("Library/Application Support/com.recent.app/now.json", old: false)
        let report = cleaner(installed: [("com.here.app", "Here")]).scan()

        let leftovers = report.items(.leftover)
        XCTAssertEqual(leftovers.map(\.name).sorted(), ["Gone", "OldTool"])
        let gone = try XCTUnwrap(leftovers.first { $0.name == "Gone" })
        XCTAssertEqual(gone.paths.count, 4, "one item for every place the app left something")
        XCTAssertEqual(gone.safety, .review, "never ticked for you")
        XCTAssertFalse(report.items.contains { $0.paths.contains { $0.contains("com.recent.app") } },
                       "something still writes there, so it isn't left over")
        XCTAssertFalse(report.items(.cache).contains { $0.bundleID == "com.gone.app" }, "listed once, as a leftover")
    }

    func testDuplicatesKeepOneCopyAndSkipCodeProjectsAndHardLinks() throws {
        let kept = try file("Documents/photo.jpg", "same bytes")
        try file("Downloads/photo (1).jpg", "same bytes")
        try file("Desktop/photo copy.jpg", "same bytes")
        try file("Documents/other.jpg", "different")
        try file("Documents/site/.git/HEAD", "ref")
        try file("Documents/site/photo.jpg", "same bytes")
        try FileManager.default.linkItem(at: kept, to: home.appendingPathComponent("Documents/hardlink.jpg"))
        let report = cleaner().scan()

        let duplicates = report.items(.duplicate)
        XCTAssertEqual(duplicates.count, 1)
        let item = try XCTUnwrap(duplicates.first)
        XCTAssertTrue(item.keeps?.hasSuffix("Desktop/photo copy.jpg") == true || item.keeps?.hasSuffix("Documents/photo.jpg") == true,
                      "a copy outside Downloads stays")
        XCTAssertFalse(item.paths.contains(item.keeps ?? ""), "the kept copy never goes")
        XCTAssertTrue(item.paths.contains { $0.hasSuffix("Downloads/photo (1).jpg") })
        XCTAssertFalse(item.paths.contains { $0.contains("/site/") }, "a code project's files are its own")
        XCTAssertEqual(item.paths.count, 2, "the hard link is the same file, so only the two real copies can go")
    }

    func testOldInstallersAndBigFiles() throws {
        try file("Downloads/Setup.dmg")
        try file("Downloads/notes.txt")
        try file("Downloads/new.dmg", old: false)
        try file("Movies/huge.mov", String(repeating: "x", count: 60_000))
        let report = cleaner().scan()
        XCTAssertEqual(report.items(.largeFile).map(\.name).sorted(), ["Setup.dmg", "huge.mov"])
        XCTAssertTrue(report.items(.largeFile).allSatisfy { $0.safety == .review })
    }

    func testMovesOnlyWhatTheScanFoundAndWaitsForOpenApps() throws {
        try file("Library/Caches/com.here.app/cache.db")
        try file("Library/Caches/com.open.app/cache.db")
        let keep = try file("Documents/keep.txt")
        let cleaner = self.cleaner(installed: [("com.here.app", "Here"), ("com.open.app", "Open")], running: ["com.open.app"])
        let report = cleaner.scan()
        let here = try XCTUnwrap(report.items.first { $0.bundleID == "com.here.app" })
        let open = try XCTUnwrap(report.items.first { $0.bundleID == "com.open.app" })
        // Paths slipped into an item are ignored: what moves is what the scan listed under that id.
        var forged = here
        forged.paths = [keep.path]
        let stranger = CleanupItem(kind: .cache, name: "Not scanned", detail: "", paths: [keep.path], bytes: 1, safety: .safe)

        let result = cleaner.moveToTrash([forged, open, stranger])
        XCTAssertEqual(result.trashed.map(\.id), [here.id])
        XCTAssertEqual(result.waiting.map(\.id), [open.id])
        XCTAssertEqual(result.failures.count, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: home.appendingPathComponent("Library/Caches/com.here.app").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: keep.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: home.appendingPathComponent("Library/Caches/com.open.app").path))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: trashFolder.path).count, 1, "it went to the Trash")
        XCTAssertFalse(cleaner.lastReport()?.items.contains { $0.id == here.id } ?? true, "the saved list drops what moved")
        XCTAssertEqual(cleaner.lastReport()?.lastResult?.trashed.count, 1)
    }

    func testWhatWaitsForOneAppKeepsWaitingWhenAnotherAppsItemsMove() throws {
        try file("Library/Caches/com.one.app/cache.db")
        try file("Library/Caches/com.two.app/cache.db")
        var cleaner = self.cleaner(installed: [("com.one.app", "One"), ("com.two.app", "Two")], running: ["com.one.app", "com.two.app"])
        let report = cleaner.scan()
        let one = try XCTUnwrap(report.items.first { $0.bundleID == "com.one.app" })
        let two = try XCTUnwrap(report.items.first { $0.bundleID == "com.two.app" })
        XCTAssertEqual(Set(cleaner.moveToTrash([one, two]).waiting.map(\.id)), [one.id, two.id])

        // One quits and its item moves: Two's item, still waiting for Two, stays in the list.
        cleaner.isRunning = { $0 == "com.two.app" }
        let result = cleaner.moveToTrash([one])
        XCTAssertEqual(result.trashed.map(\.id), [one.id])
        XCTAssertEqual(cleaner.lastReport()?.lastResult?.waiting.map(\.id), [two.id])

        // Once Two isn't running either, a later move no longer carries it.
        cleaner.isRunning = { _ in false }
        _ = cleaner.moveToTrash([])
        XCTAssertEqual(cleaner.lastReport()?.lastResult?.waiting.map(\.id) ?? [], [])
    }

    func testMovingReportsHowFarAlongUpToAllOfIt() throws {
        try file("Library/Caches/com.one.app/cache.db")
        try file("Library/Caches/com.two.app/cache.db")
        try file("Library/Caches/com.three.app/cache.db")
        let cleaner = self.cleaner(installed: [("com.one.app", "One"), ("com.two.app", "Two"), ("com.three.app", "Three")],
                                   running: ["com.three.app"])
        let items = cleaner.scan().items.filter { $0.bundleID != nil }
        var seen: [Double] = []
        let result = cleaner.moveToTrash(items, fraction: { seen.append($0) })
        XCTAssertEqual(result.waiting.count, 1)
        XCTAssertEqual(seen.first, 0)
        XCTAssertEqual(seen.last, 1, "what waits counts as handled, so the bar ends full")
        XCTAssertEqual(seen, seen.sorted(), "the bar only moves forward")
    }

    func testWhatFillsTheDiskAddsUpToTheDataVolume() {
        let gb: Int64 = 1_000_000_000
        // Folders more than the Data volume holds (APFS clones counted twice): capped, nothing goes negative.
        let uses = DiskCleaner.assemble(measured: [.apps: 50 * gb, .documents: 400 * gb, .caches: 100 * gb],
                                        macOS: 27 * gb, data: 500 * gb, swap: 10 * gb)
        XCTAssertEqual(uses.map(\.kind), [.apps, .documents, .caches, .macOS, .systemData])
        XCTAssertEqual(uses.first { $0.kind == .caches }?.bytes, 50 * gb)
        XCTAssertEqual(uses.first { $0.kind == .systemData }?.bytes, 10 * gb, "only swap is left")
        // What the folders don't cover is System Data.
        let rest = DiskCleaner.assemble(measured: [.apps: 50 * gb], macOS: 27 * gb, data: 500 * gb, swap: 10 * gb)
        XCTAssertEqual(rest.last, DiskUse(kind: .systemData, bytes: 460 * gb))
    }

    func testWhatFillsTheDiskIsKeptWithTheScanAndCarriedToTheNext() throws {
        var cleaner = cleaner()
        _ = cleaner.scan()
        XCTAssertNil(cleaner.lastReport()?.use)
        let counted = [DiskUse(kind: .apps, bytes: 5), DiskUse(kind: .systemData, bytes: 7)]
        cleaner.measureUse = { _ in counted }
        XCTAssertEqual(cleaner.measureDiskUse(), counted)
        XCTAssertEqual(cleaner.lastReport()?.use, counted)
        // A new scan doesn't wait to count again: it shows the last count meanwhile.
        XCTAssertEqual(cleaner.scan().use, counted)
    }

    func testReadsDuAndTheStartupVolumes() throws {
        XCTAssertEqual(DiskCleaner.parseDu("100\t/a\n  20\t/b\nnot a line\n"), 120 * 1024)
        let plist: [String: Any] = ["Containers": [
            ["Volumes": [["Roles": ["Preboot"], "CapacityInUse": 6]]],
            ["Volumes": [["Roles": ["System"], "CapacityInUse": 13], ["Roles": ["Preboot"], "CapacityInUse": 11],
                         ["Roles": ["Recovery"], "CapacityInUse": 2], ["Roles": ["Data"], "CapacityInUse": 700],
                         ["Roles": ["VM"], "CapacityInUse": 9], ["Roles": [String](), "CapacityInUse": 99]]],
        ]]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        let volumes = try XCTUnwrap(DiskCleaner.parseVolumes(data))
        XCTAssertEqual(volumes.macOS, 26)
        XCTAssertEqual(volumes.data, 700)
        XCTAssertEqual(volumes.swap, 9)
    }

    func testNeverMovesProtectedFoldersOrAnythingOutsideHome() {
        let cleaner = cleaner()
        XCTAssertNotNil(cleaner.refusal("/etc/hosts"))
        XCTAssertNotNil(cleaner.refusal(home.path))
        XCTAssertNotNil(cleaner.refusal(home.path + "/Library/Caches"))
        XCTAssertNotNil(cleaner.refusal(home.path + "/Documents"))
        XCTAssertNotNil(cleaner.refusal(home.path + "/Library/Mobile Documents/com~apple~CloudDocs/file"))
        XCTAssertNotNil(cleaner.refusal(home.path + "/Library/Caches/../../Documents"))
        XCTAssertNotNil(cleaner.refusal(root.appendingPathComponent("sync/machines/a.json").path))
    }

    func testBundleIDsAndNames() {
        XCTAssertEqual(DiskCleaner.bundleID(fromEntry: "com.spotify.client.plist"), "com.spotify.client")
        XCTAssertEqual(DiskCleaner.bundleID(fromEntry: "com.spotify.client.savedState"), "com.spotify.client")
        XCTAssertNil(DiskCleaner.bundleID(fromEntry: "Spotify"))
        XCTAssertNil(DiskCleaner.bundleID(fromEntry: "notes.plist"))
        XCTAssertEqual(DiskCleaner.guessName("com.spotify.client"), "Spotify")
        XCTAssertEqual(DiskCleaner.guessName("io.tailscale.ipn.macsys"), "Tailscale")
    }
    func testExtraBuildFoldersTestDevicesAndWallpapers() throws {
        try file("Library/Developer/Xcode/DerivedData-myapp/build.o")
        try file("Library/Developer/XCTestDevices/ABC/data.img")
        let old = try file("Library/Application Support/com.apple.wallpaper/aerials/videos/a.mov", String(repeating: "x", count: 60_000))
        let used = try file("Library/Application Support/com.apple.wallpaper/aerials/videos/b.mov", String(repeating: "y", count: 60_000))
        try FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: used.path)
        let report = cleaner().scan()
        let developer = report.items(.developer).map(\.name)
        XCTAssertTrue(developer.contains("Xcode build files (myapp)"))
        XCTAssertTrue(developer.contains("Xcode test devices"))
        let walls = try XCTUnwrap(report.items.first { $0.name.hasPrefix("Moving wallpapers") })
        XCTAssertEqual(walls.paths.map { URL(fileURLWithPath: $0).lastPathComponent }, [old.lastPathComponent], "the one used last stays")
        XCTAssertEqual(walls.safety, .review)
    }

    func testMovingToTheTrashFillsTheTrashAndEmptyingItFreesTheSpace() throws {
        try file("Library/Caches/com.here.app/cache.db")
        var cleaner = self.cleaner(installed: [("com.here.app", "Here")])
        // The real Trash for this test is home/.Trash.
        let trash = home.appendingPathComponent(".Trash")
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        cleaner.trash = { url in try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(url.lastPathComponent)) }
        let report = cleaner.scan()
        XCTAssertNil(report.items.first { $0.id == "trash" })
        let before = report.volumeFree
        cleaner.moveToTrash(report.safeItems)
        let after = try XCTUnwrap(cleaner.lastReport())
        let trashItem = try XCTUnwrap(after.items.first { $0.id == "trash" })
        XCTAssertEqual(trashItem.action, .emptyTrash)
        XCTAssertGreaterThan(trashItem.bytes, 0)
        XCTAssertEqual(after.volumeFree, before, "nothing is free until the Trash is emptied")

        let result = cleaner.emptyTrash()
        XCTAssertTrue(result.failures.isEmpty)
        XCTAssertGreaterThan(result.freed, 0)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: trash.path), [])
        XCTAssertNil(cleaner.lastReport()?.items.first { $0.id == "trash" })
        XCTAssertEqual(cleaner.lastReport()?.volumeFree, before.map { $0 + result.freed })
    }

    func sqlite(_ path: URL, _ sql: String) throws {
        try FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true)
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = [path.path, sql]
        try process.run(); process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)
    }

    func messagesDB(_ rows: [String]) throws {
        try? FileManager.default.removeItem(at: home.appendingPathComponent("Library/Messages/chat.db"))
        try sqlite(home.appendingPathComponent("Library/Messages/chat.db"), """
            CREATE TABLE attachment (guid TEXT, original_guid TEXT, filename TEXT, ck_sync_state INTEGER, transfer_state INTEGER);
            CREATE TABLE message (date INTEGER);
            CREATE TABLE message_attachment_join (message_id INTEGER, attachment_id INTEGER);
            """ + rows.map { "INSERT INTO attachment VALUES (\($0));" }.joined(separator: "\n"))
    }

    func testMessagesOnlyRemovesUnusedCopiesThatAreInICloud() throws {
        let big = String(repeating: "m", count: 20_000)
        let att = home.path + "/Library/Messages/Attachments"
        // In iCloud, not downloaded, the file it points to gone: what's left in its folder can go.
        try file("Library/Messages/Attachments/aa/01/A1/IMG_1.MOV", big)
        // In iCloud but Messages's own copy is here: in use, stays.
        try file("Library/Messages/Attachments/aa/02/A2/IMG_2.PNG", big)
        // Not synced: the only copy, stays.
        try file("Library/Messages/Attachments/aa/03/A3/IMG_3.PNG", big)
        // In iCloud, but another row that isn't uses the same folder: stays.
        try file("Library/Messages/Attachments/aa/04/A4/IMG_4.PNG", big)
        try messagesDB([
            "'A1', 'A1', '~/Library/Messages/Attachments/aa/01/A1/IMG_1.HEIC', 1, 0",
            "'A2', 'A2', '\(att)/aa/02/A2/IMG_2.PNG', 1, 0",
            "'A3', 'A3', NULL, 0, 0",
            "'A4', 'A4', NULL, 1, 0",
            "'at_1_A4', 'A4', '~/Library/Messages/Attachments/aa/04/A4/gone.png', 2, 5",
        ])
        var cleaner = self.cleaner()
        cleaner.hasFullDiskAccess = { true }
        cleaner.messagesInICloud = { true }
        let item = try XCTUnwrap(cleaner.scan().items.first { $0.id == "messages-icloud" })
        XCTAssertEqual(item.paths.map { URL(fileURLWithPath: $0).lastPathComponent }, ["A1"])
        XCTAssertEqual(item.bundleID, "com.apple.MobileSMS", "waits while Messages is open")
        XCTAssertEqual(item.parts?.first?.date, nil, "undated, so an age range never takes it")

        cleaner.messagesInICloud = { false }
        XCTAssertNil(cleaner.scan().items.first { $0.id == "messages-icloud" }, "with Messages in iCloud off, nothing goes")
    }

    func testMessagesAreAskedAgainJustBeforeMoving() throws {
        let big = String(repeating: "m", count: 20_000)
        try file("Library/Messages/Attachments/aa/01/A1/IMG_1.MOV", big)
        try file("Library/Messages/Attachments/aa/02/A2/IMG_2.MOV", big)
        try messagesDB(["'A1', 'A1', NULL, 1, 0", "'A2', 'A2', NULL, 1, 0"])
        var cleaner = self.cleaner()
        cleaner.hasFullDiskAccess = { true }
        cleaner.messagesInICloud = { true }
        let item = try XCTUnwrap(cleaner.scan().items.first { $0.id == "messages-icloud" })
        XCTAssertEqual(item.paths.count, 2)
        // Since the scan, Messages downloaded A2 again.
        try messagesDB(["'A1', 'A1', NULL, 1, 0", "'A2', 'A2', NULL, 1, 5"])
        let result = cleaner.moveToTrash([item])
        XCTAssertEqual(result.trashed.first?.paths.map { URL(fileURLWithPath: $0).lastPathComponent }, ["A1"])
        XCTAssertTrue(FileManager.default.fileExists(atPath: home.appendingPathComponent("Library/Messages/Attachments/aa/02/A2/IMG_2.MOV").path))
        XCTAssertEqual(result.failures.count, 1, "says what stayed")

        // Messages in iCloud turned off since: nothing moves.
        try file("Library/Messages/Attachments/aa/03/A3/IMG_3.MOV", big)
        try messagesDB(["'A3', 'A3', NULL, 1, 0"])
        let again = try XCTUnwrap(cleaner.scan().items.first { $0.id == "messages-icloud" })
        cleaner.messagesInICloud = { false }
        XCTAssertTrue(cleaner.moveToTrash([again]).trashed.isEmpty)
        XCTAssertTrue(FileManager.default.fileExists(atPath: home.appendingPathComponent("Library/Messages/Attachments/aa/03/A3/IMG_3.MOV").path))
    }

    func mailAccounts(_ rows: String, mailboxes: [String]) throws {
        try? FileManager.default.removeItem(at: home.appendingPathComponent("Library/Accounts/Accounts4.sqlite"))
        try sqlite(home.appendingPathComponent("Library/Accounts/Accounts4.sqlite"), """
            CREATE TABLE ZACCOUNTTYPE (Z_PK INTEGER, ZIDENTIFIER TEXT);
            CREATE TABLE ZACCOUNT (ZIDENTIFIER TEXT, ZACCOUNTTYPE INTEGER);
            INSERT INTO ZACCOUNTTYPE VALUES (1, 'com.apple.account.IMAP'), (2, 'com.apple.account.POP'), (3, 'com.apple.account.OnMyDevice');
            INSERT INTO ZACCOUNT VALUES \(rows);
            """)
        let index = home.appendingPathComponent("Library/Mail/V10/MailData/Envelope Index")
        try? FileManager.default.removeItem(at: index)
        try sqlite(index, "CREATE TABLE mailboxes (ROWID INTEGER PRIMARY KEY, url TEXT);"
                   + mailboxes.map { "INSERT INTO mailboxes (url) VALUES ('\($0)');" }.joined())
    }

    func testMailOnlyRemovesAttachmentsOfServerMailboxes() throws {
        let big = String(repeating: "a", count: 20_000)
        try file("Library/Mail/V10/IMAP-1/INBOX.mbox/X/Data/1/Attachments/5/2/report.pdf", big)
        try file("Library/Mail/V10/IMAP-1/[Gmail].mbox/All Mail.mbox/X/Data/Attachments/9/2/all.pdf", big)
        try file("Library/Mail/V10/IMAP-1/Drafts.mbox/X/Data/1/Attachments/6/2/draft.pdf", big)
        try file("Library/Mail/V10/IMAP-1/Entwürfe.mbox/X/Data/1/Attachments/10/2/draft.pdf", big)
        try file("Library/Mail/V10/IMAP-1/OnlyHere.mbox/X/Data/1/Attachments/11/2/local.pdf", big)
        try file("Library/Mail/V10/POP-1/INBOX.mbox/X/Data/1/Attachments/7/2/only-here.pdf", big)
        try file("Library/Mail/V10/LOCAL/Mine.mbox/X/Data/1/Attachments/8/2/mine.pdf", big)
        try mailAccounts("('IMAP-1', 1), ('POP-1', 2), ('LOCAL', 3)", mailboxes: [
            "imap://IMAP-1/INBOX", "imap://IMAP-1/%5BGmail%5D/All%20Mail", "imap://IMAP-1/Drafts", "imap://IMAP-1/Entw%C3%BCrfe",
            "local://IMAP-1/OnlyHere", "imap://POP-1/INBOX", "local://LOCAL/Mine",
        ])
        var cleaner = self.cleaner()
        cleaner.hasFullDiskAccess = { true }
        let item = try XCTUnwrap(cleaner.scan().items.first { $0.id == "mail-attachments" })
        XCTAssertEqual(item.paths.map { URL(fileURLWithPath: $0).lastPathComponent }.sorted(), ["5", "9"],
                       "drafts in any language, mailboxes only on this Mac, POP and local accounts stay")
        XCTAssertEqual(item.bundleID, "com.apple.mail")
        XCTAssertTrue(item.removable)

        // Without Mail's index, nothing of Mail goes.
        try FileManager.default.removeItem(at: home.appendingPathComponent("Library/Mail/V10/MailData/Envelope Index"))
        XCTAssertNil(cleaner.scan().items.first { $0.id == "mail-attachments" })
    }

    func testMailIsAskedAgainJustBeforeMoving() throws {
        let big = String(repeating: "a", count: 20_000)
        try file("Library/Mail/V10/IMAP-1/INBOX.mbox/X/Data/1/Attachments/5/2/report.pdf", big)
        try file("Library/Mail/V10/IMAP-1/Work.mbox/X/Data/1/Attachments/6/2/work.pdf", big)
        try mailAccounts("('IMAP-1', 1)", mailboxes: ["imap://IMAP-1/INBOX", "imap://IMAP-1/Work"])
        var cleaner = self.cleaner()
        cleaner.hasFullDiskAccess = { true }
        let item = try XCTUnwrap(cleaner.scan().items.first { $0.id == "mail-attachments" })
        XCTAssertEqual(item.paths.count, 2)
        // Since the scan, Work became a mailbox kept only on this Mac.
        try mailAccounts("('IMAP-1', 1)", mailboxes: ["imap://IMAP-1/INBOX", "local://IMAP-1/Work"])
        let result = cleaner.moveToTrash([item])
        XCTAssertEqual(result.trashed.first?.paths.count, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: home.appendingPathComponent("Library/Mail/V10/IMAP-1/Work.mbox/X/Data/1/Attachments/6/2/work.pdf").path))
        XCTAssertEqual(cleaner.lastReport()?.items.first { $0.id == "mail-attachments" }?.paths.count, 1, "what stayed is still listed")
    }

    func testMailAttachmentsAreDatedByTheirMessageAndCanGoByAge() throws {
        let big = String(repeating: "a", count: 20_000)
        let data = "Library/Mail/V10/IMAP-1/INBOX.mbox/X/Data/1"
        try file("\(data)/Attachments/5/2/old.pdf", big)
        try file("\(data)/Messages/5.partial.emlx", "123\nFrom: a@b.c\nDate: Mon, 12 Oct 2020 17:37:20 +0000 (UTC)\nSubject: old\n\nbody")
        try file("\(data)/Attachments/6/2/new.pdf", big)
        try file("\(data)/Messages/6.partial.emlx", "123\nDate: \(DateFormatter.mailHeader.string(from: Date()))\n\nbody")
        // No message to date it by: counts as new, so it never goes by age.
        try file("\(data)/Attachments/8/2/undated.pdf", big)
        try file("\(data)/Messages/7.emlx", "just a message, no attachment")
        try mailAccounts("('IMAP-1', 1)", mailboxes: ["imap://IMAP-1/INBOX"])
        var cleaner = self.cleaner()
        cleaner.hasFullDiskAccess = { true }
        let item = try XCTUnwrap(cleaner.scan().items.first { $0.id == "mail-attachments" })
        XCTAssertEqual(item.parts?.count, 3)
        XCTAssertNil(item.parts?.first { $0.path.hasSuffix("/8") }?.date)
        let year = item.limited(to: .year)
        XCTAssertEqual(year.paths.map { URL(fileURLWithPath: $0).lastPathComponent }, ["5"])
        XCTAssertEqual(item.limited(to: .month).paths.count, 1)
        XCTAssertEqual(item.limited(to: .all).paths.count, 3)

        let result = cleaner.moveToTrash([year])
        XCTAssertEqual(result.trashed.count, 1, "\(result.failures) \(result.waiting.count)")
        XCTAssertFalse(FileManager.default.fileExists(atPath: home.appendingPathComponent("\(data)/Attachments/5").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: home.appendingPathComponent("\(data)/Attachments/6/2/new.pdf").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: home.appendingPathComponent("\(data)/Messages/5.partial.emlx").path),
                      "only the attachment goes: the message stays")
        let rest = try XCTUnwrap(cleaner.lastReport()?.items.first { $0.id == "mail-attachments" })
        XCTAssertEqual(rest.parts?.count, 2, "the newer attachments are still listed")
    }

    func testMailDatesInTheFormsMailCarries() throws {
        func year(_ text: String) -> Int? {
            DiskCleaner.parseMailDate(text).map { Calendar(identifier: .gregorian).dateComponents(in: TimeZone(identifier: "UTC")!, from: $0).year! }
        }
        XCTAssertEqual(year("Mon, 12 Oct 2020 17:37:20 +0000 (UTC)"), 2020)
        XCTAssertEqual(year("12 Oct 2020 17:37:20 -0700"), 2020)
        XCTAssertEqual(year("Mon, 12 Oct 2020 17:37 +0000"), 2020)
        XCTAssertEqual(year("Mon, 12 Oct 2020 17:37:20 GMT"), 2020)
        XCTAssertEqual(year("Mon, 12 Oct 2020 17:37:20 UT"), 2020)
        XCTAssertEqual(year("Mon,  2 Oct 2020  7:37:20 EST"), 2020)
        XCTAssertEqual(year("Mon, 12 Oct 98 17:37:20 +0000"), 1998, "a two-digit year")
        XCTAssertEqual(year("Mon, 12 Oct 26 17:37:20 +0000"), 2026, "never the year 26")
        XCTAssertNil(year("Thu, 1 Jan 1960 00:00:00 +0000"), "nothing before 1970")
        XCTAssertNil(year("yesterday"))

        // CR LF line ends, a folded header, and the length line .emlx files start with.
        let crlf = "2048\r\nFrom: a@b.c\r\nDate: Mon, 12 Oct 2020\r\n 17:37:20 +0000\r\nSubject: x\r\n\r\nDate: Tue, 1 Jan 2030 00:00:00 +0000\r\n"
        XCTAssertEqual(DiskCleaner.headerDate(crlf).map { Calendar(identifier: .gregorian).component(.year, from: $0) }, 2020,
                       "the body's own Date line isn't a header")
        // Headers longer than one read.
        let messages = home.appendingPathComponent("Messages")
        try FileManager.default.createDirectory(at: messages, withIntermediateDirectories: true)
        let long = "100\n" + (0..<3000).map { "X-Long-\($0): \(String(repeating: "x", count: 40))\n" }.joined()
            + "Date: Mon, 12 Oct 2020 17:37:20 +0000\n\nbody"
        try long.write(to: messages.appendingPathComponent("1.emlx"), atomically: true, encoding: .utf8)
        XCTAssertNotNil(DiskCleaner.mailDate(messages, "1"))
    }

    func testAPartlyFailedMoveCountsOnlyWhatMoved() throws {
        let big = String(repeating: "a", count: 20_000)
        let data = "Library/Mail/V10/IMAP-1/INBOX.mbox/X/Data/1"
        try file("\(data)/Attachments/5/2/a.pdf", big)
        try file("\(data)/Attachments/6/2/b.pdf", big)
        try mailAccounts("('IMAP-1', 1)", mailboxes: ["imap://IMAP-1/INBOX"])
        var cleaner = self.cleaner()
        cleaner.hasFullDiskAccess = { true }
        let item = try XCTUnwrap(cleaner.scan().items.first { $0.id == "mail-attachments" })
        let bin = trashFolder
        cleaner.trash = { url in
            if url.lastPathComponent == "6" { throw CocoaError(.fileWriteNoPermission) }
            try FileManager.default.moveItem(at: url, to: bin.appendingPathComponent(UUID().uuidString))
        }
        let result = cleaner.moveToTrash([item])
        XCTAssertEqual(result.trashed.first?.paths.map { URL(fileURLWithPath: $0).lastPathComponent }, ["5"])
        XCTAssertEqual(result.freed, item.parts?.first { $0.path.hasSuffix("/5") }?.bytes)
        XCTAssertEqual(result.failures.count, 1)
        let report = try XCTUnwrap(cleaner.lastReport())
        XCTAssertEqual(report.items.first { $0.id == "mail-attachments" }?.paths.map { URL(fileURLWithPath: $0).lastPathComponent }, ["6"])
        XCTAssertEqual(report.items.first { $0.id == "trash" }?.bytes, result.freed)
    }

    func testReportChangesAreNeverLost() throws {
        try file("Library/Caches/com.here.app/cache.db")
        let cleaner = self.cleaner(installed: [("com.here.app", "Here")])
        cleaner.scan()
        DispatchQueue.concurrentPerform(iterations: 40) { n in
            cleaner.updateReport { report in
                report.items.append(CleanupItem(kind: .systemData, name: "n\(n)", detail: "", paths: [], bytes: 1, safety: .info, id: "n\(n)"))
            }
            if n % 5 == 0 { cleaner.refreshTrash() }
        }
        let ids = Set(cleaner.lastReport()?.items.map(\.id) ?? [])
        XCTAssertTrue((0..<40).allSatisfy { ids.contains("n\($0)") })
    }

    func testEmptyTrashOnlyEmptiesWhatYouSaw() throws {
        let cleaner = self.cleaner()
        let trash = home.appendingPathComponent(".Trash")
        try file(".Trash/seen.txt", "x")
        let seen = cleaner.trashEntries()
        try file(".Trash/arrived-since.txt", "y")
        let result = cleaner.emptyTrash(only: seen)
        XCTAssertTrue(result.failures.isEmpty)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: trash.path), ["arrived-since.txt"])
    }

}

extension DateFormatter {
    static let mailHeader: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "EEE, d MMM yyyy HH:mm:ss Z"; return f
    }()
}
