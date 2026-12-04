import AppKit
import MacSyncCore
import SwiftUI

@main
struct MacSyncApp: App {
    @StateObject private var model = AppModel()

    /// The copy that draws the website's pictures stays out of the menu bar.
    @State private var inMenuBar = ProcessInfo.processInfo.environment["MACSYNC_UI_PROBE"] == nil

    var body: some Scene {
        MenuBarExtra(isInserted: $inMenuBar) {
            MenuView(model: model)
        } label: {
            MenuBarLabel(model: model, spinner: model.spinner)
        }
        .menuBarExtraStyle(.window)
    }
}

/// The review window lives in AppKit because a SwiftUI Window scene would open itself at launch.
@MainActor
final class ReviewWindow {
    static let shared = ReviewWindow()
    private var window: NSWindow?
    var isVisible: Bool { window?.isVisible == true }

    func show(model: AppModel) {
        // Each page shows its sections open, as System Settings does. Free Up Space's own groups
        // and the long lists (tools, history) still start folded.
        if window?.isVisible != true {
            let defaults = UserDefaults.standard
            for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("review.disk.") && key.hasSuffix(".open") {
                defaults.set(false, forKey: key)
            }
            for key in ReviewWindow.sectionKeys { defaults.set(!ReviewWindow.startFolded.contains(key), forKey: key) }
        }
        if window == nil {
            let host = NSHostingController(rootView: ReviewView(model: model))
            // The SwiftUI toolbar and title become the window's own, as in Apple's apps.
            if #available(macOS 14.0, *) { host.sceneBridgingOptions = [.toolbars, .title] }
            let window = NSWindow(contentViewController: host)
            window.title = "MacSync"
            window.styleMask = [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView]
            window.toolbarStyle = .unified
            // Each page shows its own title in its header, as System Settings does.
            window.titleVisibility = .hidden
            // Off: dragging Dock icons in the window must not move the window.
            window.isMovableByWindowBackground = false
            window.setContentSize(NSSize(width: 940, height: 720))
            window.contentMinSize = NSSize(width: 760, height: 480)
            window.isReleasedWhenClosed = false
            window.center()
            // Closing the window lets an update that was waiting for it go in.
            NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak model] _ in
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    model?.syncWindowClosed()
                }
            }
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func close() { window?.close() }

    /// Long lists that start folded even on their own page.
    static let startFolded: Set<String> = ["review.tools.open", "review.thisMacTools.open"]

    static let sectionKeys = ["dock", "notInstalled", "artcraft", "apps", "appStore", "tools", "thisMac", "thisMacTools", "toRemove",
                              "extrasRemoved", "settings", "appSettings", "history", "homebrew", "signIn", "loginItems", "packages",
                              "files.config", "files.ai", "files.appData", "files.dev", "adobe", "ai", "disk"].map { "review.\($0).open" }
}
