import AppKit
import MacSyncCore
import os

private let diskLog = Logger(subsystem: "com.onlymehdi.macsync", category: "disk")

/// Free Up Space: finds what takes room on this Mac and moves what you tick to the Trash.
extension AppModel {
    /// The last scan, read from disk once; a new one at most once a day, when the menu opens.
    func scanDiskIfDue() {
        // The screenshot build shows made-up items and never looks at the disk.
        if ProcessInfo.processInfo.environment["MACSYNC_UI_PROBE"] != nil { return }
        if cleanupReport == nil, let report = engine.cleaner.lastReport() { show(report, resetSelection: true) }
        // Ticked while its app was open, and the app was quit while MacSync wasn't looking: move it now.
        let waiting = (cleanupReport?.lastResult?.waiting ?? []).filter { item in
            item.bundleID.map { NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty } ?? false
        }
        if !waiting.isEmpty, !scanningDisk, trashingDisk.isEmpty { moveToTrash(waiting); return }
        if !scanningDisk, trashingDisk.isEmpty, engine.cleaner.isDue() { scanDisk() } else { refreshTrash() }
    }

    func scanDisk() {
        guard !scanningDisk, trashingDisk.isEmpty else { return }
        scanningDisk = true
        diskProgress = "Looking at what takes space…"
        let cleaner = engine.cleaner
        Task {
            let report = await Blocking { cleaner.scan { message in
                Task { @MainActor [weak self] in self?.diskProgress = message }
            } }.value
            scanningDisk = false
            diskProgress = nil
            show(report, resetSelection: true)
            // Then add up what fills the disk, for the bar: a minute or two, so after the list is up.
            measuringDiskUse = true
            _ = await Blocking { cleaner.measureDiskUse() }.value
            measuringDiskUse = false
            if let fresh = cleaner.lastReport() { cleanupReport?.use = fresh.use }
        }
    }

    func moveToTrash(_ items: [CleanupItem]) {
        Task { await moveToTrashNow(items) }
    }

    /// Moves these to the Trash and returns once they're moved.
    func moveToTrashNow(_ items: [CleanupItem]) async {
        let items = items.filter(\.removable)
        // Not while the Trash is being emptied or simulators removed, or while these are moving.
        guard !items.isEmpty, !scanningDisk, !diskActionRunning, trashingDisk.isDisjoint(with: items.map(\.id)) else { return }
        trashingDisk.formUnion(items.map(\.id))
        let cleaner = engine.cleaner
        _ = await Blocking { cleaner.moveToTrash(items, progress: { message in
            Task { @MainActor [weak self] in self?.diskProgress = message }
        }, fraction: { part in
            Task { @MainActor [weak self] in self?.diskFraction = part }
        }) }.value
        trashingDisk.subtract(items.map(\.id))
        diskProgress = nil
        diskFraction = nil
        if let report = cleaner.lastReport() { show(report, resetSelection: false) }
    }

    /// Quits the app these wait for (Mail, Messages), the way you would, moves them, and opens the
    /// app again. If it doesn't quit (a draft to save, say), nothing moves and it stays open.
    func quitAndMove(_ item: CleanupItem) {
        guard let waiting = cleanupReport?.lastResult?.waiting.first(where: { $0.id == item.id }), let id = waiting.bundleID else {
            diskLog.error("Quit and Move: \(item.id, privacy: .public) isn't waiting for an app")
            return
        }
        guard !quittingForDisk.contains(id) else { return }
        let name = diskWaitingApp(item) ?? "the app"
        let items = (cleanupReport?.lastResult?.waiting ?? []).filter { $0.bundleID == id }
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: id)
        let url = apps.first?.bundleURL
        quittingForDisk.insert(id)
        diskActionFailures = []
        diskProgress = "Quitting \(name)…"
        let sent = apps.map { $0.terminate() }
        diskLog.notice("Quit and Move: asked \(id, privacy: .public) to quit (\(apps.count) running, sent \(sent, privacy: .public))")
        Task { @MainActor in
            @MainActor func running() -> Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty }
            @MainActor func stillWaiting() -> [CleanupItem] { (self.cleanupReport?.lastResult?.waiting ?? []).filter { $0.bundleID == id } }
            // Messages can take a while to quit. Wait up to two minutes; after ten seconds show it,
            // in case it's asking something, but keep waiting rather than give up.
            var waited = 0
            while waited < 240, running() {
                try? await Task.sleep(nanoseconds: 500_000_000)
                waited += 1
                if waited == 20 {
                    diskLog.notice("Quit and Move: \(id, privacy: .public) still running after 10s")
                    NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.activate()
                    diskProgress = "Waiting for \(name) to quit. If it's asking something, answer it, or quit it with ⌘Q."
                }
            }
            if running() {
                diskActionFailures = ["\(name) didn't quit. Quit it with ⌘Q: what waits for it moves to the Trash as soon as it does."]
                diskProgress = nil
                quittingForDisk.remove(id)
                return
            }
            // Gone from the Dock a moment before it's really gone: give it a second, then move,
            // and try again while anything still waits (it may still have been closing).
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            diskLog.notice("Quit and Move: \(id, privacy: .public) quit, moving \(items.count) items")
            var tries = 0
            while tries < 10 {
                let left = tries == 0 ? items : stillWaiting()
                if left.isEmpty || running() { break }
                diskProgress = "Moving to the Trash…"
                await moveToTrashNow(left)
                if stillWaiting().isEmpty { break }
                tries += 1
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
            diskProgress = nil
            diskFraction = nil
            quittingForDisk.remove(id)
            if !stillWaiting().isEmpty, !running() {
                diskActionFailures = ["\(name) quit, but its files didn't move. Press Apply to try again."]
            }
            if let url, !running() { _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) }
        }
    }

    /// The app an item waits for: it was ticked while that app was open.
    func diskWaitingApp(_ item: CleanupItem) -> String? {
        guard let waiting = cleanupReport?.lastResult?.waiting.first(where: { $0.id == item.id }), let id = waiting.bundleID else { return nil }
        guard NSRunningApplication.runningApplications(withBundleIdentifier: id).first != nil else { return nil }
        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            .map { FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: "") } ?? "its app"
    }

    /// Each open app something ticked is waiting for, with what waits and its size, so the panel
    /// can say so up top instead of only on a row that may be folded away.
    var diskWaitingApps: [(app: String, items: [CleanupItem], bytes: Int64)] {
        let waiting = cleanupReport?.lastResult?.waiting ?? []
        var order: [String] = []
        var byApp: [String: [CleanupItem]] = [:]
        for item in waiting {
            guard let app = diskWaitingApp(item) else { continue }
            if byApp[app] == nil { order.append(app) }
            byApp[app, default: []].append(item)
        }
        return order.map { app in (app, byApp[app]!, byApp[app]!.reduce(0) { $0 + $1.bytes }) }
    }

    /// What waited for an app (Mail, Messages) moves to the Trash once that app quits.
    func moveWaitingDiskItems(quit bundleID: String) {
        guard (cleanupReport?.lastResult?.waiting ?? []).contains(where: { $0.bundleID == bundleID }) else { return }
        Task { @MainActor [weak self] in
            // A moment later, so an app that's only restarting is left alone. Whether Quit and Move
            // is handling it is asked then, not now: it may have stopped waiting in the meantime.
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard let self, !self.quittingForDisk.contains(bundleID),
                  NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty else { return }
            let items = (self.cleanupReport?.lastResult?.waiting ?? []).filter { $0.bundleID == bundleID }
            guard !items.isEmpty else { return }
            self.moveToTrash(items)
        }
    }

    /// The button next to an item that can't go to the Trash.
    func perform(_ action: CleanupAction, on item: CleanupItem) {
        switch action {
        case .storageSettings:
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.settings.Storage")!)
        case .openDocker:
            if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.docker.docker") {
                NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
            }
        case .emptyTrash, .removeOldSimulators:
            // Never while anything is moving to the Trash: what's moving there isn't what you saw.
            guard trashingDisk.isEmpty, !scanningDisk else { return }
            trashingDisk.insert(item.id)
            let names = trashWhenAsked
            trashWhenAsked = nil
            diskProgress = action == .emptyTrash ? "Emptying the Trash…" : "Removing old simulators…"
            let cleaner = engine.cleaner
            Task {
                let failures: [String] = await Blocking {
                    if action == .emptyTrash { return cleaner.emptyTrash(only: names).failures }
                    return cleaner.removeOldSimulators() ? [] : ["Xcode's simctl couldn't remove them. Is Xcode installed?"]
                }.value
                trashingDisk.remove(item.id)
                diskProgress = nil
                diskActionFailures = failures
                if action == .removeOldSimulators { scanDisk() }
                else if let report = cleaner.lastReport() { show(report, resetSelection: false) }
            }
        }
    }

    /// Notes what's in the Trash as you ask to empty it, so only that goes.
    func noteTrashForEmptying() {
        trashWhenAsked = engine.cleaner.trashEntries()
    }

    /// Emptying the Trash or removing simulators is under way.
    var diskActionRunning: Bool {
        trashingDisk.contains { id in cleanupReport?.items.first { $0.id == id }?.action != nil }
    }

    /// The Trash's size changes outside MacSync too: measured again whenever the menu opens.
    func refreshTrash() {
        guard !scanningDisk, trashingDisk.isEmpty, cleanupReport != nil else { return }
        let cleaner = engine.cleaner
        Task {
            guard let report = await Blocking({ cleaner.refreshTrash() }).value, !scanningDisk, trashingDisk.isEmpty else { return }
            show(report, resetSelection: false)
        }
    }

    /// What can go to the Trash with the age each item is set to ("a month or older"), not every
    /// byte of it: what the headline and the menu say you can free.
    var freeableDiskBytes: Int64 {
        (cleanupReport?.items ?? []).filter(\.removable).reduce(0) { $0 + $1.limited(to: diskAge($1)).bytes }
    }

    var selectedDiskItems: [CleanupItem] {
        (cleanupReport?.items ?? []).filter { $0.removable && diskSelection.contains($0.id) }
            .map { $0.limited(to: diskAge($0)) }.filter { !$0.paths.isEmpty }
    }

    func diskAge(_ item: CleanupItem) -> CleanupAge {
        item.parts == nil ? .all : diskAges[item.id] ?? .month
    }

    func revealInFinder(_ item: CleanupItem) {
        let urls = (item.keeps.map { [$0] } ?? []) + item.paths
        NSWorkspace.shared.activateFileViewerSelecting(urls.prefix(20).map { URL(fileURLWithPath: $0) })
    }

    func openFullDiskAccessSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
    }

    private func show(_ report: CleanupReport, resetSelection: Bool) {
        cleanupReport = report
        let ids = Set(report.items.map(\.id))
        diskSelection = resetSelection ? Set(report.safeItems.map(\.id)) : diskSelection.intersection(ids)
    }
}
