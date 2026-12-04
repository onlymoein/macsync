import AppKit
import MacSyncCore

/// Free Up Space: finds what takes room on this Mac and moves what you tick to the Trash.
extension AppModel {
    /// The last scan, read from disk once; a new one at most once a day, when the menu opens.
    func scanDiskIfDue() {
        // The screenshot build shows made-up items and never looks at the disk.
        if ProcessInfo.processInfo.environment["MACSYNC_UI_PROBE"] != nil { return }
        if cleanupReport == nil, let report = engine.cleaner.lastReport() { show(report, resetSelection: true) }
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
        }
    }

    func moveToTrash(_ items: [CleanupItem]) {
        let items = items.filter(\.removable)
        // Not while the Trash is being emptied or simulators removed.
        guard !items.isEmpty, !scanningDisk, !diskActionRunning else { return }
        trashingDisk.formUnion(items.map(\.id))
        let cleaner = engine.cleaner
        Task {
            _ = await Blocking { cleaner.moveToTrash(items) { message in
                Task { @MainActor [weak self] in self?.diskProgress = message }
            } }.value
            trashingDisk.subtract(items.map(\.id))
            diskProgress = nil
            if let report = cleaner.lastReport() { show(report, resetSelection: false) }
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
