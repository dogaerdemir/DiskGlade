//
//  AppCleanupPlanner.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 20.10.2026.
//

import Security
import SwiftUI

struct Leftover: Sendable {
    let path: String
    let note: String?
}

enum AppCleanupPlanner {
    private enum Bucket: CaseIterable {
        case data
        case preferences
        case caches
        case launch
        case system

        var id: String {
            switch self {
            case .data: "data"
            case .preferences: "preferences"
            case .caches: "caches"
            case .launch: "launch"
            case .system: "system"
            }
        }

        var title: String {
            switch self {
            case .data: String(localized: "Application Data")
            case .preferences: String(localized: "Preferences")
            case .caches: String(localized: "Caches & Logs")
            case .launch: String(localized: "Login Items & Helpers")
            case .system: String(localized: "System-Wide Files")
            }
        }

        var symbol: String {
            switch self {
            case .data: "folder.fill"
            case .preferences: "slider.horizontal.3"
            case .caches: "clock.arrow.circlepath"
            case .launch: "power"
            case .system: "lock.fill"
            }
        }

        var tint: Color {
            switch self {
            case .data: Theme.violet
            case .preferences: Theme.orange
            case .caches: Theme.yellow
            case .launch: Theme.pink
            case .system: Theme.orange
            }
        }

        var note: String? {
            switch self {
            case .launch: String(localized: "Some helpers may stay active until you log out.")
            case .system: String(localized: "These files affect all users. Moving them may require an administrator password.")
            default: nil
            }
        }
    }

    static func plan(for app: AppInfo) -> RemovalPlan {
        var plan = RemovalPlan()
        plan.kind = .app
        let leftovers = discover(bundleID: app.bundleID, name: app.name, teamID: teamIdentifier(of: app.path), excluding: [app.path])
        let sizes = PathTools.sizes(of: [app.path] + leftovers.map(\.path))
        plan.groups.append(RemovalGroup(
            id: "app",
            title: String(localized: "Application"),
            symbol: "square.grid.2x2.fill",
            tint: Theme.blue,
            items: [RemovalItem.file(
                app.path,
                size: sizes[app.path] ?? app.size,
                title: app.name,
                detail: [app.version.map { String(localized: "Version \($0)") }, Fmt.path((app.path as NSString).deletingLastPathComponent)].compactMap { $0 }.joined(separator: " · "),
                note: app.isAppStore ? String(localized: "Installed from the App Store.") : nil
            )]
        ))
        plan.groups += bucketGroups(leftovers, sizes: sizes)
        let identifiers = app.bundleID.map { [$0] } ?? []
        plan.hooks = [.quitApps(bundlePaths: [app.path], bundleIdentifiers: identifiers)]
        let running = RunningApps.matching(bundlePaths: [app.path], identifiers: identifiers).map { $0.localizedName ?? app.name }
        if !running.isEmpty {
            plan.notices.append(String(localized: "\(app.name) is open. Save your work before continuing. The app will be asked to quit."))
        }
        if leftovers.isEmpty {
            plan.notices.append(String(localized: "No additional files were found in the Library folders."))
        }
        return plan
    }

    static func xcodePlan(for app: AppInfo) -> RemovalPlan {
        var plan = RemovalPlan()
        plan.kind = .xcode

        var xcodes = XcodeSupport.installedXcodes()
        if let index = xcodes.firstIndex(where: { $0.path == app.path }) {
            xcodes.insert(xcodes.remove(at: index), at: 0)
        } else {
            xcodes.insert((app.path, app.version), at: 0)
        }
        let xcodePaths = xcodes.map(\.path)
        let developerDir = xcodePaths
            .map { $0 + "/Contents/Developer" }
            .first { XcodeSupport.trustedTools(in: $0) }
        var runtimes: [RuntimeEntry] = []
        var simulatorCount = 0
        if let developerDir {
            runtimes = XcodeSupport.listRuntimes(developerDir: developerDir)
            simulatorCount = XcodeSupport.simulatorCount(developerDir: developerDir)
        }

        let developerRoot = XcodeSupport.userDeveloperPath
        let developerItems = XcodeSupport.developerFolderContents()
        let systemPaths = XcodeSupport.systemPaths()
        let hasCommandLineTools = PathTools.exists(XcodeSupport.commandLineToolsPath)
        var leftovers = XcodeSupport.userPatternPaths().map { Leftover(path: $0, note: nil) }
        for match in discover(bundleID: XcodeSupport.bundleID, name: "Xcode", teamID: nil, excluding: Set(xcodePaths))
        where !leftovers.contains(where: { $0.path == match.path }) {
            leftovers.append(match)
        }
        leftovers = leftovers.filter { item in
            item.path != developerRoot && !item.path.hasPrefix(developerRoot + "/") && !systemPaths.contains(item.path)
        }

        let measuredPaths = xcodePaths + developerItems + leftovers.map(\.path) + systemPaths
            + [XcodeSupport.devicesPath] + (hasCommandLineTools ? [XcodeSupport.commandLineToolsPath] : [])
        let sizes = PathTools.sizes(of: measuredPaths)
        let devicesSize = sizes[XcodeSupport.devicesPath] ?? 0

        plan.groups.append(RemovalGroup(
            id: "xcodes",
            title: String(localized: "Xcode Applications"),
            symbol: "hammer.fill",
            tint: Theme.blue,
            items: xcodes.map { xcode in
                RemovalItem.file(
                    xcode.path,
                    size: sizes[xcode.path] ?? 0,
                    title: ((xcode.path as NSString).lastPathComponent as NSString).deletingPathExtension,
                    detail: [xcode.version.map { String(localized: "Version \($0)") }, Fmt.path((xcode.path as NSString).deletingLastPathComponent)].compactMap { $0 }.joined(separator: " · "),
                    selected: xcode.path == app.path
                )
            },
            note: xcodes.count > 1 ? String(localized: "Multiple copies of Xcode share developer data and simulators.") : nil
        ))

        if let developerDir, simulatorCount > 0 || !runtimes.isEmpty {
            var items: [RemovalItem] = []
            if simulatorCount > 0 {
                items.append(RemovalItem(
                    id: "simulator-devices",
                    path: nil,
                    title: String(localized: "Simulator devices and data (\(simulatorCount))"),
                    detail: String(localized: "All simulators will be shut down and deleted."),
                    size: devicesSize,
                    method: .simulatorDevices(developerDir: developerDir),
                    symbol: "iphone",
                    isSelected: false
                ))
            }
            items += runtimes.map { runtime in
                RemovalItem(
                    id: "runtime-" + runtime.id,
                    path: nil,
                    title: String(localized: "\(runtime.title) runtime"),
                    detail: runtime.detail.isEmpty ? String(localized: "Simulator runtime") : String(localized: "Build \(runtime.detail)"),
                    size: runtime.size,
                    method: .simulatorRuntime(developerDir: developerDir, identifier: runtime.id),
                    symbol: "shippingbox.fill",
                    isSelected: false
                )
            }
            plan.groups.append(RemovalGroup(
                id: "simulators",
                title: String(localized: "Simulators & Runtimes"),
                symbol: "iphone.gen3",
                tint: Theme.mint,
                items: items,
                note: String(localized: "These items will be deleted permanently.")
            ))
        }

        plan.groups.append(RemovalGroup(
            id: "developer",
            title: String(localized: "Developer Data"),
            symbol: "wrench.and.screwdriver.fill",
            tint: Theme.violet,
            items: developerItems.map { path in
                let size = sizes[path] ?? 0
                return RemovalItem.file(
                    path,
                    size: size,
                    detail: XcodeSupport.description(forDeveloperItem: path),
                    selected: false,
                    note: path == XcodeSupport.archivesPath ? String(localized: "Archived dSYMs are needed to read crash reports. Keep your archives unless you have a backup.") : nil
                )
            }
            .sorted { $0.size > $1.size }
        ))

        var groups = bucketGroups(leftovers, sizes: sizes)
        let systemItems = systemPaths.map { path in
            RemovalItem.file(path, size: sizes[path] ?? 0, selected: false)
        }
        if let index = groups.firstIndex(where: { $0.id == Bucket.system.id }) {
            groups[index].items += systemItems
        } else if !systemItems.isEmpty {
            groups.append(RemovalGroup(id: Bucket.system.id, title: Bucket.system.title, symbol: Bucket.system.symbol, tint: Bucket.system.tint, items: systemItems, note: Bucket.system.note))
        }
        plan.groups += groups

        if hasCommandLineTools {
            plan.groups.append(RemovalGroup(
                id: "command-line-tools",
                title: String(localized: "Command Line Tools"),
                symbol: "terminal.fill",
                tint: Color(white: 0.55),
                items: [RemovalItem.file(
                    XcodeSupport.commandLineToolsPath,
                    size: sizes[XcodeSupport.commandLineToolsPath] ?? 0,
                    title: "CommandLineTools",
                    selected: false,
                    note: String(localized: "Kept by default."),
                    confirmation: String(localized: "This affects tools such as git, clang, make and swift. Use “xcode-select --install” to reinstall them.")
                )]
            ))
        }

        plan.groups = plan.groups.filter { !$0.items.isEmpty }
        plan.hooks = [
            .quitApps(bundlePaths: xcodePaths, bundleIdentifiers: [XcodeSupport.bundleID, XcodeSupport.simulatorBundleID]),
            .unmountDeviceFS,
            .inspectDeveloperLeftovers(xcodePaths: xcodePaths)
        ]
        let running = RunningApps.matching(bundlePaths: xcodePaths, identifiers: [XcodeSupport.bundleID, XcodeSupport.simulatorBundleID])
        if !running.isEmpty {
            let names = Set(running.map { $0.localizedName ?? "Xcode" }).sorted().joined(separator: ", ")
            plan.notices.append(String(localized: "\(names) is open. Save your work before continuing. The app will be asked to quit."))
        }
        if developerDir == nil {
            plan.notices.append(String(localized: "No usable Xcode installation was found. Simulators and runtimes are unavailable."))
        }
        return plan
    }

    static func discover(bundleID: String?, name: String, teamID: String?, excluding: Set<String>) -> [Leftover] {
        let library = NSHomeDirectory() + "/Library"
        let id = bundleID?.lowercased() ?? ""
        let lowerName = name.lowercased()
        let canUseName = name.count >= 3
        var found: [String: Leftover] = [:]

        func idMatches(_ entry: String) -> Bool {
            guard !id.isEmpty else { return false }
            let value = entry.lowercased()
            return value == id || value.hasPrefix(id + ".") || value.hasSuffix("." + id) || value.contains("." + id + ".")
        }

        func nameMatches(_ entry: String) -> Bool {
            guard canUseName else { return false }
            let value = entry.lowercased()
            return value == lowerName || value == lowerName + ".plist"
        }

        func crashMatches(_ entry: String) -> Bool {
            guard canUseName else { return false }
            let value = entry.lowercased()
            return value.hasPrefix(lowerName + "_") || value.hasPrefix(lowerName + "-")
        }

        func scan(_ directory: String, byID: Bool = true, byName: Bool = false, byCrash: Bool = false, byTeam: Bool = false) {
            for entry in PathTools.entries(of: directory) {
                let path = directory + "/" + entry
                guard !excluding.contains(path), found[path] == nil else { continue }
                if byID, idMatches(entry) {
                    found[path] = Leftover(path: path, note: nil)
                } else if byName, nameMatches(entry) {
                    found[path] = Leftover(path: path, note: String(localized: "Matched by application name"))
                } else if byCrash, crashMatches(entry) {
                    found[path] = Leftover(path: path, note: String(localized: "Crash report"))
                } else if byTeam, let teamID, !teamID.isEmpty, entry.hasPrefix(teamID + ".") {
                    found[path] = Leftover(path: path, note: String(localized: "May be shared with other apps from the same developer"))
                }
            }
        }

        scan(library + "/Application Support", byName: true)
        scan(library + "/Containers")
        scan(library + "/Group Containers", byTeam: true)
        scan(library + "/Application Scripts", byTeam: true)
        scan(library + "/HTTPStorages")
        scan(library + "/WebKit")
        scan(library + "/Cookies")
        scan(library + "/Saved Application State")
        scan(library + "/Preferences")
        scan(library + "/Preferences/ByHost")
        scan(library + "/Caches", byName: true)
        scan(library + "/Logs", byName: true)
        scan(library + "/Logs/DiagnosticReports", byID: false, byCrash: true)
        scan(library + "/Application Support/CrashReporter", byID: false, byCrash: true)
        scan(library + "/LaunchAgents")
        if let cache = PathTools.darwinCacheDirectory { scan(cache) }
        if let temp = PathTools.darwinTempDirectory { scan(temp) }
        scan("/Library/Application Support", byName: true)
        scan("/Library/Logs", byName: true)
        for directory in ["/Library/Caches", "/Library/Preferences", "/Library/LaunchAgents", "/Library/LaunchDaemons", "/Library/PrivilegedHelperTools"] {
            scan(directory)
        }
        return PathTools.removingNested(Array(found.keys)).compactMap { found[$0] }
    }

    private static func bucket(for path: String) -> Bucket {
        let home = NSHomeDirectory()
        if path.contains("/LaunchAgents/") || path.contains("/LaunchDaemons/") || path.contains("/PrivilegedHelperTools/") {
            return path.hasPrefix(home + "/") ? .launch : .system
        }
        let isDarwin = [PathTools.darwinCacheDirectory, PathTools.darwinTempDirectory].contains { dir in
            dir.map { path.hasPrefix($0 + "/") } ?? false
        }
        if isDarwin { return .caches }
        guard path.hasPrefix(home + "/") else { return .system }
        if path.contains("/Library/Preferences/") { return .preferences }
        if path.contains("/Library/Caches/") || path.contains("/Library/Logs/") || path.contains("/CrashReporter/") { return .caches }
        return .data
    }

    private static func bucketGroups(_ leftovers: [Leftover], sizes: [String: Int64]) -> [RemovalGroup] {
        let grouped = Dictionary(grouping: leftovers) { bucket(for: $0.path) }
        return Bucket.allCases.compactMap { bucket in
            guard let items = grouped[bucket], !items.isEmpty else { return nil }
            return RemovalGroup(
                id: bucket.id,
                title: bucket.title,
                symbol: bucket.symbol,
                tint: bucket.tint,
                items: items
                    .map { RemovalItem.file($0.path, size: sizes[$0.path] ?? 0, selected: false, note: $0.note) }
                    .sorted { $0.size > $1.size },
                note: bucket.note
            )
        }
    }

    static func teamIdentifier(of path: String) -> String? {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: path) as CFURL, [], &code) == errSecSuccess, let code else { return nil }
        var information: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &information) == errSecSuccess,
              let dictionary = information as? [String: Any] else { return nil }
        return dictionary[kSecCodeInfoTeamIdentifier as String] as? String
    }
}
