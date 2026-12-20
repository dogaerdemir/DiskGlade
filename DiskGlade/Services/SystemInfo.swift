//
//  SystemInfo.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import Foundation
import AppKit

struct DiskInfo: Sendable {
    let name: String
    let total: Int64
    let available: Int64
    let availableForImportantUsage: Int64

    var free: Int64 { min(total, max(availableForImportantUsage, available)) }

    var used: Int64 { max(total - free, 0) }

    var purgeable: Int64 { max(availableForImportantUsage - available, 0) }

    var usedFraction: Double { total > 0 ? Double(used) / Double(total) : 0 }

    static func current(at path: String = NSHomeDirectory()) -> DiskInfo {
        let keys: Set<URLResourceKey> = [
            .volumeLocalizedNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey
        ]
        let values = try? URL(fileURLWithPath: path).resourceValues(forKeys: keys)
        let available = Int64(values?.volumeAvailableCapacity ?? 0)
        return DiskInfo(
            name: values?.volumeLocalizedName ?? "Macintosh HD",
            total: Int64(values?.volumeTotalCapacity ?? 0),
            available: available,
            availableForImportantUsage: values?.volumeAvailableCapacityForImportantUsage ?? available
        )
    }
}

struct SystemInfo: Sendable {
    let chip: String
    let memory: String
    let osVersion: String

    static func current() -> SystemInfo {
        let chip = sysctlString("machdep.cpu.brand_string") ?? "Mac"
        let memoryFormatter = ByteCountFormatter()
        memoryFormatter.countStyle = .memory
        let memory = memoryFormatter.string(fromByteCount: Int64(ProcessInfo.processInfo.physicalMemory))
        let version = ProcessInfo.processInfo.operatingSystemVersion
        var os = "macOS \(version.majorVersion).\(version.minorVersion)"
        if version.patchVersion > 0 { os += ".\(version.patchVersion)" }
        return SystemInfo(chip: chip, memory: memory, osVersion: os)
    }

    private static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
        let bytes = buffer.prefix { $0 != 0 }
        return String(decoding: bytes, as: UTF8.self)
    }
}

enum Permissions {
    private static let protectedProbes = [
        "Library/Safari",
        "Library/Mail",
        "Library/Messages",
        "Library/Suggestions",
        "Library/Metadata/CoreSpotlight",
        "Library/Cookies",
        ".Trash"
    ]

    static func hasFullDiskAccess() -> Bool {
        let fm = FileManager.default
        let home = NSHomeDirectory()
        for probe in protectedProbes {
            let path = home + "/" + probe
            guard fm.fileExists(atPath: path) else { continue }
            if (try? fm.contentsOfDirectory(atPath: path)) != nil { return true }
        }
        return false
    }

    @MainActor
    static func openFullDiskAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    @MainActor
    static func revealInstalledApp() {
        let path = Bundle.main.bundlePath
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }
}
