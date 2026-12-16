import MacSyncCore
import SwiftUI

// MARK: - Colors

extension Color {
    /// A section box: white in light mode, a step lighter than the window in dark mode.
    static let panel = Color(nsColor: NSColor(name: "MacSyncPanel") { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(white: 1, alpha: 0.06)
            : NSColor(white: 0, alpha: 0.04)
    })
    /// Orange that stays readable on glass: deep amber in light mode, soft amber in dark mode.
    static let warning = Color(nsColor: NSColor(name: "MacSyncWarning") { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(red: 1.0, green: 0.72, blue: 0.30, alpha: 1)
            : NSColor(red: 0.62, green: 0.30, blue: 0.0, alpha: 1)
    })
}

// MARK: - Glass

extension View {
    /// A section's box, as in System Settings: white on the grey window (a lighter grey in dark mode),
    /// with a hairline edge. Glass belongs to floating bars, not content.
    func glassPanel(cornerRadius: CGFloat = 12) -> some View {
        self.background(Color.panel, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    /// A group inside a section's box: a faint grey inset, so groups read as separate.
    func insetGroup(cornerRadius: CGFloat = 10) -> some View {
        self.background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    /// Liquid Glass for what floats over the content (the Apply bar), frosted material before macOS 26.
    @ViewBuilder func floatingGlass(cornerRadius: CGFloat = 18) -> some View {
        if #available(macOS 26.0, *) {
            // Glass behind the content, not around it, so colours (badges, status icons) keep their colour.
            self.background { Color.clear.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius)) }
        } else {
            self.background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).strokeBorder(.white.opacity(0.12)))
        }
    }

    @ViewBuilder func primaryGlassButton() -> some View {
        if #available(macOS 26.0, *), !offscreenPictures { self.buttonStyle(.glassProminent) } else { self.buttonStyle(.borderedProminent) }
    }

    @ViewBuilder func glassButton() -> some View {
        if #available(macOS 26.0, *), !offscreenPictures { self.buttonStyle(.glass) } else { self.buttonStyle(.bordered) }
    }
}

/// Test builds drawing the website's pictures offscreen: glass buttons don't draw there, and take the
/// text beside them with them, so those pictures use the plain buttons.
#if UIPROBE
private let offscreenPictures = ProcessInfo.processInfo.environment["MACSYNC_UI_PROBE_SECTIONS"] != nil
#else
private let offscreenPictures = false
#endif

/// A soft brand-coloured wash behind the glass, so the panels have something to refract.
private struct Backdrop: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Color(nsColor: .windowBackgroundColor).ignoresSafeArea()
    }
}

// MARK: - Window

/// A page of the sync window, listed in its sidebar like System Settings' panes.
enum ReviewPage: String, CaseIterable, Identifiable, Hashable {
    case summary, preferences, macs, dock, apps, creative, ai, settings, files, updates, signIn, disk, history
    var id: String { rawValue }

    var title: String {
        switch self {
        case .summary: return "Summary"
        case .preferences: return "MacSync Preferences"
        case .macs: return "Your Macs"
        case .dock: return "Dock"
        case .apps: return "Apps"
        case .creative: return "Creative Apps"
        case .ai: return "AI"
        case .settings: return "Settings"
        case .files: return "Config Files"
        case .updates: return "App Updates"
        case .signIn: return "Login and Sign-In"
        case .disk: return "Free Up Space"
        case .history: return "History"
        }
    }

    var symbol: String {
        switch self {
        case .summary: return "house.fill"
        case .preferences: return "slider.horizontal.3"
        case .macs: return "desktopcomputer"
        case .dock: return "menubar.dock.rectangle"
        case .apps: return "square.grid.2x2.fill"
        case .creative: return "paintbrush.pointed.fill"
        case .ai: return "sparkles"
        case .settings: return "gearshape.fill"
        case .files: return "doc.text.fill"
        case .updates: return "arrow.down.to.line"
        case .signIn: return "person.fill"
        case .disk: return "internaldrive.fill"
        case .history: return "clock.fill"
        }
    }

    /// The tile's colour, as System Settings colours its panes.
    var color: Color {
        switch self {
        case .summary: return .purple
        case .preferences: return .gray
        case .macs: return .blue
        case .dock: return .blue
        case .apps: return .indigo
        case .creative: return .pink
        case .ai: return .purple
        case .settings: return .gray
        case .files: return .teal
        case .updates: return .blue
        case .signIn: return .green
        case .disk: return .gray
        case .history: return .orange
        }
    }

    /// One line under the page's title saying what it's for.
    var summary: String {
        switch self {
        case .summary: return "What's waiting on this Mac, and one click to sync it all."
        case .preferences: return "How and when MacSync syncs and updates."
        case .macs: return "The Macs that keep the same setup, and how each one is doing."
        case .dock: return "The same apps, in the same order, in every Mac's Dock."
        case .apps: return "Apps and tools your other Macs have, and ones you removed from all of them."
        case .creative: return "ArtCraft and Adobe apps, installed and kept current on every Mac."
        case .ai: return "AI apps, and skills, rules and MCP servers for Claude, Codex and Cursor."
        case .settings: return "Trackpad, keyboard, Finder and more, set the same on every Mac."
        case .files: return "Your shell, Git, editors and developer setup, on every Mac."
        case .signIn: return "Apps that open at login, and the ones to sign in to after a new install."
        case .updates: return "Newer versions of your apps and tools, installed for you on every Mac."
        case .disk: return "What fills this Mac's disk, and what can go to the Trash."
        case .history: return "Every Apply, with the restore point saved before it."
        }
    }

    /// The coloured tile: a white symbol on the page's colour.
    func tile(size: CGFloat) -> some View {
        SettingsTile(symbol: symbol, color: color, size: size)
    }

    /// The sidebar's groups, as System Settings groups its panes. Preferences is the row above them.
    static let groups: [[ReviewPage]] = [[.summary], [.dock, .apps, .creative, .ai], [.settings, .files, .signIn], [.updates], [.disk], [.history]]

    /// Words people might search for, besides the title and its line.
    var keywords: String {
        switch self {
        case .summary: return "overview status sync everything ai apple intelligence"
        case .macs: return "macs computers devices machines family other add laptop macbook"
        case .preferences: return "preferences automatic login updates beta stable channel coffee welcome import"
        case .dock: return "dock icons order layout"
        case .apps: return "homebrew app store install tools cask formula remove"
        case .creative: return "artcraft adobe photoshop illustrator creative cloud"
        case .ai: return "claude codex cursor chatgpt mcp skills rules"
        case .settings: return "trackpad keyboard finder mouse hot corners defaults app settings"
        case .files: return "zsh shell git ssh config dotfiles editor terminal xcode android studio"
        case .signIn: return "login items open at login sign in password"
        case .updates: return "updates upgrade outdated brew homebrew newer version"
        case .disk: return "storage cleanup cache trash mail messages attachments system data space"
        case .history: return "undo restore point changes"
        }
    }

    func matches(_ search: String) -> Bool {
        let words = search.lowercased().split(separator: " ")
        let text = (title + " " + summary + " " + keywords).lowercased()
        return words.allSatisfy { text.contains($0) }
    }
}

struct ReviewView: View {
    @ObservedObject var model: AppModel
    @State private var sharing = false
    @State private var confirmDiskTrash = false
    @AppStorage("review.page") private var page: ReviewPage = .summary
    @State private var search = ""

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detail
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 760, minHeight: 480)
        .toolbar { toolbar }
        .sheet(isPresented: $sharing) { ShareSheet(model: model) }
        .onChange(of: model.requestShare) { wanted in if wanted { sharing = true; model.requestShare = false } }
        .onAppear { jump() }
        .onChange(of: model.showHistory) { _ in jump() }
        .onChange(of: model.showDisk) { _ in jump() }
        .confirmationDialog("Move \(model.selectedDiskItems.count) item\(model.selectedDiskItems.count == 1 ? "" : "s") to the Trash?",
                            isPresented: $confirmDiskTrash) {
            Button("Move to Trash", role: .destructive) { model.moveToTrash(model.selectedDiskItems) }
        } message: {
            Text("What you ticked in Free Up Space, \(DiskCleaner.format(diskBytes)). You can put it back from the Trash, and the space comes back when you empty it. Anything whose app is open waits until you quit it.")
        }
    }

    // MARK: Sidebar

    private var sidebar: some View {
        List(selection: Binding<ReviewPage?>(get: { page }, set: { if let new = $0 { page = new } })) {
            if search.isEmpty || ReviewPage.preferences.matches(search) {
                PreferencesRow(thisMac: model.overview?.machines.first(where: \.isThisMac), all: model.overview?.machines ?? []).tag(ReviewPage.preferences)
            }
            // Like Family under the Apple Account: the other Macs, one row.
            if search.isEmpty || ReviewPage.macs.matches(search) {
                MacsRow(machines: (model.overview?.machines ?? []).filter { !$0.isThisMac }, all: model.overview?.machines ?? []).tag(ReviewPage.macs)
            }
            ForEach(Array(ReviewPage.groups.enumerated()), id: \.offset) { _, all in
                let group = search.isEmpty ? all : all.filter { $0.matches(search) }
                if !group.isEmpty { Section {
                    ForEach(group) { item in
                        Label { Text(item.title) } icon: { item.tile(size: 20) }
                            .badge(count(item))
                            .tag(item)
                    }
                } }
            }
        }
        .listStyle(.sidebar)
        .searchable(text: $search, placement: .sidebar, prompt: "Search")
        .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 260)
        // What's happening, under the list, as Mail shows its activity.
        .safeAreaInset(edge: .bottom) { status.padding(12) }
    }

    /// How many things on a page wait for Apply, shown as the sidebar's badge.
    private func count(_ item: ReviewPage) -> Int {
        let overview = model.overview
        switch item {
        case .dock:
            guard let plan = overview?.dockPlan else { return 0 }
            return plan.added.count + plan.removed.count
        case .apps:
            let wanted = (overview?.wantedApps ?? []).filter { model.gotten[$0.app.token] == nil }
            return wanted.filter { !AppSuite.contains($0) }.count
        case .creative:
            let skipped = Set(overview?.skippedApps ?? [])
            return model.craftApps.filter { $0.availableOnMac && !$0.isInstalled && !skipped.contains($0.skipToken) && !model.craftBusy.contains($0.id) }.count
        case .settings: return overview?.settingsPlan?.changes.count ?? 0
        case .disk: return model.selectedDiskItems.count
        default: return 0
        }
    }

    @ViewBuilder private var status: some View {
        Group {
            if let job = model.activeWork {
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView(value: Double(min(job.done, job.total)), total: Double(max(job.total, 1))).progressViewStyle(.linear)
                    TimelineView(.periodic(from: .now, by: 5)) { time in
                        Text(job.line(at: time.date)).lineLimit(2).truncationMode(.middle)
                    }
                }
            } else if model.isBusy {
                // No count to fill against (a sync, a check, an apply): the bar keeps moving.
                VStack(alignment: .leading, spacing: 4) {
                    ProgressView().progressViewStyle(.linear)
                    Text(model.busyLine ?? "Working…").lineLimit(2).truncationMode(.middle)
                }
            } else if let error = model.actionError ?? model.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(Color.warning).lineLimit(3)
            } else if let message = model.undoMessage {
                Text(message).lineLimit(3)
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Detail

    private var detail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                pageHeader
                if let report = model.lastReport { ResultPanel(report: report, model: model) }
                if model.overview == nil, ![.disk, .history, .preferences].contains(page) {
                    HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Looking at your Macs…").foregroundStyle(.secondary) }
                        .frame(maxWidth: .infinity, minHeight: 120)
                } else {
                    pageContent
                }
            }
            .environment(\.pageTitle, page.title)
            .padding(.horizontal, 24).padding(.top, 8).padding(.bottom, 24)
            .frame(maxWidth: 760, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(page.title)
        // macOS 13 can't put a SwiftUI toolbar in this window, so Apply sits in a bar along the bottom there.
        .safeAreaInset(edge: .bottom) {
            if #unavailable(macOS 14.0) {
                HStack {
                    Spacer()
                    Button("Apply") {
                        if model.canApply { model.apply() }
                        if diskReady { confirmDiskTrash = true }
                    }
                    .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                    .disabled(!model.canApply && !diskReady)
                }
                .padding(12)
                .background(.bar)
            }
        }
    }

    /// The page's own header, as System Settings opens each pane: a big tile, the title and a line.
    private var pageHeader: some View {
        VStack(spacing: 6) {
            page.tile(size: 44).padding(.bottom, 2)
            Text(page.title).font(.title2.weight(.bold))
            Text(page.summary).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(.vertical, 18).padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .glassPanel()
    }

    @ViewBuilder private var pageContent: some View {
        switch page {
        case .summary:
            SummaryPage(model: model, page: $page)
        case .preferences:
            PreferencesPage(model: model)
        case .macs:
            MacsPage(model: model)
        case .dock:
            if let plan = model.overview?.dockPlan ?? model.overview?.dockPreview {
                DockPanel(plan: plan, model: model, matches: model.overview?.dockPlan == nil)
                if !plan.missing.isEmpty { NotInstalledPanel(items: plan.missing, model: model) }
            }
            if let overview = model.overview, !overview.hasPendingChanges, !model.canApply, model.lastReport == nil { allMatch }
        case .apps:
            SharedSetupsPanel(model: model)
            ToRemovePanel(model: model)
            ExtrasRemovedPanel(model: model)
            AppsPanel(kind: .apps, model: model)
            AppsPanel(kind: .appStore, model: model)
            AppsPanel(kind: .tools, model: model)
            ThisMacPanel(kind: .apps, model: model)
            ThisMacPanel(kind: .tools, model: model)
            RemovedEverywherePanel(model: model)
            PackagesPanel(model: model)
        case .creative:
            ArtCraftPanel(model: model)
            AdobePanel(model: model)
        case .ai:
            AIAppsPanel(model: model)
            FilesPanel(area: .ai, model: model)
        case .settings:
            if let plan = model.overview?.settingsPlan { SettingsPanel(plan: plan, model: model) }
            else if model.proEnabled { SettingsMatchPanel(model: model) }
            if model.proEnabled { AppSettingsPanel(model: model) }
        case .files:
            FilesPanel(area: .config, model: model)
            FilesPanel(area: .appData, model: model)
            FilesPanel(area: .dev, model: model)
        case .updates:
            UpdatesPanel(model: model)
        case .signIn:
            LoginItemsPanel(model: model)
            SignInPanel(model: model)
        case .disk:
            DiskPanel(model: model)
        case .history:
            HistoryPanel(model: model)
        }
    }

    private var allMatch: some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.circle").font(.system(size: 34, weight: .light)).foregroundStyle(.green)
            Text("Your Macs match").font(.title3.weight(.semibold))
            Text("Every Mac has the same Dock and apps.").foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 200)
    }

    // MARK: Toolbar

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        // The page's title is in its header, so a flexible space pushes the actions to the trailing edge.
        if #available(macOS 26.0, *) { ToolbarSpacer(.flexible) }
        ToolbarItemGroup(placement: .automatic) {
            Button { model.chooseSharedSetup() } label: { Label("Import", systemImage: "square.and.arrow.down") }
                .help("Open a setup a friend shared with you (a .macsync file)")
            Button { sharing = true } label: { Label("Share", systemImage: "square.and.arrow.up") }
                .help("Share your setup with a friend")
            if model.lastReport?.restorePoint != nil, model.overview?.lastRestorePoint != nil {
                Button { model.undo() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
                    .help("Put back what the last Apply changed")
                    .disabled(model.isApplying)
            }
        }
        // The one prominent action, on the trailing side (Apple: toolbars, Style).
        ToolbarItem(placement: .automatic) {
            Button("Apply") {
                if model.canApply { model.apply() }
                if diskReady { confirmDiskTrash = true }
            }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
            .disabled(!model.canApply && !diskReady)
            .help(applyHelp)
        }
    }

    private var diskBytes: Int64 { model.selectedDiskItems.reduce(Int64(0)) { $0 + $1.bytes } }
    /// Ticked items in Free Up Space that Apply can move to the Trash.
    private var diskReady: Bool { !model.selectedDiskItems.isEmpty && model.trashingDisk.isEmpty && !model.scanningDisk }
    private var applyHelp: String {
        var parts: [String] = []
        if model.canApply { parts.append("Applies the changes on this Mac. A restore point is saved first.") }
        if diskReady { parts.append("Moves \(DiskCleaner.format(diskBytes)) you ticked in Free Up Space to the Trash.") }
        return parts.isEmpty ? "Nothing to apply on this Mac" : parts.joined(separator: " ")
    }

    /// The menu asked for a page: History or Free Up Space.
    private func jump() {
        if model.showHistory {
            page = .history
            UserDefaults.standard.set(true, forKey: "review.history.open")
            model.showHistory = false
        }
        if model.showDisk {
            page = .disk
            UserDefaults.standard.set(true, forKey: "review.disk.open")
            model.showDisk = false
        }
    }
}

// MARK: - Panels

private struct PageTitleKey: EnvironmentKey { static let defaultValue: String? = nil }
extension EnvironmentValues {
    /// The sync window page a panel is on, so a panel of the same name doesn't repeat its title.
    var pageTitle: String? {
        get { self[PageTitleKey.self] }
        set { self[PageTitleKey.self] = newValue }
    }
}

struct PanelHeader<Trailing: View>: View {
    let symbol: String
    let title: String
    let subtitle: String?
    /// A picture used in place of the symbol, drawn white on the blue tile (ArtCraft's logo).
    var mark: NSImage? = nil
    /// When given, the header opens and closes its panel.
    var isExpanded: Binding<Bool>? = nil
    @ViewBuilder let trailing: Trailing
    @Environment(\.pageTitle) private var pageTitle

    var body: some View {
        if title == pageTitle {
            // The page already says what this is: just the line and the controls.
            HStack(alignment: .center, spacing: 12) {
                if let subtitle { Text(subtitle).font(.callout).foregroundStyle(.secondary) }
                Spacer(minLength: 8)
                trailing
            }
            .onAppear { isExpanded?.wrappedValue = true }
        } else {
            full
        }
    }

    private var full: some View {
        HStack(alignment: .center, spacing: 12) {
            if let isExpanded {
                Button { withAnimation(.easeInOut(duration: 0.2)) { isExpanded.wrappedValue.toggle() } } label: {
                    HStack(alignment: .center, spacing: 12) {
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                            .rotationEffect(.degrees(isExpanded.wrappedValue ? 90 : 0))
                            .frame(width: 12)
                        label
                        Spacer(minLength: 8)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(isExpanded.wrappedValue ? "Collapse" : "Expand") \(title)")
            } else {
                label
                Spacer(minLength: 8)
            }
            trailing
        }
    }

    private var label: some View {
        HStack(alignment: .center, spacing: 12) {
            if let mark {
                Image(nsImage: mark).renderingMode(.template).resizable().interpolation(.high).scaledToFit()
                    .foregroundStyle(.white).padding(5)
                    .frame(width: 26, height: 26)
                    .background(Color.blue.gradient, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.headline)
                if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading) }
            }
        }
    }
}

private struct DockPanel: View {
    let plan: DockPlan
    @ObservedObject var model: AppModel
    /// Nothing to change: this Mac's Dock already is the combined one.
    var matches = false

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            // What this page does, and its one switch.
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Keep the Dock the same on every Mac").font(.headline)
                    Text(status).font(.callout).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Toggle("Update Dock", isOn: $model.applyDock).toggleStyle(.switch).labelsHidden()
            }
            .padding(14)
            .glassPanel()

            Group {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Your Dock").font(.headline).padding(.leading, 2)
                    DockStrip(items: plan.targetApps + plan.targetOthers, model: model, added: Set(plan.added.map(\.key)), apps: plan.targetApps)
                    // What you can do here, said plainly next to the Dock it's about.
                    HStack(alignment: .top, spacing: 20) {
                        hint("hand.draw", "Drag an icon", "to change the order on every Mac")
                        hint("xmark.circle", "Click an icon", "to take it out of every Mac's Dock")
                    }
                    .padding(.top, 2)
                }

                if model.dockArrangement != nil || !model.dockRemovals.isEmpty { pending }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Order").font(.headline).padding(.leading, 2)
                    VStack(spacing: 0) {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Follow the order of")
                                Text("Every Mac's Dock keeps this order. Apps another Mac adds go next to their neighbours.")
                                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 8)
                            Menu {
                                Button("Whichever Mac changed last") { model.setDockOrder(nil) }
                                Divider()
                                ForEach(model.overview?.machines ?? []) { mac in
                                    Button(mac.name + (mac.isThisMac ? " (this Mac)" : "")) { model.setDockOrder(mac.id) }
                                }
                            } label: { Text(orderLabel) }
                            .fixedSize()
                        }
                        .padding(.horizontal, 14).padding(.vertical, 10)
                        if let change = plan.tileSizeChange {
                            changeRow("Icon size", change.from.map { String(format: "%g", $0) } ?? "Normal", String(format: "%g", change.to))
                        }
                        if let change = plan.orientationChange {
                            changeRow("Position on screen", (change.from ?? "bottom").capitalized, change.to.capitalized)
                        }
                    }
                    .glassPanel()
                }

                if !plan.removed.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Removed on another Mac").font(.headline).padding(.leading, 2)
                        HStack(spacing: 10) {
                            ForEach(plan.removed) { item in DockIcon(item: item, image: model.icon(for: item), badge: .removed, size: 40) }
                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .glassPanel()
                        Text("These come out of this Dock too when you press Apply.").font(.caption).foregroundStyle(.secondary).padding(.horizontal, 4)
                    }
                }
            }
            .opacity(model.applyDock ? 1 : 0.5)
            .disabled(!model.applyDock)
        }
    }

    private var status: String {
        if !model.applyDock { return "Off. This Mac's Dock stays as it is." }
        if matches && model.dockArrangement == nil && model.dockRemovals.isEmpty { return "Matches your other Macs." }
        return "Changes from \(plan.sourceMachine). Press Apply to use them."
    }

    /// What's been changed here and not applied yet, with the way back.
    private var pending: some View {
        HStack(spacing: 12) {
            Image(systemName: "pencil.circle.fill").font(.title2).foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text([model.dockArrangement != nil ? "New order" : nil,
                      model.dockRemovals.isEmpty ? nil : "\(model.dockRemovals.count) to remove"].compactMap { $0 }.joined(separator: " · "))
                    .font(.body.weight(.medium))
                Text("Press Apply to use this on every Mac. Click a marked icon again to keep it.").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if model.dockArrangement != nil {
                Button("Reset Order") { model.dockArrangement = nil }
            }
        }
        .padding(14)
        .glassPanel()
    }

    private func hint(_ symbol: String, _ action: String, _ result: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: symbol).foregroundStyle(.secondary)
            (Text(action).fontWeight(.medium) + Text(" " + result).foregroundColor(.secondary)).font(.callout)
        }
    }

    private func changeRow(_ title: String, _ from: String, _ to: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
            Spacer(minLength: 8)
            Text(from).foregroundStyle(.secondary)
            Image(systemName: "arrow.right").font(.caption).foregroundStyle(.tertiary)
            Text(to)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .overlay(alignment: .top) { Divider().padding(.leading, 14) }
    }

    private var orderLabel: String {
        guard let id = model.overview?.dockOrderFrom,
              let mac = model.overview?.machines.first(where: { $0.id == id }) else { return "Whichever Mac changed last" }
        return mac.name + (mac.isThisMac ? " (this Mac)" : "")
    }
}

private enum Badge { case added, removed, waiting }

/// One switch for a whole section: on when every item in it is on.
struct AllSwitch: View {
    let onCount: Int
    let total: Int
    let set: (Bool) -> Void

    var body: some View {
        let allOn = onCount == total
        Toggle(isOn: Binding(get: { allOn }, set: { set($0) })) {
            Text(allOn ? "All on" : onCount == 0 ? "All off" : "\(onCount) on").font(.caption).foregroundStyle(.secondary)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .disabled(total == 0)
        .help(allOn ? "Turn all off" : "Turn all on")
        .accessibilityLabel(allOn ? "Turn all off" : "Turn all on")
    }
}

private struct DockStrip: View {
    let items: [DockItem]
    @ObservedObject var model: AppModel
    let added: Set<String>
    /// The apps part of the Dock, which can be dragged into a new order.
    let apps: [DockItem]
    @State private var dragging: String?

    private let columns = [GridItem(.adaptive(minimum: 54, maximum: 54), spacing: 8)]

    private var arrangedApps: [DockItem] {
        guard let order = model.dockArrangement else { return apps }
        let byKey = Dictionary(apps.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        return order.compactMap { byKey[$0] } + apps.filter { !order.contains($0.key) }
    }

    var body: some View {
        let others = items.filter { item in !apps.contains { $0.key == item.key } }
        LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
            ForEach(Array(arrangedApps.enumerated()), id: \.offset) { _, item in
                icon(item)
                    .opacity(dragging == item.key ? 0.3 : 1)
                    .onDrag {
                        dragging = item.key
                        return NSItemProvider(object: item.key as NSString)
                    }
                    .onDrop(of: [.text], delegate: DockDrop(target: item.key, apps: apps, model: model, dragging: $dragging))
            }
            ForEach(Array(others.enumerated()), id: \.offset) { _, item in icon(item) }
        }
        // Looks like the Dock itself: a frosted shelf of big icons.
        .padding(14)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.primary.opacity(0.08)))
        .animation(.easeInOut(duration: 0.15), value: model.dockArrangement)
        // A drag let go anywhere in the strip, or abandoned: no icon stays dimmed.
        .onDrop(of: [.text], isTargeted: nil) { _ in dragging = nil; return true }
        .onHover { inside in if inside, NSEvent.pressedMouseButtons == 0 { dragging = nil } }
    }

    private func icon(_ item: DockItem) -> some View {
        DockStripIcon(item: item, model: model, added: added.contains(item.key))
    }
}

/// One Dock icon in the preview: drag to move it, click it or its × to remove it from every Mac.
private struct DockStripIcon: View {
    let item: DockItem
    @ObservedObject var model: AppModel
    let added: Bool
    @State private var hovering = false

    var body: some View {
        let removing = model.dockRemovals.contains(item.key)
        DockIcon(item: item, image: model.icon(for: item), badge: removing ? .removed : (added ? .added : nil), size: 54)
            .scaleEffect(hovering && !removing ? 1.08 : 1)
            .animation(.easeOut(duration: 0.12), value: hovering)
            .contentShape(Rectangle())
            .simultaneousGesture(TapGesture().onEnded { toggle() })
            .overlay(alignment: .topLeading) {
                if hovering && !removing && item.kind != .spacer {
                    Button(action: toggle) {
                        ZStack {
                            Circle().fill(Color(white: 0.25))
                            Image(systemName: "xmark").font(.system(size: 7, weight: .heavy)).foregroundColor(.white)
                        }
                        .frame(width: 18, height: 18)
                    }
                    .buttonStyle(.plain)
                    .offset(x: -4, y: -4)
                    .help("Remove \(item.label) from the Dock on every Mac")
                }
            }
            .onHover { hovering = $0 }
            .contextMenu {
                if item.kind != .spacer {
                    Button(removing ? "Keep in the Dock" : "Remove from Dock on Every Mac") { toggle() }
                }
            }
            .help(removing ? "\(item.label) will be removed from every Mac's Dock. Click to keep it." : item.label)
    }

    private func toggle() { if item.kind != .spacer { model.toggleDockRemoval(item.key) } }
}

/// Moves the dragged icon in front of the one it's over, as the Dock itself does.
private struct DockDrop: DropDelegate {
    let target: String
    let apps: [DockItem]
    let model: AppModel
    @Binding var dragging: String?

    func dropEntered(info: DropInfo) {
        guard let dragging, dragging != target else { return }
        model.moveDockItem(dragging, before: target, in: apps)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        dragging = nil
        return true
    }
}

private struct IconRow: View {
    let title: String
    let items: [DockItem]
    @ObservedObject var model: AppModel
    let badge: Badge

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Text(title).font(.callout).foregroundStyle(.secondary).frame(width: 190, alignment: .leading)
            HStack(spacing: 6) {
                ForEach(items) { item in DockIcon(item: item, image: model.icon(for: item), badge: badge) }
            }
        }
    }
}

/// Dock items from another Mac whose apps aren't on this one yet: their icon and name, a link to
/// where to get each one, and a switch for the ones this Mac doesn't need (remembered).
struct NotInstalledPanel: View {
    let items: [DockItem]
    @ObservedObject var model: AppModel
    @AppStorage("review.notInstalled.open") private var open = false

    private var needed: Int { items.filter { !model.isSkipped($0) }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PanelHeader(symbol: "arrow.down.app.fill", title: "Dock apps to install",
                        subtitle: "\(needed) of \(items.count) needed · in your other Mac's Dock, missing on this one", isExpanded: $open) {
                AllSwitch(onCount: needed, total: items.count) { on in
                    model.setSkipped(tokens: items.map { model.skipToken(for: $0) }, !on)
                }
            }
            if open {
                Text("Click one to open its download page. Switch off what this Mac doesn't need. Each one joins this Dock once it's installed.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: 2) {
                    ForEach(items) { item in WaitingItem(item: item, model: model) }
                }
            }
        }
        .padding(16)
        .glassPanel()
    }
}

private struct WaitingItem: View {
    let item: DockItem
    @ObservedObject var model: AppModel

    var body: some View {
        let skipped = model.isSkipped(item)
        HStack(spacing: 12) {
            Button { model.openDownloadPage(for: item) } label: {
                HStack(spacing: 12) {
                    Group {
                        if let image = model.icon(for: item) { Image(nsImage: image).resizable().scaledToFit() }
                        else {
                            Image(systemName: "app.fill").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                                .frame(width: 30, height: 30)
                                .background(Color.accentColor.opacity(0.8), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                    }
                    .frame(width: 34, height: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(model.name(for: item)).font(.body.weight(.medium)).lineLimit(1)
                        Text(skipped ? "Not needed on this Mac"
                             : model.missingApp(for: item)?.app.source == .appStore ? "Open in App Store" : "Open download page")
                            .font(.caption).foregroundStyle(skipped ? Color.secondary : Color.accentColor)
                    }
                    Spacer(minLength: 8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(skipped)
            .help("Open the page where you can get \(model.name(for: item))")
            if !skipped {
                Button { model.openDownloadPage(for: item) } label: { Image(systemName: "arrow.up.right.square") }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Open download page")
            }
            Toggle("", isOn: Binding(get: { !skipped }, set: { model.setSkipped(token: model.skipToken(for: item), !$0) }))
                .toggleStyle(.switch).labelsHidden().controlSize(.small)
                .help(skipped ? "Switch on if this Mac needs it" : "Switch off if this Mac doesn't need it. MacSync remembers.")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .opacity(skipped ? 0.5 : 1)
    }
}

private struct DockIcon: View {
    let item: DockItem
    let image: NSImage?
    let badge: Badge?
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            if item.kind == .spacer {
                Color.clear
            } else if let image {
                Image(nsImage: image).resizable().scaledToFit()
            } else {
                Image(systemName: "app.dashed").font(.system(size: 24)).foregroundStyle(.secondary)
            }
        }
        .frame(width: size, height: size)
        .opacity(badge == .removed ? 0.45 : badge == .waiting ? 0.7 : 1)
        .overlay(alignment: .bottomTrailing) {
            switch badge {
            case .added: mark("plus", .green)
            case .removed: mark("minus", .red)
            case .waiting: mark("arrow.down", .blue)
            case nil: EmptyView()
            }
        }
        .help(item.label)
        .accessibilityLabel(item.label)
    }

    private func mark(_ symbol: String, _ color: Color) -> some View {
        ZStack {
            Circle().fill(Color.white)
            Circle().fill(color).padding(1.5)
            Image(systemName: symbol).font(.system(size: 8, weight: .heavy)).foregroundColor(.white)
        }
        .frame(width: 16, height: 16)
        .offset(x: 3, y: 3)
    }
}

// MARK: - Apps

extension AppSuite {
    public func member(for app: MissingApp) -> Member? {
        members.first { m in app.app.shortName == m.cask || app.detail?.bundleID == m.bundleID || app.app.name == m.bundleID }
    }
    public static func contains(_ app: MissingApp) -> Bool {
        if all.contains(where: { $0.member(for: app) != nil }) { return true }
        let id = (app.detail?.bundleID ?? (app.app.source == .direct ? app.app.name : "")).lowercased()
        return id.hasPrefix("ai.storyteller.")
    }
}

/// The ArtCraft suite, straight from ArtCraft's catalog: every app, installed or not, with its
/// version. MacSync installs and updates them in ArtCraft Launcher's folder and records them in
/// the launcher's list, so the launcher keeps them up to date too.
private struct ArtCraftPanel: View {
    @ObservedObject var model: AppModel
    @AppStorage("review.artcraft.open") private var open = false
    @State private var confirmRemove: [CraftApp] = []
    @State private var confirmInstall: [CraftApp] = []

    /// Only what can go on a Mac now; the rest shows up once it has a Mac release.
    private var apps: [CraftApp] { model.craftApps.filter { $0.availableOnMac || $0.isInstalled } }
    private var skipped: Set<String> { Set(model.overview?.skippedApps ?? []) }
    private var toInstall: [CraftApp] {
        apps.filter { $0.availableOnMac && !$0.isInstalled && !skipped.contains($0.skipToken) && !model.craftBusy.contains($0.id)
            && removedEverywhere[$0.skipToken] == nil }
    }
    private var toUpdate: [CraftApp] { apps.filter { $0.needsUpdate && !model.craftBusy.contains($0.id) } }
    /// Removed from all Macs, by token, with the Mac it was removed on.
    private var removedEverywhere: [String: String] {
        Dictionary((model.overview?.removed ?? []).map { ($0.token, $0.fromMachine) }, uniquingKeysWith: { a, _ in a })
    }
    /// Still here, though another Mac removed them from all Macs.
    private var toRemoveHere: [CraftApp] {
        apps.filter { $0.isInstalled && removedEverywhere[$0.skipToken] != nil && !model.craftBusy.contains($0.id) }
    }

    /// Remove All leaves ArtCraft Launcher itself; it has its own Remove.
    private var removable: [CraftApp] { apps.filter { $0.isInstalled && $0.id != "artcraft-launcher" && !model.craftBusy.contains($0.id) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            let installed = apps.filter(\.isInstalled).count
            PanelHeader(symbol: "paintpalette.fill", title: "ArtCraft",
                        subtitle: apps.isEmpty ? (model.craftLoading ? "Loading ArtCraft's apps…" : "ArtCraft's list isn't reachable right now")
                            : "\(installed) of \(apps.count) apps on this Mac" + (toUpdate.isEmpty ? "" : " · \(toUpdate.count) to update"),
                        mark: ArtCraftMark.image, isExpanded: $open) {
                HStack(spacing: 10) {
                    if !toRemoveHere.isEmpty {
                        Button("Remove \(toRemoveHere.count) Removed Elsewhere") { model.removeCraft(toRemoveHere) }
                            .glassButton().controlSize(.small)
                    }
                    if !removable.isEmpty {
                        Button("Remove All") { confirmRemove = removable }.glassButton().controlSize(.small)
                    }
                    if !toUpdate.isEmpty {
                        Button("Update All \(toUpdate.count)") { model.installCraft(toUpdate) }.glassButton().controlSize(.small)
                    }
                    Button(toInstall.isEmpty ? "Install All" : "Install All \(toInstall.count)") { confirmInstall = toInstall }
                        .primaryGlassButton().controlSize(.small).disabled(toInstall.isEmpty)
                }
            }
            if open && !apps.isEmpty {
                Text("From ArtCraft's own downloads, checked against their published checksums. ArtCraft Launcher installs first; it knows about the others and keeps them updated.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                // Where the apps go, as its own row: a setting worth seeing before Install All.
                HStack(spacing: 12) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: model.craftFolder.path))
                        .resizable().frame(width: 32, height: 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Install Location").font(.callout.weight(.medium))
                        Text(model.craftFolder.path).font(.caption).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle).help(model.craftFolder.path)
                    }
                    Spacer(minLength: 8)
                    Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([model.craftFolder]) }
                        .controlSize(.small)
                        .disabled(!FileManager.default.fileExists(atPath: model.craftFolder.path))
                    Button("Change…") { model.chooseCraftFolder() }.controlSize(.small)
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .insetGroup()
                VStack(spacing: 2) { ForEach(apps) { row($0) } }
            }
        }
        .padding(16)
        .glassPanel()
        .onAppear { model.loadCraft() }
        .confirmationDialog("Install \(confirmInstall.count) ArtCraft app\(confirmInstall.count == 1 ? "" : "s") into \(model.craftFolder.path)?",
                            isPresented: Binding(get: { !confirmInstall.isEmpty }, set: { if !$0 { confirmInstall = [] } })) {
            Button("Install") { model.installCraft(confirmInstall); confirmInstall = [] }
            Button("Choose Another Folder…") {
                let apps = confirmInstall
                confirmInstall = []
                if model.chooseCraftFolder() { model.installCraft(apps) }
            }
        } message: {
            Text("ArtCraft Launcher goes in first, then each app downloads from ArtCraft, is checked, and is added to the launcher's list.")
        }
        .confirmationDialog(confirmRemove.count == 1 ? "Remove \(confirmRemove[0].name)?"
                                : "Remove \(confirmRemove.count) ArtCraft apps?",
                            isPresented: Binding(get: { !confirmRemove.isEmpty }, set: { if !$0 { confirmRemove = [] } })) {
            Button("Remove from All Macs", role: .destructive) {
                model.removeCraft(confirmRemove, everywhere: true)
                confirmRemove = []
            }
            Button("Remove from This Mac Only") {
                model.removeCraft(confirmRemove)
                confirmRemove = []
            }
        } message: {
            Text(confirmRemove.count == 1
                 ? "It goes to the Trash, where you can put it back, and ArtCraft Launcher shows it as not installed. From all Macs: your other Macs mark it as removed, with a Remove button. Installing it again brings it back everywhere."
                 : "They go to the Trash, where you can put them back, and ArtCraft Launcher shows them as not installed. From all Macs: your other Macs mark them as removed, with a Remove button. Installing one again brings it back everywhere.")
        }
    }

    private func row(_ app: CraftApp) -> some View {
        let isSkipped = skipped.contains(app.skipToken)
        return HStack(spacing: 12) {
            Group {
                if let image = model.craftIcon(app) { Image(nsImage: image).resizable().scaledToFit() }
                else {
                    // Until its icon arrives: its first letter on ArtCraft blue, not a grey square.
                    Text(String(app.name.prefix(1))).font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(LinearGradient(colors: [Color(red: 0.31, green: 0.47, blue: 1.0), Color(red: 0.2, green: 0.35, blue: 0.9)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                                    in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
            .frame(width: 34, height: 34)
            VStack(alignment: .leading, spacing: 1) {
                Text(app.name).font(.body.weight(.medium)).lineLimit(1)
                if let error = model.craftErrors[app.id] ?? (model.craftBusy.contains(app.id) ? nil : model.craftFailures[app.id]) {
                    Text(error).font(.caption).foregroundStyle(Color.warning).lineLimit(2)
                } else if let from = removedEverywhere[app.skipToken] {
                    Text(app.isInstalled ? "Removed on \(from) · still on this Mac" : "Removed from all Macs on \(from)")
                        .font(.caption).foregroundStyle(Color.warning).lineLimit(1)
                } else {
                    Text([app.tagline, app.publisher.flatMap { $0 == "ArtCraft" ? nil : "by \($0)" },
                          !app.availableOnMac ? "Not available for Mac yet"
                            : app.isInstalled ? "Installed \(app.installedVersion ?? "")" + (app.needsUpdate ? ", \(app.version) available" : "")
                            : "Version \(app.version)" + (app.sizeBytes.map { ", \(ByteCountFormatter.string(fromByteCount: $0, countStyle: .file))" } ?? "")]
                            .compactMap { $0 }.joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            if model.craftBusy.contains(app.id) {
                if model.isWaiting("craft", app.id) || model.isWaiting("craftRemove", app.id) {
                    let ahead = model.work["craft"]?.current ?? model.work["craftRemove"]?.current
                    let first = (model.work["craft"] ?? model.work["craftRemove"])?.names.first == app.name
                    Label(ahead.map { "After \($0)" } ?? (first ? "Preparing…" : "Waiting"), systemImage: "clock")
                        .font(.caption).foregroundStyle(.secondary)
                } else if let percent = model.craftPercent, model.work["craftRemove"] == nil {
                    VStack(alignment: .trailing, spacing: 3) {
                        ProgressView(value: Double(percent), total: 100).progressViewStyle(.linear).frame(width: 120)
                        Text("Downloading \(percent)%").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                } else {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.small)
                        Text(model.work["craftRemove"] != nil ? "Removing"
                             : model.work["craft"]?.status.map { status in
                                 status.replacingOccurrences(of: "\(app.name)'s ", with: "the ")
                                     .replacingOccurrences(of: " \(app.name)", with: "").replacingOccurrences(of: "…", with: "")
                             } ?? "Starting")
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
            } else if app.needsUpdate {
                Button("Update") { model.installCraft([app]) }.primaryGlassButton().controlSize(.small)
            } else if app.isInstalled {
                Label("Installed", systemImage: "checkmark.circle.fill").font(.callout).foregroundStyle(.green)
            } else if !app.availableOnMac {
                Text("Not for Mac yet").font(.callout).foregroundStyle(.secondary)
            } else if isSkipped {
                Text("Not needed").font(.callout).foregroundStyle(.secondary)
            } else {
                Button("Install") { model.installCraft([app]) }.primaryGlassButton().controlSize(.small)
            }
            if app.isInstalled && removedEverywhere[app.skipToken] != nil && !model.craftBusy.contains(app.id) {
                Button("Remove") { model.removeCraft([app]) }.glassButton().controlSize(.small)
            } else if app.isInstalled && !model.craftBusy.contains(app.id) {
                Button { confirmRemove = [app] } label: { Image(systemName: "trash") }
                    .buttonStyle(.borderless).foregroundStyle(.secondary)
                    .help("Remove \(app.name) from this Mac")
                    .accessibilityLabel("Remove \(app.name)")
            }
            if !app.isInstalled && app.availableOnMac {
                Toggle("", isOn: Binding(get: { !isSkipped }, set: { model.setSkipped(token: app.skipToken, !$0) }))
                    .toggleStyle(.switch).labelsHidden().controlSize(.small)
                    .help(isSkipped ? "Not needed on this Mac" : "Switch off if this Mac doesn't need it")
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 5)
        .opacity(isSkipped && !app.isInstalled ? 0.5 : 1)
    }
}

/// Several apps from one developer (the ArtCraft suite) shown as one row.
struct AppFamily: Identifiable {
    let id: String
    let name: String
    let apps: [MissingApp]

    enum Entry: Identifiable {
        case single(MissingApp)
        case family(AppFamily)
        var id: String {
            switch self { case .single(let app): return app.id; case .family(let family): return "family:" + family.id }
        }
    }

    /// Apps sharing a developer's bundle ID prefix (ai.storyteller.photocraft, ai.storyteller.vectorcraft)
    /// form one family when there are three or more. The family is named after its launcher
    /// app when there is one ("ArtCraft Launcher" → "ArtCraft"), otherwise after the developer.
    static func group(_ apps: [MissingApp]) -> [Entry] {
        func key(_ app: MissingApp) -> String? {
            guard let id = app.detail?.bundleID ?? (app.app.source == .direct ? app.app.name : nil) else { return nil }
            let parts = id.split(separator: ".")
            guard parts.count >= 3 else { return nil }
            let prefix = parts.prefix(2).joined(separator: ".").lowercased()
            // Big developers ship unrelated apps under one prefix; only group small suites.
            return ["com.apple", "com.google", "com.microsoft", "com.adobe"].contains(prefix) ? nil : prefix
        }
        let byKey = Dictionary(grouping: apps.filter { key($0) != nil }, by: { key($0)! }).filter { $0.value.count >= 3 }
        var seen = Set<String>()
        var entries: [Entry] = []
        for app in apps {
            if let k = key(app), let members = byKey[k] {
                guard seen.insert(k).inserted else { continue }
                let launcher = members.first { $0.displayName.hasSuffix(" Launcher") }
                let suite = AppSuite.all.first { suite in suite.members.contains { $0.bundleID.lowercased().hasPrefix(k + ".") } }
                let name = suite?.name ?? launcher.map { String($0.displayName.dropLast(" Launcher".count)) }
                    ?? k.split(separator: ".").reversed().joined(separator: ".")
                let sorted = members.sorted { a, b in
                    (a.displayName.hasSuffix(" Launcher") ? 0 : 1, a.displayName) < (b.displayName.hasSuffix(" Launcher") ? 0 : 1, b.displayName)
                }
                entries.append(.family(AppFamily(id: k, name: name, apps: sorted)))
            } else {
                entries.append(.single(app))
            }
        }
        return entries
    }
}

private struct FamilyRow: View {
    let family: AppFamily
    @ObservedObject var model: AppModel
    @State private var expanded = false

    private var skipped: Set<String> { Set(model.overview?.skippedApps ?? []) }
    private var wanted: [MissingApp] { family.apps.filter { !skipped.contains($0.app.token) } }
    private var left: [MissingApp] {
        wanted.filter { $0.canInstall && model.gotten[$0.app.token] == nil && !model.getting.contains($0.app.token) }
    }
    private var busy: Bool { family.apps.contains { model.getting.contains($0.app.token) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 12) {
                AppIcon(missing: family.apps[0], image: model.icon(for: family.apps[0]))
                Button { withAnimation(.easeInOut(duration: 0.2)) { expanded.toggle() } } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Text(family.name).font(.body.weight(.medium))
                            Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                                .rotationEffect(.degrees(expanded ? 90 : 0))
                        }
                        Text("\(family.apps.count) apps · \(family.apps.map(\.displayName).prefix(4).joined(separator: ", "))\(family.apps.count > 4 ? "…" : "")")
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer(minLength: 8)
                if busy {
                    ProgressView().controlSize(.small)
                } else if left.isEmpty {
                    Text(wanted.isEmpty ? "Not needed" : "Done").font(.callout).foregroundStyle(.secondary)
                } else {
                    Button("Get All \(left.count)…") {
                        if let folder = model.chooseFolder(for: family.id, name: family.name) { model.get(left, into: folder) }
                    }
                    .primaryGlassButton().controlSize(.small)
                    .help("Choose a folder, then install all \(left.count) apps there")
                }
                Toggle("", isOn: Binding(get: { !wanted.isEmpty }, set: { on in model.setSkipped(tokens: family.apps.map(\.app.token), !on) }))
                    .toggleStyle(.switch).labelsHidden().controlSize(.small)
                    .help(wanted.isEmpty ? "Not needed on this Mac. Switch on to get them." : "Switch off if this Mac doesn't need any of them.")
            }
            .padding(.horizontal, 8).padding(.vertical, 6)
            .opacity(wanted.isEmpty ? 0.5 : 1)
            if expanded {
                VStack(spacing: 2) { ForEach(family.apps) { AppRow(missing: $0, model: model) } }
                    .padding(.leading, 28)
            }
        }
    }
}

/// Apps, or command-line tools, from the other Macs: each in its own section.
/// Apps removed on another Mac that are still here: uninstall them in one click, or keep them.
private struct ToRemovePanel: View {
    @ObservedObject var model: AppModel
    @AppStorage("review.toRemove.open") private var open = false
    @State private var confirmAll = false

    /// Test builds only: a fixed list for the website's picture.
    var demo: [MissingApp]? = nil

    private var list: [MissingApp] { demo ?? model.overview?.toRemove ?? [] }

    var body: some View {
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                PanelHeader(symbol: "trash.fill", title: "Removed on your other Macs",
                            subtitle: "\(list.count) still on this Mac · Homebrew uninstalls them, others go to the Trash",
                            isExpanded: $open) {
                    Button("Uninstall All") { confirmAll = true }
                        .glassButton().controlSize(.small)
                        .disabled(!model.removing.isEmpty)
                }
                if open {
                    VStack(spacing: 2) {
                        ForEach(list) { app in
                            HStack(spacing: 12) {
                                AppIcon(missing: app, image: model.icon(for: app))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(app.displayName).font(.body.weight(.medium)).lineLimit(1)
                                    Text("Removed on \(app.fromMachines.first ?? "another Mac")").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if model.removing.contains(app.app.token) && model.isWaiting("remove", app.app.token) {
                                    Label("Waiting", systemImage: "clock").font(.caption).foregroundStyle(.secondary)
                                } else if model.removing.contains(app.app.token) {
                                    HStack(spacing: 6) { ProgressView().controlSize(.small); Text("Removing").font(.caption).foregroundStyle(.secondary) }
                                } else if let result = model.removeResults[app.app.token], result.outcome == .failed {
                                    Text(result.message ?? "Didn't uninstall").font(.caption).foregroundStyle(Color.warning).lineLimit(2)
                                    Button("Keep Here") { model.keepHere(app) }.glassButton().controlSize(.small)
                                    Button("Try Again") { model.uninstallHere([app]) }.primaryGlassButton().controlSize(.small)
                                } else {
                                    Button("Keep Here") { model.keepHere(app) }.glassButton().controlSize(.small)
                                    Button("Uninstall") { model.uninstallHere([app]) }.primaryGlassButton().controlSize(.small)
                                }
                            }
                            .padding(.horizontal, 8).padding(.vertical, 5)
                        }
                    }
                }
            }
            .padding(16)
            .glassPanel()
            .confirmationDialog("Uninstall \(list.count) app\(list.count == 1 ? "" : "s") from this Mac?", isPresented: $confirmAll) {
                Button("Uninstall All", role: .destructive) { model.uninstallHere(list) }
            } message: {
                Text("Homebrew apps are uninstalled. Other apps are moved to the Trash, where you can put them back.")
            }
        }
    }
}

/// What this Mac offers the others. Switch an app off to stop sending it; remove an app to take
/// it off every Mac.
private struct ThisMacPanel: View {
    enum Kind { case apps, tools }
    let kind: Kind
    @ObservedObject var model: AppModel
    @AppStorage private var open: Bool
    @State private var search = ""
    @State private var confirm: MissingApp?

    init(kind: Kind, model: AppModel) {
        self.kind = kind
        self.model = model
        _open = AppStorage(wrappedValue: false, kind == .apps ? "review.thisMac.open" : "review.thisMacTools.open")
    }

    private var list: [MissingApp] {
        (model.overview?.installedApps ?? [])
            .filter { ($0.app.source == .formula) == (kind == .tools) }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }
    private var hidden: Set<String> { Set(model.overview?.unshared ?? []) }
    private var shown: [MissingApp] { search.isEmpty ? list : list.filter { $0.displayName.localizedCaseInsensitiveContains(search) } }

    var body: some View {
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                let shared = list.filter { !hidden.contains($0.app.token) }.count
                PanelHeader(symbol: kind == .apps ? "arrow.up.circle.fill" : "terminal",
                            title: kind == .apps ? "Shared from this Mac" : "Command-line tools shared from this Mac",
                            subtitle: "\(shared) of \(list.count) sent to your other Macs", isExpanded: $open) {
                    AllSwitch(onCount: shared, total: list.count) { on in model.setShared(list.map(\.app.token), on) }
                }
                if open {
                    Text("Switch off what your other Macs shouldn't get. Remove one to take it off every Mac.")
                        .font(.caption).foregroundStyle(.secondary)
                    TextField("Search", text: $search).textFieldStyle(.roundedBorder)
                    VStack(spacing: 2) { ForEach(shown) { row($0) } }
                }
            }
            .padding(16)
            .glassPanel()
            .confirmationDialog("Remove \(confirm?.displayName ?? "this app")?",
                                isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } })) {
                Button("Remove from All Macs", role: .destructive) { if let app = confirm { model.removeEverywhere(app) } }
                Button("Remove from This Mac Only") { if let app = confirm { model.removeHereOnly(app) } }
            } message: {
                Text("All Macs: it's removed here now, and each other Mac lists it under Removed and uninstalls it when you click there. This Mac only: it's uninstalled here and not offered here again; your other Macs keep it. Homebrew apps are uninstalled; others go to the Trash.")
            }
        }
    }

    private func row(_ app: MissingApp) -> some View {
        let token = app.app.token
        let isShared = !hidden.contains(token)
        return HStack(spacing: 12) {
            AppIcon(missing: app, image: model.icon(for: app))
            VStack(alignment: .leading, spacing: 1) {
                Text(app.displayName).font(.body.weight(.medium)).lineLimit(1)
                Text(isShared ? "Sent to your other Macs" : "Only on this Mac").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if model.removing.contains(token) && model.isWaiting("remove", token) {
                Label("Waiting", systemImage: "clock").font(.caption).foregroundStyle(.secondary)
            } else if model.removing.contains(token) {
                HStack(spacing: 6) { ProgressView().controlSize(.small); Text("Removing").font(.caption).foregroundStyle(.secondary) }
            } else if let result = model.removeResults[token], result.outcome == .failed {
                Text(result.message ?? "Didn't uninstall").font(.caption).foregroundStyle(Color.warning).lineLimit(2).frame(maxWidth: 220)
                Button("Try Again") { model.removeEverywhere(app) }.glassButton().controlSize(.small)
            } else {
                Button { confirm = app } label: { Label("Remove", systemImage: "trash") }
                    .glassButton().controlSize(.small)
                    .help("Remove from this Mac and all your other Macs")
            }
            Toggle("", isOn: Binding(get: { isShared }, set: { model.setShared([token], $0) }))
                .toggleStyle(.switch).labelsHidden().controlSize(.small)
                .help(isShared ? "Switch off to stop sending it to your other Macs" : "Switch on to send it to your other Macs")
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .opacity(isShared ? 1 : 0.6)
    }
}

/// Apps removed from all Macs: their own box, folded until you want one back.
private struct RemovedEverywherePanel: View {
    @ObservedObject var model: AppModel
    @AppStorage("review.removedEverywhere.open") private var open = false

    var body: some View {
        if let removed = model.overview?.removed, !removed.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                PanelHeader(symbol: "arrow.uturn.backward.circle", title: "Removed from all Macs",
                            subtitle: "\(removed.count) app\(removed.count == 1 ? "" : "s") · Bring one back to offer it on every Mac again",
                            isExpanded: $open) { EmptyView() }
                if open {
                    VStack(spacing: 2) {
                        ForEach(removed, id: \.token) { removal in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(removal.name).font(.body.weight(.medium)).lineLimit(1)
                                    Text("Removed on \(removal.fromMachine)").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 8)
                                Button("Bring Back") { model.cancelRemoval(removal.token) }.glassButton().controlSize(.small)
                            }
                            .padding(.horizontal, 8).padding(.vertical, 4)
                        }
                    }
                }
            }
            .padding(16)
            .glassPanel()
        }
    }
}

/// Every Apply on this Mac, newest first. Restore goes back to just before any of them.
private struct HistoryPanel: View {
    @ObservedObject var model: AppModel
    @AppStorage("review.history.open") private var open = false
    @State private var confirm: RestorePointInfo?

    private var points: [RestorePointInfo] { model.overview?.history ?? [] }

    var body: some View {
        do {
            VStack(alignment: .leading, spacing: 12) {
                PanelHeader(symbol: "clock.arrow.circlepath", title: "History",
                            subtitle: points.isEmpty ? "Nothing applied on this Mac yet"
                                : "\(points.count) saved on this Mac · go back to before any of them", isExpanded: $open) { EmptyView() }
                if open && points.isEmpty {
                    Text("Each time you press Apply, MacSync saves how this Mac was first. They show up here, and Restore goes back to any of them.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if open && !points.isEmpty {
                    VStack(spacing: 2) {
                        ForEach(points) { point in
                            HStack(spacing: 12) {
                                Image(systemName: point.undoneAt == nil ? "circle.fill" : "arrow.uturn.backward.circle")
                                    .font(.caption).foregroundStyle(point.undoneAt == nil ? Color.accentColor : .secondary)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(point.createdAt.formatted(date: .abbreviated, time: .shortened)).font(.body.weight(.medium))
                                    Text("\(point.summary.prefix(1).uppercased() + point.summary.dropFirst()), from \(point.sourceMachine)"
                                         + (point.undoneAt != nil ? " · undone" : ""))
                                        .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                }
                                Spacer()
                                Button("Restore") { confirm = point }
                                    .glassButton().controlSize(.small)
                                    .disabled(model.isApplying)
                                    .help("Put this Mac's Dock and settings back to just before this")
                            }
                            .padding(.horizontal, 8).padding(.vertical, 5)
                            .opacity(point.undoneAt == nil ? 1 : 0.6)
                        }
                    }
                    Text("Each Apply saves one. Restoring puts this Mac's Dock and settings back to just before it, undoing it and anything applied after it. Installed apps stay installed. The last 20 are kept.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .glassPanel()
            .confirmationDialog("Go back to before \(confirm?.createdAt.formatted(date: .abbreviated, time: .shortened) ?? "")?",
                                isPresented: Binding(get: { confirm != nil }, set: { if !$0 { confirm = nil } })) {
                Button("Restore") { if let point = confirm { model.restore(point) } }
            } message: {
                Text("This Mac's Dock and settings go back to how they were then. Your other Macs follow this Dock next time you apply there.")
            }
        }
    }
}

/// Which apps' own settings match on every Mac. Passwords, tokens and keys never sync.
private struct AppSettingsPanel: View {
    @ObservedObject var model: AppModel
    @AppStorage("review.appSettings.open") private var open = false
    @State private var chosen: Set<String> = []
    @State private var apps: [PrefApp] = []
    @State private var search = ""
    @State private var loaded = false

    private var shown: [PrefApp] {
        search.isEmpty ? apps : apps.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PanelHeader(symbol: "slider.horizontal.3", title: "App settings",
                        subtitle: model.pendingAppPrefs != nil ? "Changed · press Apply to save"
                            : "\(apps.filter { model.appPrefsChosen.contains($0.domain) }.count) of \(apps.count) apps match on all your Macs",
                        isExpanded: $open) {
                AllSwitch(onCount: apps.filter { model.appPrefsChosen.contains($0.domain) }.count, total: apps.count) { on in
                    model.setAppPref(apps.map(\.domain), on)
                }
            }
            if open {
                Text("Turn on the apps whose settings should match on all your Macs, then press Apply. Your other Macs then show these settings to apply. Passwords, tokens, license keys and window positions are never copied.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                TextField("Search apps", text: $search).textFieldStyle(.roundedBorder)
                VStack(spacing: 2) { ForEach(shown) { row($0) } }
            }
        }
        .padding(16)
        .glassPanel()
        .onAppear { load(); loaded = true }
        .onChange(of: model.overview?.appPrefDomains ?? []) { domains in
            // Settings applied from another Mac can bring more apps: show them, don't overwrite them.
            let fresh = Set(domains)
            guard fresh != chosen else { return }
            chosen = fresh
            for domain in fresh where !apps.contains(where: { $0.domain == domain }) && domain != "com.onlymehdi.macsync" {
                if let app = PrefApp.find(domain) { apps.append(app) }
            }
            apps.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
    }

    private func row(_ app: PrefApp) -> some View {
        let isOn = Binding(
            get: { model.appPrefsChosen.contains(app.domain) },
            set: { on in model.setAppPref([app.domain], on) })
        return HStack(spacing: 12) {
            Group {
                if let icon = app.icon { Image(nsImage: icon).resizable().scaledToFit() }
                else { Image(systemName: "app.dashed").font(.title2).foregroundStyle(.secondary) }
            }
            .frame(width: 30, height: 30)
            Text(app.name).lineLimit(1)
            Spacer()
            Toggle("", isOn: isOn).toggleStyle(.switch).labelsHidden().controlSize(.small)
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
    }

    private func load() {
        chosen = Set(model.appPrefDomains())
        let domains = Set(model.availableAppPrefDomains()).union(chosen)
        var found: [PrefApp] = []
        var names = Set<String>()
        for domain in domains.sorted() {
            if domain == "com.onlymehdi.macsync" { continue }
            if let app = PrefApp.find(domain) {
                guard names.insert(app.name.lowercased()).inserted || chosen.contains(domain) else { continue }
                found.append(app)
            } else if chosen.contains(domain) {
                found.append(PrefApp(domain: domain, name: domain, icon: nil))
            }
        }
        apps = found.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}

private struct AppsPanel: View {
    enum Kind { case apps, appStore, tools }
    let kind: Kind
    @ObservedObject var model: AppModel
    @AppStorage private var open: Bool

    init(kind: Kind, model: AppModel) {
        self.kind = kind
        self.model = model
        // Apps start open; the long list of tools starts closed.
        _open = AppStorage(wrappedValue: kind != .tools,
                           kind == .apps ? "review.apps.open" : kind == .appStore ? "review.appStore.open" : "review.tools.open")
    }

    private var list: [MissingApp] {
        (model.overview?.missingApps ?? [])
            .filter { app in
                switch kind {
                case .apps: return (app.app.source == .cask || app.app.source == .direct) && !AppSuite.contains(app)
                case .appStore: return app.app.source == .appStore
                case .tools: return app.app.source == .formula
                }
            }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }
    private var skippedTokens: Set<String> { Set(model.overview?.skippedApps ?? []) }
    private var wanted: Int { list.filter { !skippedTokens.contains($0.app.token) }.count }

    var body: some View {
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                PanelHeader(symbol: kind == .apps ? "square.grid.2x2.fill" : kind == .appStore ? "bag.fill" : "terminal.fill",
                            title: kind == .apps ? "Apps on your other Macs" : kind == .appStore ? "App Store apps" : "Command-line tools",
                            subtitle: "\(wanted) of \(list.count) needed" + (kind == .apps ? " · Homebrew installs them, others download from the developer"
                                : kind == .appStore ? " · each opens its App Store page, click Get there" : " · installed with Homebrew"),
                            isExpanded: $open) {
                    HStack(spacing: 12) {
                        let password = list.filter { Engine.needsPassword(model.gotten[$0.app.token]?.message) }
                        if password.count > 1 {
                            Button("Install \(password.count) in Terminal") { model.installInTerminal(password) }
                                .glassButton().controlSize(.small)
                                .help("Opens one Terminal window that installs them all; type your Mac password there. MacSync never types it.")
                        }
                        getAll(list, label: kind == .tools ? "Install All" : "Get All")
                        switchAll(list)
                    }
                }
                if open {
                    VStack(spacing: 2) {
                        ForEach(AppFamily.group(list)) { entry in
                            switch entry {
                            case .single(let app): AppRow(missing: app, model: model)
                            case .family(let family): FamilyRow(family: family, model: model)
                            }
                        }
                    }
                    if model.overview?.brewAvailable == false, list.contains(where: { $0.app.source == .cask || $0.app.source == .formula }) {
                        Text("Homebrew isn't on this Mac yet, so Homebrew apps can't be installed. Get it at brew.sh.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
            .padding(16)
            .glassPanel()
        }
    }

    private func switchAll(_ list: [MissingApp]) -> some View {
        AllSwitch(onCount: list.filter { !skippedTokens.contains($0.app.token) }.count, total: list.count) { on in
            model.setSkipped(tokens: list.map(\.app.token), !on)
        }
    }

    private func getAll(_ list: [MissingApp], label: String) -> some View {
        let skipped = skippedTokens
        let left = list.filter { $0.canInstall && !skipped.contains($0.app.token) && model.gotten[$0.app.token] == nil && !model.getting.contains($0.app.token) }
        return Button(label) { model.get(left) }
            .glassButton()
            .controlSize(.small)
            .disabled(left.isEmpty)
    }
}

private struct AppRow: View {
    let missing: MissingApp
    @ObservedObject var model: AppModel

    private var token: String { missing.app.token }
    private var isSkipped: Bool { model.overview?.skippedApps.contains(token) == true }
    private var result: InstallResult? { model.gotten[token] }
    @State private var confirmRemove = false

    var body: some View {
        HStack(spacing: 12) {
            AppIcon(missing: missing, image: model.icon(for: missing))
            VStack(alignment: .leading, spacing: 1) {
                Text(missing.displayName).font(.body.weight(.medium)).lineLimit(1)
                if model.inTerminal.contains(token) {
                    Label("Installing in Terminal. Type your Mac password there.", systemImage: "terminal")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                } else if let result, result.outcome == .failed, Engine.needsPassword(result.message) {
                    Label("Needs your Mac password, so it installs in Terminal", systemImage: "lock.fill")
                        .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                } else if let result, result.outcome == .failed, let message = result.message {
                    Text(message).font(.caption).foregroundStyle(Color.warning).lineLimit(2)
                } else if let summary = missing.detail?.summary {
                    Text(summary).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Text(sourceLabel).font(.caption).foregroundStyle(.secondary)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(.quaternary.opacity(0.6), in: Capsule())
            action.frame(minWidth: 92, alignment: .trailing)
            Button { confirmRemove = true } label: { Image(systemName: "trash") }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .disabled(model.getting.contains(token) || model.removing.contains(token))
                .help("Uninstall \(missing.displayName) from all your Macs")
                .accessibilityLabel("Uninstall from all Macs")
            Toggle("", isOn: Binding(get: { !isSkipped }, set: { model.setSkipped(missing, !$0) }))
                .toggleStyle(.switch).labelsHidden().controlSize(.small)
                .disabled(model.getting.contains(token))
                .help(isSkipped ? "Not needed on this Mac. Switch on to get it." : "Switch off if this Mac doesn't need it. MacSync remembers.")
        }
        .opacity(isSkipped ? 0.5 : 1)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .help(help)
        .confirmationDialog("Remove \(missing.displayName)?", isPresented: $confirmRemove) {
            Button("Uninstall from All Macs", role: .destructive) { model.removeEverywhere(missing) }
            Button("Not Needed on This Mac") { model.setSkipped(missing, true) }
        } message: {
            Text(missing.fromMachines.isEmpty ? "Each Mac that has it lists it under Removed and uninstalls it when you click there."
                 : "It's on \(missing.fromMachines.joined(separator: ", ")). Each of those Macs lists it under Removed and uninstalls it when you click there. MacSync stops offering it here.")
        }
    }

    @ViewBuilder private var action: some View {
        if model.inTerminal.contains(token) {
            Button("Check") { model.inTerminal.remove(token); model.syncNow() }.glassButton().controlSize(.small)
                .help("When Terminal says Done, click to see it here. If you closed Terminal early, this shows Install again.")
        } else if model.getting.contains(token) && model.isWaiting("get", token) {
            Label(model.work["get"]?.current.map { "After \($0)" } ?? "Starting…", systemImage: "clock")
                .font(.caption).foregroundStyle(.secondary)
        } else if model.getting.contains(token) {
            VStack(alignment: .trailing, spacing: 3) {
                ProgressView().progressViewStyle(.linear).frame(width: 120)
                Text(model.work["get"]?.status.map { $0.replacingOccurrences(of: "\(missing.displayName)… ", with: "").replacingOccurrences(of: "…", with: "") }
                     ?? (missing.app.source == .direct ? "Downloading" : missing.app.source == .appStore ? "Opening the App Store" : "Installing with Homebrew"))
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.trailing).frame(maxWidth: 260, alignment: .trailing)
            }
        } else if let result {
            switch result.outcome {
            case .installed:
                Label("Installed", systemImage: "checkmark.circle.fill").font(.callout).foregroundStyle(.green)
            case .downloaded:
                Button("Open") { model.openDownload(result) }.glassButton().controlSize(.small)
                    .help("Open the installer in Downloads")
            case .openedInAppStore:
                Label("In App Store", systemImage: "bag").font(.callout).foregroundStyle(.secondary)
            case .removed:
                Label("Removed", systemImage: "trash").font(.callout).foregroundStyle(.secondary)
            case .failed:
                if Engine.needsPassword(result.message), Engine.brewCommand(for: missing) != nil {
                    Button("Install in Terminal") { model.installInTerminal(missing) }.primaryGlassButton().controlSize(.small)
                        .help("Opens Terminal with the install ready; type your Mac password there. MacSync never types it.")
                } else {
                    Button("Try Again") { model.get([missing]) }.glassButton().controlSize(.small)
                }
            }
        } else if isSkipped {
            Text("Not needed").font(.callout).foregroundStyle(.secondary)
        } else if !missing.canInstall {
            Text("No link").font(.callout).foregroundStyle(.secondary)
        } else {
            Button(buttonTitle) { model.get([missing]) }.primaryGlassButton().controlSize(.small)
        }
    }

    private var buttonTitle: String {
        switch missing.app.source {
        case .cask, .formula: return "Install"
        case .appStore: return "Open in App Store"
        case .direct: return "Download"
        }
    }

    private var sourceLabel: String {
        switch missing.app.source {
        case .cask, .formula: return "Homebrew"
        case .appStore: return "App Store"
        case .direct: return "Developer"
        }
    }

    private var help: String {
        switch missing.app.source {
        case .cask, .formula: return missing.fromMachines.isEmpty ? "Installs with Homebrew. Suggested by MacSync."
            : "Installs with Homebrew. On \(missing.fromMachines.joined(separator: ", "))."
        case .appStore: return "Opens its App Store page. Click Get there."
        case .direct:
            return missing.canInstall
                ? "Downloads the installer from the developer into Downloads and opens it, so you can finish installing it."
                : "MacSync doesn't know where this app is published. Get it from the developer's website."
        }
    }
}

private struct AppIcon: View {
    let missing: MissingApp
    let image: NSImage?

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().scaledToFit()
            } else {
                Image(systemName: missing.app.source == .formula ? "terminal.fill" : "app.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(missing.app.source == .formula ? Color(white: 0.18) : Color.accentColor.opacity(0.8),
                                in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .padding(2)
            }
        }
        .frame(width: 34, height: 34)
    }
}

// MARK: - Results

private struct ResultPanel: View {
    let report: ApplyReport
    @ObservedObject var model: AppModel

    /// Dock apps still waiting to be installed here, leaving out the ones switched off.
    private var waiting: [DockItem] { report.skippedDockItems.filter { !model.isSkipped($0) } }
    private var extras: ExtrasReport { report.extras ?? ExtrasReport() }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(headline, systemImage: report.hasFailures ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.headline)
                .foregroundStyle(report.hasFailures ? Color.warning : Color.green)
            line("Installed", .installed)
            line("Downloaded from the developer and opened. Finish installing them from Downloads", .downloaded)
            line("Opened in the App Store. Click Get to finish", .openedInAppStore)
            ForEach(report.results.filter { $0.outcome == .failed }) { result in
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(result.displayName ?? result.app.name) didn't install").font(.callout.weight(.medium))
                    if let message = result.message {
                        Text(message).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                }
            }
            if let error = report.settingsError { Text(error).font(.callout).foregroundStyle(.secondary) }
            list("Files updated", extras.filesChanged.map { ($0 as NSString).lastPathComponent })
            list("Opens at login now", extras.loginItemsAdded)
            list("Installed packages", extras.packagesInstalled.map { $0.components(separatedBy: ":").dropFirst().joined(separator: ":") })
            if !extras.failures.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Didn't apply:").font(.callout.weight(.medium))
                    ForEach(extras.failures, id: \.self) { failure in
                        Text(failure).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                }
            }
            if !waiting.isEmpty {
                // Not a failure: these join the Dock by themselves once they're on this Mac.
                Text("\(waiting.map(\.label).joined(separator: ", ")) \(waiting.count == 1 ? "joins" : "join") this Dock once installed. Get \(waiting.count == 1 ? "it" : "them") under Dock apps to install, or switch \(waiting.count == 1 ? "it" : "them") off there.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassPanel()
    }

    @ViewBuilder private func list(_ title: String, _ names: [String]) -> some View {
        if !names.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(title):").font(.callout.weight(.medium))
                Text(names.joined(separator: ", ")).font(.callout).foregroundStyle(.secondary).lineLimit(3)
            }
        }
    }

    @ViewBuilder private func line(_ title: String, _ outcome: InstallResult.Outcome) -> some View {
        let names = report.results.filter { $0.outcome == outcome }.map { $0.displayName ?? $0.app.name }
        if !names.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(title):").font(.callout.weight(.medium))
                Text(names.joined(separator: ", ")).font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var headline: String {
        if report.hasFailures { return "Some changes didn't apply" }
        let applied = report.dockChanged || report.settingsChanged || !report.results.isEmpty || !extras.filesChanged.isEmpty
            || !extras.loginItemsAdded.isEmpty || !extras.packagesInstalled.isEmpty
        return applied ? "Changes applied" : "Done"
    }
}

/// A coloured square with a white symbol, the same size glyph in every one, as System Settings draws its panes.
struct SettingsTile: View {
    let symbol: String
    let color: Color
    let size: CGFloat
    var body: some View {
        Image(systemName: symbol)
            .resizable().scaledToFit()
            .fontWeight(.semibold)
            .foregroundStyle(.white)
            .padding(size * 0.2)
            .frame(width: size, height: size)
            .background(color.gradient, in: RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
    }
}

/// The settings page's groups in System Settings' order, each with its tile.
private enum SettingsGroups {
    static let order = ["Appearance", "Dock", "Finder", "Hot corners", "Keyboard", "Trackpad and mouse", "Trackpad gestures", "Screenshots"]
    static func tile(_ category: String) -> SettingsTile {
        let (symbol, color): (String, Color) = switch category {
        case "Appearance": ("circle.lefthalf.filled", .gray)
        case "Dock": ("menubar.dock.rectangle", .blue)
        case "Finder": ("folder.fill", .blue)
        case "Hot corners": ("rectangle.inset.topleft.filled", .indigo)
        case "Keyboard": ("keyboard.fill", .gray)
        case "Trackpad and mouse", "Trackpad gestures": ("rectangle.and.hand.point.up.left.fill", .gray)
        case "Screenshots": ("camera.viewfinder", .purple)
        default: ("gearshape.fill", .gray)
        }
        return SettingsTile(symbol: symbol, color: color, size: 22)
    }
    static func sorted(_ changes: [SettingsChange]) -> [(String, [SettingsChange])] {
        Dictionary(grouping: changes, by: \.category).sorted { a, b in
            (order.firstIndex(of: a.key) ?? order.count, a.key) < (order.firstIndex(of: b.key) ?? order.count, b.key)
        }
    }
}

/// One group of settings: its name and tile above, then a box of rows with lines between.
private struct SettingsGroupBox<Row: View>: View {
    let category: String
    let items: [SettingsChange]
    @ViewBuilder let row: (SettingsChange) -> Row

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                SettingsGroups.tile(category)
                Text(category).font(.headline)
            }
            .padding(.leading, 2)
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    row(item)
                        .font(.body)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .frame(minHeight: 36)
                        .overlay(alignment: .top) { if index > 0 { Divider().padding(.leading, 14) } }
                }
            }
            .glassPanel()
        }
    }
}

/// The settings that match on every Mac, with their values here, when nothing needs applying.
private struct SettingsMatchPanel: View {
    @ObservedObject var model: AppModel
    @State private var settings: [SettingsChange] = []

    var body: some View {
        let synced = settings.filter { !model.excludedSettingsChosen.contains($0.id) }.count
        VStack(alignment: .leading, spacing: 22) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Keep settings the same on every Mac").font(.headline)
                        Text(model.pendingExcludedSettings != nil ? "Changed. Press Apply to save."
                             : "\(synced) of \(settings.count) kept the same on your Macs")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    AllSwitch(onCount: synced, total: settings.count) { on in model.setSettingSynced(settings.map(\.id), on) }
                }
                .padding(14)
                .glassPanel()
                Text("Switch one off to keep it to this Mac, then press Apply. Change a setting in System Settings on any Mac and the others offer it here. \"Not changed\" means nobody changed it on this Mac, so it works the way macOS comes.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
            // A hot corner's key rides along with its corner: one row each, as System Settings shows them.
            ForEach(SettingsGroups.sorted(settings.filter { !$0.id.hasSuffix("-modifier") }), id: \.0) { category, items in
                SettingsGroupBox(category: category, items: items) { item in
                    let on = !model.excludedSettingsChosen.contains(item.id)
                    HStack(spacing: 10) {
                        Text(item.label).foregroundStyle(on ? .primary : .secondary)
                        Spacer(minLength: 8)
                        Text(on ? value(item) : "This Mac only")
                            .foregroundStyle(.secondary).lineLimit(1)
                        Toggle(item.label, isOn: Binding(get: { on }, set: { model.setSettingSynced([item.id] + modifier(item), $0) }))
                            .toggleStyle(.switch).labelsHidden().controlSize(.small)
                            .help(on ? "Kept the same on all your Macs" : "Only on this Mac")
                    }
                }
            }
        }
        .onAppear { settings = model.currentSettings() }
    }

    /// A hot corner's key setting, which follows its corner's switch.
    private func modifier(_ item: SettingsChange) -> [String] {
        guard item.id.hasSuffix("-corner") else { return [] }
        let id = item.id.replacingOccurrences(of: "-corner", with: "-modifier")
        return settings.contains { $0.id == id } ? [id] : []
    }

    private func value(_ item: SettingsChange) -> String {
        let text = SettingsCatalog.describe(item.id, item.to)
        guard let key = modifier(item).first.flatMap({ id in settings.first { $0.id == id } }), key.to != nil else { return text }
        let keys = SettingsCatalog.describe(key.id, key.to)
        return keys == "No key" || text == "Nothing" ? text : "\(keys) \(text)"
    }
}

/// Settings another Mac changed, waiting for Apply.
private struct SettingsPanel: View {
    let plan: SettingsPlan
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(plan.changes.count) setting\(plan.changes.count == 1 ? "" : "s") from \(plan.sourceMachine)").font(.headline)
                    Text(plan.needsLogout ? "Press Apply to use them here. Some take effect after you log out." : "Press Apply to use them here.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Toggle("Update settings", isOn: $model.applySettings).toggleStyle(.switch).labelsHidden()
            }
            .padding(14)
            .glassPanel()
            ForEach(SettingsGroups.sorted(plan.changes), id: \.0) { category, changes in
                SettingsGroupBox(category: category, items: changes) { change in
                    HStack(spacing: 8) {
                        Text(change.label)
                        Spacer(minLength: 8)
                        Text(SettingsCatalog.describe(change.id, change.from)).foregroundStyle(.secondary).lineLimit(1)
                        Image(systemName: "arrow.right").font(.caption).foregroundStyle(.tertiary)
                        Text(SettingsCatalog.describe(change.id, change.to)).lineLimit(1)
                    }
                }
            }
            .opacity(model.applySettings ? 1 : 0.55)
        }
    }
}

#if UIPROBE
/// Test builds only: one section of the sync window on its own, for the website's pictures.
extension ReviewView {
    static let probeSections = ["dock", "notInstalled", "artcraft", "apps", "appStore", "tools", "toRemove", "settings", "history",
                                "config", "ai", "signin", "updates", "share", "artcraftBusy", "ai-apps", "adobe", "disk"]

    @MainActor static func probeSection(_ key: String, model: AppModel) -> AnyView? {
        let o = model.overview
        let panel: AnyView
        switch key {
        case "dock":
            guard let plan = o?.dockPlan ?? o?.dockPreview else { return nil }
            panel = AnyView(DockPanel(plan: plan, model: model, matches: o?.dockPlan == nil))
        case "notInstalled":
            guard let plan = o?.dockPlan ?? o?.dockPreview, !plan.missing.isEmpty else { return nil }
            panel = AnyView(NotInstalledPanel(items: plan.missing, model: model))
        case "artcraft": panel = AnyView(ArtCraftPanel(model: model))
        case "adobe": panel = AnyView(AdobePanel(model: model))
        case "artcraftBusy":
            let names = Array(model.craftApps.prefix(4))
            model.craftBusy = Set(names.dropFirst().map(\.id))
            model.work["craft"] = WorkProgress(verb: "Installing ArtCraft apps", names: names.dropFirst().map(\.name), done: 0,
                                               current: names.dropFirst().first?.name, status: "Downloading \(names.dropFirst().first?.name ?? "")… 42%")
            model.workCurrent["craft"] = names.dropFirst().first?.id
            panel = AnyView(ArtCraftPanel(model: model))
        case "apps": panel = AnyView(AppsPanel(kind: .apps, model: model))
        case "appStore": panel = AnyView(AppsPanel(kind: .appStore, model: model))
        case "tools": panel = AnyView(AppsPanel(kind: .tools, model: model))
        case "toRemove":
            // The demo Mac's own removal doesn't always reach this list in a probe run: show one, for the website.
            let demo = model.overview?.toRemove.isEmpty == false ? nil : [
                MissingApp(app: AppRef(source: .cask, name: "rectangle"), fromMachines: ["Mac Studio"],
                           detail: AppDetail(displayName: "Rectangle", bundleID: "com.knollsoft.Rectangle")),
                MissingApp(app: AppRef(source: .formula, name: "jq"), fromMachines: ["Mac Studio"],
                           detail: AppDetail(displayName: "jq", summary: "Command-line JSON processor")),
            ]
            UserDefaults.standard.set(true, forKey: "review.toRemove.open")
            panel = AnyView(ToRemovePanel(model: model, demo: demo))
        case "settings":
            panel = o?.settingsPlan.map { AnyView(SettingsPanel(plan: $0, model: model)) } ?? AnyView(SettingsMatchPanel(model: model))
        case "history": panel = AnyView(HistoryPanel(model: model))
        case "disk":
            // Made-up items, for the website: never anyone's real files.
            let home = "/Users/alex"
            func item(_ kind: CleanupKind, _ name: String, _ detail: String, _ path: String, _ gb: Double, _ safety: CleanupSafety,
                      keeps: String? = nil, action: CleanupAction? = nil, id: String? = nil) -> CleanupItem {
                CleanupItem(kind: kind, name: name, detail: detail, paths: path.isEmpty ? [] : [home + path], bytes: Int64(gb * 1_000_000_000),
                            safety: safety, keeps: keeps.map { home + $0 }, action: action, id: id)
            }
            let items = [
                item(.cache, "Google Chrome", "Google Chrome makes these again when it needs them.", "/Library/Caches/Google", 1.8, .safe),
                item(.cache, "Spotify", "Spotify makes these again when it needs them.", "/Library/Caches/com.spotify.client", 1.2, .safe),
                item(.cache, "App logs", "Records apps keep of what they did. They start new ones.", "/Library/Logs/DiagnosticReports", 0.31, .safe),
                item(.developer, "Xcode build files", "Xcode builds them again the next time you build.", "/Library/Developer/Xcode/DerivedData", 14.2, .safe),
                item(.developer, "Xcode test devices", "Copies of simulators Xcode made to run tests side by side. It makes them again when it needs them.",
                     "/Library/Developer/XCTestDevices", 9.3, .safe),
                item(.developer, "iPhone and iPad symbols", "Xcode downloads them again when you connect the device.", "/Library/Developer/Xcode/iOS DeviceSupport", 6.4, .safe),
                item(.developer, "Homebrew downloads", "Installers Homebrew kept after installing. It downloads them again if it needs to.", "/Library/Caches/Homebrew", 2.9, .safe),
                item(.developer, "npm cache", "npm downloads packages again when a project needs them.", "/.npm/_cacache", 1.6, .safe),
                item(.leftover, "Sketchbook", "Sketchbook isn't on this Mac. It left data in 4 places, last changed 8 months ago.", "/Library/Application Support/Sketchbook", 2.3, .review),
                item(.largeFile, "Holiday edit final.mov", "A big file, last opened or changed 1 year ago. In ~/Movies.", "/Movies/Holiday edit final.mov", 8.7, .review),
                item(.largeFile, "Install macOS.dmg", "An installer you downloaded. You can download it again if you need it.", "/Downloads/Install macOS.dmg", 1.1, .review),
                item(.duplicate, "Wedding photos.zip", "2 copies. The one in ~/Documents/Wedding photos.zip stays.", "/Downloads/Wedding photos.zip", 3.4, .review,
                     keeps: "/Documents/Wedding photos.zip"),
                item(.systemData, "Backup of Alex's iPhone", "An iPhone or iPad backup from 2 years ago. Keep the newest backup of a device you still use.",
                     "/Library/Application Support/MobileSync/Backup/0001", 21.5, .review),
                item(.systemData, "Moving wallpapers (12)", "Wallpaper and screen saver videos macOS downloaded. The one you used last stays; any other downloads again when you pick it.",
                     "/Library/Application Support/com.apple.wallpaper/aerials/videos/0001.mov", 7.4, .review),
                item(.systemData, "Messages attachments in use", "Photos and files Messages shows from this Mac. They stay, so nothing breaks in your conversations. To remove some on all your devices, use System Settings.", "", 9.8, .info,
                     action: .storageSettings, id: "messages-attachments"),
                item(.systemData, "The Trash", "What you moved to the Trash still takes space until it's emptied.", "", 4.2, .info, action: .emptyTrash, id: "trash"),
                item(.systemData, "Purgeable space", "iCloud copies, caches and snapshots macOS removes by itself when it needs the room.", "", 12.6, .info),
            ]
            model.cleanupReport = CleanupReport(scannedAt: Date().addingTimeInterval(-240), items: items, volumeTotal: 994_000_000_000,
                                                volumeFree: 61_000_000_000, fullDiskAccess: true)
            let gb = 1_000_000_000.0
            model.cleanupReport?.use = [(DiskUse.Kind.apps, 48.2), (.documents, 86.4), (.code, 142.7), (.photos, 211.5),
                                        (.media, 64.1), (.iCloud, 18.9), (.mail, 41.3), (.appData, 52.6), (.developer, 96.8),
                                        (.caches, 9.4), (.temporary, 6.2), (.otherFiles, 21.7), (.macOS, 38.5), (.systemData, 95.7)]
                .map { DiskUse(kind: $0.0, bytes: Int64($0.1 * gb)) }
            model.diskSelection = Set(model.cleanupReport!.safeItems.map(\.id))
            model.scanningDisk = false
            model.diskProgress = nil
            UserDefaults.standard.set(true, forKey: "review.disk.open")
            for kind in CleanupKind.allCases { UserDefaults.standard.set(true, forKey: "review.disk.\(kind.rawValue).open") }
            panel = AnyView(DiskPanel(model: model))
        case "share": panel = AnyView(ShareSheet(model: model, demoName: "Alex").background(Color(nsColor: .windowBackgroundColor)))
        case "ai-apps":
            model.aiApps = model.engine.aiApps()
            panel = AnyView(AIAppsPanel(model: model))
        case "updates":
            model.upgradeReport = UpgradeReport(ranAt: Date().addingTimeInterval(-180), upgraded: [], waiting: [], failures: [], outdated: [
                OutdatedItem(token: "cask:visual-studio-code", name: "Visual Studio Code", from: "1.106.0", to: "1.106.2", bundleID: "com.microsoft.VSCode"),
                OutdatedItem(token: "formula:ffmpeg", name: "ffmpeg", from: "8.0", to: "8.0.1"),
                OutdatedItem(token: "npm:vercel", name: "vercel", from: "48.1.0", to: "48.2.3")])
            panel = AnyView(UpdatesPanel(model: model))
        case "config": panel = AnyView(FilesPanel(area: .config, model: model))
        case "ai": panel = AnyView(FilesPanel(area: .ai, model: model))
        case "signin":
            model.signInQueue = [SignInItem(name: "1Password", bundleID: "com.1password.1password", hint: SignIn.hint(for: "1Password") ?? ""),
                                 SignInItem(name: "Slack", bundleID: "com.tinyspeck.slackmacgap", hint: SignIn.hint(for: "Slack") ?? ""),
                                 SignInItem(name: "WhatsApp", bundleID: "net.whatsapp.WhatsApp", hint: SignIn.hint(for: "WhatsApp") ?? "")]
            panel = AnyView(SignInPanel(model: model))
        default: return nil
        }
        return AnyView(panel.padding(22).frame(width: 680).background(Backdrop()))
    }
}
#endif


