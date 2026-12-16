import XCTest
@testable import MacSyncCore

/// Casks from someone's own tap (alixrezax/tap/plume), which Homebrew installs only by full name
/// on a Mac that doesn't have the tap, and which MacSync 2.0.9 and older listed as just "plume".
final class TappedCaskTests: XCTestCase {
    let plume = "alixrezax/tap/plume"
    let info = #"{"formulae": [], "casks": [{"token": "plume", "full_token": "alixrezax/tap/plume", "name": ["Plume"], "desc": "Writes things", "artifacts": [{"app": ["Plume.app"]}]}, {"token": "ghostty", "full_token": "homebrew/cask/ghostty", "name": ["Ghostty"], "artifacts": [{"app": ["Ghostty.app"]}]}]}"#

    private func other(_ id: String, _ inventory: Inventory) -> MachineSnapshot {
        var snapshot = TestWorld.snapshot(id: id, apps: [], changedAt: Date())
        snapshot.inventory = inventory
        return snapshot
    }

    private func tokens(local: Inventory, _ others: Inventory...) -> [String] {
        Planner.missingApps(local: local, others: others.enumerated().map { other("m\($0.offset)", $0.element) }).map(\.app.token)
    }

    // MARK: Names

    func testFullNamesAreSafeAndPathsAreNot() {
        for name in ["plume", plume, "google-chrome@beta", "Owner-1/my_tap/app.x"] {
            XCTAssertTrue(AppRef(source: .cask, name: name).isSafe, name)
            XCTAssertTrue(AppRef.isSafeToken("cask:" + name), name)
        }
        XCTAssertTrue(AppRef(source: .formula, name: "supabase/tap/supabase").isSafe)
        for name in ["", "tap/plume", "a/b/c/d", "a/../plume", "/a/b/c", "a//plume", "a/b/", "a/b/--force", "-x", "a/b/c;ls", "a/b/c d"] {
            XCTAssertFalse(AppRef(source: .cask, name: name).isSafe, name)
        }
    }

    func testHomebrewsOwnTapIsLeftOffAndACaskItCannotLoadStaysListed() {
        XCTAssertEqual(CaskName.merged(short: ["codex", "ghostty", "plume"], full: ["homebrew/cask/ghostty", plume]),
                       [plume, "codex", "ghostty"])
        XCTAssertEqual(CaskName.key("cask:" + plume), "cask:plume")
        XCTAssertEqual(CaskName.key("formula:supabase/tap/supabase"), "formula:supabase/tap/supabase")
    }

    // MARK: Inventory

    func testInventoryKeepsTheFullNameWithItsDetailsAndDoesNotCallItAHandInstalledApp() throws {
        let world = try TestWorld()
        let studio = try world.mac("studio", dock: ["a"])
        try world.installDirectApp("Plume", bundleID: "com.example.plume", on: "studio")
        try world.installDirectApp("Ghostty", bundleID: "com.mitchellh.ghostty", on: "studio")
        studio.runner.casks = ["ghostty", plume]
        studio.runner.brewInfo = info
        let inventory = InventoryReader(runner: studio.runner, env: studio.engine.env).read()
        XCTAssertTrue(studio.runner.calls.contains(["/fake/brew", "list", "--cask", "--full-name", "-1"]))
        XCTAssertEqual(inventory.casks, [plume, "ghostty"])
        XCTAssertEqual(inventory.fullCaskNames, true)
        let detail = try XCTUnwrap(inventory.details?["cask:" + plume])
        XCTAssertEqual(detail.displayName, "Plume")
        XCTAssertEqual(detail.summary, "Writes things")
        XCTAssertEqual(detail.bundleID, "com.example.plume")
        XCTAssertEqual(detail.iconID, IconStore.id(for: AppRef(source: .cask, name: plume)))
        XCTAssertNil(inventory.details?["cask:plume"])
        XCTAssertEqual(inventory.details?["cask:ghostty"]?.displayName, "Ghostty")
        XCTAssertEqual(inventory.directApps ?? [], [], "both are Homebrew's")
    }

    func testOlderSnapshotsStillReadAndAreKnownToHaveShortNames() throws {
        let old = try JSONDecoder().decode(Inventory.self, from: Data(#"{"brewAvailable": true, "casks": ["plume"], "formulae": [], "appStore": []}"#.utf8))
        XCTAssertNil(old.fullCaskNames)
    }

    // MARK: Planning

    func testShortAndFullNamesOfOneCaskAreTheSameApp() {
        let old = Inventory(casks: ["plume"]), new = Inventory(casks: [plume], fullCaskNames: true)
        XCTAssertEqual(tokens(local: new, old), [], "another Mac still lists the short name")
        XCTAssertEqual(tokens(local: old, new), [], "this Mac's list is from before the update")
        XCTAssertEqual(tokens(local: Inventory(), old), ["cask:plume"])
    }

    func testAnAppListedBothWaysIsOfferedOnceByItsFullName() throws {
        let detail = ["cask:" + plume: AppDetail(displayName: "Plume")]
        let missing = Planner.missingApps(local: Inventory(), others: [
            other("old", Inventory(casks: ["plume"])),
            other("new", Inventory(casks: [plume], details: detail, fullCaskNames: true)),
        ])
        XCTAssertEqual(missing.map(\.app.token), ["cask:" + plume])
        XCTAssertEqual(missing.first?.fromMachines.count, 2)
        XCTAssertEqual(missing.first?.displayName, "Plume")
    }

    func testHomebrewsOwnCaskIsNeverSwappedForATappedOneWithTheSameShortName() {
        let tapped = Inventory(casks: ["someone/tap/notes"], details: ["cask:someone/tap/notes": AppDetail(bundleID: "com.someone.notes")], fullCaskNames: true)
        XCTAssertEqual(tokens(local: Inventory(), tapped, Inventory(casks: ["notes"], fullCaskNames: true)), ["cask:notes", "cask:someone/tap/notes"])
        let old = Inventory(casks: ["notes"], details: ["cask:notes": AppDetail(bundleID: "com.real.notes")])
        XCTAssertEqual(tokens(local: Inventory(), tapped, old), ["cask:notes", "cask:someone/tap/notes"], "their bundle IDs differ")
        let second = Inventory(casks: ["else/tap/notes"], fullCaskNames: true)
        XCTAssertEqual(tokens(local: Inventory(), tapped, second, Inventory(casks: ["notes"])).count, 3, "unclear which tap it is")
    }

    func testNeverOfferAlsoMatchesTheShortName() {
        let rules = CloudRules(version: 1, neverOffer: ["cask:plume"])
        XCTAssertTrue(Planner.missingApps(local: Inventory(), others: [other("m", Inventory(casks: [plume], fullCaskNames: true))], rules: rules).isEmpty)
    }

    func testAnAppWithoutDetailsIsShownByItsShortName() {
        XCTAssertEqual(MissingApp(app: AppRef(source: .cask, name: plume), fromMachines: []).displayName, "plume")
    }

    // MARK: Install, upgrade, uninstall

    func testInstallsOnAnotherMacByFullName() throws {
        let world = try TestWorld()
        let studio = try world.mac("studio", dock: ["a"])
        studio.runner.casks = [plume]
        try studio.engine.sync()
        let air = try world.mac("air", dock: ["a"])
        let offered = try XCTUnwrap(try air.engine.sync().missingApps.first)
        XCTAssertEqual(offered.app.token, "cask:" + plume)
        XCTAssertEqual(Engine.brewCommand(for: offered), "brew install --cask " + plume)
        let report = try air.engine.apply(ApplyRequest(applyDock: false, apps: [offered.app]))
        XCTAssertEqual(report.results.map(\.outcome), [.installed])
        XCTAssertTrue(air.runner.calls.contains(["/fake/brew", "install", "--cask", plume]))
        XCTAssertTrue(try air.engine.sync().missingApps.isEmpty)
    }

    func testUninstallsByFullNameAndByShortNameOnceTheTapIsGone() throws {
        let world = try TestWorld()
        let studio = try world.mac("studio", dock: ["a"])
        let app = MissingApp(app: AppRef(source: .cask, name: plume), fromMachines: [])
        XCTAssertEqual(studio.engine.uninstallHere([app]).first?.outcome, .removed)
        XCTAssertTrue(studio.runner.calls.contains(["/fake/brew", "uninstall", "--cask", plume]))
        XCTAssertFalse(studio.runner.calls.contains(["/fake/brew", "uninstall", "--cask", "plume"]))

        studio.runner.stderrFor[plume] = "Error: Cask 'alixrezax/tap/plume' is unavailable.\nThis command requires the tap alixrezax/tap."
        XCTAssertEqual(studio.engine.uninstallHere([app]).first?.outcome, .removed)
        XCTAssertTrue(studio.runner.calls.contains(["/fake/brew", "uninstall", "--cask", "plume"]))

        studio.runner.calls = []
        studio.runner.stderrFor[plume] = "Error: Permission denied"
        XCTAssertEqual(studio.engine.uninstallHere([app]).first?.outcome, .failed)
        XCTAssertFalse(studio.runner.calls.contains(["/fake/brew", "uninstall", "--cask", "plume"]), "only a missing tap is retried")
    }

    private final class OutdatedRunner: CommandRunning {
        var calls: [[String]] = []
        func run(_ executable: String, _ arguments: [String], input: Data?, environment: [String: String]) -> CommandResult {
            calls.append(arguments)
            let text: String
            switch arguments.first {
            case "outdated": text = #"{"formulae": [], "casks": [{"name": "plume", "installed_versions": ["1.0"], "current_version": "1.1"}, {"name": "ghostty", "installed_versions": ["1.0"], "current_version": "1.2"}, {"name": "macsync", "installed_versions": ["1"], "current_version": "2"}]}"#
            case "list": text = "ghostty\nalixrezax/tap/plume\nonlymoein/tap/macsync"
            case "info": text = #"{"casks": [{"token": "plume", "full_token": "alixrezax/tap/plume", "name": ["Plume"]}, {"token": "ghostty", "full_token": "ghostty", "name": ["Ghostty"]}]}"#
            default: text = ""
            }
            return CommandResult(status: 0, stdout: Data(text.utf8))
        }
    }

    func testUpgradesByFullNameThoughHomebrewListsTheShortOne() throws {
        let world = try TestWorld()
        let env = MacSyncEnvironment(syncDirectory: world.sync, dataDirectory: world.root.appendingPathComponent("data"), machineID: "s",
                                     machineName: "S", dockFile: nil, brewPath: "/fake/brew",
                                     applicationsDirectory: world.root.appendingPathComponent("Applications"), homeDirectory: "/nowhere")
        let runner = OutdatedRunner()
        let upgrader = Upgrader(env: env, runner: runner)
        let items = upgrader.brewOutdated()
        XCTAssertEqual(items.map(\.token), ["cask:" + plume, "cask:ghostty"])
        XCTAssertEqual(items.map(\.name), ["Plume", "Ghostty"])
        _ = upgrader.upgrade(items)
        XCTAssertTrue(runner.calls.contains(["upgrade", "--cask", "--greedy", plume]))
        XCTAssertTrue(runner.calls.contains(["upgrade", "--cask", "--greedy", "ghostty"]))
    }

    // MARK: Choices and requests made under the short name

    /// A Mac on an older MacSync, as its file in the sync folder.
    private func saveOldMac(_ world: TestWorld, removals: [AppRemoval]) throws {
        var old = other("old", Inventory(brewAvailable: true, casks: []))
        old.removals = removals
        let env = MacSyncEnvironment(syncDirectory: world.sync, dataDirectory: world.root.appendingPathComponent("old"), machineID: "old",
                                     machineName: "Old", dockFile: nil, brewPath: nil, applicationsDirectory: world.root, homeDirectory: "/nowhere")
        try SyncStore(env: env).save(old)
    }

    func testARemovalAskedForByShortNameFindsTheAppAndCanBeTakenBack() throws {
        let world = try TestWorld()
        let studio = try world.mac("studio", dock: ["a"])
        studio.runner.casks = [plume]
        XCTAssertTrue(try studio.engine.sync().toRemove.isEmpty)
        try saveOldMac(world, removals: [AppRemoval(token: "cask:plume", name: "Plume", bundleID: nil, at: world.clock, active: true, fromMachine: "Old")])
        world.tick()
        let asked = try studio.engine.sync()
        XCTAssertEqual(asked.toRemove.map(\.app.token), ["cask:" + plume])
        XCTAssertEqual(asked.toRemove.first?.fromMachines, ["Old"])
        XCTAssertFalse(asked.installedApps.contains { $0.app.name == self.plume })
        try studio.engine.cancelRemoval("cask:" + plume)
        world.tick()
        let after = try studio.engine.sync()
        XCTAssertTrue(after.toRemove.isEmpty, "the older Mac's request is still in its file, but it's the earlier one")
        XCTAssertTrue(after.installedApps.contains { $0.app.name == self.plume })
    }

    func testARemovalOfADifferentAppWithTheSameShortNameAsksNothing() throws {
        let world = try TestWorld()
        let studio = try world.mac("studio", dock: ["a"])
        try world.installDirectApp("Plume", bundleID: "com.example.plume", on: "studio")
        studio.runner.casks = [plume]
        studio.runner.brewInfo = info
        try saveOldMac(world, removals: [AppRemoval(token: "cask:plume", name: "Plume", bundleID: "org.other.plume", at: world.clock, active: true, fromMachine: "Old")])
        XCTAssertTrue(try studio.engine.sync().toRemove.isEmpty)
    }

    func testAnAppKeptOffOtherMacsByShortNameStaysOff() throws {
        let world = try TestWorld()
        let studio = try world.mac("studio", dock: ["a"])
        studio.runner.casks = [plume]
        try studio.engine.sync()
        try studio.engine.setShared(["cask:plume"], false)
        XCTAssertTrue(try studio.engine.sync().unshared.contains("cask:" + plume), "the switch shows it as off")
        let air = try world.mac("air", dock: ["a"])
        XCTAssertTrue(try air.engine.sync().missingApps.isEmpty)
        try studio.engine.setShared(["cask:" + plume], true)
        XCTAssertEqual(try studio.engine.sync().unshared, [])
        XCTAssertEqual(try air.engine.sync().missingApps.map(\.app.token), ["cask:" + plume])
    }
}
