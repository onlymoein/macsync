import AppKit
import MacSyncCore

/// Free Up Space: finds what takes room on this Mac and moves what you tick to the Trash.
extension AppModel {
    /// The last scan, read from disk once; a new one at most once a day, when the menu opens.
    func scanDiskIfDue() {
        // The screenshot build shows made-up items and never looks at the disk.
        if ProcessInfo.processInfo.environment["MACSYNC_UI_PROBE"] != nil { return }
        if cleanupReport == nil, let report = engine.cleaner.lastReport() { show(report, resetSelection: true) }
        if !scanningDisk, trashingDisk.isEmpty, engine.cleaner.isDue() { scanDisk() }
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
        guard !items.isEmpty, !scanningDisk else { return }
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

    var selectedDiskItems: [CleanupItem] {
        (cleanupReport?.items ?? []).filter { $0.removable && diskSelection.contains($0.id) }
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
