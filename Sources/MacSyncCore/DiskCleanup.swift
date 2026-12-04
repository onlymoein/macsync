import AppKit
import CryptoKit
import Foundation
import SQLite3

/// What a found item is. The order is the order they're shown in.
public enum CleanupKind: String, Codable, CaseIterable, Identifiable {
    case cache, developer, leftover, largeFile, duplicate, systemData
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .cache: return "App caches"
        case .developer: return "Developer files"
        case .leftover: return "Left by deleted apps"
        case .largeFile: return "Big files you haven't used"
        case .duplicate: return "Duplicate files"
        case .systemData: return "Inside System Data"
        }
    }

    public var explanation: String {
        switch self {
        case .cache: return "Apps keep these to open things faster, and make them again when they need to."
        case .developer: return "Build files, downloads and device symbols that developer tools make again or download again."
        case .leftover: return "Settings and data from apps that aren't on this Mac any more. Nothing changed inside them for a while."
        case .largeFile: return "Your own files: big ones, and installers you already used. Check them before you tick them."
        case .duplicate: return "Files that are exactly the same, byte for byte. One copy of each always stays."
        case .systemData: return "What macOS counts as System Data, so it isn't a mystery number."
        }
    }

    public var symbol: String {
        switch self {
        case .cache: return "shippingbox"
        case .developer: return "hammer"
        case .leftover: return "app.dashed"
        case .largeFile: return "doc.richtext"
        case .duplicate: return "doc.on.doc"
        case .systemData: return "gearshape.2"
        }
    }
}

/// What a button next to an item does, for things that don't go to the Trash.
public enum CleanupAction: String, Codable {
    /// Deletes what's in the Trash for good.
    case emptyTrash
    /// System Settings › General › Storage, where macOS lists Messages and Mail attachments to remove.
    case storageSettings
    case openDocker
    /// `xcrun simctl delete unavailable`: simulators for iOS versions that aren't installed any more.
    case removeOldSimulators

    public var title: String {
        switch self {
        case .emptyTrash: return "Empty Trash"
        case .storageSettings: return "Review in Settings"
        case .openDocker: return "Open Docker"
        case .removeOldSimulators: return "Remove Old Simulators"
        }
    }
}

/// How sure MacSync is that removing an item is harmless.
public enum CleanupSafety: String, Codable {
    /// Made again by itself. Ticked from the start.
    case safe
    /// Yours, or maybe still wanted. Never ticked for you.
    case review
    /// Explained here, removed somewhere else.
    case info
}

/// How old something must be to go: for items made of many dated parts, like Mail attachments.
public enum CleanupAge: String, Codable, CaseIterable, Identifiable {
    case all, month, year
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .all: return "All"
        case .month: return "A month or older"
        case .year: return "A year or older"
        }
    }
    public func cutoff(now: Date) -> Date? {
        switch self {
        case .all: return nil
        case .month: return Calendar.current.date(byAdding: .month, value: -1, to: now)
        case .year: return Calendar.current.date(byAdding: .year, value: -1, to: now)
        }
    }
}

/// One part of an item, with the date of the message it came with.
public struct CleanupPart: Codable, Equatable, Hashable {
    public var path: String
    public var bytes: Int64
    public var date: Date?
}

/// One thing that takes space: a folder, a file, an app's leftovers in several places, or the
/// extra copies of a duplicate.
public struct CleanupItem: Codable, Equatable, Identifiable, Hashable {
    public var id: String
    public var kind: CleanupKind
    public var name: String
    /// What it is and what happens when it goes, in a sentence.
    public var detail: String
    /// Everything that goes to the Trash together. The kept copy of a duplicate is never here.
    public var paths: [String]
    public var bytes: Int64
    public var safety: CleanupSafety
    /// When anything inside last changed.
    public var modified: Date?
    /// The app it belongs to, so it can wait while that app is open.
    public var bundleID: String?
    /// The copy of a duplicate that stays.
    public var keeps: String?
    /// In iCloud Drive: removing it removes it from every device.
    public var inICloud: Bool?
    /// A button for what can't go to the Trash.
    public var action: CleanupAction?
    /// Its parts, each dated, when you choose how old they must be to go.
    public var parts: [CleanupPart]?

    public var removable: Bool { safety != .info && !paths.isEmpty }

    /// Only the parts at least this old. Parts with no known date count as new, so they stay
    /// unless it's All. Items without parts are whole.
    public func limited(to age: CleanupAge, now: Date = Date()) -> CleanupItem {
        guard let parts, let cutoff = age.cutoff(now: now) else { return self }
        var item = self
        let kept = parts.filter { ($0.date ?? .distantFuture) <= cutoff }
        item.parts = kept
        item.paths = kept.map(\.path)
        item.bytes = kept.reduce(0) { $0 + $1.bytes }
        return item
    }

    public init(kind: CleanupKind, name: String, detail: String, paths: [String], bytes: Int64, safety: CleanupSafety,
                modified: Date? = nil, bundleID: String? = nil, keeps: String? = nil, inICloud: Bool? = nil, action: CleanupAction? = nil,
                parts: [CleanupPart]? = nil, id: String? = nil) {
        self.parts = parts
        self.kind = kind; self.name = name; self.detail = detail; self.paths = paths; self.bytes = bytes; self.safety = safety
        self.modified = modified; self.bundleID = bundleID; self.keeps = keeps; self.inICloud = inICloud; self.action = action
        self.id = id ?? DiskCleaner.shortID(kind.rawValue + ":" + paths.joined(separator: "\n") + (paths.isEmpty ? name : ""))
    }
}

public struct CleanupResult: Codable, Equatable {
    public var finishedAt: Date
    public var trashed: [CleanupItem] = []
    /// The app they belong to is open, so they wait until it's quit.
    public var waiting: [CleanupItem] = []
    public var failures: [String] = []
    public var freed: Int64 { trashed.reduce(0) { $0 + $1.bytes } }

    public init(finishedAt: Date, trashed: [CleanupItem] = [], waiting: [CleanupItem] = [], failures: [String] = []) {
        self.finishedAt = finishedAt; self.trashed = trashed; self.waiting = waiting; self.failures = failures
    }

    public var summary: String {
        var parts: [String] = []
        if !trashed.isEmpty { parts.append("Moved \(trashed.count) to the Trash (\(DiskCleaner.format(freed)))") }
        if !waiting.isEmpty { parts.append("\(waiting.count) waiting until you quit \(waiting.count == 1 ? "its app" : "their apps")") }
        if !failures.isEmpty { parts.append("\(failures.count) couldn't move") }
        return parts.isEmpty ? "Nothing moved" : parts.joined(separator: " · ")
    }
}

public struct CleanupReport: Codable, Equatable {
    public var scannedAt: Date
    public var items: [CleanupItem]
    public var volumeTotal: Int64?
    public var volumeFree: Int64?
    /// Space macOS frees by itself when it needs it (iCloud copies, snapshots).
    public var purgeable: Int64?
    public var fullDiskAccess: Bool
    public var lastResult: CleanupResult?
    /// The look for big files and duplicates ran out of time, so some folders weren't seen.
    public var filesStoppedEarly: Bool?
    /// What fills the disk, by kind, for the bar. Nil from scans before 2.0.9, or when it couldn't be read.
    public var use: [DiskUse]?

    public init(scannedAt: Date, items: [CleanupItem], volumeTotal: Int64? = nil, volumeFree: Int64? = nil,
                purgeable: Int64? = nil, fullDiskAccess: Bool, lastResult: CleanupResult? = nil) {
        self.scannedAt = scannedAt; self.items = items; self.volumeTotal = volumeTotal; self.volumeFree = volumeFree
        self.purgeable = purgeable; self.fullDiskAccess = fullDiskAccess; self.lastResult = lastResult
    }

    public func items(_ kind: CleanupKind) -> [CleanupItem] { items.filter { $0.kind == kind } }
    public func bytes(_ kind: CleanupKind) -> Int64 { items(kind).filter(\.removable).reduce(0) { $0 + $1.bytes } }
    /// Everything that can go to the Trash.
    public var reclaimable: Int64 { items.filter(\.removable).reduce(0) { $0 + $1.bytes } }
    /// What goes without a second look.
    public var safeItems: [CleanupItem] { items.filter { $0.safety == .safe && $0.removable } }
    public var safeBytes: Int64 { safeItems.reduce(0) { $0 + $1.bytes } }

    public var summary: String {
        reclaimable == 0 ? "Nothing to free up" : "Up to \(DiskCleaner.format(reclaimable)) to free"
            + (safeBytes > 0 ? ", \(DiskCleaner.format(safeBytes)) of it safe to remove" : "")
    }
}

/// Finds what takes space on this Mac and moves what you pick to the Trash. It never deletes
/// anything, never leaves your home folder, and only moves what a scan listed. Nothing it finds is
/// synced: it stays on this Mac.
public struct DiskCleaner {
    let env: MacSyncEnvironment
    let runner: CommandRunning
    var fm = FileManager.default

    /// The thresholds. Tests use small ones.
    public struct Limits {
        public var cache: Int64 = 5_000_000
        public var leftover: Int64 = 1_000_000
        public var largeFile: Int64 = 500_000_000
        public var largeDownload: Int64 = 100_000_000
        public var installer: Int64 = 5_000_000
        public var duplicate: Int64 = 1_000_000
        /// A leftover that changed since is still in use by something.
        public var leftoverQuiet: TimeInterval = 7 * 86_400
        public var unusedDownload: TimeInterval = 30 * 86_400
        public var oldInstaller: TimeInterval = 7 * 86_400
        /// How long the look through your own folders may take.
        public var fileWalk: TimeInterval = 120
        public init() {}
    }
    public var limits = Limits()

    /// Apps on this Mac, by bundle ID and name. Tests pass their own.
    var installedApps: () -> [(bundleID: String, name: String)]
    /// True when Launch Services knows an app with this bundle ID, wherever it is.
    var appExists: (String) -> Bool = { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil }
    var isRunning: (String) -> Bool = { !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty }
    var hasFullDiskAccess: () -> Bool = DiskCleaner.checkFullDiskAccess
    /// What fills the disk, by kind. Tests pass their own.
    var measureUse: (String) -> [DiskUse]? = DiskCleaner.measureUse(home:)
    /// Messages in iCloud is on: what Messages synced is in iCloud, not only here.
    var messagesInICloud: () -> Bool = {
        UserDefaults(suiteName: "com.apple.madrid")?.bool(forKey: "CloudKitSyncingEnabled") == true
    }
    /// Moves one item to the Trash. Tests move it into a folder of their own.
    var trash: (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }
    var now: () -> Date = Date.init

    public init(env: MacSyncEnvironment, runner: CommandRunning) {
        self.env = env
        self.runner = runner
        let folders = [env.applicationsDirectory.path, "/Applications", "/System/Applications",
                       env.homeDirectory + "/Applications"]
        installedApps = { DiskCleaner.scanApps(in: folders) }
    }

    var home: URL { URL(fileURLWithPath: env.homeDirectory) }
    var library: URL { home.appendingPathComponent("Library") }
    var stateURL: URL { env.dataDirectory.appendingPathComponent("cleanup.json") }
    public static let interval: TimeInterval = 24 * 3600

    // MARK: Saved report

    public func lastReport() -> CleanupReport? {
        (try? Data(contentsOf: stateURL)).flatMap { try? JSONDecoder.iso.decode(CleanupReport.self, from: $0) }
    }

    public func isDue(now: Date = Date()) -> Bool {
        guard let last = lastReport()?.scannedAt else { return true }
        return now.timeIntervalSince(last) > Self.interval
    }

    private func save(_ report: CleanupReport) {
        try? fm.createDirectory(at: env.dataDirectory, withIntermediateDirectories: true)
        try? JSONEncoder.iso.encode(report).write(to: stateURL, options: .atomic)
    }

    /// One change to the saved report at a time, across threads and the app and the command line:
    /// read, changed and written while holding a lock, so no change is lost to another.
    func withReportLock<T>(_ body: () -> T) -> T {
        try? fm.createDirectory(at: env.dataDirectory, withIntermediateDirectories: true)
        let fd = open(stateURL.path + ".lock", O_CREAT | O_RDWR, 0o644)
        if fd >= 0 { flock(fd, LOCK_EX) }
        defer { if fd >= 0 { flock(fd, LOCK_UN); close(fd) } }
        return body()
    }

    @discardableResult
    func updateReport(_ change: (inout CleanupReport) -> Void) -> CleanupReport? {
        withReportLock {
            guard var report = lastReport() else { return nil }
            change(&report)
            save(report)
            return report
        }
    }

    // MARK: Scan

    /// Looks everywhere, saves what it found and returns it. Changes nothing.
    @discardableResult
    public func scan(progress: (String) -> Void = { _ in }) -> CleanupReport {
        let fullAccess = hasFullDiskAccess()
        let apps = installedApps()
        progress("Looking at developer files…")
        var items = developerItems()
        var taken = Set(items.flatMap(\.paths))
        progress("Looking for leftovers of deleted apps…")
        let leftovers = leftoverItems(apps: apps, fullAccess: fullAccess).filter { $0.paths.allSatisfy { !taken.contains($0) } }
        items += leftovers
        taken.formUnion(leftovers.flatMap(\.paths))
        progress("Looking at app caches…")
        items += cacheItems(apps: apps, fullAccess: fullAccess, taken: taken)
        progress("Looking for big files and duplicates…")
        let (large, duplicates, stoppedEarly) = fileItems(progress: progress)
        items += large + duplicates
        progress("Looking inside System Data…")
        items += systemDataItems(fullAccess: fullAccess)

        let volume = try? home.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityKey,
                                                        .volumeAvailableCapacityForImportantUsageKey])
        let free = volume?.volumeAvailableCapacity.map(Int64.init)
        let important = volume?.volumeAvailableCapacityForImportantUsage
        var report = CleanupReport(scannedAt: now(), items: Self.sorted(items),
                                   volumeTotal: volume?.volumeTotalCapacity.map(Int64.init), volumeFree: free,
                                   purgeable: important.flatMap { imp in free.map { max(0, imp - $0) } }, fullDiskAccess: fullAccess)
        report.filesStoppedEarly = stoppedEarly ? true : nil
        // What fills the disk takes a minute or two to add up, so it's measured on its own
        // (measureDiskUse); until then the bar shows what the last count found.
        report.use = lastReport()?.use
        if let purgeable = report.purgeable, purgeable > 0 {
            report.items.append(CleanupItem(kind: .systemData, name: "Purgeable space",
                                            detail: "iCloud copies, caches and snapshots macOS removes by itself when it needs the room.",
                                            paths: [], bytes: purgeable, safety: .info))
        }
        withReportLock { save(report) }
        return report
    }

    /// Adds up what fills the disk, by kind, and keeps it with the last scan. Slow: run it after scan().
    @discardableResult
    public func measureDiskUse() -> [DiskUse]? {
        guard let use = measureUse(env.homeDirectory) else { return nil }
        withReportLock {
            guard var report = lastReport() else { return }
            report.use = use
            save(report)
        }
        return use
    }

    static func sorted(_ items: [CleanupItem]) -> [CleanupItem] {
        let order = Dictionary(uniqueKeysWithValues: CleanupKind.allCases.enumerated().map { ($1, $0) })
        return items.sorted { a, b in
            a.kind != b.kind ? order[a.kind]! < order[b.kind]! : (a.bytes != b.bytes ? a.bytes > b.bytes : a.name < b.name)
        }
    }

    // MARK: Developer files

    struct Known {
        let path: String
        let name: String
        let detail: String
        var safety: CleanupSafety = .safe
        var bundleID: String? = nil
    }

    static let developerFolders: [Known] = [
        Known(path: "Library/Developer/Xcode/DerivedData", name: "Xcode build files",
              detail: "Xcode builds them again the next time you build.", bundleID: "com.apple.dt.Xcode"),
        Known(path: "Library/Developer/Xcode/iOS DeviceSupport", name: "iPhone and iPad symbols",
              detail: "Xcode downloads them again when you connect the device."),
        Known(path: "Library/Developer/Xcode/watchOS DeviceSupport", name: "Apple Watch symbols",
              detail: "Xcode downloads them again when you connect the watch."),
        Known(path: "Library/Developer/Xcode/tvOS DeviceSupport", name: "Apple TV symbols",
              detail: "Xcode downloads them again when you connect the Apple TV."),
        Known(path: "Library/Developer/Xcode/visionOS DeviceSupport", name: "Vision Pro symbols",
              detail: "Xcode downloads them again when you connect the device."),
        Known(path: "Library/Developer/Xcode/Archives", name: "Xcode archives",
              detail: "Builds you archived to ship. Keep the ones you may need to read crash reports.", safety: .review),
        Known(path: "Library/Developer/XCTestDevices", name: "Xcode test devices",
              detail: "Copies of simulators Xcode made to run tests side by side. It makes them again when it needs them.",
              bundleID: "com.apple.dt.Xcode"),
        Known(path: "Library/Developer/CoreSimulator/Caches", name: "Simulator caches",
              detail: "The Simulator makes them again when it starts."),
        Known(path: "Library/Caches/com.apple.dt.Xcode", name: "Xcode cache",
              detail: "Xcode makes it again.", bundleID: "com.apple.dt.Xcode"),
        Known(path: "Library/Caches/Homebrew", name: "Homebrew downloads",
              detail: "Installers Homebrew kept after installing. It downloads them again if it needs to."),
        Known(path: ".npm/_cacache", name: "npm cache", detail: "npm downloads packages again when a project needs them."),
        Known(path: ".cache/uv", name: "uv cache", detail: "uv downloads packages again when a project needs them."),
        Known(path: "Library/Caches/pip", name: "pip cache", detail: "pip downloads packages again when it needs them."),
        Known(path: "Library/Caches/Yarn", name: "Yarn cache", detail: "Yarn downloads packages again when a project needs them."),
        Known(path: "Library/pnpm/store", name: "pnpm store", detail: "pnpm downloads packages again the next time you install."),
        Known(path: ".bun/install/cache", name: "Bun cache", detail: "Bun downloads packages again when a project needs them."),
        Known(path: ".gradle/caches", name: "Gradle cache", detail: "Gradle downloads and builds these again."),
        Known(path: ".cargo/registry/cache", name: "Cargo downloads", detail: "Cargo downloads crates again when a project needs them."),
        Known(path: "Library/Caches/CocoaPods", name: "CocoaPods cache", detail: "CocoaPods downloads pods again."),
        Known(path: "Library/Caches/go-build", name: "Go build cache", detail: "Go builds it again."),
        Known(path: "Library/Caches/JetBrains", name: "JetBrains caches", detail: "JetBrains IDEs index projects again when you open them."),
        Known(path: "Library/Caches/ms-playwright", name: "Playwright browsers",
              detail: "Browsers Playwright downloaded for tests. It downloads them again."),
        Known(path: "Library/Application Support/Code/CachedData", name: "VS Code cache",
              detail: "VS Code makes it again.", bundleID: "com.microsoft.VSCode"),
        Known(path: "Library/Android/sdk/system-images", name: "Android emulator images",
              detail: "System images for the Android emulator. Android Studio downloads them again from the SDK Manager.", safety: .review),
        Known(path: ".android/avd", name: "Android emulators",
              detail: "The emulators you made in Android Studio, with everything installed on them.", safety: .review),
        Known(path: ".cache/huggingface", name: "Hugging Face models",
              detail: "Models and datasets you downloaded. They download again when a project needs them.", safety: .review),
    ]

    func developerItems() -> [CleanupItem] {
        var items: [CleanupItem] = Self.developerFolders.compactMap { known in
            let url = home.appendingPathComponent(known.path)
            guard isRealFolder(url) else { return nil }
            let (bytes, modified) = measure(url)
            guard bytes >= limits.cache else { return nil }
            return CleanupItem(kind: .developer, name: known.name, detail: known.detail, paths: [url.path], bytes: bytes,
                               safety: known.safety, modified: modified, bundleID: known.bundleID)
        }
        // Build folders a project or script pointed somewhere else, like DerivedData-myapp.
        let xcode = library.appendingPathComponent("Developer/Xcode")
        for entry in ((try? fm.contentsOfDirectory(atPath: xcode.path)) ?? []).sorted()
        where entry.hasPrefix("DerivedData") && entry != "DerivedData" {
            let url = xcode.appendingPathComponent(entry)
            guard isRealFolder(url) else { continue }
            let (bytes, modified) = measure(url)
            guard bytes >= limits.cache else { continue }
            let label = entry.dropFirst("DerivedData".count).trimmingCharacters(in: CharacterSet(charactersIn: "-_. "))
            items.append(CleanupItem(kind: .developer, name: label.isEmpty ? "Xcode build files" : "Xcode build files (\(label))",
                                     detail: "Xcode builds them again the next time you build.", paths: [url.path], bytes: bytes,
                                     safety: .safe, modified: modified, bundleID: "com.apple.dt.Xcode"))
        }
        // Simulators: removed with Xcode's own tool, never by moving their folders.
        let devices = library.appendingPathComponent("Developer/CoreSimulator/Devices")
        let (simBytes, _) = measure(devices)
        if simBytes >= limits.largeFile {
            let old = oldSimulatorCount()
            items.append(CleanupItem(kind: .developer, name: "Simulators",
                                     detail: old > 0
                                        ? "\(old) of them are for iOS versions that aren't installed any more, so they can't run."
                                        : "Every simulator you made in Xcode. Remove the ones you don't use in Xcode, under Window › Devices and Simulators.",
                                     paths: [], bytes: simBytes, safety: .info, action: old > 0 ? .removeOldSimulators : nil, id: "simulators"))
        }
        return items
    }

    func oldSimulatorCount() -> Int {
        let list = runner.run("/usr/bin/xcrun", ["simctl", "list", "devices", "unavailable"], input: nil, environment: [:])
        guard list.status == 0 else { return 0 }
        return InventoryReader.lines(list.output).filter { $0.contains("(unavailable") }.count
    }

    // MARK: Leftovers

    /// Where apps leave things, in ~/Library. Containers need Full Disk Access: reading another
    /// app's container without it asks you about each one.
    static let leftoverPlaces: [(folder: String, needsFullAccess: Bool)] = [
        ("Application Support", false), ("Caches", false), ("Preferences", false), ("Saved Application State", false),
        ("HTTPStorages", false), ("WebKit", false), ("Logs", false), ("Containers", true),
    ]

    /// Folders in Application Support that belong to macOS, or to more than one app.
    static let systemFolders: Set<String> = [
        "addressbook", "animoji", "applemediaservices", "callhistorydb", "callhistorytransactions", "cloud docs", "clouddocs",
        "coreparsec", "crashreporter", "differentialprivacy", "diskimages", "dock", "facetime", "fileprovider", "icdd",
        "icloud", "knowledge", "mobilesync", "networkserviceproxy", "quick look", "spotlight", "syncservices",
        "videosubscriptionsd", "accountsd", "homeenergyd", "macsync", "caches", "cache", "logs", "tmp", "temp",
        "shipit", "default", "com.apple.sharedfilelist", "cloudkit", "familycircle", "geoservices", "siri", "photos",
        "contextstoreagent", "ahp", "app store", "askpermission", "backgroundtaskmanagement", "callservices", "identityservices",
        "mail", "messages", "safari", "music", "tv", "podcasts", "books", "notes", "freeform", "weather", "maps", "stocks",
    ]

    static func isBundleID(_ name: String) -> Bool {
        let parts = name.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count >= 3, parts.allSatisfy({ !$0.isEmpty }) else { return false }
        return name.allSatisfy { $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" || $0 == "_" }
    }

    /// The bundle ID a file or folder in ~/Library stands for: "com.spotify.client.plist" and
    /// "com.spotify.client.savedState" are "com.spotify.client".
    static func bundleID(fromEntry name: String) -> String? {
        var base = name
        for suffix in [".plist", ".savedState", ".binarycookies"] where base.hasSuffix(suffix) { base = String(base.dropLast(suffix.count)) }
        return isBundleID(base) ? base : nil
    }

    static func letters(_ text: String) -> String { text.lowercased().filter { $0.isLetter || $0.isNumber } }

    func isInstalled(bundleID: String, apps: [(bundleID: String, name: String)]) -> Bool {
        let id = bundleID.lowercased()
        if id.hasPrefix("com.apple.") || id.hasPrefix("group.") || id == "com.onlymehdi.macsync" { return true }
        for app in apps {
            let installed = app.bundleID.lowercased()
            if installed == id || id.hasPrefix(installed + ".") || installed.hasPrefix(id + ".") { return true }
        }
        return appExists(bundleID) || isRunning(bundleID)
    }

    func isInstalled(folderName: String, apps: [(bundleID: String, name: String)]) -> Bool {
        let key = Self.letters(folderName)
        guard key.count >= 3, !Self.systemFolders.contains(folderName.lowercased()) else { return true }
        for app in apps {
            let name = Self.letters(app.name), id = Self.letters(app.bundleID)
            if name.contains(key) || key.contains(name) || id.contains(key) { return true }
        }
        // A command-line tool keeps its things here too.
        let lower = folderName.lowercased()
        return ["/opt/homebrew/bin/", "/usr/local/bin/", env.homeDirectory + "/.local/bin/"]
            .contains { fm.fileExists(atPath: $0 + lower) }
    }

    func leftoverItems(apps: [(bundleID: String, name: String)], fullAccess: Bool) -> [CleanupItem] {
        // One item per app, however many places it left things in.
        var found: [String: (name: String, bundleID: String?, paths: [String])] = [:]
        for place in Self.leftoverPlaces where fullAccess || !place.needsFullAccess {
            let folder = library.appendingPathComponent(place.folder)
            for entry in (try? fm.contentsOfDirectory(atPath: folder.path)) ?? [] where !entry.hasPrefix(".") {
                let path = folder.appendingPathComponent(entry).path
                if let id = Self.bundleID(fromEntry: entry) {
                    guard !isInstalled(bundleID: id, apps: apps) else { continue }
                    let key = id.lowercased()
                    found[key, default: (name: Self.guessName(id), bundleID: id, paths: [])].paths.append(path)
                } else if place.folder == "Application Support" {
                    guard isRealFolder(URL(fileURLWithPath: path)), !isInstalled(folderName: entry, apps: apps) else { continue }
                    found["name:" + entry.lowercased(), default: (name: entry, bundleID: nil, paths: [])].paths.append(path)
                }
            }
        }
        // A folder named for an app and one named for its bundle ID are the same app.
        for (key, value) in found where key.hasPrefix("name:") {
            let name = Self.letters(value.name)
            if let match = found.first(where: { !$0.key.hasPrefix("name:") && Self.letters($0.value.name) == name }) {
                found[match.key]?.paths += value.paths
                found[key] = nil
            }
        }
        return found.values.compactMap { entry in
            var bytes: Int64 = 0
            var modified: Date?
            for path in entry.paths {
                let measured = measure(URL(fileURLWithPath: path))
                bytes += measured.bytes
                if let date = measured.modified, date > (modified ?? .distantPast) { modified = date }
            }
            // Something still writes there, so it isn't left over.
            if let modified, now().timeIntervalSince(modified) < limits.leftoverQuiet { return nil }
            guard bytes >= limits.leftover else { return nil }
            let places = entry.paths.count == 1 ? "1 place" : "\(entry.paths.count) places"
            let when = modified.map { ", last changed \(Self.relative($0, now: now()))" } ?? ""
            return CleanupItem(kind: .leftover, name: entry.name,
                               detail: "\(entry.name) isn't on this Mac. It left data in \(places)\(when).",
                               paths: entry.paths.sorted(), bytes: bytes, safety: .review, modified: modified, bundleID: entry.bundleID)
        }
    }

    /// "com.spotify.client" → "Spotify". A good enough name for an app that's gone.
    static func guessName(_ bundleID: String) -> String {
        let parts = bundleID.split(separator: ".").map(String.init)
        let skip: Set<String> = ["com", "org", "net", "io", "app", "co", "dev", "ai", "client", "mac", "macos", "osx", "desktop", "helper"]
        let word = parts.dropFirst().first { !skip.contains($0.lowercased()) } ?? parts.last ?? bundleID
        return word.prefix(1).uppercased() + word.dropFirst()
    }

    // MARK: Caches

    func cacheItems(apps: [(bundleID: String, name: String)], fullAccess: Bool, taken: Set<String>) -> [CleanupItem] {
        let names = Dictionary(apps.map { ($0.bundleID.lowercased(), $0.name) }, uniquingKeysWith: { a, _ in a })
        var items: [CleanupItem] = []
        let caches = library.appendingPathComponent("Caches")
        for entry in (try? fm.contentsOfDirectory(atPath: caches.path)) ?? [] where !entry.hasPrefix(".") {
            let url = caches.appendingPathComponent(entry)
            let lower = entry.lowercased()
            guard !taken.contains(url.path), !lower.hasPrefix("com.apple."), !Self.systemFolders.contains(lower),
                  lower != "com.onlymehdi.macsync", isRealFolder(url) else { continue }
            // Developer folders that live in Caches are listed with the developer files.
            guard !Self.developerFolders.contains(where: { home.appendingPathComponent($0.path).path.hasPrefix(url.path) }) else { continue }
            let (bytes, modified) = measure(url)
            guard bytes >= limits.cache else { continue }
            let id = Self.isBundleID(entry) ? entry : nil
            let name = id.flatMap { names[$0.lowercased()] } ?? (id.map(Self.guessName) ?? entry)
            items.append(CleanupItem(kind: .cache, name: name, detail: "\(name) makes these again when it needs them.",
                                     paths: [url.path], bytes: bytes, safety: .safe, modified: modified, bundleID: id))
        }
        // Logs as one item, without what's already listed as an app's leftovers.
        let logs = library.appendingPathComponent("Logs")
        let logPaths = ((try? fm.contentsOfDirectory(atPath: logs.path)) ?? []).filter { !$0.hasPrefix(".") }
            .map { logs.appendingPathComponent($0).path }.filter { !taken.contains($0) }.sorted()
        var logBytes: Int64 = 0
        var logModified: Date?
        for path in logPaths {
            let measured = measure(URL(fileURLWithPath: path))
            logBytes += measured.bytes
            if let date = measured.modified, date > (logModified ?? .distantPast) { logModified = date }
        }
        if logBytes >= limits.cache {
            items.append(CleanupItem(kind: .cache, name: "App logs", detail: "Records apps keep of what they did. They start new ones.",
                                     paths: logPaths, bytes: logBytes, safety: .safe, modified: logModified))
        }
        if fullAccess {
            let mail = library.appendingPathComponent("Containers/com.apple.mail/Data/Library/Mail Downloads")
            let (bytes, modified) = measure(mail)
            if bytes >= limits.cache {
                items.append(CleanupItem(kind: .cache, name: "Mail attachments you opened",
                                         detail: "Copies Mail saved when you opened attachments. The attachments stay in your mail.",
                                         paths: [mail.path], bytes: bytes, safety: .safe, modified: modified, bundleID: "com.apple.mail"))
            }
        }
        return items.filter { !$0.paths.isEmpty }
    }

    // MARK: Big files and duplicates

    static let fileFolders = ["Downloads", "Desktop", "Documents", "Movies", "Pictures", "Music"]
    /// Folders that are a project's own, or a library an app manages.
    static let skippedFolders: Set<String> = ["node_modules", "Pods", ".build", "DerivedData", "venv", ".venv", "Music", "Photos Library.photoslibrary"]
    static let installerExtensions: Set<String> = ["dmg", "pkg", "zip", "iso", "xip", "mpkg"]

    struct FileInfo {
        let url: URL
        let size: Int64
        let modified: Date?
        let used: Date?
        let created: Date?
        let inICloud: Bool
    }

    /// A folder with one of these in it is a code project: its files belong to the project.
    static let projectMarkers = [".git", "package.json", "Package.swift", "Cargo.toml", "pyproject.toml", "go.mod",
                                 "build.gradle", "Gemfile", "Podfile", "composer.json", "requirements.txt"]

    func isProject(_ url: URL) -> Bool {
        Self.projectMarkers.contains { fm.fileExists(atPath: url.appendingPathComponent($0).path) }
            || url.pathExtension == "xcodeproj" || url.pathExtension == "xcworkspace"
    }

    func fileItems(progress: (String) -> Void) -> (large: [CleanupItem], duplicates: [CleanupItem], stoppedEarly: Bool) {
        // Only what every entry needs is read up front; the rest only for files big enough to matter.
        let walkKeys: [URLResourceKey] = [.isRegularFileKey, .isDirectoryKey, .totalFileAllocatedSizeKey, .isSymbolicLinkKey]
        let detailKeys: Set<URLResourceKey> = [.contentModificationDateKey, .contentAccessDateKey, .creationDateKey,
                                               .isUbiquitousItemKey, .ubiquitousItemDownloadingStatusKey]
        let smallest = min(limits.duplicate, limits.installer)
        let deadline = now().addingTimeInterval(limits.fileWalk)
        var stoppedEarly = false
        var large: [CleanupItem] = []
        var bySize: [Int64: [FileInfo]] = [:]
        walking: for folder in Self.fileFolders {
            let root = home.appendingPathComponent(folder)
            // Music is the Music app's library. Pictures only for duplicates; the Photos library is skipped.
            guard folder != "Music", isRealFolder(root),
                  let walker = fm.enumerator(at: root, includingPropertiesForKeys: walkKeys,
                                             options: [.skipsHiddenFiles, .skipsPackageDescendants], errorHandler: { _, _ in true })
            else { continue }
            var seen = 0
            for case let url as URL in walker {
                seen += 1
                if seen % 2000 == 0, now() > deadline { stoppedEarly = true; break walking }
                guard let v = try? url.resourceValues(forKeys: Set(walkKeys)), v.isSymbolicLink != true else { continue }
                if v.isDirectory == true {
                    if Self.skippedFolders.contains(url.lastPathComponent) || isProject(url) { walker.skipDescendants() }
                    continue
                }
                let size = Int64(v.totalFileAllocatedSize ?? 0)
                guard v.isRegularFile == true, size >= smallest,
                      let d = try? url.resourceValues(forKeys: detailKeys) else { continue }
                let inICloud = d.isUbiquitousItem == true
                // In iCloud and not downloaded: it takes no space here.
                if inICloud, d.ubiquitousItemDownloadingStatus != .current { continue }
                let info = FileInfo(url: url, size: size, modified: d.contentModificationDate, used: d.contentAccessDate,
                                    created: d.creationDate, inICloud: inICloud)
                if folder != "Pictures", let item = largeItem(info, inDownloads: folder == "Downloads") { large.append(item) }
                if info.size >= limits.duplicate { bySize[info.size, default: []].append(info) }
            }
        }
        progress("Comparing files that might be the same…")
        let flagged = Set(large.flatMap(\.paths))
        let duplicates = duplicateItems(bySize).filter { item in item.paths.allSatisfy { !flagged.contains($0) } }
        return (large, duplicates, stoppedEarly)
    }

    func largeItem(_ file: FileInfo, inDownloads: Bool) -> CleanupItem? {
        let lastUsed = [file.modified, file.used].compactMap { $0 }.max()
        let idle = lastUsed.map { now().timeIntervalSince($0) } ?? .infinity
        let ext = file.url.pathExtension.lowercased()
        let detail: String
        if inDownloads, Self.installerExtensions.contains(ext), file.size >= limits.installer, idle >= limits.oldInstaller {
            detail = ext == "zip" ? "An archive you downloaded. Whatever was in it is probably unpacked already."
                : "An installer you downloaded. You can download it again if you need it."
        } else if file.size >= limits.largeFile || (inDownloads && file.size >= limits.largeDownload && idle >= limits.unusedDownload) {
            detail = "A big file" + (lastUsed.map { ", last opened or changed \(Self.relative($0, now: now()))" } ?? "") + "."
        } else {
            return nil
        }
        let place = file.url.deletingLastPathComponent().path.replacingOccurrences(of: env.homeDirectory, with: "~")
        return CleanupItem(kind: .largeFile, name: file.url.lastPathComponent,
                           detail: detail + " In \(place)." + (file.inICloud ? " It's in iCloud Drive, so it goes from every device." : ""),
                           paths: [file.url.path], bytes: file.size, safety: .review, modified: lastUsed, inICloud: file.inICloud)
    }

    func duplicateItems(_ bySize: [Int64: [FileInfo]]) -> [CleanupItem] {
        var items: [CleanupItem] = []
        for (size, files) in bySize where files.count > 1 {
            // Hard links are one file under two names: removing one frees nothing.
            var seen = Set<Int>()
            let distinct = files.filter { file in
                guard let inode = (try? fm.attributesOfItem(atPath: file.url.path))?[.systemFileNumber] as? Int else { return true }
                return seen.insert(inode).inserted
            }
            guard distinct.count > 1 else { continue }
            // A cheap look at the start first, then the whole file only for those that match.
            let byHead = Dictionary(grouping: distinct) { Self.hash($0.url, limit: 65_536) ?? UUID().uuidString }
            for group in byHead.values where group.count > 1 {
                let byWhole = Dictionary(grouping: group) { Self.hash($0.url, limit: nil) ?? UUID().uuidString }
                for copies in byWhole.values where copies.count > 1 {
                    let keep = Self.keeper(copies, downloads: home.appendingPathComponent("Downloads").path)
                    let extra = copies.filter { $0.url != keep.url }
                    let kept = keep.url.path.replacingOccurrences(of: env.homeDirectory, with: "~")
                    items.append(CleanupItem(kind: .duplicate, name: keep.url.lastPathComponent,
                                             detail: "\(copies.count) copies. The one in \(kept) stays.",
                                             paths: extra.map(\.url.path).sorted(), bytes: size * Int64(extra.count), safety: .review,
                                             modified: copies.compactMap(\.modified).max(), keeps: keep.url.path,
                                             inICloud: extra.contains(where: \.inICloud) ? true : nil))
                }
            }
        }
        return items
    }

    /// The copy that stays: one outside Downloads, then the oldest, then the shortest path.
    static func keeper(_ copies: [FileInfo], downloads: String) -> FileInfo {
        copies.min { a, b in
            let aDown = a.url.path.hasPrefix(downloads + "/"), bDown = b.url.path.hasPrefix(downloads + "/")
            if aDown != bDown { return !aDown }
            let aDate = a.created ?? a.modified ?? .distantFuture, bDate = b.created ?? b.modified ?? .distantFuture
            if aDate != bDate { return aDate < bDate }
            return a.url.path.count != b.url.path.count ? a.url.path.count < b.url.path.count : a.url.path < b.url.path
        }!
    }

    static func hash(_ url: URL, limit: Int?) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        var left = limit ?? Int.max
        while left > 0 {
            let chunk = autoreleasepool { (try? handle.read(upToCount: min(1_048_576, left))) ?? Data() }
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
            left -= chunk.count
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    // MARK: System Data

    func systemDataItems(fullAccess: Bool) -> [CleanupItem] {
        var items: [CleanupItem] = []
        if fullAccess {
            let backups = library.appendingPathComponent("Application Support/MobileSync/Backup")
            for entry in (try? fm.contentsOfDirectory(atPath: backups.path)) ?? [] where !entry.hasPrefix(".") {
                let url = backups.appendingPathComponent(entry)
                guard isRealFolder(url) else { continue }
                let info = NSDictionary(contentsOf: url.appendingPathComponent("Info.plist"))
                let device = info?["Device Name"] as? String ?? "A device"
                let date = info?["Last Backup Date"] as? Date
                let (bytes, modified) = measure(url)
                guard bytes > 0 else { continue }
                items.append(CleanupItem(kind: .systemData, name: "Backup of \(device)",
                                         detail: "An iPhone or iPad backup" + ((date ?? modified).map { " from \(Self.relative($0, now: now()))" } ?? "")
                                            + ". Keep the newest backup of a device you still use.",
                                         paths: [url.path], bytes: bytes, safety: .review, modified: date ?? modified))
            }
            items += messagesItems()
            let docker = library.appendingPathComponent("Containers/com.docker.docker/Data/vms/0/data/Docker.raw")
            if let size = (try? docker.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize, size > 0 {
                items.append(CleanupItem(kind: .systemData, name: "Docker's disk",
                                         detail: "Where Docker keeps images and containers. Make it smaller in Docker Desktop, under Resources.",
                                         paths: [], bytes: Int64(size), safety: .info, action: .openDocker, id: "docker-disk"))
            }
            items += mailItems()
        }
        if let wallpapers = wallpaperItem() { items.append(wallpapers) }
        let (trashBytes, _) = measure(trashFolder)
        if trashBytes >= 1_000_000 { items.append(trashItem(trashBytes)) }
        let snapshots = runner.run("/usr/bin/tmutil", ["listlocalsnapshots", "/"], input: nil, environment: [:])
        let count = InventoryReader.lines(snapshots.output).filter { $0.contains("com.apple.TimeMachine.") }.count
        if snapshots.status == 0, count > 0 {
            items.append(CleanupItem(kind: .systemData, name: "\(count) Time Machine snapshot\(count == 1 ? "" : "s")",
                                     detail: "Copies Time Machine keeps on this Mac between backups. macOS removes them by itself when space runs low.",
                                     paths: [], bytes: 0, safety: .info, id: "snapshots"))
        }
        return items
    }

    // MARK: Messages and Mail

    /// What Messages in iCloud keeps and Messages here no longer uses: attachment folders by name
    /// (upper-cased), with the newest date each was sent where chat.db knows it. Nil when Messages in
    /// iCloud is off or chat.db can't be read, so nothing of Messages goes.
    ///
    /// An attachment Messages synced (`ck_sync_state` 1) and marked as not downloaded
    /// (`transfer_state` 0) is fetched from iCloud when it's opened, yet Messages often leaves what was
    /// in its folder behind. A folder counts as in use, and stays, when any other attachment row names
    /// it (by its ID, its original ID or its file), or when the file a row points to is there.
    func messagesCloudOnly() -> (folders: Set<String>, sent: [String: Date])? {
        guard messagesInICloud() else { return nil }
        guard let rows = Self.queryRows(library.appendingPathComponent("Messages/chat.db").path, """
            SELECT a.guid, a.original_guid, a.filename, a.ck_sync_state, a.transfer_state, MAX(m.date) FROM attachment a
            LEFT JOIN message_attachment_join j ON j.attachment_id = a.ROWID LEFT JOIN message m ON m.ROWID = j.message_id
            GROUP BY a.ROWID
            """) else { return nil }
        var cloudOnly = Set<String>()
        var inUse = Set<String>()
        var sent: [String: Date] = [:]
        for row in rows {
            let folder = Self.attachmentFolder(row[2])
            guard row[3] == "1", row[4] == "0" else {
                for id in [row[0], row[1], folder] { if let id { inUse.insert(id.uppercased()) } }
                continue
            }
            // Messages's own copy is there after all: it's in use.
            if let folder, let file = row[2], fm.fileExists(atPath: expandingHome(file)) { inUse.insert(folder) }
            guard let guid = row[1]?.uppercased() else { continue }
            cloudOnly.insert(guid)
            if let raw = row[5].flatMap(Double.init), raw > 0 {
                // Seconds since 2001, or nanoseconds in newer databases.
                let date = Date(timeIntervalSinceReferenceDate: raw > 1e11 ? raw / 1e9 : raw)
                if date > (sent[guid] ?? .distantPast) { sent[guid] = date }
            }
        }
        return (cloudOnly.subtracting(inUse), sent)
    }

    /// The attachment folder a chat.db file name is in: Attachments/xx/yy/<folder>/file.
    static func attachmentFolder(_ filename: String?) -> String? {
        guard let filename, let range = filename.range(of: "/Attachments/") else { return nil }
        let parts = filename[range.upperBound...].split(separator: "/")
        return parts.count >= 3 ? parts[2].uppercased() : nil
    }

    func expandingHome(_ path: String) -> String {
        path == "~" ? env.homeDirectory : path.hasPrefix("~/") ? env.homeDirectory + path.dropFirst() : path
    }

    /// Messages attachments that are in iCloud and that Messages itself no longer keeps here.
    /// Only those copies go: Messages doesn't use them, and iCloud has the attachment. Anything
    /// Messages points to, anything not synced, and everything when Messages in iCloud is off stays.
    func messagesItems() -> [CleanupItem] {
        let attachments = library.appendingPathComponent("Messages/Attachments")
        let (total, _) = measure(attachments)
        guard total >= limits.cache else { return [] }
        var leftover: [String] = []
        var parts: [CleanupPart] = []
        var leftoverBytes: Int64 = 0
        var newest: Date?
        let cloud = messagesCloudOnly()
        if let cloud {
            // Attachments/xx/yy/<original id>/file
            for first in (try? fm.contentsOfDirectory(atPath: attachments.path)) ?? [] {
                let firstURL = attachments.appendingPathComponent(first)
                for second in (try? fm.contentsOfDirectory(atPath: firstURL.path)) ?? [] {
                    let secondURL = firstURL.appendingPathComponent(second)
                    for folder in (try? fm.contentsOfDirectory(atPath: secondURL.path)) ?? [] where cloud.folders.contains(folder.uppercased()) {
                        let url = secondURL.appendingPathComponent(folder)
                        guard isRealFolder(url) else { continue }
                        let (bytes, modified) = measure(url)
                        guard bytes > 0 else { continue }
                        leftover.append(url.path)
                        // Undated counts as new, so an age range never takes it.
                        parts.append(CleanupPart(path: url.path, bytes: bytes, date: cloud.sent[folder.uppercased()]))
                        leftoverBytes += bytes
                        if let modified, modified > (newest ?? .distantPast) { newest = modified }
                    }
                }
            }
        }
        var items: [CleanupItem] = []
        if leftoverBytes >= limits.cache {
            items.append(CleanupItem(kind: .systemData, name: "Messages attachments, also in iCloud",
                                     detail: "Old copies Messages no longer uses. iCloud keeps every one, and Messages downloads it again when you open it. Only the attachments go; your conversations stay, and nothing is removed from iCloud or your other devices.",
                                     paths: leftover.sorted(), bytes: leftoverBytes, safety: .review, modified: newest,
                                     bundleID: "com.apple.MobileSMS", parts: parts.sorted { $0.path < $1.path }, id: "messages-icloud"))
        }
        let rest = total - leftoverBytes
        if rest >= limits.largeFile {
            items.append(CleanupItem(kind: .systemData, name: "Messages attachments in use",
                                     detail: messagesInICloud()
                                        ? "Photos and files Messages shows from this Mac. They stay, so nothing breaks in your conversations. To remove some on all your devices, use System Settings."
                                        : "Messages in iCloud is off, so these are the only copies on this Mac and they stay. Turn it on in Messages › Settings › iMessage, or remove the biggest in System Settings.",
                                     paths: [], bytes: rest, safety: .info, action: .storageSettings, id: "messages-attachments"))
        }
        return items
    }

    /// Account types whose mail lives on a server: Mail downloads it again when it's needed.
    static let serverMailTypes: Set<String> = ["com.apple.account.IMAP", "com.apple.account.Exchange"]

    /// Mailboxes whose names say drafts or the outbox, in the languages Mail and mail servers use.
    static let draftMailboxNames: Set<String> = [
        "drafts", "draft", "outbox", "sendlater", "send later", "entwürfe", "brouillons", "borradores", "bozze",
        "concepten", "rascunhos", "utkast", "kladder", "luonnokset", "szkice", "koncepty", "piszkozatok", "taslaklar",
        "черновики", "чернетки", "πρόχειρα", "טיוטות", "مسودات", "下書き", "草稿", "草稿箱", "임시 보관함",
    ]

    /// Where Mail keeps its mail, and the mailboxes it keeps on a server: "ACCOUNT/Parent/Child",
    /// from Mail's own index. Nil when either can't be read, so no mail goes.
    struct MailScope {
        let root: URL
        let mailboxes: Set<String>

        /// The mailbox a path in Mail's folder is in, as "ACCOUNT/Parent/Child".
        func mailbox(of path: String) -> String? {
            guard path.hasPrefix(root.path + "/") else { return nil }
            let parts = path.dropFirst(root.path.count + 1).split(separator: "/")
            guard let account = parts.first else { return nil }
            let names = parts.dropFirst().prefix { $0.hasSuffix(".mbox") }.map { $0.dropLast(5) }
            return names.isEmpty ? nil : account.uppercased() + "/" + names.joined(separator: "/")
        }

        /// A mailbox on the server that isn't drafts or the outbox.
        func allows(_ path: String) -> Bool {
            guard let box = mailbox(of: path), mailboxes.contains(box) else { return false }
            return !box.split(separator: "/").dropFirst().contains { name in
                let lower = name.lowercased()
                return lower.contains("draft") || DiskCleaner.draftMailboxNames.contains(lower)
            }
        }
    }

    func mailScope() -> MailScope? {
        let mail = library.appendingPathComponent("Mail")
        let versions = ((try? fm.contentsOfDirectory(atPath: mail.path)) ?? []).filter { $0.hasPrefix("V") && Int($0.dropFirst()) != nil }
        guard let version = versions.max(by: { Int($0.dropFirst())! < Int($1.dropFirst())! }) else { return nil }
        let root = mail.appendingPathComponent(version)
        guard let accounts = Self.queryRows(library.appendingPathComponent("Accounts/Accounts4.sqlite").path,
                                            "SELECT a.ZIDENTIFIER, t.ZIDENTIFIER FROM ZACCOUNT a JOIN ZACCOUNTTYPE t ON a.ZACCOUNTTYPE = t.Z_PK"),
              let boxes = Self.queryRows(root.appendingPathComponent("MailData/Envelope Index").path, "SELECT url FROM mailboxes")
        else { return nil }
        var onServer = Set<String>()
        for row in accounts { if let id = row[0], let type = row[1], Self.serverMailTypes.contains(type) { onServer.insert(id.uppercased()) } }
        var mailboxes = Set<String>()
        for row in boxes {
            // imap://<account>/<mailbox>: local:// is kept only on this Mac.
            guard let text = row[0], let url = URL(string: text), ["imap", "ews"].contains(url.scheme?.lowercased() ?? ""),
                  let account = url.host?.uppercased(), onServer.contains(account) else { continue }
            let path = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            if !path.isEmpty { mailboxes.insert(account + "/" + path) }
        }
        return mailboxes.isEmpty ? nil : MailScope(root: root, mailboxes: mailboxes)
    }

    /// Attachments Mail downloaded into mailboxes on an IMAP or Exchange server. The server keeps
    /// every one, and Mail downloads an attachment again when you open its message. Mailboxes kept
    /// only on this Mac, POP accounts, drafts and the outbox are never touched.
    func mailItems() -> [CleanupItem] {
        guard let scope = mailScope() else { return [] }
        var paths: [String] = []
        var parts: [CleanupPart] = []
        var bytes: Int64 = 0
        var newest: Date?
        let accounts = Set(scope.mailboxes.compactMap { $0.split(separator: "/").first.map(String.init) })
        for account in (try? fm.contentsOfDirectory(atPath: scope.root.path)) ?? [] where accounts.contains(account.uppercased()) {
            let accountURL = scope.root.appendingPathComponent(account)
            guard let walker = fm.enumerator(at: accountURL, includingPropertiesForKeys: [.isDirectoryKey], options: [],
                                             errorHandler: { _, _ in true }) else { continue }
            for case let found as URL in walker {
                // The walker may spell the folder another way (/private/var for /var): rebuilt from the account's own path.
                guard let range = found.path.range(of: "/" + account + "/") else { continue }
                let url = accountURL.appendingPathComponent(String(found.path[range.upperBound...]))
                guard url.lastPathComponent == "Attachments", isRealFolder(url) else { continue }
                walker.skipDescendants()
                guard scope.allows(url.path) else { continue }
                // Attachments/<message number>/<part>/file, next to Messages/<message number>.emlx.
                let messagesFolder = url.deletingLastPathComponent().appendingPathComponent("Messages")
                for number in (try? fm.contentsOfDirectory(atPath: url.path)) ?? [] where !number.hasPrefix(".") {
                    let folder = url.appendingPathComponent(number)
                    guard isRealFolder(folder) else { continue }
                    let measured = measure(folder)
                    guard measured.bytes > 0 else { continue }
                    paths.append(folder.path)
                    // Undated counts as new, so an age range never takes it.
                    parts.append(CleanupPart(path: folder.path, bytes: measured.bytes, date: Self.mailDate(messagesFolder, number)))
                    bytes += measured.bytes
                    if let modified = measured.modified, modified > (newest ?? .distantPast) { newest = modified }
                }
            }
        }
        guard bytes >= limits.cache else { return [] }
        return [CleanupItem(kind: .systemData, name: "Mail attachments, also on your server",
                            detail: "Copies Mail downloaded. Your mail server keeps every one, and Mail downloads it again when you open the email. Only the attachments go; your emails, drafts and mailboxes kept only on this Mac stay. To stop Mail downloading them all again, set Download Attachments to Recent in Mail › Settings › Accounts.",
                            paths: paths.sorted(), bytes: bytes, safety: .review, modified: newest, bundleID: "com.apple.mail",
                            parts: parts.sorted { $0.path < $1.path }, id: "mail-attachments")]
    }

    /// Of an item's paths, the ones still fine to move now. Messages and Mail are asked again just
    /// before moving: what they use may have changed since the scan.
    func stillRemovable(_ item: CleanupItem) -> [String] {
        switch item.id {
        case "messages-icloud":
            guard let cloud = messagesCloudOnly() else { return [] }
            let attachments = library.appendingPathComponent("Messages/Attachments").path + "/"
            return item.paths.filter { path in
                // Attachments/xx/yy/<folder>, nothing deeper or elsewhere.
                guard path.hasPrefix(attachments) else { return false }
                let parts = path.dropFirst(attachments.count).split(separator: "/", omittingEmptySubsequences: false)
                return parts.count == 3 && cloud.folders.contains(parts[2].uppercased())
            }
        case "mail-attachments":
            guard let scope = mailScope() else { return [] }
            return item.paths.filter { path in
                // .../<mailbox>.mbox/.../Attachments/<message number>
                let url = URL(fileURLWithPath: path)
                return url.deletingLastPathComponent().lastPathComponent == "Attachments" && scope.allows(path)
            }
        default:
            return item.paths
        }
    }

    /// The Date header of a message Mail keeps, from its .emlx file.
    static func mailDate(_ messages: URL, _ number: String) -> Date? {
        for name in ["\(number).partial.emlx", "\(number).emlx"] {
            guard let handle = try? FileHandle(forReadingFrom: messages.appendingPathComponent(name)) else { continue }
            defer { try? handle.close() }
            // Up to the end of the headers, however long they are, within reason.
            var data = Data()
            while data.count < 1_048_576, let chunk = try? handle.read(upToCount: 65_536), !chunk.isEmpty {
                data.append(chunk)
                if data.range(of: Data("\n\n".utf8)) != nil || data.range(of: Data("\r\n\r\n".utf8)) != nil { break }
            }
            return headerDate(String(decoding: data, as: UTF8.self))
        }
        return nil
    }

    /// The Date header of a message's headers: lines folded onto the next joined, CR LF or LF.
    static func headerDate(_ text: String) -> Date? {
        var lines = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
        // An .emlx starts with the message's length on a line of its own.
        if let first = lines.first, !first.isEmpty, first.trimmingCharacters(in: .whitespaces).allSatisfy(\.isNumber) { lines.removeFirst() }
        var headers: [String] = []
        for line in lines {
            if line.trimmingCharacters(in: .whitespaces).isEmpty { break }   // end of the headers
            if line.first == " " || line.first == "\t", !headers.isEmpty {
                headers[headers.count - 1] += " " + line.trimmingCharacters(in: .whitespaces)
            } else {
                headers.append(line)
            }
        }
        guard let header = headers.first(where: { $0.lowercased().hasPrefix("date:") }) else { return nil }
        return parseMailDate(String(header.dropFirst(5)))
    }

    /// "Mon, 12 Oct 2026 17:37:20 +0000 (UTC)", and the older forms mail still carries: no weekday,
    /// no seconds, a zone by name, a two-digit year. Nil for anything before 1970.
    static func parseMailDate(_ text: String) -> Date? {
        var clean = text.replacingOccurrences(of: #"\([^)]*\)"#, with: " ", options: .regularExpression)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        if let comma = clean.firstIndex(of: ","), clean.distance(from: clean.startIndex, to: comma) <= 9 {
            clean = clean[clean.index(after: comma)...].trimmingCharacters(in: .whitespaces)
        }
        if clean.hasSuffix(" UT") { clean = clean.dropLast(3) + " +0000" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.isLenient = false
        var start = DateComponents(calendar: Calendar(identifier: .gregorian), timeZone: TimeZone(identifier: "UTC"), year: 1950, month: 1, day: 1)
        start.hour = 0
        formatter.twoDigitStartDate = start.date
        let earliest = Date(timeIntervalSince1970: 0)
        for year in ["yyyy", "yy"] {
            for time in ["HH:mm:ss Z", "HH:mm Z", "HH:mm:ss zzz", "HH:mm zzz", "HH:mm:ss"] {
                formatter.dateFormat = "d MMM \(year) \(time)"
                // "yyyy" reads "26" as the year 26: the two-digit year is tried next.
                if let date = formatter.date(from: clean), date >= earliest { return date }
            }
        }
        return nil
    }

    /// Rows from a database read-only, as text. Empty if it can't be opened.
    static func query(_ path: String, _ sql: String) -> [[String?]] { queryRows(path, sql) ?? [] }

    /// Rows from a database read-only, as text. Nil if it can't be opened or read.
    static func queryRows(_ path: String, _ sql: String) -> [[String?]]? {
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        var db: OpaquePointer?
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else { sqlite3_close(db); return nil }
        defer { sqlite3_close(db) }
        sqlite3_busy_timeout(db, 3000)
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(statement) }
        var rows: [[String?]] = []
        while true {
            let step = sqlite3_step(statement)
            if step == SQLITE_DONE { return rows }
            guard step == SQLITE_ROW else { return nil }
            rows.append((0..<sqlite3_column_count(statement)).map { column in
                sqlite3_column_text(statement, column).map { String(cString: $0) }
            })
        }
    }

    public var trashFolder: URL { home.appendingPathComponent(".Trash") }

    func trashItem(_ bytes: Int64) -> CleanupItem {
        CleanupItem(kind: .systemData, name: "The Trash", detail: "What you moved to the Trash still takes space until it's emptied.",
                    paths: [], bytes: bytes, safety: .info, action: .emptyTrash, id: "trash")
    }

    /// The moving wallpapers and screen savers macOS downloaded. The one used last stays.
    func wallpaperItem() -> CleanupItem? {
        let folder = library.appendingPathComponent("Application Support/com.apple.wallpaper/aerials/videos")
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .contentAccessDateKey, .contentModificationDateKey, .isRegularFileKey]
        let files = ((try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys))) ?? [])
            .compactMap { url -> (url: URL, size: Int64, used: Date)? in
                guard let v = try? url.resourceValues(forKeys: keys), v.isRegularFile == true else { return nil }
                return (url, Int64(v.totalFileAllocatedSize ?? 0), [v.contentAccessDate, v.contentModificationDate].compactMap { $0 }.max() ?? .distantPast)
            }
            .sorted { $0.used > $1.used }
        let extra = files.dropFirst()
        let bytes = extra.reduce(Int64(0)) { $0 + $1.size }
        guard bytes >= limits.largeFile else { return nil }
        return CleanupItem(kind: .systemData, name: "Moving wallpapers (\(extra.count))",
                           detail: "Wallpaper and screen saver videos macOS downloaded. The one you used last stays; any other downloads again when you pick it.",
                           paths: extra.map(\.url.path).sorted(), bytes: bytes, safety: .review, modified: extra.first?.used)
    }

    // MARK: Actions

    /// What's in the Trash now, by name: what Empty Trash empties, if you confirm.
    public func trashEntries() -> Set<String> {
        Set(((try? fm.contentsOfDirectory(atPath: trashFolder.path)) ?? []).filter { $0 != ".DS_Store" })
    }

    /// Empties the Trash for good, and notes the space in the saved report. Returns what it freed.
    /// Given the names you saw when you confirmed, only those go: nothing moved there since.
    @discardableResult
    public func emptyTrash(only names: Set<String>? = nil) -> (freed: Int64, failures: [String]) {
        guard let entries = try? fm.contentsOfDirectory(at: trashFolder, includingPropertiesForKeys: nil) else {
            return (0, ["macOS didn't let MacSync open the Trash. Give it Full Disk Access, or empty it in Finder."])
        }
        var freed: Int64 = 0
        var failures: [String] = []
        for entry in entries where entry.lastPathComponent != ".DS_Store" && names?.contains(entry.lastPathComponent) != false {
            let size = measure(entry).bytes
            do { try fm.removeItem(at: entry); freed += size } catch { failures.append("\(entry.lastPathComponent): \(error.localizedDescription)") }
        }
        updateReport { report in
            report.items.removeAll { $0.id == "trash" }
            let left = measure(trashFolder).bytes
            if left >= 1_000_000 { report.items.append(trashItem(left)) }
            if let free = report.volumeFree { report.volumeFree = free + freed }
        }
        return (freed, failures)
    }

    /// Measures the Trash again and updates the saved report, so its size is current without a whole scan.
    /// Only the Trash's own line changes, whatever else changed the report meanwhile.
    @discardableResult
    public func refreshTrash() -> CleanupReport? {
        let bytes = measure(trashFolder).bytes
        let shown = bytes >= 1_000_000 ? bytes : 0
        return withReportLock {
            guard var report = lastReport() else { return nil }
            guard shown != (report.items.first { $0.id == "trash" }?.bytes ?? 0) else { return report }
            report.items.removeAll { $0.id == "trash" }
            if shown > 0 { report.items.append(trashItem(shown)) }
            save(report)
            return report
        }
    }

    /// Simulators for iOS versions that aren't installed. Returns false if Xcode's tool failed.
    @discardableResult
    public func removeOldSimulators() -> Bool {
        let result = runner.run("/usr/bin/xcrun", ["simctl", "delete", "unavailable"], input: nil, environment: [:])
        return result.status == 0
    }

    // MARK: Moving to the Trash

    /// The folders themselves never go, only what's in them.
    var protectedPaths: Set<String> {
        let h = env.homeDirectory
        var set: Set<String> = [h, h + "/Library", h + "/Library/Caches", h + "/Library/Application Support", h + "/Library/Containers",
                                h + "/Library/Preferences", h + "/Library/Logs", h + "/Library/Mobile Documents", h + "/Library/CloudStorage",
                                h + "/.Trash", env.dataDirectory.path, env.syncDirectory.path]
        for folder in Self.fileFolders { set.insert(h + "/" + folder) }
        return set
    }

    /// Nil when it's fine to move, else why not.
    func refusal(_ path: String) -> String? {
        // No "..", "." or empty parts: a path that says plainly where it is.
        let parts = path.split(separator: "/", omittingEmptySubsequences: false).dropFirst()
        if !path.hasPrefix("/") || parts.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." }) { return "the path isn't plain" }
        guard path.hasPrefix(env.homeDirectory + "/") else { return "it's outside your home folder" }
        if protectedPaths.contains(path) { return "MacSync never moves that folder" }
        for kept in [env.dataDirectory.path, env.syncDirectory.path, env.homeDirectory + "/Library/Mobile Documents"]
            where path.hasPrefix(kept + "/") { return "MacSync never moves that folder" }
        guard fm.fileExists(atPath: path) || (try? fm.destinationOfSymbolicLink(atPath: path)) != nil else { return "it's gone already" }
        return nil
    }

    /// Moves these to the Trash, where you can put them back. Only items from the last scan move;
    /// one whose app is open waits until you quit it.
    @discardableResult
    public func moveToTrash(_ items: [CleanupItem], progress: (String) -> Void = { _ in },
                            fraction: (Double) -> Void = { _ in }) -> CleanupResult {
        var result = CleanupResult(finishedAt: now())
        // How far along, by paths: Messages attachments are thousands of small files.
        let total = max(1, items.reduce(0) { $0 + $1.paths.count })
        var handled = 0
        var shown = -1
        func step(_ n: Int = 1) {
            handled += n
            let percent = min(100, handled * 100 / total)
            if percent != shown { shown = percent; fraction(Double(percent) / 100) }
        }
        fraction(0)
        let scanned = Dictionary((lastReport()?.items ?? []).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        // What moved, with its size, and what was gone already: both leave the saved report.
        var moved: [String: Int64] = [:]
        var gone = Set<String>()
        for asked in items {
            // What the scan found, not what the caller says: paths can't be slipped in.
            guard var item = scanned[asked.id], item.removable else {
                result.failures.append("\(asked.name): not in the last scan. Scan again first.")
                step(asked.paths.count)
                continue
            }
            // Only part of it, like attachments a month or older: still only what the scan listed.
            if item.parts != nil, asked.paths != item.paths {
                let wanted = Set(asked.paths)
                item.parts = item.parts?.filter { wanted.contains($0.path) }
                item.paths = item.paths.filter(wanted.contains)
                item.bytes = item.parts?.reduce(0) { $0 + $1.bytes } ?? 0
                guard !item.paths.isEmpty else { step(asked.paths.count); continue }
            }
            if let id = item.bundleID, isRunning(id) { result.waiting.append(item); step(asked.paths.count); continue }
            // Paths the scan listed but that stay (still in use) count as handled too.
            step(max(0, asked.paths.count - item.paths.count))
            progress("Moving \(item.name) to the Trash…")
            // Messages and Mail are asked again now: what they use may have changed since the scan.
            let paths = stillRemovable(item)
            if paths.count < item.paths.count {
                let app = item.id == "messages-icloud" ? "Messages uses them again, or Messages in iCloud is off"
                    : "Mail no longer keeps their mailbox on a server"
                result.failures.append("\(item.name): \(item.paths.count - paths.count) stayed, as \(app). Scan again to see what's left.")
            }
            let partBytes = Dictionary((item.parts ?? []).map { ($0.path, $0.bytes) }, uniquingKeysWith: { a, _ in a })
            var problems: [String] = []
            var done = item
            done.paths = []
            done.bytes = 0
            step(item.paths.count - paths.count)
            for path in paths {
                defer { step() }
                if let why = refusal(path) {
                    if why == "it's gone already" { gone.insert(path) } else { problems.append(why) }
                    continue
                }
                // Measured before it moves, when the scan's size covers more than this one path.
                let bytes = partBytes[path] ?? (item.paths.count == 1 ? item.bytes : measure(URL(fileURLWithPath: path)).bytes)
                do {
                    try trash(URL(fileURLWithPath: path))
                    moved[path] = bytes
                    done.paths.append(path)
                    done.bytes += bytes
                } catch {
                    problems.append((error as NSError).code == NSFileWriteNoPermissionError
                                    ? "macOS didn't allow it. Give MacSync Full Disk Access and try again."
                                    : error.localizedDescription)
                }
            }
            if !done.paths.isEmpty {
                let movedPaths = Set(done.paths)
                done.parts = item.parts?.filter { movedPaths.contains($0.path) }
                result.trashed.append(done)
            }
            if let first = problems.first {
                result.failures.append("\(item.name): \(first)" + (done.paths.isEmpty ? "" : " (\(done.paths.count) of \(paths.count) moved)"))
            }
        }
        let removed = Set(moved.keys).union(gone)
        let finished = result
        updateReport { report in
            // What moved or was gone leaves its item; the rest of the item stays.
            report.items = report.items.compactMap { item in
                guard item.paths.contains(where: removed.contains) else { return item }
                var rest = item
                rest.paths.removeAll(where: removed.contains)
                if var parts = item.parts {
                    parts.removeAll { removed.contains($0.path) }
                    rest.parts = parts
                    rest.bytes = parts.reduce(0) { $0 + $1.bytes }
                } else {
                    rest.bytes = max(0, item.bytes - item.paths.reduce(0) { $0 + (moved[$1] ?? 0) })
                }
                return rest.paths.isEmpty ? nil : rest
            }
            // What still waits for an app from an earlier run keeps waiting: moving Mail's
            // attachments mustn't forget the Messages ones still waiting for Messages.
            var merged = finished
            let asked = Set(items.map(\.id)).union(merged.waiting.map(\.id))
            merged.waiting += (report.lastResult?.waiting ?? []).filter { old in
                !asked.contains(old.id) && (old.bundleID.map(isRunning) ?? false)
            }
            report.lastResult = merged
            // The space only comes back when the Trash is emptied, so the Trash grows instead.
            if finished.freed > 0 {
                let before = report.items.first { $0.id == "trash" }?.bytes ?? 0
                report.items.removeAll { $0.id == "trash" }
                report.items.append(trashItem(before + finished.freed))
            }
        }
        return result
    }

    // MARK: Helpers

    func isRealFolder(_ url: URL) -> Bool {
        guard let v = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]) else { return false }
        return v.isDirectory == true && v.isSymbolicLink != true
    }

    /// Space it takes on disk, and when anything in it last changed.
    public func measure(_ url: URL) -> (bytes: Int64, modified: Date?) {
        let keys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .contentModificationDateKey, .isSymbolicLinkKey, .isDirectoryKey]
        guard let top = try? url.resourceValues(forKeys: Set(keys)), top.isSymbolicLink != true else { return (0, nil) }
        var bytes = Int64(top.totalFileAllocatedSize ?? top.fileAllocatedSize ?? 0)
        var modified = top.contentModificationDate
        guard top.isDirectory == true,
              let walker = fm.enumerator(at: url, includingPropertiesForKeys: keys, options: [], errorHandler: { _, _ in true })
        else { return (bytes, modified) }
        for case let child as URL in walker {
            guard let v = try? child.resourceValues(forKeys: Set(keys)) else { continue }
            bytes += Int64(v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? 0)
            if let date = v.contentModificationDate, date > (modified ?? .distantPast) { modified = date }
        }
        return (bytes, modified)
    }

    static func scanApps(in folders: [String]) -> [(bundleID: String, name: String)] {
        var apps: [(bundleID: String, name: String)] = []
        var seen = Set<String>()
        func add(_ path: String) {
            guard let plist = NSDictionary(contentsOfFile: path + "/Contents/Info.plist"),
                  let id = plist["CFBundleIdentifier"] as? String, seen.insert(id.lowercased()).inserted else { return }
            let name = plist["CFBundleDisplayName"] as? String ?? plist["CFBundleName"] as? String
                ?? URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
            apps.append((id, name))
        }
        for folder in Set(folders) {
            for entry in (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? [] {
                let path = folder + "/" + entry
                if entry.hasSuffix(".app") { add(path); continue }
                // One folder down: Utilities, and suites like "Adobe Photoshop 2026".
                for inner in (try? FileManager.default.contentsOfDirectory(atPath: path)) ?? [] where inner.hasSuffix(".app") {
                    add(path + "/" + inner)
                }
            }
        }
        return apps
    }

    /// Without Full Disk Access, macOS won't let anything read Safari's folder.
    static func checkFullDiskAccess() -> Bool {
        let probe = NSHomeDirectory() + "/Library/Safari"
        return (try? FileManager.default.contentsOfDirectory(atPath: probe)) != nil
    }

    public static func format(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    static func relative(_ date: Date, now: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: now)
    }

    static func shortID(_ text: String) -> String { String(Hashing.sha256(Data(text.utf8)).prefix(12)) }
}
