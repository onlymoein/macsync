import AppKit
import MacSyncCore
import SwiftUI

/// Free Up Space, in the sync window: what takes room on this Mac, explained, with a tick for
/// each thing that can go to the Trash.
struct DiskPanel: View {
    @ObservedObject var model: AppModel
    @AppStorage("review.disk.open") private var open = false
    @State private var confirm = false
    @State private var confirmEmpty = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            let report = model.cleanupReport
            let chosen = model.selectedDiskItems
            let chosenBytes = chosen.reduce(Int64(0)) { $0 + $1.bytes }
            PanelHeader(symbol: "internaldrive.fill", title: "Free Up Space", subtitle: subtitle(report), isExpanded: $open) {
                // Moving what's ticked is the window's Apply button, so there's one way to do it.
                Button(model.scanningDisk ? "Scanning…" : "Scan Again") { model.scanDisk() }
                    .buttonStyle(.link)
                    .disabled(model.scanningDisk || !model.trashingDisk.isEmpty)
                    .help("Look at what takes space again. Changes nothing.")
            }
            if open {
                if let report {
                    DiskBar(report: report, chosen: chosenBytes, measuring: model.measuringDiskUse)
                    if let result = report.lastResult, Date().timeIntervalSince(result.finishedAt) < 3600 {
                        Label(result.summary, systemImage: result.failures.isEmpty ? "checkmark.circle" : "exclamationmark.triangle")
                            .font(.caption).foregroundStyle(result.failures.isEmpty ? Color.secondary : Color.warning)
                        ForEach(result.failures, id: \.self) { Text($0).font(.caption).foregroundStyle(Color.warning) }
                    }
                    // Quitting an app or moving to the Trash: a bar, filling as files move.
                    if !model.quittingForDisk.isEmpty || (!model.trashingDisk.isEmpty && !model.diskActionRunning) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(model.diskProgress ?? "Moving to the Trash…").font(.callout)
                                Spacer()
                                if let part = model.diskFraction {
                                    Text(part, format: .percent.precision(.fractionLength(0))).font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                                }
                            }
                            if let part = model.diskFraction { ProgressView(value: part).progressViewStyle(.linear) }
                            else { ProgressView().progressViewStyle(.linear) }
                        }
                    }
                    // Ticked while its app is open (Raycast, Mail…): say which app, and offer to finish it.
                    if model.quittingForDisk.isEmpty { ForEach(model.diskWaitingApps, id: \.app) { waiting in
                        HStack(spacing: 10) {
                            Label("\(DiskCleaner.format(waiting.bytes)) waits for \(waiting.app) to quit. It moves to the Trash as soon as it does.",
                                  systemImage: "clock").font(.callout)
                            Spacer(minLength: 6)
                            Button("Quit \(waiting.app) and Move") { if let item = waiting.items.first { model.quitAndMove(item) } }
                                .glassButton().controlSize(.small)
                                .disabled(!model.trashingDisk.isEmpty)
                        }
                    } }
                    if let trash = report.items.first(where: { $0.id == "trash" }), trash.bytes > 0 {
                        HStack(spacing: 10) {
                            Label("\(DiskCleaner.format(trash.bytes)) is in the Trash. The space comes back when it's emptied.", systemImage: "trash")
                                .font(.callout)
                            Spacer(minLength: 6)
                            Button(model.trashingDisk.contains("trash") ? "Emptying…" : "Empty Trash") { model.noteTrashForEmptying(); confirmEmpty = true }
                                .glassButton().controlSize(.small)
                                // Not while something is on its way there: only what you saw goes.
                                .disabled(!model.trashingDisk.isEmpty)
                        }
                    }
                    ForEach(model.diskActionFailures, id: \.self) { Text($0).font(.caption).foregroundStyle(Color.warning) }
                    if !report.fullDiskAccess {
                        HStack(spacing: 10) {
                            Label("With Full Disk Access, MacSync also sees iPhone backups, Mail and Messages attachments and apps' own folders.",
                                  systemImage: "lock.shield").font(.caption).foregroundStyle(.secondary)
                            Spacer(minLength: 6)
                            Button("Open Settings") { model.openFullDiskAccessSettings() }.glassButton().controlSize(.small)
                        }
                    }
                    if report.filesStoppedEarly == true {
                        Label("Your folders have so many files that the look for big files and duplicates stopped after two minutes.",
                              systemImage: "clock").font(.caption).foregroundStyle(.secondary)
                    }
                    ForEach(CleanupKind.allCases) { kind in
                        // The Trash has its own line above. Only what can be freed: from here, or with a
                        // button to the place that can. Space nobody can free (purgeable) isn't listed.
                        let items = report.items(kind).filter { $0.id != "trash" && ($0.removable || $0.action != nil) }
                        if !items.isEmpty {
                            DiskKindGroup(kind: kind, items: items, model: model, confirmEmpty: $confirmEmpty)
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                .insetGroup()
                        }
                    }
                } else if model.scanningDisk {
                    HStack(spacing: 8) { ProgressView().controlSize(.small); Text(model.diskProgress ?? "Looking…").font(.callout) }
                } else {
                    Text("Press Scan Again to see what takes space on this Mac.").font(.callout).foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .glassPanel()
        .confirmationDialog("Move \(model.selectedDiskItems.count) item\(model.selectedDiskItems.count == 1 ? "" : "s") to the Trash?",
                            isPresented: $confirm) {
            Button("Move to Trash", role: .destructive) { model.moveToTrash(model.selectedDiskItems) }
        } message: {
            Text("You can put them back from the Trash. The space comes back when you empty it. Anything whose app is open waits until you quit it.")
        }
        .confirmationDialog("Empty the Trash?", isPresented: $confirmEmpty) {
            Button("Empty Trash", role: .destructive) {
                if let trash = model.cleanupReport?.items.first(where: { $0.id == "trash" }) { model.perform(.emptyTrash, on: trash) }
            }
        } message: {
            Text("Everything in the Trash is deleted for good, \(DiskCleaner.format(model.cleanupReport?.items.first { $0.id == "trash" }?.bytes ?? 0)). You can't put it back.")
        }
    }

    private func subtitle(_ report: CleanupReport?) -> String {
        if model.scanningDisk || !model.trashingDisk.isEmpty { return model.diskProgress ?? "Looking at what takes space…" }
        guard let report else { return "Caches, developer files, leftovers of deleted apps, big files, duplicates and System Data" }
        var parts: [String] = []
        if let free = report.volumeFree, let total = report.volumeTotal {
            parts.append("\(DiskCleaner.format(free)) free of \(DiskCleaner.format(total))")
        }
        let freeable = model.freeableDiskBytes
        parts.append(freeable == 0 ? "Nothing to free up" : "Up to \(DiskCleaner.format(freeable)) to free")
        parts.append(Date().timeIntervalSince(report.scannedAt) < 60 ? "scanned just now" : "scanned \(report.scannedAt.formatted(.relative(presentation: .named)))")
        return parts.joined(separator: " · ")
    }
}

/// The disk as one bar: used, what you ticked, free.
private struct DiskBar: View {
    let report: CleanupReport
    let chosen: Int64
    var measuring = false

    var body: some View {
        if let total = report.volumeTotal, let free = report.volumeFree, total > 0 {
            let used = max(0, total - free)
            // What fills the disk, by kind, scaled to what macOS says is used (APFS shares blocks,
            // so the pieces are a little off its count; the bar never shows more than is used).
            let pieces = scaled(report.use ?? [], to: used)
            VStack(alignment: .leading, spacing: 6) {
                GeometryReader { geo in
                    let width = geo.size.width
                    HStack(spacing: 1) {
                        if pieces.isEmpty {
                            Rectangle().fill(Color.accentColor.opacity(0.75))
                                .frame(width: max(4, width * CGFloat(Double(used) / Double(total))))
                        } else {
                            ForEach(pieces) { piece in
                                Rectangle().fill(Self.color(piece.kind))
                                    .frame(width: max(2, width * CGFloat(Double(piece.bytes) / Double(total)) - 1))
                                    .help("\(piece.kind.title), \(DiskCleaner.format(piece.bytes)): \(piece.kind.detail)")
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(width: width, alignment: .leading)
                    .background(Color.secondary.opacity(0.15))
                    .clipShape(Capsule())
                }
                .frame(height: 12)
                if measuring {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.mini)
                        Text(pieces.isEmpty ? "Adding up what fills the disk…" : "Adding it up again…")
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
                if pieces.isEmpty {
                    HStack(spacing: 12) {
                        legend(.accentColor, "Used", used)
                        if chosen > 0 { legend(.green, "Ticked", chosen) }
                        legend(Color.secondary.opacity(0.4), "Free", free)
                    }
                    .font(.caption).foregroundStyle(.secondary)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12, alignment: .leading)], alignment: .leading, spacing: 4) {
                        // Biggest first, so what fills the disk most reads first.
                        ForEach(pieces.sorted { $0.bytes > $1.bytes }) { piece in
                            legend(Self.color(piece.kind), piece.kind.title, piece.bytes).help(piece.kind.detail)
                        }
                        legend(Color.secondary.opacity(0.3), "Free", free)
                    }
                    .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    /// The bar keeps a fixed order, so a colour stays in the same place from one scan to the next.
    private func scaled(_ use: [DiskUse], to used: Int64) -> [DiskUse] {
        let sum = use.reduce(Int64(0)) { $0 + $1.bytes }
        guard sum > 0, used > 0 else { return [] }
        let factor = sum > used ? Double(used) / Double(sum) : 1
        return use.map { DiskUse(kind: $0.kind, bytes: Int64(Double($0.bytes) * factor)) }.filter { $0.bytes > 0 }
    }

    static func color(_ kind: DiskUse.Kind) -> Color {
        switch kind {
        case .apps: return .blue
        case .documents: return .orange
        case .code: return .green
        case .photos: return .yellow
        case .media: return .pink
        case .iCloud: return .cyan
        case .mail: return .indigo
        case .appData: return .brown
        case .developer: return .purple
        case .caches: return .mint
        case .temporary: return Color(red: 0.62, green: 0.12, blue: 0.16)
        case .otherFiles: return Color(red: 0.85, green: 0.65, blue: 0.45)
        case .macOS: return Color(white: 0.55)
        case .systemData: return Color(white: 0.72)
        }
    }

    private func legend(_ color: Color, _ title: String, _ bytes: Int64) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title).foregroundStyle(.primary)
            Text(DiskCleaner.format(bytes)).monospacedDigit()
        }
        .lineLimit(1)
    }
}

/// One kind of thing (caches, leftovers…): a line you can tick all at once, and its items.
private struct DiskKindGroup: View {
    let kind: CleanupKind
    let items: [CleanupItem]
    @ObservedObject var model: AppModel
    @Binding var confirmEmpty: Bool
    @State private var showAll = false
    private var open: Binding<Bool> {
        Binding(get: { UserDefaults.standard.bool(forKey: "review.disk.\(kind.rawValue).open") },
                set: { UserDefaults.standard.set($0, forKey: "review.disk.\(kind.rawValue).open"); model.objectWillChange.send() })
    }

    var body: some View {
        let removable = items.filter(\.removable)
        let ticked = removable.filter { model.diskSelection.contains($0.id) }
        // Only what can go, with each item's age choice: rows MacSync can't move (shown only so
        // you know what takes space) never count toward a total.
        let bytes = removable.reduce(Int64(0)) { $0 + $1.limited(to: model.diskAge($1)).bytes }
        let shownOnly = items.count - removable.count
        let waitingFor = Set(removable.compactMap { model.diskWaitingApp($0) }).sorted()
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                if removable.isEmpty {
                    Color.clear.frame(width: 18)
                } else {
                    Button {
                        let ids = removable.map(\.id)
                        if ticked.count == removable.count { model.diskSelection.subtract(ids) } else { model.diskSelection.formUnion(ids) }
                    } label: {
                        Image(systemName: ticked.isEmpty ? "square" : ticked.count == removable.count ? "checkmark.square.fill" : "minus.square.fill")
                            .font(.system(size: 15)).foregroundStyle(ticked.isEmpty ? Color.secondary : Color.accentColor)
                    }
                    .buttonStyle(.plain)
                    .help(ticked.count == removable.count ? "Untick all of these" : "Tick all of these")
                    .accessibilityLabel("Tick all \(kind.title)")
                }
                Button { withAnimation(.easeInOut(duration: 0.2)) { open.wrappedValue.toggle() } } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                            .rotationEffect(.degrees(open.wrappedValue ? 90 : 0)).frame(width: 10)
                        Image(systemName: kind.symbol).font(.system(size: 13)).foregroundStyle(.secondary)
                            .frame(width: 18)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(kind.title).font(.body.weight(.semibold))
                            Text(kind.explanation).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                        Spacer(minLength: 8)
                        VStack(alignment: .trailing, spacing: 1) {
                            if bytes > 0 { Text(DiskCleaner.format(bytes)).font(.body.monospacedDigit().weight(.medium)) }
                            Text(removable.isEmpty ? "Can't be moved from here"
                                 : waitingFor.isEmpty ? "\(removable.count) to move" + (shownOnly > 0 ? " · \(shownOnly) elsewhere" : "")
                                 : "Waits for \(waitingFor.joined(separator: ", ")) to quit")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 4)
            if open.wrappedValue {
                let shown = showAll ? items : Array(items.prefix(40))
                let canMove = shown.filter(\.removable), onlyShown = shown.filter { !$0.removable }
                ForEach(canMove) { DiskItemRow(item: $0, model: model, confirmEmpty: $confirmEmpty) }
                if !onlyShown.isEmpty {
                    Text("MacSync can't move these to the Trash itself. Each button opens the place where you can free it.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        .padding(.leading, 28).padding(.top, 12).padding(.bottom, 2)
                    ForEach(onlyShown) { DiskItemRow(item: $0, model: model, confirmEmpty: $confirmEmpty) }
                }
                if items.count > shown.count {
                    Button("Show \(items.count - shown.count) more") { showAll = true }.buttonStyle(.link).font(.caption).padding(.leading, 64)
                }
            }
        }
    }
}

private struct DiskItemRow: View {
    let item: CleanupItem
    @ObservedObject var model: AppModel
    @Binding var confirmEmpty: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if item.removable {
                Toggle("", isOn: Binding(get: { model.diskSelection.contains(item.id) },
                                         set: { on in if on { model.diskSelection.insert(item.id) } else { model.diskSelection.remove(item.id) } }))
                    .toggleStyle(.checkbox).labelsHidden()
                    .accessibilityLabel("Move \(item.name) to the Trash")
            } else {
                Image(systemName: "info.circle").foregroundStyle(.secondary).frame(width: 16)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.name).font(.callout.weight(.medium)).lineLimit(1).truncationMode(.middle)
                    if let app = model.diskWaitingApp(item) {
                        Label("Waits for \(app) to quit", systemImage: "clock").font(.caption).foregroundStyle(.secondary)
                            .help("\(app) is open, so this waits. MacSync moves it to the Trash as soon as you quit \(app).")
                        if model.quittingForDisk.isEmpty {
                            Button("Quit \(app) and Move") { model.quitAndMove(item) }
                                .buttonStyle(.link).font(.caption)
                                .disabled(!model.trashingDisk.isEmpty)
                                .help("Quits \(app), moves this to the Trash, and opens \(app) again")
                        } else {
                            ProgressView().controlSize(.mini)
                            Text(model.diskProgress ?? "Quitting \(app)…").font(.caption).foregroundStyle(.secondary)
                        }
                    } else if item.safety == .review {
                        Text("Check first").font(.caption).foregroundStyle(Color.warning)
                            .help("Make sure you don't need it before you tick it")
                    }
                    if item.inICloud == true {
                        Image(systemName: "icloud").font(.caption).foregroundStyle(.secondary).help("In iCloud Drive: it goes from every device")
                    }
                }
                Text(item.detail).font(.caption).foregroundStyle(.secondary).lineLimit(2).help(item.detail)
            }
            Spacer(minLength: 8)
            if model.trashingDisk.contains(item.id) {
                ProgressView().controlSize(.small)
            } else if item.parts != nil {
                let age = model.diskAge(item)
                let part = item.limited(to: age)
                VStack(alignment: .trailing, spacing: 3) {
                    // "of 2.33 GB" says what the rest is, so a small or zero part doesn't look like a mistake.
                    Text(part.bytes == 0 ? "None, of \(DiskCleaner.format(item.bytes))"
                         : age == .all ? DiskCleaner.format(part.bytes) : "\(DiskCleaner.format(part.bytes)) of \(DiskCleaner.format(item.bytes))")
                        .font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                        .help(age == .all ? "All of it" : "\(DiskCleaner.format(part.bytes)) of \(DiskCleaner.format(item.bytes)) is \(age.title.lowercased())")
                    Picker("", selection: Binding(get: { age }, set: { model.diskAges[item.id] = $0 })) {
                        ForEach(CleanupAge.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden().pickerStyle(.menu).controlSize(.small).fixedSize()
                    .accessibilityLabel("Which \(item.name) to remove")
                }
                Button { model.revealInFinder(item) } label: { Image(systemName: "magnifyingglass") }
                    .buttonStyle(.borderless).help("Show in Finder")
            } else {
                if item.bytes > 0 { Text(DiskCleaner.format(item.bytes)).font(.callout.monospacedDigit()).foregroundStyle(.secondary) }
                if let action = item.action {
                    Button(action.title) {
                        if action == .emptyTrash { model.noteTrashForEmptying(); confirmEmpty = true } else { model.perform(action, on: item) }
                    }
                    .buttonStyle(.link)
                    .disabled(action == .emptyTrash || action == .removeOldSimulators ? !model.trashingDisk.isEmpty : model.trashingDisk.contains(item.id))
                }
                if !item.paths.isEmpty {
                    Button { model.revealInFinder(item) } label: { Image(systemName: "magnifyingglass") }
                        .buttonStyle(.borderless).help("Show in Finder")
                        .accessibilityLabel("Show \(item.name) in Finder")
                }
            }
        }
        .padding(.leading, 28).padding(.vertical, 7)
        .overlay(alignment: .top) { Divider().padding(.leading, 28) }
    }
}

/// The menu's line about the disk: how much can be freed, or what's happening.
struct DiskMenuRow: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "internaldrive").font(.system(size: 16)).foregroundStyle(.secondary).frame(width: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.body).lineLimit(1)
                if let detail { Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1) }
            }
            Spacer(minLength: 6)
            if model.scanningDisk || !model.trashingDisk.isEmpty { ProgressView().controlSize(.small) }
            else if model.freeableDiskBytes > 0 {
                Button("Free Up") { open() }.buttonStyle(.borderless).font(.caption.weight(.semibold)).foregroundStyle(Color.accentColor)
            } else {
                Button { model.scanDisk() } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.borderless).help("Look at what takes space. Changes nothing.")
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .contentShape(Rectangle())
        .onTapGesture { open() }
    }

    private func open() {
        model.showDisk = true
        ReviewWindow.shared.show(model: model)
    }

    private var title: String {
        if !model.trashingDisk.isEmpty { return "Moving to the Trash…" }
        if model.scanningDisk { return "Looking at what takes space…" }
        guard let report = model.cleanupReport else { return "See what takes space" }
        let freeable = model.freeableDiskBytes
        _ = report
        return freeable > 0 ? "\(DiskCleaner.format(freeable)) you can free up" : "Nothing to free up"
    }

    private var detail: String? {
        guard !model.scanningDisk, model.trashingDisk.isEmpty, let report = model.cleanupReport else { return nil }
        var parts: [String] = []
        if let free = report.volumeFree { parts.append("\(DiskCleaner.format(free)) free") }
        if report.safeBytes > 0 { parts.append("\(DiskCleaner.format(report.safeBytes)) safe to remove") }
        return parts.joined(separator: " · ")
    }
}
