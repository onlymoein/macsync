import AppKit
import MacSyncCore
import SwiftUI
#if canImport(FoundationModels)
import FoundationModels
#endif

/// What's waiting on this Mac, counted once for the Summary page and its one button.
struct SyncFacts: Equatable {
    var macs: [String] = []
    var appsToGet = 0
    var dockChanges = 0
    var settingsChanges = 0
    var filesWaiting = 0
    var updates = 0
    var freeable: Int64 = 0
    var safeToFree: Int64 = 0
    var behind: [String] = []

    @MainActor init(model: AppModel) {
        let overview = model.overview
        macs = overview?.machines.map(\.name) ?? []
        appsToGet = installable(model).count
        if let plan = overview?.dockPlan { dockChanges = plan.added.count + plan.removed.count }
        settingsChanges = overview?.settingsPlan?.changes.count ?? 0
        filesWaiting = (overview?.wantedFiles.count ?? 0) + (overview?.wantedExtras.count ?? 0)
        updates = model.upgradeReport?.outdated?.count ?? 0
        freeable = model.cleanupReport?.reclaimable ?? 0
        safeToFree = model.cleanupReport?.safeBytes ?? 0
        behind = overview?.machines.filter(\.isOutdated).map(\.name) ?? []
    }

    var nothingWaiting: Bool { appsToGet + dockChanges + settingsChanges + filesWaiting + updates == 0 }

    /// The facts as plain lines: what the summary is written from, and the summary when there's no model.
    var lines: [String] {
        var out: [String] = []
        if macs.count > 1 { out.append("\(macs.count) Macs sync: \(macs.joined(separator: ", ")).") }
        else { out.append("Only this Mac is saved so far.") }
        if appsToGet > 0 { out.append("\(appsToGet) app\(appsToGet == 1 ? "" : "s") from your other Macs can be installed here.") }
        if dockChanges > 0 { out.append("The Dock has \(dockChanges) change\(dockChanges == 1 ? "" : "s") from another Mac.") }
        if settingsChanges > 0 { out.append("\(settingsChanges) setting\(settingsChanges == 1 ? "" : "s") differ from your other Macs.") }
        if filesWaiting > 0 { out.append("\(filesWaiting) config file\(filesWaiting == 1 ? "" : "s") or login item\(filesWaiting == 1 ? "" : "s") are waiting.") }
        if updates > 0 { out.append("\(updates) app\(updates == 1 ? "" : "s") or tool\(updates == 1 ? "" : "s") have updates.") }
        if safeToFree > 0 { out.append("\(DiskCleaner.format(safeToFree)) of caches and developer files can be freed.") }
        if !behind.isEmpty { out.append("\(behind.joined(separator: ", ")) need\(behind.count == 1 ? "s" : "") a MacSync update.") }
        if nothingWaiting { out.append("Nothing is waiting: this Mac matches your other Macs.") }
        return out
    }
}

/// Apps from the other Macs that one click can install here.
@MainActor func installable(_ model: AppModel) -> [MissingApp] {
    let skipped = Set(model.overview?.skippedApps ?? [])
    return (model.overview?.wantedApps ?? []).filter {
        !$0.fromMachines.isEmpty && $0.canInstall && !skipped.contains($0.app.token)
            && model.gotten[$0.app.token] == nil && !model.getting.contains($0.app.token)
    }
}

/// The first page: a short summary, written on this Mac by Apple Intelligence when it's on, and one
/// button that syncs everything that's waiting.
struct SummaryPage: View {
    @ObservedObject var model: AppModel
    @Binding var page: ReviewPage
    @State private var summary: String?
    @State private var writtenFor: SyncFacts?
    @State private var byAI = false

    var body: some View {
        let facts = SyncFacts(model: model)
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: byAI ? "apple.intelligence" : "text.alignleft").foregroundStyle(byAI ? Color.purple : .secondary)
                    Text(byAI ? "Summary by Apple Intelligence" : "Summary").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                }
                if let summary {
                    Text(summary).font(.title3).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                } else {
                    HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Writing a summary…").foregroundStyle(.secondary) }
                }
                HStack(spacing: 10) {
                    Button { syncEverything(facts) } label: {
                        Label(model.isApplying || model.isSyncing ? "Syncing…" : "Sync Everything", systemImage: "arrow.triangle.2.circlepath")
                            .padding(.horizontal, 6)
                    }
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .disabled(model.isApplying || model.isSyncing)
                    .help(everythingHelp(facts))
                    Text(everythingHelp(facts)).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 4)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassPanel()

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                tile(.apps, facts.appsToGet == 0 ? "None to get" : "\(facts.appsToGet) to get")
                tile(.dock, facts.dockChanges == 0 ? "Matches" : "\(facts.dockChanges) change\(facts.dockChanges == 1 ? "" : "s")")
                tile(.settings, facts.settingsChanges == 0 ? "Matches" : "\(facts.settingsChanges) to change")
                tile(.files, facts.filesWaiting == 0 ? "Matches" : "\(facts.filesWaiting) waiting")
                tile(.updates, facts.updates == 0 ? "Up to date" : "\(facts.updates) to update")
                tile(.disk, facts.freeable == 0 ? "Scan to see" : "\(DiskCleaner.format(facts.freeable)) to free")
            }
        }
        .task(id: facts) { await write(facts) }
    }

    private func tile(_ target: ReviewPage, _ value: String) -> some View {
        Button { page = target } label: {
            HStack(spacing: 10) {
                target.tile(size: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(target.title).font(.callout.weight(.medium)).foregroundStyle(.primary).lineLimit(1)
                    Text(value).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.tertiary)
            }
            // Every tile the same size, whatever its words.
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 56, maxHeight: 56)
            .contentShape(Rectangle())
            .glassPanel()
        }
        .buttonStyle(.plain)
    }

    private func everythingHelp(_ facts: SyncFacts) -> String {
        var parts: [String] = []
        if model.canApply { parts.append("applies the Dock, settings and files") }
        if facts.appsToGet > 0 { parts.append("installs \(facts.appsToGet) app\(facts.appsToGet == 1 ? "" : "s")") }
        if facts.updates > 0 { parts.append("updates \(facts.updates)") }
        let what = parts.isEmpty ? "Saves this Mac and checks your other Macs" : "Saves this Mac, " + parts.joined(separator: ", ")
        return what + ". A restore point is saved first. Free Up Space is never included."
    }

    /// One click: save and check, apply what's waiting, install the apps and run the updates.
    private func syncEverything(_ facts: SyncFacts) {
        let apps = installable(model)
        if model.canApply { model.apply() } else { model.syncNow() }
        if !apps.isEmpty { model.get(apps) }
        if facts.updates > 0 { model.upgradeAll() }
    }

    private func write(_ facts: SyncFacts) async {
        if writtenFor == facts, summary != nil { return }
        writtenFor = facts
        let plain = facts.lines.joined(separator: " ")
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *), case .available = SystemLanguageModel.default.availability {
            summary = nil
            do {
                let session = LanguageModelSession(instructions: """
                    You write a short, friendly status summary for MacSync, an app that keeps several Macs set up the same way. \
                    Use only the facts given. Two or three plain sentences, no lists, no headings, no emoji. \
                    Say what's waiting first, then anything worth knowing. If nothing is waiting, say so briefly.
                    """)
                let response = try await session.respond(to: "Facts:\n" + facts.lines.map { "- " + $0 }.joined(separator: "\n"))
                guard writtenFor == facts else { return }
                summary = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
                byAI = true
                return
            } catch {
                // Falls through to the plain summary.
            }
        }
        #endif
        summary = plain
        byAI = false
    }
}

/// The top of the sidebar, like the Apple Account row in System Settings: this Mac, and MacSync's preferences.
struct PreferencesRow: View {
    /// This Mac in the synced list, for its colour; its name before the first sync.
    var thisMac: MachineSummary?
    var all: [MachineSummary] = []
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: MachineSummary.symbol(for: thisMac?.name ?? Host.current().localizedName ?? ""))
                .resizable().scaledToFit().fontWeight(.medium)
                .foregroundStyle(.white)
                .padding(9)
                .frame(width: 36, height: 36)
                .background((thisMac?.color(among: all) ?? .blue).gradient, in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(thisMac?.name ?? Host.current().localizedName ?? "This Mac").font(.headline).lineLimit(1)
                Text("MacSync Preferences").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

/// MacSync's own preferences, as a grouped form like System Settings.
struct PreferencesPage: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            group("Sync") {
                SwitchRow("Sync automatically", isOn: $model.autoSync)
                Divider()
                SwitchRow("Apply Dock changes when I open the lid", isOn: $model.autoApplyDock)
            }
            group("Updates") {
                SwitchRow("Update apps and tools automatically", isOn: $model.autoUpgrade)
                Divider()
                SwitchRow("Update MacSync automatically", isOn: $model.autoUpdate)
                Divider()
                HStack {
                    Text("MacSync versions")
                    Spacer()
                    Picker("MacSync versions", selection: $model.updateChannel) {
                        ForEach(UpdateChannel.allCases) { Text($0.menuTitle).tag($0) }
                    }
                    .labelsHidden().fixedSize()
                }
            }
            group("MacSync \(MacSyncEnvironment.appVersion)") {
                SwitchRow("Open at login", isOn: Binding(get: { model.openAtLogin }, set: { model.setOpenAtLogin($0) }))
                Divider()
                SwitchRow("Count this install anonymously", isOn: $model.countInstall)
                    .help("A random number shared by your Macs, once a day, so there's a count of installs. Nothing about you or your Macs.")
            }
            group("More") {
                HStack {
                    Button("Welcome and Install…") { OnboardingWindow.shared.show(model: model) }
                    Button("Open a Shared Setup…") { model.chooseSharedSetup() }
                    Spacer()
                    Button("Buy Me a Coffee…") { NSWorkspace.shared.open(URL(string: "https://buymeacoffee.com/onlymoein")!) }
                }
            }
        }
    }

    private func group<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).padding(.leading, 4)
            VStack(alignment: .leading, spacing: 10) { content() }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .glassPanel()
        }
    }
}

/// A setting as System Settings shows one: the name on the left, the switch on the right.
private struct SwitchRow: View {
    let title: String
    @Binding var isOn: Bool
    init(_ title: String, isOn: Binding<Bool>) { self.title = title; _isOn = isOn }
    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Toggle(title, isOn: $isOn).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
    }
}

/// Under the preferences, as Family sits under the Apple Account: the Macs, as overlapping circles.
struct MacsRow: View {
    let machines: [MachineSummary]
    /// Every Mac, this one too, so each keeps the same colour on every page.
    let all: [MachineSummary]

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: -7) {
                ForEach(Array(machines.prefix(3).enumerated()), id: \.element.id) { index, mac in
                    Image(systemName: mac.symbol)
                        .resizable().scaledToFit().padding(4)
                        .foregroundStyle(.white)
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(mac.color(among: all).gradient))
                        .overlay(Circle().stroke(Color(nsColor: .windowBackgroundColor), lineWidth: 1.5))
                        .zIndex(Double(3 - index))
                }
                if machines.isEmpty {
                    Image(systemName: "desktopcomputer").resizable().scaledToFit().padding(4).foregroundStyle(.white)
                        .frame(width: 20, height: 20).background(Circle().fill(Color.blue.gradient))
                }
            }
            Text("Your Macs")
            // No count, as Family has none: this Mac is the row above, the circles are the others,
            // and a number next to them read as more Macs than there are.
            Spacer(minLength: 0)
        }
    }
}

/// Every Mac that syncs, this one first: what each runs, when it last saved, and whether it's caught up.
struct MacsPage: View {
    @ObservedObject var model: AppModel

    var body: some View {
        let machines = (model.overview?.machines ?? []).sorted { ($0.isThisMac ? 0 : 1, $0.name) < ($1.isThisMac ? 0 : 1, $1.name) }
        VStack(alignment: .leading, spacing: 22) {
            VStack(spacing: 0) {
                ForEach(Array(machines.enumerated()), id: \.element.id) { index, mac in
                    row(mac)
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        .overlay(alignment: .top) { if index > 0 { Divider().padding(.leading, 60) } }
                }
                if machines.isEmpty {
                    Text("No Macs saved yet. Press Sync Now to save this one.").foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(14)
                }
            }
            .glassPanel()

            VStack(alignment: .leading, spacing: 8) {
                Text("Add a Mac").font(.headline).padding(.leading, 2)
                HStack(spacing: 12) {
                    Text("Install MacSync on another Mac and choose the same sync folder. It joins this list after its first sync.")
                        .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Button("Welcome and Install…") { OnboardingWindow.shared.show(model: model) }
                }
                .padding(14)
                .glassPanel()
            }
        }
    }

    private func row(_ mac: MachineSummary) -> some View {
        HStack(spacing: 12) {
            SettingsTile(symbol: mac.symbol, color: mac.color(among: model.overview?.machines ?? []), size: 34)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(mac.name).font(.body.weight(.medium)).lineLimit(1)
                    if mac.isThisMac {
                        Text("This Mac").font(.caption2.weight(.medium)).foregroundStyle(.secondary)
                            .padding(.horizontal, 5).padding(.vertical, 1)
                            .background(Capsule().fill(Color.primary.opacity(0.08)))
                    }
                }
                Text(details(mac)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                if mac.isOutdated {
                    Text("Has MacSync \(mac.appVersion). Update it on that Mac to get the newest features.")
                        .font(.caption).foregroundStyle(Color.warning)
                }
            }
            Spacer(minLength: 8)
            let state = state(mac)
            Text(state.0).font(.callout).foregroundStyle(state.1)
        }
    }

    private func details(_ mac: MachineSummary) -> String {
        var parts = ["Saved " + mac.savedAt.formatted(.relative(presentation: .named))]
        // Stored as "Version 27.3 (Build 26C5056a)": the number is what people know.
        if let range = mac.osVersion.range(of: #"\d+(\.\d+)+"#, options: .regularExpression) { parts.append("macOS " + mac.osVersion[range]) }
        if !mac.appVersion.isEmpty { parts.append("MacSync " + mac.appVersion) }
        parts.append("\(mac.appCount) apps")
        return parts.joined(separator: " · ")
    }

    private func state(_ mac: MachineSummary) -> (String, Color) {
        if mac.isLayoutSource { return ("Newest", .secondary) }
        return mac.dockMatchesSource ? ("In sync", .green) : ("Behind", Color.warning)
    }
}
