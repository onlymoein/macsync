import Foundation
import MacSyncCore

let usage = """
macsync \(MacSyncEnvironment.appVersion): keep your Macs set up the same way.

  macsync status             Show each Mac and whether it's in sync
  macsync sync               Save this Mac's setup and check the others (changes nothing here)
  macsync preview            Show what applying would change
  macsync apply              Apply, after showing the preview and asking
      --yes                  Don't ask (required when not run from a terminal)
      --no-dock              Leave the Dock alone
      --no-settings          Leave settings alone (Pro)
      --install a,b          Also install these (e.g. cask:ghostty,formula:jq,mas:497799835)
      --all-apps             Also install everything your other Macs have
  macsync undo [--yes]       Undo the last apply
  macsync app-prefs [add|remove <domain>]   Choose apps whose preferences sync (Pro)
  macsync upgrade            Update every Homebrew app and tool, npm package and uv tool (open apps wait)
  macsync outdated           List Homebrew apps and tools, npm packages and uv tools with newer versions
  macsync clean              Show what takes space: caches, developer files, leftovers of deleted apps,
                             big files, duplicates and what's inside System Data (changes nothing)
      --safe                 Move everything that's safe to remove to the Trash
      --trash id,id          Move these to the Trash (ids from `macsync clean`)
      --empty-trash          Empty the Trash, for good
      --sizes                Also add up what fills the disk, by kind (a minute or two)
      --older-than all|month|year   Mail and Messages attachments: how old they must be (default month)
  macsync files              List the config files, AI setup and app data this Mac shares, and what it keeps back
  macsync restore-points     List saved restore points
  macsync restore <id>       Go back to just before that restore point

Add --json to status, sync, preview, apply, undo or clean for machine-readable output.
"""

func fail(_ message: String, code: Int32 = 1) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(code)
}

func printJSON<T: Encodable>(_ value: T) throws {
    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .iso8601
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    print(String(decoding: try encoder.encode(value), as: UTF8.self))
}

func confirm(_ question: String, assumeYes: Bool) {
    if assumeYes { return }
    guard isatty(STDIN_FILENO) == 1 else { fail("Refusing to change this Mac without --yes.", code: 2) }
    print("\(question) [y/N] ", terminator: "")
    guard let answer = readLine()?.lowercased(), answer == "y" || answer == "yes" else {
        print("Nothing changed.")
        exit(0)
    }
}

func printStatus(_ overview: SyncOverview) {
    let formatter = RelativeDateTimeFormatter()
    if !overview.iCloudAvailable { print("iCloud Drive isn't available.") }
    for machine in overview.machines {
        let state = machine.isLayoutSource ? "latest layout" : (machine.dockMatchesSource ? "in sync" : "behind")
        let name = machine.name + (machine.isThisMac ? " (this Mac)" : "")
        print("\(name): \(state), \(machine.dockItemCount) Dock items, \(machine.appCount) apps, saved \(formatter.localizedString(for: machine.savedAt, relativeTo: Date()))")
    }
    for issue in overview.issues { print("Note: \(issue)") }
}

let arguments = Array(CommandLine.arguments.dropFirst())
let command = arguments.first ?? "status"
let flags = Set(arguments.dropFirst().filter { $0.hasPrefix("--") })
let json = flags.contains("--json")
let yes = flags.contains("--yes")

let known: Set<String> = ["--json", "--yes", "--no-dock", "--no-settings", "--install", "--all-apps", "--safe", "--trash", "--empty-trash", "--older-than", "--sizes"]
if let unknown = flags.first(where: { !known.contains($0) }) { fail("Unknown option \(unknown).\n\n\(usage)", code: 2) }

do {
    let engine = Engine.live()
    switch command {
    case "help", "--help", "-h":
        print(usage)
    case "version", "--version":
        print(MacSyncEnvironment.appVersion)
    case "status", "sync", "push":
        let overview = try engine.sync()
        if json { try printJSON(overview) } else { printStatus(overview) }
    case "preview":
        let overview = try engine.sync()
        if json { try printJSON(overview) } else { print(PreviewText.render(overview)) }
    case "apply", "pull":
        let overview = try engine.sync()
        var tokens = Set<String>()
        if let index = arguments.firstIndex(of: "--install"), index + 1 < arguments.count {
            tokens = Set(arguments[index + 1].split(separator: ",").map(String.init))
        }
        let known = Dictionary(uniqueKeysWithValues: overview.missingApps.map { ($0.app.token, $0.app) })
        // cask:plume also means alixrezax/tap/plume, when only one app goes by that name.
        tokens = Set(tokens.map { token in
            let matches = overview.missingApps.map(\.app).filter { $0.source == .cask && "cask:" + $0.shortName == token }
            return known[token] == nil && matches.count == 1 ? matches[0].token : token
        })
        if let bad = tokens.first(where: { known[$0] == nil }) {
            fail("\(bad) isn't on your other Macs, or is already here. Run `macsync preview` to see what can be installed.", code: 2)
        }
        let apps = flags.contains("--all-apps") ? overview.missingApps.map(\.app) : tokens.compactMap { known[$0] }.sorted()
        let applyDock = !flags.contains("--no-dock")
        if !json {
            print(PreviewText.render(overview))
            if !apps.isEmpty { print("Will install: " + apps.map(\.token).joined(separator: ", ")) }
        }
        let applySettings = !flags.contains("--no-settings")
        guard (applyDock && overview.dockPlan != nil) || (applySettings && overview.settingsPlan != nil) || !apps.isEmpty else {
            if json { try printJSON(ApplyReportEmpty()) } else if !overview.missingApps.isEmpty {
                print("\nNothing selected. Use --install or --all-apps to install apps.")
            }
            exit(0)
        }
        confirm("Apply these changes? A restore point is saved first.", assumeYes: yes)
        let report = try engine.apply(ApplyRequest(applyDock: applyDock, apps: apps, applySettings: applySettings)) { message in
            if !json { print(message) }
        }
        if json {
            try printJSON(report)
        } else {
            for result in report.results {
                print("\(result.app.token): \(result.outcome.rawValue)\(result.message.map { " (\($0))" } ?? "")")
            }
            print(report.dockChanged ? "Dock updated. Run `macsync undo` to go back." : "Dock not changed.")
            if report.settingsChanged { print("Settings updated. Run `macsync undo` to go back.") }
            if let error = report.settingsError { print("Settings: \(error)") }
        }
        if report.hasFailures { exit(1) }
    case "undo":
        guard let point = engine.restorePoints().first(where: { $0.undoneAt == nil }) else { throw EngineError.nothingToUndo }
        if !json { print("Undo: \(point.summary), from \(point.sourceMachine).") }
        confirm("Put the Dock back as it was?", assumeYes: yes)
        let undone = try engine.undoLast()
        if json {
            try printJSON(undone)
        } else {
            print("Restored.")
            if !undone.installed.isEmpty {
                print("These stay installed. Remove them yourself if you want: " + undone.installed.joined(separator: ", "))
            }
        }
    case "app-prefs":
        guard engine.proEnabledForCLI else { fail("App preferences are a Pro feature.") }
        let words = arguments.dropFirst().filter { !$0.hasPrefix("--") }
        var chosen = engine.appPrefDomains()
        if words.first == "add", words.count == 2 {
            chosen.append(words[1])
            try engine.setAppPrefDomains(chosen)
        } else if words.first == "remove", words.count == 2 {
            try engine.setAppPrefDomains(chosen.filter { $0 != words[1] })
        } else if !words.isEmpty {
            fail("Usage: macsync app-prefs [add|remove <domain>]", code: 2)
        }
        let now = engine.appPrefDomains()
        if json { try printJSON(now) } else {
            print(now.isEmpty ? "No apps chosen yet. Try: macsync app-prefs add com.raycast.macos" : "Syncing preferences of: " + now.joined(separator: ", "))
            if words.isEmpty { print("Available on this Mac: \(engine.availableAppPrefDomains().count). Passwords, tokens and keys are never synced.") }
        }
    case "upgrade":
        let report = engine.upgrader.upgradeAll { message in print(message) }
        if json { try printJSON(report) } else {
            print(report.summary)
            for item in report.waiting { print("Waiting until you quit it: \(item.name)") }
            for failure in report.failures { print("Didn't update: \(failure)") }
        }
    case "outdated":
        let report = engine.upgrader.check()
        let items = report.outdated ?? []
        if json { try printJSON(items) } else if items.isEmpty { print("Everything is up to date.") } else {
            for item in items { print("\(item.name): \(item.from) → \(item.to)  (\(item.token))") }
        }
    case "clean":
        let cleaner = engine.cleaner
        if flags.contains("--empty-trash") {
            let bytes = cleaner.measure(cleaner.trashFolder).bytes
            guard bytes > 0 else { print("The Trash is empty."); exit(0) }
            // Only what was there when you said yes.
            let seen = cleaner.trashEntries()
            confirm("Empty the Trash (\(DiskCleaner.format(bytes)))? Everything in it is deleted for good.", assumeYes: yes)
            let result = cleaner.emptyTrash(only: seen)
            if json { try printJSON(["freed": result.freed]) } else {
                print("Emptied the Trash: \(DiskCleaner.format(result.freed)) back.")
                for failure in result.failures { print("Didn't delete: \(failure)") }
            }
            exit(result.failures.isEmpty ? 0 : 1)
        }
        let wantsTrash = flags.contains("--safe") || flags.contains("--trash")
        // Progress goes to stderr, so the list itself can be piped.
        var report = cleaner.scan { message in if !json { FileHandle.standardError.write(Data((message + "\n").utf8)) } }
        if flags.contains("--sizes") {
            if !json { FileHandle.standardError.write(Data("Adding up what fills the disk…\n".utf8)) }
            report.use = cleaner.measureDiskUse() ?? report.use
        }
        guard wantsTrash else {
            if json { try printJSON(report) } else { printCleanup(report) }
            exit(0)
        }
        var chosen: [CleanupItem] = []
        if flags.contains("--safe") { chosen = report.safeItems }
        if let index = arguments.firstIndex(of: "--trash"), index + 1 < arguments.count {
            let ids = Set(arguments[index + 1].split(separator: ",").map(String.init))
            let byID = Dictionary(uniqueKeysWithValues: report.items.map { ($0.id, $0) })
            if let bad = ids.first(where: { byID[$0]?.removable != true }) {
                fail("\(bad) isn't something MacSync can move. Run `macsync clean` to see the ids.", code: 2)
            }
            chosen += ids.compactMap { byID[$0] }.filter { item in !chosen.contains(item) }
        }
        var age = CleanupAge.month
        if let index = arguments.firstIndex(of: "--older-than") {
            guard index + 1 < arguments.count, let picked = CleanupAge(rawValue: arguments[index + 1]) else {
                fail("--older-than takes all, month or year.", code: 2)
            }
            age = picked
        }
        chosen = chosen.map { $0.limited(to: age) }.filter { !$0.paths.isEmpty }
        guard !chosen.isEmpty else {
            if json { try printJSON(CleanupResult(finishedAt: Date())) } else { print("Nothing to move.") }
            exit(0)
        }
        if !json {
            for item in chosen { print("  \(DiskCleaner.format(item.bytes).padding(toLength: 10, withPad: " ", startingAt: 0)) \(item.name)") }
        }
        let total = DiskCleaner.format(chosen.reduce(0) { $0 + $1.bytes })
        confirm("Move \(chosen.count) item\(chosen.count == 1 ? "" : "s") (\(total)) to the Trash? You can put them back from there.", assumeYes: yes)
        let result = cleaner.moveToTrash(chosen) { message in if !json { print(message) } }
        if json { try printJSON(result) } else {
            print(result.summary)
            for item in result.waiting { print("Waiting until you quit it: \(item.name)") }
            for failure in result.failures { print("Didn't move: \(failure)") }
            if !result.trashed.isEmpty { print("Empty the Trash to get the space back: macsync clean --empty-trash") }
        }
        if !result.failures.isEmpty { exit(1) }
    case "files":
        let scan = engine.scanFiles()
        if json { try printJSON(["shared": scan.shared.map(\.path), "kept": scan.kept.map { "\($0.path): \($0.reason)" }]) } else {
            for (group, files) in Dictionary(grouping: scan.shared, by: \.group).sorted(by: { $0.key < $1.key }) {
                print("\(group) (\(files.count))")
                for file in files.prefix(12) { print("  \(file.path)\(file.localOnly ? "  [kept to this Mac]" : "")") }
                if files.count > 12 { print("  … and \(files.count - 12) more") }
            }
            if !scan.kept.isEmpty {
                print("\nKept on this Mac:")
                for file in scan.kept { print("  \(file.path): \(file.reason)") }
            }
        }
    case "restore-points":
        let points = engine.restorePoints()
        if json { try printJSON(points) } else if points.isEmpty { print("No restore points yet.") } else {
            for point in points {
                print("\(point.id)  \(point.createdAt): \(point.summary) from \(point.sourceMachine)\(point.undoneAt == nil ? "" : " (undone)")")
            }
        }
    case "restore":
        guard let id = arguments.dropFirst().first(where: { !$0.hasPrefix("-") }) else {
            fail("Say which restore point: macsync restore <id> (see macsync restore-points).", code: 2)
        }
        let point = try engine.restore(id)
        print("Back to how this Mac was before \(point.createdAt).")
    default:
        fail("Unknown command \(command).\n\n\(usage)", code: 2)
    }
} catch {
    fail(error.localizedDescription)
}

struct ApplyReportEmpty: Encodable { var dockChanged = false }

func printCleanup(_ report: CleanupReport) {
    if let free = report.volumeFree, let total = report.volumeTotal {
        print("\(DiskCleaner.format(free)) free of \(DiskCleaner.format(total)). \(report.summary).")
    } else {
        print(report.summary + ".")
    }
    if let use = report.use, !use.isEmpty {
        print("\nWhat fills the disk")
        for piece in use.sorted(by: { $0.bytes > $1.bytes }) {
            print("  \(DiskCleaner.format(piece.bytes).padding(toLength: 10, withPad: " ", startingAt: 0)) \(piece.kind.title)")
        }
    }
    for kind in CleanupKind.allCases {
        let items = report.items(kind)
        guard !items.isEmpty else { continue }
        let size = report.bytes(kind)
        print("\n\(kind.title)\(size > 0 ? " (\(DiskCleaner.format(size)))" : "")")
        for item in items.prefix(15) {
            let tag = item.safety == .safe ? "safe" : item.safety == .review ? "check first" : "info"
            let size = item.bytes > 0 ? DiskCleaner.format(item.bytes) : ""
            print("  \(item.removable ? item.id : "            ")  \(size.padding(toLength: 10, withPad: " ", startingAt: 0)) \(item.name)  [\(tag)]")
            print("                \(item.detail)")
        }
        if items.count > 15 { print("  … and \(items.count - 15) more (see --json)") }
    }
    if report.filesStoppedEarly == true {
        print("\nYour folders have so many files that the look for big files and duplicates stopped after two minutes.")
    }
    if !report.fullDiskAccess {
        print("\nGive MacSync Full Disk Access to also see iPhone backups, Mail and Messages attachments and app containers.")
    }
    if report.reclaimable > 0 {
        print("\nMove what's safe: macsync clean --safe. Or pick: macsync clean --trash <id>,<id>. Everything goes to the Trash.")
    }
}
