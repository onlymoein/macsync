import AppKit
import MacSyncCore

/// An app to sign in to, with how.
struct SignInItem: Codable, Equatable, Identifiable {
    var name: String
    var bundleID: String?
    var hint: String
    var id: String { bundleID ?? name }

    /// v2: only apps MacSync itself installed. The first list also held every app on the Mac.
    static let key = "signIn.queue.v2"
    static func load() -> [SignInItem] {
        (UserDefaults.standard.data(forKey: key)).flatMap { try? JSONDecoder().decode([SignInItem].self, from: $0) } ?? []
    }
    static func save(_ items: [SignInItem]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(items), forKey: key)
    }
}

extension AppModel {
    // MARK: Files, login items, packages

    func removeExtra(_ token: String, name: String, everywhere: Bool) {
        guard !extraBusy.contains(token) else { return }
        extraBusy.insert(token)
        extraErrors[token] = nil
        let engine = engine
        Task {
            let result = await Blocking { engine.removeExtra(token, name: name, everywhere: everywhere) }.value
            extraBusy.remove(token)
            if case .failure(let error) = result { extraErrors[token] = error.localizedDescription }
            // Taken off this Mac only: stop offering it here too.
            else if !everywhere && !token.hasPrefix("file:") { _ = await Blocking { try? engine.setSkipped([token], true) }.value }
            runSync(refreshInventory: false)
        }
    }

    func keepExtraHere(_ token: String) {
        let engine = engine
        Task { _ = await Blocking { try? engine.keepExtraHere(token) }.value; runSync(refreshInventory: false) }
    }

    func cancelExtraRemoval(_ token: String) {
        let engine = engine
        Task { _ = await Blocking { try? engine.cancelExtraRemoval(token) }.value; runSync(refreshInventory: false) }
    }

    func setFilesLocalOnly(_ paths: [String], _ localOnly: Bool) {
        let engine = engine
        Task { _ = await Blocking { try? engine.setFilesLocalOnly(paths, localOnly) }.value; runSync(refreshInventory: false) }
    }

    // MARK: Keeping apps and tools up to date

    /// Runs on open and after a sync, at most every six hours.
    func upgradeIfDue() {
        sendInstallCount()
        // Read again each time: an app may have updated itself since the check.
        if !upgrading, upgradeBusy.isEmpty, let report = engine.upgrader.lastReport(), report != upgradeReport { upgradeReport = report }
        // Not while apps install: both need Homebrew, which does one job at a time.
        guard !upgrading, !isApplying, getting.isEmpty, craftBusy.isEmpty, engine.upgrader.isDue() else { return }
        if autoUpgrade && !cloudRules.isOff(.autoUpgrade) { upgradeAll() } else { checkUpgrades() }
    }

    /// Updates an app that was waiting as soon as it's quit. A moment later, so an app that's only
    /// restarting, or replacing itself, is left alone.
    func watchForQuitApps() {
        Task { @MainActor [weak self] in
            for await note in NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.didTerminateApplicationNotification) {
                guard let self else { return }
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                if let id = app?.bundleIdentifier { self.moveWaitingDiskItems(quit: id) }
                guard let id = app?.bundleIdentifier, self.upgradeReport?.waiting.contains(where: { $0.bundleID == id }) == true else { continue }
                Task { @MainActor [weak self] in
                    try? await Task.sleep(nanoseconds: 20_000_000_000)
                    guard let self, self.autoUpgrade, !self.cloudRules.isOff(.autoUpgrade), !self.upgrading, !self.isApplying,
                          self.getting.isEmpty, self.craftBusy.isEmpty, self.upgradeBusy.isEmpty,
                          let item = self.engine.upgrader.waitingItem(quit: id) else { return }
                    self.upgrade([item])
                }
            }
        }
    }

    /// Fetches the rules file (at most every six hours). A new one can change which apps count as
    /// missing, so the overview is worked out again once.
    func refreshCloudRules() {
        let store = engine.cloudRules
        Task {
            _ = await Blocking { store.refresh() }.value
            let rules = store.current()
            guard rules != cloudRules else { return }
            let first = cloudRules.version == 0 && rules.version == 0
            cloudRules = rules
            if !first { runSync(refreshInventory: false) }
        }
    }

    /// Looks for newer versions and lists them, without installing anything.
    func checkUpgrades() {
        guard !upgrading else { return }
        upgrading = true
        let upgrader = engine.upgrader
        Task {
            let report = await Blocking { upgrader.check() }.value
            upgrading = false
            upgradeReport = report
        }
    }

    /// Updates the ones listed (all of them, or one row).
    func upgrade(_ items: [OutdatedItem]) {
        guard !upgrading, !items.isEmpty else { return }
        upgrading = true
        for item in items { upgradeBusy.insert(item.token) }
        let upgrader = engine.upgrader
        let ids = Dictionary(items.map { ($0.name, $0.token) }, uniquingKeysWith: { a, _ in a })
        work["brew"] = WorkProgress(verb: "Updating with Homebrew", names: items.map(\.name))
        Task {
            let report = await Blocking { upgrader.upgrade(items) { message in
                Task { @MainActor [weak self] in self?.advance("brew", message: message, ids: ids) }
            } }.value
            work["brew"] = nil
            workCurrent["brew"] = nil
            for item in items { upgradeBusy.remove(item.token) }
            upgrading = false
            progress = nil
            upgradeReport = report
            if !report.upgraded.isEmpty { runSync(refreshInventory: true) }
        }
    }

    func upgradeAll() {
        guard !upgrading else { return }
        upgrading = true
        let upgrader = engine.upgrader
        // The list from the last check gives the bar its steps: "2 of 5 · netlify-cli".
        let items = upgradeReport?.outdated ?? []
        let ids = Dictionary(items.map { ($0.name, $0.token) }, uniquingKeysWith: { a, _ in a })
        if !items.isEmpty { work["brew"] = WorkProgress(verb: "Updating", names: items.map(\.name)) }
        Task {
            let report = await Blocking { upgrader.upgradeAll { message in
                Task { @MainActor [weak self] in
                    if self?.work["brew"] != nil { self?.advance("brew", message: message, ids: ids) } else { self?.progress = message }
                }
            } }.value
            work["brew"] = nil
            workCurrent["brew"] = nil
            upgrading = false
            progress = nil
            upgradeReport = report
            if !report.upgraded.isEmpty { runSync(refreshInventory: true) }
        }
    }

    /// Quits an open app, updates it, and opens it again.
    func upgradeNow(_ item: OutdatedItem) {
        guard !upgradeBusy.contains(item.token) else { return }
        upgradeBusy.insert(item.token)
        let upgrader = engine.upgrader
        Task {
            let result = await Blocking { upgrader.upgradeNow(item) }.value
            upgradeBusy.remove(item.token)
            upgradeReport = upgrader.lastReport()
            if case .failure(let error) = result { upgradeReport?.failures.append("\(item.name): \(error.localizedDescription)") }
        }
    }

    // MARK: Signing in

    /// After MacSync installs an app that needs an account, it's listed so you can sign in.
    func addToSignIn(name: String, bundleID: String?) {
        let lower = name.lowercased()
        // Helpers and command-line parts of an app (1Password CLI, 1Password for Safari) sign in through the app.
        guard !["cli", "for safari", "helper", "extension", "code"].contains(where: { lower.hasSuffix($0) }),
              let hint = SignIn.hint(for: name) ?? bundleID.flatMap({ SignIn.hint(for: $0) }),
              !signInQueue.contains(where: { $0.name == name }) else { return }
        signInQueue.append(SignInItem(name: name, bundleID: bundleID, hint: hint))
        sortSignIn()
    }

    func signInDone(_ item: SignInItem) {
        signInQueue.removeAll { $0.id == item.id }
        SignInItem.save(signInQueue)
    }

    func openForSignIn(_ item: SignInItem) {
        if let id = item.bundleID, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        } else {
            NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/\(item.name).app"))
        }
    }

    private func sortSignIn() {
        signInQueue.sort { (SignIn.goesFirst($0.name) ? 0 : 1, $0.name) < (SignIn.goesFirst($1.name) ? 0 : 1, $1.name) }
        SignInItem.save(signInQueue)
    }

    func icon(forApp bundleID: String?) -> NSImage? {
        guard let bundleID, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}

// MARK: Sharing a setup

extension AppModel {
    /// Writes a .macsync file with the chosen sections, then saves it or hands it to the share menu.
    func makeSetupFile(name: String, sections: Set<ShareSection>) async -> Result<URL, Error> {
        let engine = engine
        return await Blocking {
            Result {
                let data = try engine.exportSetup(name: name, sections: sections)
                let folder = FileManager.default.temporaryDirectory.appendingPathComponent("MacSync Share", isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let safe = name.replacingOccurrences(of: "/", with: "-").trimmingCharacters(in: .whitespaces)
                let url = folder.appendingPathComponent("\(safe.isEmpty ? "My" : safe + "'s") MacSync setup.macsync")
                try data.write(to: url, options: .atomic)
                return url
            }
        }.value
    }

    func openSharedSetup(_ url: URL) {
        let engine = engine
        Task {
            let result = await Blocking { Result { try engine.importSetup(try Data(contentsOf: url)) } }.value
            switch result {
            case .success(let info):
                importedSetups = engine.importedSetups()
                actionError = nil
                undoMessage = "\(info.name) is ready. Pick what you want from it, then press Apply."
            case .failure(let error):
                actionError = error.localizedDescription
            }
            runSync(refreshInventory: false)
            ReviewWindow.shared.show(model: self)
        }
    }

    func chooseSharedSetup() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.init(filenameExtension: "macsync") ?? .data]
        panel.message = "Choose a MacSync setup someone shared with you"
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url { openSharedSetup(url) }
    }

    func removeImportedSetup(_ setup: ImportedSetup) {
        let engine = engine
        Task {
            _ = await Blocking { try? engine.removeImportedSetup(setup.id) }.value
            importedSetups = engine.importedSetups()
            runSync(refreshInventory: false)
        }
    }
}


/// How far a long job has got.
struct WorkProgress: Equatable {
    var verb: String
    var names: [String]
    var done = 0
    var failed = 0
    var current: String?
    /// What's happening to the current item ("Downloading AniCraft… 40%").
    var status: String?
    /// When the current item started, so a slow one shows it's still going.
    var since = Date()
    var total: Int { names.count }
    var next: String? {
        guard let current, let i = names.firstIndex(of: current), i + 1 < names.count else { return nil }
        return names[i + 1]
    }
    var line: String {
        let step = min(done + 1, max(total, 1))
        var text = "\(verb): \(step) of \(total)"
        if let status { text += " · " + status.replacingOccurrences(of: "…", with: "") }
        else if let current { text += " · \(current)" }
        else if let first = names.dropFirst(min(done, names.count)).first { text += " · \(first) · starting" }
        if let next { text += " · next: \(next)" }
        if failed > 0 { text += " · \(failed) failed" }
        return text
    }

    /// The line, with how long the current item has taken once it's been a while.
    func line(at now: Date) -> String {
        let seconds = Int(now.timeIntervalSince(since))
        guard seconds >= 20 else { return line }
        return line + (seconds < 60 ? " · \(seconds)s" : " · \(seconds / 60) min")
    }
}

extension AppModel {
    /// A job's progress message ("Installing AniCraft…") moves its bar to that item.
    func advance(_ job: String, message: String, ids: [String: String]) {
        guard var w = work[job] else { return }
        let name = w.names.first { message.contains($0) }
        if let name, let index = w.names.firstIndex(of: name) {
            if w.current != name { w.since = Date() }
            w.done = index
            w.current = name
            workCurrent[job] = ids[name]
        }
        w.status = message
        work[job] = w
        progress = message
    }

    /// One ArtCraft app is done: its row shows Installed or why not straight away.
    func craftFinished(_ app: CraftApp, _ result: Result<String, EngineError>) {
        craftBusy.remove(app.id)
        switch result {
        case .failure(let error):
            craftErrors[app.id] = error.localizedDescription
            // Kept until this app installs, whatever else refreshes the list.
            craftFailures[app.id] = error.localizedDescription
            work["craft"]?.failed += 1
        case .success:
            craftFailures[app.id] = nil
        }
        if let index = work["craft"]?.names.firstIndex(of: app.name) { work["craft"]?.done = index + 1 }
        if workCurrent["craft"] == app.id { workCurrent["craft"] = nil; work["craft"]?.status = nil }
        loadCraft()
    }

    /// The job to show in the footer: installs first.
    var activeWork: WorkProgress? {
        for key in ["get", "craft", "remove", "craftRemove", "brew"] { if let w = work[key] { return w } }
        return nil
    }

    /// Where ArtCraft apps go: the folder picked here, else ArtCraft Launcher's own.
    var craftFolder: URL {
        if let path = UserDefaults.standard.string(forKey: "craft.folder") { return URL(fileURLWithPath: path) }
        return engine.craftInstallFolder()
    }

    /// Asks where ArtCraft apps go. True when a folder was picked.
    @discardableResult
    func chooseCraftFolder() -> Bool {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.directoryURL = craftFolder.deletingLastPathComponent()
        panel.prompt = "Install Here"
        panel.message = "Choose where ArtCraft apps go. ArtCraft Launcher looks in this folder too."
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        UserDefaults.standard.set(url.path, forKey: "craft.folder")
        objectWillChange.send()
        return true
    }

    /// The current ArtCraft download's percentage, while it's downloading.
    var craftPercent: Int? {
        guard let status = work["craft"]?.status, status.hasPrefix("Downloading"),
              let range = status.range(of: "\\d+(?=%)", options: .regularExpression) else { return nil }
        return Int(status[range])
    }

    /// Whether this row's item is queued but not started yet.
    func isWaiting(_ job: String, _ id: String) -> Bool { work[job] != nil && workCurrent[job] != id }
}

// MARK: AI apps

extension AppModel {
    func loadAIApps() {
        let engine = engine
        Task {
            let apps = await Blocking { engine.aiApps() }.value
            aiApps = apps
        }
    }

    /// Installs here; on all Macs it's then offered to your other Macs like any app. This Mac
    /// only keeps it off the list your other Macs see.
    func installAI(_ items: [AIAppStatus], everywhere: Bool) {
        let missing = items.filter { !$0.isInstalled }.map(\.missing)
        get(missing)
        if !everywhere { setShared(missing.map(\.app.token), false) }
    }

    func updateAI(_ items: [AIAppStatus]) {
        // By short name: one from someone's tap is listed by its full name.
        let brewCasks = Dictionary((overview?.installedApps ?? []).filter { $0.app.source == .cask }.map { ($0.app.shortName, $0.app.token) },
                                   uniquingKeysWith: { a, _ in a })
        let outdated = items.filter(\.needsUpdate).compactMap { status -> OutdatedItem? in
            guard case .cask(let token) = status.app.source else { return nil }
            // Already Homebrew's: a normal upgrade. Installed another way: Homebrew takes it over.
            return OutdatedItem(token: brewCasks[token] ?? "adopt:" + token, name: status.app.name,
                                from: status.installedVersion ?? "?", to: status.latestVersion ?? "?", bundleID: status.app.bundleIDs.first)
        }
        upgrade(outdated)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.loadAIApps() }
    }
}


extension AppModel {
    /// For an installer that needs the Mac's password: Terminal opens with the install ready.
    func installInTerminal(_ missing: MissingApp) { installInTerminal([missing]) }

    func installInTerminal(_ apps: [MissingApp]) {
        let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("MacSync")
        guard let url = Engine.terminalInstall(apps, in: folder) else { return }
        NSWorkspace.shared.open(url)
        for app in apps {
            gotten[app.app.token] = nil
            inTerminal.insert(app.app.token)
        }
        // Picks it up once it's installed.
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { [weak self] in self?.syncNow() }
    }
}
