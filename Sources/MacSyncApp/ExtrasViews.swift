import MacSyncCore
import SwiftUI

// Sections for config files, AI setup, app data, login items, packages and signing in.

/// Something that can be removed from this Mac or from every Mac.
struct RemoveTarget: Identifiable, Equatable {
    var token: String
    var name: String
    var id: String { token }
}

extension View {
    /// Asks whether to remove from all Macs or from this Mac only.
    func removeChoices(_ target: Binding<RemoveTarget?>, model: AppModel, what: String = "it") -> some View {
        confirmationDialog("Remove \(target.wrappedValue?.name ?? what)?",
                           isPresented: Binding(get: { target.wrappedValue != nil }, set: { if !$0 { target.wrappedValue = nil } })) {
            Button("Remove from All Macs", role: .destructive) {
                if let t = target.wrappedValue { model.removeExtra(t.token, name: t.name, everywhere: true) }
            }
            Button("Remove from This Mac Only") {
                if let t = target.wrappedValue { model.removeExtra(t.token, name: t.name, everywhere: false) }
            }
        } message: {
            Text(target.wrappedValue?.token.hasPrefix("file:") == true
                 ? "Files go to the Trash, where you can put them back. All Macs: each other Mac lists it under Removed. This Mac only: it stays on your other Macs and isn't taken here again."
                 : "All Macs: each other Mac lists it under Removed and removes it when you click there. This Mac only: your other Macs keep it, and it isn't offered here again.")
        }
    }
}

private func shortPath(_ path: String) -> String {
    path.replacingOccurrences(of: "~/Library/Application Support/", with: "~/…/")
}

private struct RowIcon: View {
    let symbol: String
    var tint: Color = .accentColor
    var body: some View {
        SettingsTile(symbol: symbol, color: tint, size: 26)
    }
}

/// The small arrow that opens a row, as Finder and System Settings use.
private struct Disclosure: View {
    let isOpen: Bool
    let toggle: () -> Void
    var body: some View {
        Button(action: { withAnimation(.easeInOut(duration: 0.2)) { toggle() } }) {
            Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                .rotationEffect(.degrees(isOpen ? 90 : 0))
                .frame(width: 14, height: 26).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isOpen ? "Hide files" : "Show files")
    }
}

/// Rows in one box with a line between each, as System Settings lists them.
private struct RowsBox<Item, ID: Hashable, Row: View>: View {
    let items: [Item]
    let id: KeyPath<Item, ID>
    @ViewBuilder let row: (Item) -> Row
    init(_ items: [Item], id: KeyPath<Item, ID>, @ViewBuilder row: @escaping (Item) -> Row) {
        self.items = items; self.id = id; self.row = row
    }
    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                row(item)
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .overlay(alignment: .top) { if index > 0 { Divider().padding(.leading, 12) } }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .insetGroup()
    }
}

private struct BusyOrError: View {
    @ObservedObject var model: AppModel
    let token: String
    var body: some View {
        if model.extraBusy.contains(token) { ProgressView().controlSize(.small) }
        else if let error = model.extraErrors[token] { Text(error).font(.caption).foregroundStyle(Color.warning).lineLimit(2) }
    }
}

// MARK: Files

struct FilesPanel: View {
    let area: FileArea
    @ObservedObject var model: AppModel
    @AppStorage private var open: Bool
    /// The list of files kept back for a secret: folded until opened, since it rarely changes.
    @AppStorage private var keptOpen: Bool
    @State private var expanded: Set<String> = []
    @State private var remove: RemoveTarget?

    init(area: FileArea, model: AppModel) {
        self.area = area
        self.model = model
        _open = AppStorage(wrappedValue: false, "review.files.\(area.rawValue).open")
        _keptOpen = AppStorage(wrappedValue: false, "review.files.\(area.rawValue).kept.open")
    }

    private var title: String { ["config": "Config files", "ai": "AI setup", "appData": "App data", "dev": "Developer setup"][area.rawValue] ?? "" }
    private var symbol: String { ["config": "doc.text.fill", "ai": "sparkles", "appData": "tray.full.fill", "dev": "hammer.fill"][area.rawValue] ?? "doc" }
    private var about: String {
        switch area {
        case .config: return "Shell, Git, editors, terminals, Raycast and your fonts"
        case .ai: return "Skills, agents, rules, CLAUDE.md, settings and MCP servers for Claude, Codex and Cursor"
        case .appData: return "Presets and settings for apps such as Photoshop, Camera Raw and iStat Menus"
        case .dev: return "Xcode themes, key bindings, snippets and templates; Android Studio keymaps, code styles, colors and templates. Simulators and the Android SDK are under Extensions and packages"
        }
    }

    private var changes: [FileChange] { (model.overview?.extras.files ?? []).filter { $0.area == area } }
    private var kept: [KeptFile] { (model.overview?.extras.kept ?? []).filter { $0.area == area } }
    private var shared: [SharedFileInfo] { (model.overview?.extras.shared ?? []).filter { $0.area == area } }
    private var skipped: Set<String> { Set(model.overview?.skippedApps ?? []) }

    var body: some View {
        if !changes.isEmpty || !kept.isEmpty || !shared.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                let on = changes.filter { !skipped.contains($0.token) }.count
                PanelHeader(symbol: symbol, title: title,
                            subtitle: changes.isEmpty ? "\(shared.filter { !$0.localOnly }.count.formatted()) files the same on your Macs"
                                : "\(changes.count.formatted()) from your other Macs",
                            isExpanded: $open) {
                    if !changes.isEmpty {
                        AllSwitch(onCount: on, total: changes.count) { model.setSkipped(tokens: changes.map(\.token), !$0) }
                    } else if !shared.isEmpty {
                        // Nothing incoming: the switch is for what this Mac shares.
                        AllSwitch(onCount: shared.filter { !$0.localOnly }.count, total: shared.count) { on in
                            model.setFilesLocalOnly(shared.map(\.path), !on)
                        }
                    }
                }
                if open {
                    Text(about).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if !changes.isEmpty {
                        // Many files from one place (a folder of skills) fold into one row.
                        let groups = Dictionary(grouping: changes, by: \.group).sorted { $0.key < $1.key }
                        RowsBox(groups, id: \.key) { entry in
                            let (group, items) = (entry.key, entry.value)
                            Group {
                                if items.count <= 6 {
                                    ForEach(items) { change in changeRow(change) }
                                } else {
                                    changeGroupRow(group, items)
                                    if expanded.contains("changes:" + group) {
                                        ForEach(items.prefix(60)) { change in changeRow(change) }
                                        if items.count > 60 {
                                            Text("and \(items.count - 60) more").font(.caption).foregroundStyle(.secondary).padding(.leading, 48)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    if !kept.isEmpty { keptList }
                    if !shared.isEmpty { sharedList }
                }
            }
            .padding(16)
            .glassPanel()
            .removeChoices($remove, model: model)
        }
    }

    private func changeGroupRow(_ group: String, _ items: [FileChange]) -> some View {
        let on = items.filter { !skipped.contains($0.token) }.count
        let sources = Set(items.map(\.sourceMachine)).sorted().joined(separator: ", ")
        let waiting = items.filter(\.waiting).count
        let key = "changes:" + group
        return HStack(spacing: 10) {
            Disclosure(isOpen: expanded.contains(key)) { if expanded.contains(key) { expanded.remove(key) } else { expanded.insert(key) } }
            RowIcon(symbol: items[0].symbol)
            VStack(alignment: .leading, spacing: 1) {
                Text(group).font(.body.weight(.medium))
                Text("\(items.count) files from \(sources)" + (waiting > 0 ? " · \(waiting) still arriving through iCloud" : ""))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Toggle(group, isOn: Binding(get: { on == items.count }, set: { model.setSkipped(tokens: items.map(\.token), !$0) }))
                .toggleStyle(.switch).labelsHidden().controlSize(.small)
        }
    }

    private func changeRow(_ change: FileChange) -> some View {
        let on = !skipped.contains(change.token)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                RowIcon(symbol: change.symbol)
                VStack(alignment: .leading, spacing: 1) {
                    Text(shortPath(change.path)).font(.body.weight(.medium).monospaced()).lineLimit(1).truncationMode(.middle)
                    Text("\(change.group) · \(change.isNew ? "new" : "changed") on \(change.sourceMachine) · \(change.detail)")
                        .font(.caption).foregroundStyle(change.waiting ? Color.warning : Color.secondary).lineLimit(1)
                }
                Spacer(minLength: 8)
                BusyOrError(model: model, token: change.token)
                if !change.preview.isEmpty {
                    Button { if expanded.contains(change.path) { expanded.remove(change.path) } else { expanded.insert(change.path) } } label: {
                        Image(systemName: expanded.contains(change.path) ? "eye.slash" : "eye")
                    }
                    .buttonStyle(.plain).foregroundStyle(.secondary).help("Show what changes")
                }
                Button { remove = RemoveTarget(token: change.token, name: shortPath(change.path)) } label: { Image(systemName: "trash") }
                    .buttonStyle(.plain).foregroundStyle(.secondary).help("Remove from this Mac or all Macs")
                Toggle("", isOn: Binding(get: { on }, set: { model.setSkipped(tokens: [change.token], !$0) }))
                    .toggleStyle(.switch).labelsHidden().controlSize(.small)
                    .help(on ? "Taken when you press Apply" : "Not taken on this Mac")
            }
            if expanded.contains(change.path) {
                VStack(alignment: .leading, spacing: 1) {
                    ForEach(Array(change.preview.enumerated()), id: \.offset) { _, line in
                        Text(line).font(.caption.monospaced())
                            .foregroundStyle(line.hasPrefix("+") ? Color.green : line.hasPrefix("−") ? Color.red : .secondary)
                            .lineLimit(1)
                    }
                }
                .padding(8).frame(maxWidth: .infinity, alignment: .leading)
                .background(.black.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
                .padding(.leading, 40)
            }
        }
        .opacity(on ? 1 : 0.5)
    }

    /// Files held back for a secret: a white box like the others, its first row opening the list.
    private var keptList: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 0) {
                Button { withAnimation(.easeInOut(duration: 0.2)) { keptOpen.toggle() } } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(.secondary)
                            .rotationEffect(.degrees(keptOpen ? 90 : 0)).frame(width: 14)
                        RowIcon(symbol: "key.fill", tint: .orange)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Kept on this Mac").font(.body.weight(.medium))
                            Text("\(kept.count) file\(kept.count == 1 ? "" : "s") with a key, token or password, never sent")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(keptOpen ? "Hide files kept on this Mac" : "Show files kept on this Mac")
                if keptOpen {
                    ForEach(kept) { file in
                        let full = NSString(string: file.path).expandingTildeInPath
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text((file.path as NSString).lastPathComponent).lineLimit(1)
                                Text(shortPath((file.path as NSString).deletingLastPathComponent) + " · " + file.reason)
                                    .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                            }
                            .help(file.path)
                            Spacer(minLength: 8)
                            Button { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: full)]) } label: {
                                Image(systemName: "magnifyingglass")
                            }
                            .buttonStyle(.plain).foregroundStyle(.secondary).help("Show in Finder")
                        }
                        .padding(.leading, 60).padding(.trailing, 12).padding(.vertical, 7)
                        .overlay(alignment: .top) { Divider().padding(.leading, 60) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .insetGroup()
            if keptOpen {
                Text("To share one, move the secret into a file MacSync never copies (like ~/.zshrc.local or ~/.secrets) and load it from there.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
            }
        }
    }

    private var sharedList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Shared from this Mac").font(.headline).padding(.leading, 2)
                .padding(.top, changes.isEmpty && kept.isEmpty ? 0 : 6)
            let groups = Dictionary(grouping: shared, by: \.group).sorted { $0.key < $1.key }
            RowsBox(groups, id: \.key) { entry in
            let (group, files) = (entry.key, entry.value)
            Group {
                let sent = files.filter { !$0.localOnly }.count
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 10) {
                        Disclosure(isOpen: expanded.contains(group)) {
                            if expanded.contains(group) { expanded.remove(group) } else { expanded.insert(group) }
                        }
                        RowIcon(symbol: files[0].symbol)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(group).font(.body.weight(.medium))
                            Text(sent == files.count ? "\(files.count.formatted()) file\(files.count == 1 ? "" : "s")"
                                 : "\(sent.formatted()) of \(files.count.formatted()) files shared")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Toggle(group, isOn: Binding(get: { sent == files.count }, set: { model.setFilesLocalOnly(files.map(\.path), !$0) }))
                            .toggleStyle(.switch).labelsHidden().controlSize(.small)
                            .help(sent == files.count ? "Sent to your other Macs" : "Some kept to this Mac")
                    }
                    if expanded.contains(group) {
                        ForEach(files.prefix(40)) { file in
                            HStack(spacing: 8) {
                                Text(shortPath(file.path)).font(.caption.monospaced()).lineLimit(1).truncationMode(.middle)
                                Spacer()
                                BusyOrError(model: model, token: "file:" + file.path)
                                Button { remove = RemoveTarget(token: "file:" + file.path, name: shortPath(file.path)) } label: { Image(systemName: "trash") }
                                    .buttonStyle(.plain).foregroundStyle(.secondary).help("Remove from this Mac or all Macs")
                                Toggle("", isOn: Binding(get: { !file.localOnly }, set: { model.setFilesLocalOnly([file.path], !$0) }))
                                    .toggleStyle(.switch).labelsHidden().controlSize(.mini)
                                    .help(file.localOnly ? "Kept to this Mac" : "Sent to your other Macs")
                            }
                            .opacity(file.localOnly ? 0.5 : 1)
                            .padding(.leading, 60)
                        }
                        if files.count > 40 {
                            Text("and \(files.count - 40) more").font(.caption).foregroundStyle(.secondary).padding(.leading, 60)
                        }
                    }
                }
            }
            }
        }
    }
}

// MARK: Removed elsewhere

struct ExtrasRemovedPanel: View {
    @ObservedObject var model: AppModel
    @AppStorage("review.extrasRemoved.open") private var open = false

    private var list: [AppRemoval] { model.overview?.extras.toRemove ?? [] }

    var body: some View {
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                PanelHeader(symbol: "trash.fill", title: "Files and tools removed on your other Macs",
                            subtitle: "\(list.count) still on this Mac · files go to the Trash", isExpanded: $open) {
                    Button("Remove All") { for item in list { model.removeExtra(item.token, name: item.name, everywhere: false) } }
                        .glassButton().controlSize(.small)
                }
                if open {
                    ForEach(list, id: \.token) { item in
                        HStack(spacing: 12) {
                            RowIcon(symbol: item.token.hasPrefix("file:") ? "doc" : item.token.hasPrefix("login:") ? "power" : "shippingbox", tint: .red)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.name).font(.body.weight(.medium)).lineLimit(1)
                                Text("Removed on \(item.fromMachine)").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            BusyOrError(model: model, token: item.token)
                            Button("Keep Here") { model.keepExtraHere(item.token) }.glassButton().controlSize(.small)
                            Button("Remove") { model.removeExtra(item.token, name: item.name, everywhere: false) }.primaryGlassButton().controlSize(.small)
                        }
                        .padding(.horizontal, 8).padding(.vertical, 4)
                    }
                }
            }
            .padding(16)
            .glassPanel()
        }
    }
}

// MARK: Login items

struct LoginItemsPanel: View {
    @ObservedObject var model: AppModel
    @AppStorage("review.loginItems.open") private var open = false
    @State private var remove: RemoveTarget?

    private var missing: [LoginItem] { model.overview?.extras.loginItems ?? [] }
    private var mine: [LoginItem] { model.overview?.extras.installedLoginItems ?? [] }
    private var skipped: Set<String> { Set(model.overview?.skippedApps ?? []) }
    private var issue: String? { model.overview?.extras.issues.first { $0.hasPrefix("Login items") } }
    private var localOnly: Set<String> { Set(model.overview?.extras.localOnly ?? []) }

    var body: some View {
        if !missing.isEmpty || !mine.isEmpty || issue != nil {
            VStack(alignment: .leading, spacing: 12) {
                PanelHeader(symbol: "power", title: "Login items",
                            subtitle: missing.isEmpty ? "\(mine.count) open at login · the same on your Macs"
                                : "\(missing.count) open at login on your other Macs · added when you press Apply",
                            isExpanded: $open) {
                    if !missing.isEmpty {
                        AllSwitch(onCount: missing.filter { !skipped.contains($0.token) }.count, total: missing.count) {
                            model.setSkipped(tokens: missing.map(\.token), !$0)
                        }
                    } else if !mine.isEmpty {
                        // Nothing incoming: the switch is for what this Mac shares.
                        AllSwitch(onCount: mine.filter { !localOnly.contains($0.token) }.count, total: mine.count) { on in
                            model.setFilesLocalOnly(mine.map(\.token), !on)
                        }
                    }
                }
                if open {
                    if let issue {
                        Label(issue, systemImage: "lock.shield").font(.caption).foregroundStyle(Color.warning)
                    }
                    ForEach(missing) { item in
                        let on = !skipped.contains(item.token)
                        HStack(spacing: 12) {
                            appIcon(item)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.name).font(.body.weight(.medium))
                                Text("Opens at login on \((model.overview?.extras.loginItemSources[item.token] ?? []).joined(separator: ", "))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button { remove = RemoveTarget(token: item.token, name: item.name) } label: { Image(systemName: "trash") }
                                .buttonStyle(.plain).foregroundStyle(.secondary)
                            Toggle("", isOn: Binding(get: { on }, set: { model.setSkipped(tokens: [item.token], !$0) }))
                                .toggleStyle(.switch).labelsHidden().controlSize(.small)
                        }
                        .opacity(on ? 1 : 0.5)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                    }
                    if !mine.isEmpty {
                        Text("Open at login on this Mac").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            .textCase(.uppercase).padding(.top, missing.isEmpty ? 0 : 6)
                        ForEach(mine) { item in
                            HStack(spacing: 10) {
                                appIcon(item)
                                Text(item.name).font(.body)
                                Spacer()
                                BusyOrError(model: model, token: item.token)
                                Toggle("", isOn: Binding(get: { !localOnly.contains(item.token) },
                                                         set: { model.setFilesLocalOnly([item.token], !$0) }))
                                    .toggleStyle(.switch).labelsHidden().controlSize(.mini)
                                    .help(localOnly.contains(item.token) ? "Only on this Mac" : "Sent to your other Macs")
                                Button { remove = RemoveTarget(token: item.token, name: item.name) } label: { Image(systemName: "trash") }
                                    .buttonStyle(.plain).foregroundStyle(.secondary).help("Remove from this Mac or all Macs")
                            }
                            .padding(.horizontal, 8).padding(.vertical, 2)
                        }
                    }
                }
            }
            .padding(16)
            .glassPanel()
            .removeChoices($remove, model: model)
        }
    }

    @ViewBuilder private func appIcon(_ item: LoginItem) -> some View {
        if let image = model.icon(forApp: item.bundleID) {
            Image(nsImage: image).resizable().frame(width: 28, height: 28)
        } else {
            RowIcon(symbol: "power")
        }
    }
}

// MARK: Packages

struct PackagesPanel: View {
    @ObservedObject var model: AppModel
    @AppStorage("review.packages.open") private var open = false
    @State private var shownKinds: Set<String> = []
    @State private var remove: RemoveTarget?

    private var missing: [PackageItem] { model.overview?.extras.packages ?? [] }
    private var mine: [PackageItem] { model.overview?.extras.installedPackages ?? [] }
    private var skipped: Set<String> { Set(model.overview?.skippedApps ?? []) }

    var body: some View {
        if !missing.isEmpty || !mine.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                PanelHeader(symbol: "puzzlepiece.extension.fill", title: "Extensions, plugins and packages",
                            subtitle: missing.isEmpty ? "\(mine.count) on this Mac · the same on your Macs"
                                : "\(missing.count) from your other Macs · Homebrew taps, VS Code and Cursor extensions, npm, uv, Claude Code plugins, Steam",
                            isExpanded: $open) {
                    if !missing.isEmpty {
                        AllSwitch(onCount: missing.filter { !skipped.contains($0.token) }.count, total: missing.count) {
                            model.setSkipped(tokens: missing.map(\.token), !$0)
                        }
                    }
                }
                if open {
                    let groups = Dictionary(grouping: missing, by: \.kind)
                    ForEach(Packages.kinds.filter { groups[$0.kind] != nil }, id: \.kind) { kind in
                        VStack(alignment: .leading, spacing: 2) {
                            Label(kind.label, systemImage: kind.symbol).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            ForEach(groups[kind.kind] ?? []) { item in packageRow(item, symbol: kind.symbol) }
                        }
                    }
                    if !mine.isEmpty { mineList }
                }
            }
            .padding(16)
            .glassPanel()
            .removeChoices($remove, model: model)
        }
    }

    private func packageRow(_ item: PackageItem, symbol: String) -> some View {
        let on = !skipped.contains(item.token)
        return HStack(spacing: 12) {
            RowIcon(symbol: symbol)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name).font(.body.weight(.medium)).lineLimit(1)
                Text("On \(item.fromMachines.joined(separator: ", "))").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button { remove = RemoveTarget(token: item.token, name: item.name) } label: { Image(systemName: "trash") }
                .buttonStyle(.plain).foregroundStyle(.secondary).help("Remove from this Mac or all Macs")
            Toggle("", isOn: Binding(get: { on }, set: { model.setSkipped(tokens: [item.token], !$0) }))
                .toggleStyle(.switch).labelsHidden().controlSize(.small)
        }
        .opacity(on ? 1 : 0.5)
        .padding(.horizontal, 8).padding(.vertical, 3)
    }

    private var mineList: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("On this Mac").font(.caption.weight(.semibold)).foregroundStyle(.secondary).textCase(.uppercase)
                .padding(.top, missing.isEmpty ? 0 : 6)
            let groups = Dictionary(grouping: mine, by: \.kind)
            ForEach(Packages.kinds.filter { groups[$0.kind] != nil }, id: \.kind) { kind in
                let items = groups[kind.kind] ?? []
                HStack(spacing: 10) {
                    RowIcon(symbol: kind.symbol)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(kind.label).font(.body.weight(.medium))
                        Text("\(items.count) on this Mac").font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(shownKinds.contains(kind.kind) ? "Hide" : "Show") {
                        withAnimation { if shownKinds.contains(kind.kind) { shownKinds.remove(kind.kind) } else { shownKinds.insert(kind.kind) } }
                    }
                    .buttonStyle(.link).font(.callout)
                }
                .padding(.horizontal, 8).padding(.vertical, 3)
                if shownKinds.contains(kind.kind) {
                    ForEach(items) { item in
                        HStack(spacing: 8) {
                            Text(item.name).font(.callout).lineLimit(1)
                            Spacer()
                            BusyOrError(model: model, token: item.token)
                            Button { remove = RemoveTarget(token: item.token, name: item.name) } label: { Image(systemName: "trash") }
                                .buttonStyle(.plain).foregroundStyle(.secondary).help("Remove from this Mac or all Macs")
                        }
                        .padding(.leading, 46).padding(.trailing, 8)
                    }
                }
            }
        }
    }
}

// MARK: Signing in

struct SignInPanel: View {
    @ObservedObject var model: AppModel
    @AppStorage("review.signIn.open") private var open = false

    var body: some View {
        if !model.signInQueue.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                PanelHeader(symbol: "person.badge.key.fill", title: "Sign in to new apps",
                            subtitle: "\(model.signInQueue.count) app\(model.signInQueue.count == 1 ? "" : "s") MacSync installed need\(model.signInQueue.count == 1 ? "s" : "") your account",
                            isExpanded: $open) {
                    Button("Clear") { for item in model.signInQueue { model.signInDone(item) } }
                        .glassButton().controlSize(.small).help("Take them all off this list")
                }
                if open {
                    ForEach(model.signInQueue) { item in
                        HStack(spacing: 12) {
                            if let image = model.icon(forApp: item.bundleID) {
                                Image(nsImage: image).resizable().frame(width: 30, height: 30)
                            } else {
                                RowIcon(symbol: "person.crop.circle")
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.name).font(.body.weight(.medium))
                                Text(item.hint).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer()
                            Button("Sign In") { model.openForSignIn(item) }.primaryGlassButton().controlSize(.small)
                                .help("Opens \(item.name) so you can sign in")
                            Button { model.signInDone(item) } label: { Image(systemName: "checkmark") }
                                .glassButton().controlSize(.small).help("Signed in: take it off the list")
                        }
                        .padding(.horizontal, 8).padding(.vertical, 3)
                    }
                    Text("Your password manager is first, so it can fill in the rest. MacSync only opens each app; it never types a password.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .padding(16)
            .glassPanel()
        }
    }
}

// MARK: Updates

struct UpdatesPanel: View {
    @ObservedObject var model: AppModel

    static func kind(_ token: String) -> String {
        switch Packages.kind(token) {
        case "cask": return "Homebrew app"
        case "adopt": return "updates itself; Homebrew takes it over"
        case "mas": return "App Store"
        case "formula": return "Homebrew tool"
        case "npm": return "npm"
        case "uv": return "uv"
        default: return ""
        }
    }
    @AppStorage("review.homebrew.open") private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            let report = model.upgradeReport
            PanelHeader(symbol: "mug.fill", title: "App Updates",
                        subtitle: model.upgrading ? (model.work["brew"]?.line ?? "Checking Homebrew for newer versions…")
                            : report.map { "\($0.summary) · checked \($0.ranAt.formatted(.relative(presentation: .named)))" }
                            ?? "Homebrew apps and tools, apps that update themselves (ChatGPT, Claude, Grok), App Store apps, npm and uv",
                        isExpanded: $open) {
                Toggle("Install automatically", isOn: $model.autoUpgrade).toggleStyle(.switch).controlSize(.small)
                    .help("Checks on open and every six hours, and installs what's new. Off: lists them for you to update.")
                let outdated = report?.outdated ?? []
                if !outdated.isEmpty {
                    Button("Update All (\(outdated.count))") { model.upgrade(outdated) }
                        .primaryGlassButton().controlSize(.small).disabled(model.upgrading)
                }
                Button(model.upgrading ? "Checking…" : "Check Again") { if model.autoUpgrade { model.upgradeAll() } else { model.checkUpgrades() } }
                    .help(model.autoUpgrade ? "Look for newer versions and install them" : "Look for newer versions")
                    .glassButton().controlSize(.small).disabled(model.upgrading)
            }
            if open {
                Text(model.autoUpgrade
                      ? "Checks when MacSync opens and every six hours, and installs every new version. Apps you have open update when you quit them."
                      : "Checks when MacSync opens and every six hours, and lists new versions here for you to update.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if open, let report {
                let outdated = report.outdated ?? []
                if !outdated.isEmpty {
                    Text("Newer versions are out. Update them one at a time, or all at once.")
                        .font(.caption).foregroundStyle(.secondary)
                    ForEach(outdated) { item in
                        HStack(spacing: 12) {
                            if let image = model.icon(forApp: item.bundleID) { Image(nsImage: image).resizable().frame(width: 28, height: 28) }
                            else { RowIcon(symbol: item.token.hasPrefix("cask:") ? "app.dashed" : "terminal") }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.name).font(.body.weight(.medium)).lineLimit(1)
                                Text("\(item.shownFrom) → \(item.shownTo) · \(Self.kind(item.token))").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer()
                            if model.upgradeBusy.contains(item.token) { ProgressView().controlSize(.small) }
                            else { Button("Update") { model.upgrade([item]) }.glassButton().controlSize(.small).disabled(model.upgrading) }
                        }
                        .padding(.horizontal, 8).padding(.vertical, 3)
                    }
                }
                if !report.waiting.isEmpty {
                    Text(model.autoUpgrade ? "Open right now, so they update when you quit them. Quit and Update does it now and opens the app again."
                         : "Open right now, so they wait. Quit and Update closes the app, updates it and opens it again.")
                        .font(.caption).foregroundStyle(.secondary)
                    ForEach(report.waiting) { item in
                        HStack(spacing: 12) {
                            if let image = model.icon(forApp: item.bundleID) { Image(nsImage: image).resizable().frame(width: 28, height: 28) }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.name).font(.body.weight(.medium))
                                Text("\(item.shownFrom) → \(item.shownTo)").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if model.upgradeBusy.contains(item.token) { ProgressView().controlSize(.small) }
                            else { Button("Quit and Update") { model.upgradeNow(item) }.primaryGlassButton().controlSize(.small) }
                        }
                        .padding(.horizontal, 8).padding(.vertical, 3)
                    }
                }
                if !report.upgraded.isEmpty {
                    Text("Updated: " + report.upgraded.map { "\($0.name) \($0.shownTo)" }.joined(separator: ", "))
                        .font(.caption).foregroundStyle(.secondary).lineLimit(3)
                }
                ForEach(report.failures, id: \.self) { failure in
                    Label(failure, systemImage: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(Color.warning).lineLimit(2)
                }
            }
        }
        .padding(16)
        .glassPanel()
    }
}

// MARK: AI apps

struct AIAppsPanel: View {
    @ObservedObject var model: AppModel
    @AppStorage("review.ai.open") private var open = false
    @AppStorage("review.ai.missing.open") private var showMissing = true

    private var missing: [AIAppStatus] { model.aiApps.filter { !$0.isInstalled } }
    private var installed: [AIAppStatus] { model.aiApps.filter(\.isInstalled) }
    private var toUpdate: [AIAppStatus] { installed.filter(\.needsUpdate) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // The apps here, in their own box.
            VStack(alignment: .leading, spacing: 12) {
                PanelHeader(symbol: "sparkles", title: "AI apps",
                            subtitle: model.aiApps.isEmpty ? "Loading the well-known AI apps…"
                                : "\(installed.count) of \(model.aiApps.count) on this Mac" + (toUpdate.isEmpty ? "" : " · \(toUpdate.count) to update"),
                            isExpanded: $open) {
                    if !toUpdate.isEmpty {
                        Button("Update All \(toUpdate.count)") { model.updateAI(toUpdate) }.glassButton().controlSize(.small)
                    }
                }
                if open {
                    Text("Installed on all Macs, an app is offered on your other Macs too, and App Updates keeps it current.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if !installed.isEmpty { RowsBox(installed, id: \.id) { row($0) } }
                }
            }
            .padding(16)
            .glassPanel()

            // The ones to get, in a box of their own that folds away.
            if !missing.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    PanelHeader(symbol: "arrow.down.circle", title: "Not on this Mac yet",
                                subtitle: "\(missing.count) more AI apps · ChatGPT, Gemini, Grok, Copilot, Perplexity and others",
                                isExpanded: $showMissing) {
                        Menu("Install All \(missing.count)") {
                            Button("On All Macs") { model.installAI(missing, everywhere: true) }
                            Button("On This Mac Only") { model.installAI(missing, everywhere: false) }
                        }
                        .menuStyle(.button).fixedSize().controlSize(.small)
                    }
                    if showMissing {
                        Text("Homebrew apps install by themselves; App Store apps open their page.")
                            .font(.caption).foregroundStyle(.secondary)
                        RowsBox(missing, id: \.id) { row($0) }
                    }
                }
                .padding(16)
                .glassPanel()
            }
        }
        .onAppear { if model.aiApps.isEmpty { model.loadAIApps() } }
    }

    private func row(_ status: AIAppStatus) -> some View {
        let token = status.missing.app.token
        return HStack(spacing: 12) {
            Group {
                if let path = status.installedPath { Image(nsImage: NSWorkspace.shared.icon(forFile: path)).resizable() }
                else if let image = model.icon(for: status.missing) { Image(nsImage: image).resizable() }
                else {
                    Text(String(status.app.name.prefix(1))).font(.system(size: 15, weight: .bold, design: .rounded)).foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(LinearGradient(colors: [Color(red: 0.55, green: 0.36, blue: 0.97), Color(red: 0.2, green: 0.5, blue: 1.0)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 7))
                }
            }
            .frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: 1) {
                Text(status.app.name).font(.body.weight(.medium)).lineLimit(1)
                Text([status.app.maker,
                      status.isInstalled ? status.installedVersion.map { "Installed \($0)" } : nil,
                      status.needsUpdate ? status.latestVersion.map { "\($0) available" } : nil,
                      { if case .appStore = status.app.source { return "App Store" }; return nil }()]
                        .compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 8)
            if model.getting.contains(token) || model.upgradeBusy.contains("cask:" + status.app.id) || model.upgradeBusy.contains("adopt:" + status.app.id) {
                ProgressView().controlSize(.small)
            } else if let result = model.gotten[token], !status.isInstalled, result.outcome == .failed {
                Text(result.message ?? "Didn't install").font(.caption).foregroundStyle(Color.warning).lineLimit(2).frame(maxWidth: 200)
            } else if status.needsUpdate {
                Button("Update") { model.updateAI([status]) }.primaryGlassButton().controlSize(.small)
            } else if status.isInstalled {
                Label("Installed", systemImage: "checkmark.circle.fill").font(.callout).foregroundStyle(.green)
            } else {
                Menu {
                    Button("Install on All Macs") { model.installAI([status], everywhere: true) }
                    Button("Install on This Mac Only") { model.installAI([status], everywhere: false) }
                } label: {
                    Text({ if case .appStore = status.app.source { return "Get" }; return "Install" }())
                } primaryAction: { model.installAI([status], everywhere: true) }
                .menuStyle(.button).fixedSize().controlSize(.small)
            }
        }
    }
}
