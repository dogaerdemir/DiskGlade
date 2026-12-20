//
//  XcodeSupport.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 20.10.2026.
//

import Foundation
import Security

struct RuntimeEntry: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let detail: String
    let size: Int64
}

enum XcodeSupport {
    static let bundleID = "com.apple.dt.Xcode"
    static let simulatorBundleID = "com.apple.iphonesimulator"
    static let userDeveloperPath = NSHomeDirectory() + "/Library/Developer"
    static let archivesPath = userDeveloperPath + "/Xcode/Archives"
    static let devicesPath = userDeveloperPath + "/CoreSimulator/Devices"
    static let commandLineToolsPath = "/Library/Developer/CommandLineTools"
    static let xcodeSelectLink = "/var/db/xcode_select_link"


    private static let developerDescriptions: [String: String] = [
        "DerivedData": String(localized: "Build intermediates and indexes"),
        "Archives": String(localized: "Xcode archives and dSYMs"),
        "iOS DeviceSupport": String(localized: "Symbols for connected iPhones"),
        "watchOS DeviceSupport": String(localized: "Symbols for connected Apple Watches"),
        "tvOS DeviceSupport": String(localized: "Symbols for connected Apple TVs"),
        "visionOS DeviceSupport": String(localized: "Symbols for connected Apple Vision Pro devices"),
        "macOS DeviceSupport": String(localized: "Symbols for remote Macs"),
        "UserData": String(localized: "Xcode settings, code snippets and previews"),
        "DocumentationCache": String(localized: "Documentation cache"),
        "Products": String(localized: "Build products"),
        "CoreSimulator": String(localized: "Simulator data and caches"),
        "CoreDevice": String(localized: "Connected device records and DeviceFS"),
        "DVTDownloads": String(localized: "Xcode component downloads"),
        "XCPGDevices": String(localized: "Playground simulators"),
        "XCTestDevices": String(localized: "Test simulators"),
        "Shared": String(localized: "Shared developer data")
    ]

    static func installedXcodes() -> [(path: String, version: String?)] {
        PathTools.entries(of: "/Applications").compactMap { name in
            guard name.hasPrefix("Xcode"), name.hasSuffix(".app"), name != "Xcodes.app" else { return nil }
            let path = "/Applications/" + name
            let info = NSDictionary(contentsOfFile: path + "/Contents/Info.plist")
            guard info?["CFBundleIdentifier"] as? String == bundleID else { return nil }
            return (path, info?["CFBundleShortVersionString"] as? String)
        }
    }

    static func description(forDeveloperItem path: String) -> String {
        developerDescriptions[(path as NSString).lastPathComponent] ?? Fmt.path((path as NSString).deletingLastPathComponent)
    }

    static func developerFolderContents() -> [String] {
        var result: [String] = []
        for name in PathTools.entries(of: userDeveloperPath) {
            let path = userDeveloperPath + "/" + name
            if name == "Xcode", PathTools.isDirectory(path) {
                result += PathTools.entries(of: path).map { path + "/" + $0 }
            } else if name == "CoreSimulator" {
                result += PathTools.entries(of: path).filter { $0 != "Devices" }.map { path + "/" + $0 }
            } else {
                result.append(path)
            }
        }
        return result
    }

    static func userPatternPaths() -> [String] {
        let library = NSHomeDirectory() + "/Library"
        var result: [String] = []
        func match(_ directory: String, _ patterns: [String]) {
            for name in PathTools.entries(of: directory) where patterns.contains(where: { fnmatch($0, name, 0) == 0 }) {
                result.append(directory + "/" + name)
            }
        }
        match(library + "/Caches", ["com.apple.dt.*", "com.apple.CoreSimulator*", "org.swift.swiftpm", "CocoaPods"])
        match(library + "/Preferences", ["com.apple.dt.*", "com.apple.iphonesimulator.plist", "com.apple.CoreSimulator.plist"])
        match(library + "/Application Support", ["com.apple.dt.*", "Xcode"])
        match(library + "/HTTPStorages", ["com.apple.dt.*"])
        match(library + "/WebKit", ["com.apple.dt.*"])
        match(library + "/Saved Application State", ["com.apple.dt.*", "com.apple.iphonesimulator*"])
        match(library + "/Containers", ["com.apple.dt.*"])
        match(library + "/Group Containers", ["*dt.Xcode*"])
        match(library + "/Application Scripts", ["*dt.*"])
        if PathTools.exists(library + "/Logs/CoreSimulator") {
            result.append(library + "/Logs/CoreSimulator")
        }
        if let cache = PathTools.darwinCacheDirectory {
            match(cache, [
                "clang", "com.apple.dt.*", "com.apple.CoreSimulator.*", "com.apple.iphonesimulator",
                "com.apple.DeveloperTools", "com.apple.WebKit.*+com.apple.dt.Xcode*"
            ])
        }
        return result
    }

    static func systemPaths() -> [String] {
        (["CoreDevice", "DeveloperDiskImages", "DeviceKit", "PrivateFrameworks"].map { "/Library/Developer/" + $0 }
            + ["/Library/Preferences/com.apple.dt.Xcode.plist"])
            .filter(PathTools.exists)
    }

    static func trustedTools(in developerDir: String) -> Bool {
        var code: SecStaticCode?
        var requirement: SecRequirement?
        let tool = URL(fileURLWithPath: developerDir + "/usr/bin/simctl")
        guard SecStaticCodeCreateWithPath(tool as CFURL, [], &code) == errSecSuccess, let code,
              SecRequirementCreateWithString("anchor apple" as CFString, [], &requirement) == errSecSuccess,
              let requirement else { return false }
        return SecStaticCodeCheckValidity(code, [], requirement) == errSecSuccess
    }

    @discardableResult
    static func simctl(_ developerDir: String, _ arguments: [String], timeout: TimeInterval = 300) -> ShellResult {
        guard trustedTools(in: developerDir) else { return ShellResult(status: -1, output: String(localized: "Could not verify simctl.")) }
        return Shell.run(developerDir + "/usr/bin/simctl", arguments, environment: ["DEVELOPER_DIR": developerDir], timeout: timeout)
    }

    static func listRuntimes(developerDir: String) -> [RuntimeEntry] {
        guard let object = jsonObject(simctl(developerDir, ["runtime", "list", "-j"]).output) else { return [] }
        return object.compactMap { key, value -> RuntimeEntry? in
            guard let info = value as? [String: Any] else { return nil }
            if let deletable = info["deletable"] as? Bool, !deletable { return nil }
            let platform = platformName(info["platformIdentifier"] as? String)
            let version = (info["version"] as? String) ?? ""
            return RuntimeEntry(
                id: (info["identifier"] as? String) ?? key,
                title: "\(platform) \(version)".trimmingCharacters(in: .whitespaces),
                detail: (info["build"] as? String) ?? "",
                size: (info["sizeBytes"] as? NSNumber)?.int64Value ?? 0
            )
        }
        .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    static func simulatorCount(developerDir: String) -> Int {
        guard let object = jsonObject(simctl(developerDir, ["list", "devices", "-j"]).output),
              let devices = object["devices"] as? [String: Any] else { return 0 }
        return devices.values.reduce(0) { $0 + (($1 as? [Any])?.count ?? 0) }
    }

    static func remainingDiskImages(developerDir: String) -> Int? {
        let prefix = "Total Disk Images:"
        for line in simctl(developerDir, ["runtime", "list"]).output.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix(prefix) else { continue }
            return Int(trimmed.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces).prefix { $0.isNumber })
        }
        return nil
    }

    static func deviceFSMounts() -> [String] {
        let home = NSHomeDirectory()
        let lines = Shell.run("/sbin/mount", []).output.split(separator: "\n").map(String.init)
        let deviceLines = lines.filter { $0.localizedCaseInsensitiveContains("devicefs") }
        guard !deviceLines.isEmpty else { return [] }
        let points = deviceLines.compactMap { line -> String? in
            guard let on = line.range(of: " on "),
                  let type = line.range(of: " (", range: on.upperBound..<line.endIndex) else { return nil }
            let point = String(line[on.upperBound..<type.lowerBound])
            return point.hasPrefix(home + "/Library/Developer/CoreDevice/") ? point : nil
        }
        return points
    }

    static func lingeringSystemProcesses(currentUser: String, xcodePaths: [String]) -> [String] {
        let output = Shell.run("/bin/ps", ["-axo", "user=,comm="]).output
        var names = Set<String>()
        for line in output.split(separator: "\n") {
            let parts = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            guard parts.count == 2, String(parts[0]) != currentUser else { continue }
            let command = parts[1].trimmingCharacters(in: .whitespaces)
            if command.contains("/Library/Developer/") || xcodePaths.contains(where: { command.hasPrefix($0 + "/") }) {
                names.insert((command as NSString).lastPathComponent)
            }
        }
        return names.sorted()
    }

    static func summary(of output: String) -> String {
        let text = output.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? String(localized: "unknown error") : String(text.prefix(220))
    }

    private static func jsonObject(_ output: String) -> [String: Any]? {
        guard let start = output.firstIndex(of: "{"), let end = output.lastIndex(of: "}") else { return nil }
        return (try? JSONSerialization.jsonObject(with: Data(output[start...end].utf8))) as? [String: Any]
    }

    private static func platformName(_ identifier: String?) -> String {
        guard let identifier else { return String(localized: "Simulator") }
        if identifier.contains("iphone") { return "iOS" }
        if identifier.contains("watch") { return "watchOS" }
        if identifier.contains("appletv") { return "tvOS" }
        if identifier.contains("xr") { return "visionOS" }
        return identifier
    }
}
