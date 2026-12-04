import Foundation

/// One kind of thing filling the disk (apps, documents, macOS…), for the bar in Free Up Space.
public struct DiskUse: Codable, Equatable, Identifiable {
    public enum Kind: String, Codable, CaseIterable {
        case apps, documents, code, photos, media, iCloud, mail, appData, developer, caches, temporary, otherFiles, macOS, systemData

        public var title: String {
            switch self {
            case .apps: return "Apps"
            case .documents: return "Documents"
            case .code: return "Code and projects"
            case .photos: return "Photos"
            case .media: return "Music and Movies"
            case .iCloud: return "iCloud Drive"
            case .mail: return "Mail and Messages"
            case .appData: return "App data"
            case .developer: return "Developer tools"
            case .caches: return "Caches"
            case .temporary: return "Temporary files"
            case .otherFiles: return "Other files"
            case .macOS: return "macOS"
            case .systemData: return "System Data"
            }
        }

        /// What's in it, for the bar's tooltip.
        public var detail: String {
            switch self {
            case .apps: return "Applications and ~/Applications"
            case .documents: return "Documents, Desktop and Downloads"
            case .code: return "Developer, Code, Projects and other code folders in your home folder"
            case .photos: return "Pictures, with the Photos library"
            case .media: return "Music and Movies"
            case .iCloud: return "iCloud Drive files kept on this Mac"
            case .mail: return "Mail and Messages, with their attachments"
            case .appData: return "What apps keep in Application Support and their containers"
            case .developer: return "Xcode, simulators and the hidden folders tools keep in your home folder"
            case .caches: return "What apps keep to open faster"
            case .temporary: return "Temporary folders. macOS clears old ones by itself, and on restart"
            case .otherFiles: return "Other folders and files at the top of your home folder"
            case .macOS: return "macOS itself, what it keeps to start up and recover, and its downloaded parts"
            case .systemData: return "Everything else: swap, logs, system databases and more"
            }
        }
    }

    public var kind: Kind
    public var bytes: Int64
    public var id: Kind { kind }

    public init(kind: Kind, bytes: Int64) { self.kind = kind; self.bytes = bytes }
}

extension DiskCleaner {
    /// The folders each kind is measured from. System Data is what's left of the Data volume.
    static let codeFolders = ["Developer", "Code", "Projects", "Project", "src", "repos", "git", "GitHub", "workspace", "Sites"]
    static let knownHomeFolders: Set<String> = ["Library", "Applications", "Documents", "Desktop", "Downloads", "Pictures",
                                                "Music", "Movies", "Public"]

    static func useFolders(home: String) -> [DiskUse.Kind: [String]] {
        let fm = FileManager.default
        let top = (try? fm.contentsOfDirectory(atPath: home)) ?? []
        func isFolder(_ path: String) -> Bool { var dir: ObjCBool = false; return fm.fileExists(atPath: path, isDirectory: &dir) && dir.boolValue }
        // Tools keep their stuff in hidden folders at the top of the home folder (~/.npm, ~/.cargo…).
        let hidden = top.filter { $0.hasPrefix(".") && $0 != ".Trash" }.map { home + "/" + $0 }.filter(isFolder)
        let code = top.filter { codeFolders.contains($0) }.map { home + "/" + $0 }
        let other = top.filter { !$0.hasPrefix(".") && !knownHomeFolders.contains($0) && !codeFolders.contains($0) }
            .map { home + "/" + $0 }
        let library = home + "/Library"
        return [
            .apps: ["/Applications", home + "/Applications"],
            .documents: [home + "/Documents", home + "/Desktop", home + "/Downloads"],
            .code: code,
            .photos: [home + "/Pictures"],
            .media: [home + "/Music", home + "/Movies"],
            .iCloud: [library + "/Mobile Documents"],
            .mail: [library + "/Mail", library + "/Messages"],
            .appData: [library + "/Application Support", library + "/Containers", library + "/Group Containers",
                       library + "/Daemon Containers"],
            .developer: [library + "/Developer", "/Library/Developer", library + "/Android"] + hidden,
            .caches: [library + "/Caches"],
            .temporary: ["/private/tmp", "/private/var/folders"],
            .otherFiles: other,
            // macOS's downloaded parts (Apple Intelligence models, fonts, voices) sit on the Data volume.
            .macOS: ["/System/Library/AssetsV2"],
        ]
    }

    /// What fills the disk, by kind: folders measured with du (all at once, up to two minutes),
    /// macOS and swap from the startup volume group. Nil when the volumes can't be read.
    static func measureUse(home: String) -> [DiskUse]? {
        guard let volumes = startupVolumes() else { return nil }
        let folders = useFolders(home: home)
        var sizes: [DiskUse.Kind: Int64] = [:]
        let lock = NSLock()
        let group = DispatchGroup()
        for (kind, paths) in folders {
            let existing = paths.filter { FileManager.default.fileExists(atPath: $0) }
            guard !existing.isEmpty else { continue }
            group.enter()
            DispatchQueue.global(qos: .utility).async {
                let bytes = du(existing, limit: 120)
                lock.lock(); sizes[kind] = bytes; lock.unlock()
                group.leave()
            }
        }
        _ = group.wait(timeout: .now() + 130)
        lock.lock(); let measured = sizes; lock.unlock()
        return assemble(measured: measured, macOS: volumes.macOS, data: volumes.data, swap: volumes.swap)
    }

    /// The bar's pieces in order. Folders can't add up to more than the Data volume holds;
    /// what they don't cover (apps' own data, logs, swap) is System Data.
    static func assemble(measured: [DiskUse.Kind: Int64], macOS: Int64, data: Int64, swap: Int64) -> [DiskUse] {
        var uses: [DiskUse] = []
        var left = data
        for kind in DiskUse.Kind.allCases where kind != .systemData {
            let bytes = min(measured[kind] ?? 0, left)
            left -= bytes
            // macOS is its volumes plus what of it sits on the Data volume.
            let shown = kind == .macOS ? bytes + macOS : bytes
            if shown > 0 { uses.append(DiskUse(kind: kind, bytes: shown)) }
        }
        if left + swap > 0 { uses.append(DiskUse(kind: .systemData, bytes: left + swap)) }
        return uses
    }

    /// Kilobytes du counts for these, as bytes. Stops after `limit` seconds and counts what it had.
    static func du(_ paths: [String], limit: TimeInterval) -> Int64 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/du")
        process.arguments = ["-skx"] + paths
        let out = Pipe()
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return 0 }
        let timer = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + limit, execute: timer)
        let data = out.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        timer.cancel()
        return parseDu(String(decoding: data, as: UTF8.self))
    }

    static func parseDu(_ text: String) -> Int64 {
        text.split(separator: "\n").reduce(Int64(0)) { sum, line in
            sum + (Int64(line.split(separator: "\t").first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? "") ?? 0) * 1024
        }
    }

    /// The startup disk's APFS volume group: macOS (System, Preboot, Recovery, Update), Data and swap (VM).
    static func startupVolumes() -> (macOS: Int64, data: Int64, swap: Int64)? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/diskutil")
        process.arguments = ["apfs", "list", "-plist"]
        let out = Pipe()
        process.standardOutput = out
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return parseVolumes(data)
    }

    static func parseVolumes(_ data: Data) -> (macOS: Int64, data: Int64, swap: Int64)? {
        guard let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let containers = plist["Containers"] as? [[String: Any]] else { return nil }
        for container in containers {
            let volumes = container["Volumes"] as? [[String: Any]] ?? []
            func roles(_ v: [String: Any]) -> [String] { v["Roles"] as? [String] ?? [] }
            func used(_ v: [String: Any]) -> Int64 { (v["CapacityInUse"] as? NSNumber)?.int64Value ?? 0 }
            // The container with both a System and a Data volume is the one the Mac starts from.
            guard volumes.contains(where: { roles($0).contains("System") }),
                  let dataVolume = volumes.first(where: { roles($0).contains("Data") }) else { continue }
            let macOS = volumes.filter { !Set(roles($0)).isDisjoint(with: ["System", "Preboot", "Recovery", "Update"]) }
                .reduce(Int64(0)) { $0 + used($1) }
            let swap = volumes.filter { roles($0).contains("VM") }.reduce(Int64(0)) { $0 + used($1) }
            return (macOS, used(dataVolume), swap)
        }
        return nil
    }
}
