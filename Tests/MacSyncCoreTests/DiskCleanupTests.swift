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

    func testMessagesOnlyRemovesUnusedCopiesThatAreInICloud() throws {
        let big = String(repeating: "m", count: 20_000)
        // In iCloud, not downloaded, its own pointer empty: the old copy can go.
        try file("Library/Messages/Attachments/aa/01/AAAA0000-0000-0000-0000-000000000001/IMG_1.PNG", big)
        // In iCloud but Messages's own copy is here: in use, stays.
        try file("Library/Messages/Attachments/aa/02/AAAA0000-0000-0000-0000-000000000002/IMG_2.PNG", big)
        try file("Library/Messages/Attachments/bb/02/at_0_B2/IMG_2.PNG", big)
        // Not synced: the only copy, stays.
        try file("Library/Messages/Attachments/aa/03/AAAA0000-0000-0000-0000-000000000003/IMG_3.PNG", big)
        let homePath = home.path
        try sqlite(home.appendingPathComponent("Library/Messages/chat.db"), """
            CREATE TABLE attachment (original_guid TEXT, filename TEXT, ck_sync_state INTEGER, transfer_state INTEGER);
            CREATE TABLE message (date INTEGER);
            CREATE TABLE message_attachment_join (message_id INTEGER, attachment_id INTEGER);
            INSERT INTO attachment VALUES ('AAAA0000-0000-0000-0000-000000000001', '\(homePath)/Library/Messages/Attachments/cc/01/at_0_C1/IMG_1.PNG', 1, 0);
            INSERT INTO attachment VALUES ('AAAA0000-0000-0000-0000-000000000002', '\(homePath)/Library/Messages/Attachments/bb/02/at_0_B2/IMG_2.PNG', 1, 0);
            INSERT INTO attachment VALUES ('AAAA0000-0000-0000-0000-000000000003', NULL, 0, 0);
            """)
        var cleaner = self.cleaner()
        cleaner.hasFullDiskAccess = { true }
        cleaner.messagesInICloud = { true }
        let item = try XCTUnwrap(cleaner.scan().items.first { $0.id == "messages-icloud" })
        XCTAssertEqual(item.paths.map { URL(fileURLWithPath: $0).lastPathComponent }, ["AAAA0000-0000-0000-0000-000000000001"])
        XCTAssertEqual(item.bundleID, "com.apple.MobileSMS", "waits while Messages is open")

        cleaner.messagesInICloud = { false }
        XCTAssertNil(cleaner.scan().items.first { $0.id == "messages-icloud" }, "with Messages in iCloud off, nothing goes")
    }

    func testMailOnlyRemovesAttachmentsOfServerAccounts() throws {
        let big = String(repeating: "a", count: 20_000)
        try file("Library/Mail/V10/IMAP-1/INBOX.mbox/X/Data/1/Attachments/5/2/report.pdf", big)
        try file("Library/Mail/V10/IMAP-1/Drafts.mbox/X/Data/1/Attachments/6/2/draft.pdf", big)
        try file("Library/Mail/V10/POP-1/INBOX.mbox/X/Data/1/Attachments/7/2/only-here.pdf", big)
        try file("Library/Mail/V10/LOCAL/Mine.mbox/X/Data/1/Attachments/8/2/mine.pdf", big)
        try sqlite(home.appendingPathComponent("Library/Accounts/Accounts4.sqlite"), """
            CREATE TABLE ZACCOUNTTYPE (Z_PK INTEGER, ZIDENTIFIER TEXT);
            CREATE TABLE ZACCOUNT (ZIDENTIFIER TEXT, ZACCOUNTTYPE INTEGER);
            INSERT INTO ZACCOUNTTYPE VALUES (1, 'com.apple.account.IMAP'), (2, 'com.apple.account.POP'), (3, 'com.apple.account.OnMyDevice');
            INSERT INTO ZACCOUNT VALUES ('IMAP-1', 1), ('POP-1', 2), ('LOCAL', 3);
            """)
        var cleaner = self.cleaner()
        cleaner.hasFullDiskAccess = { true }
        let item = try XCTUnwrap(cleaner.scan().items.first { $0.id == "mail-attachments" })
        XCTAssertEqual(item.paths.count, 1)
        XCTAssertTrue(item.paths[0].hasSuffix("IMAP-1/INBOX.mbox/X/Data/1/Attachments/5"), "drafts, POP and local mailboxes stay")
        XCTAssertEqual(item.bundleID, "com.apple.mail")
        XCTAssertTrue(item.removable)
    }

    func testMailAttachmentsAreDatedByTheirMessageAndCanGoByAge() throws {
        let big = String(repeating: "a", count: 20_000)
        let data = "Library/Mail/V10/IMAP-1/INBOX.mbox/X/Data/1"
        try file("\(data)/Attachments/5/2/old.pdf", big)
        try file("\(data)/Messages/5.partial.emlx", "123\nFrom: a@b.c\nDate: Mon, 12 Oct 2020 17:37:20 +0000 (UTC)\nSubject: old\n\nbody")
        try file("\(data)/Attachments/6/2/new.pdf", big)
        try file("\(data)/Messages/6.partial.emlx", "123\nDate: \(DateFormatter.mailHeader.string(from: Date()))\n\nbody")
        try file("\(data)/Messages/7.emlx", "just a message, no attachment")
        try sqlite(home.appendingPathComponent("Library/Accounts/Accounts4.sqlite"), """
            CREATE TABLE ZACCOUNTTYPE (Z_PK INTEGER, ZIDENTIFIER TEXT);
            CREATE TABLE ZACCOUNT (ZIDENTIFIER TEXT, ZACCOUNTTYPE INTEGER);
            INSERT INTO ZACCOUNTTYPE VALUES (1, 'com.apple.account.IMAP');
            INSERT INTO ZACCOUNT VALUES ('IMAP-1', 1);
            """)
        var cleaner = self.cleaner()
        cleaner.hasFullDiskAccess = { true }
        let item = try XCTUnwrap(cleaner.scan().items.first { $0.id == "mail-attachments" })
        XCTAssertEqual(item.parts?.count, 2)
        let year = item.limited(to: .year)
        XCTAssertEqual(year.paths.map { URL(fileURLWithPath: $0).lastPathComponent }, ["5"])
        XCTAssertEqual(item.limited(to: .all).paths.count, 2)

        let result = cleaner.moveToTrash([year])
        XCTAssertEqual(result.trashed.count, 1, "\(result.failures) \(result.waiting.count)")
        XCTAssertFalse(FileManager.default.fileExists(atPath: home.appendingPathComponent("\(data)/Attachments/5").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: home.appendingPathComponent("\(data)/Attachments/6/2/new.pdf").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: home.appendingPathComponent("\(data)/Messages/5.partial.emlx").path),
                      "only the attachment goes: the message stays")
        let rest = try XCTUnwrap(cleaner.lastReport()?.items.first { $0.id == "mail-attachments" })
        XCTAssertEqual(rest.parts?.count, 1, "the newer attachment is still listed")
    }

}

extension DateFormatter {
    static let mailHeader: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "EEE, d MMM yyyy HH:mm:ss Z"; return f
    }()
}
