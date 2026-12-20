//
//  JunkScanner.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import AppKit
import SwiftUI

struct JunkSource: Sendable {
    let path: String
    let listsChildren: Bool
}

enum JunkKind: String, CaseIterable, Identifiable, Sendable {
    case userCaches
    case logs
    case derivedData
    case simulatorCaches
    case deviceSupport
    case xcodeArchives
    case developerCaches
    case trash

    var id: String { rawValue }

    var title: String {
        switch self {
        case .userCaches: String(localized: "User Caches")
        case .logs: String(localized: "Log Files")
        case .derivedData: String(localized: "Xcode Derived Data")
        case .simulatorCaches: String(localized: "Simulator Caches")
        case .deviceSupport: String(localized: "Device Support")
        case .xcodeArchives: String(localized: "Xcode Archives")
        case .developerCaches: String(localized: "Developer Caches")
        case .trash: String(localized: "Trash")
        }
    }

    var detail: String {
        switch self {
        case .userCaches: String(localized: "Temporary files created by applications.")
        case .logs: String(localized: "App logs and crash reports.")
        case .derivedData: String(localized: "Build products and indexes. Xcode recreates them during the next build.")
        case .simulatorCaches: String(localized: "CoreSimulator dyld and runtime caches.")
        case .deviceSupport: String(localized: "Debug symbols for connected devices.")
        case .xcodeArchives: String(localized: "Release archives and dSYMs. Keep archives for published versions.")
        case .developerCaches: String(localized: "Caches for tools including npm, Gradle and SwiftUI previews.")
        case .trash: String(localized: "Files in the Trash are deleted permanently.")
        }
    }

    var symbol: String {
        switch self {
        case .userCaches: "tray.full.fill"
        case .logs: "doc.plaintext.fill"
        case .derivedData: "hammer.fill"
        case .simulatorCaches: "iphone.gen3"
        case .deviceSupport: "cable.connector"
        case .xcodeArchives: "archivebox.fill"
        case .developerCaches: "shippingbox.fill"
        case .trash: "trash.fill"
        }
    }

    var tint: Color {
        switch self {
        case .userCaches: Color(hex: 0xFF9F43)
        case .logs: Color(hex: 0xF7C948)
        case .derivedData: Color(hex: 0x4F8BFF)
        case .simulatorCaches: Color(hex: 0x2ED3B7)
        case .deviceSupport: Color(hex: 0xB37FEB)
        case .xcodeArchives: Color(hex: 0x7C6CFF)
        case .developerCaches: Color(hex: 0x5AC8FA)
        case .trash: Color(hex: 0xFF5C8A)
        }
    }

    var deletesPermanently: Bool { self == .trash }

    var sources: [JunkSource] {
        let library = NSHomeDirectory() + "/Library"
        let xcode = library + "/Developer/Xcode"
        switch self {
        case .userCaches:
            return [JunkSource(path: library + "/Caches", listsChildren: true)]
        case .logs:
            return [JunkSource(path: library + "/Logs", listsChildren: true)]
        case .derivedData:
            return [JunkSource(path: xcode + "/DerivedData", listsChildren: true)]
        case .simulatorCaches:
            return [JunkSource(path: library + "/Developer/CoreSimulator/Caches", listsChildren: true)]
        case .deviceSupport:
            return ["iOS", "watchOS", "tvOS", "visionOS", "macOS"].map {
                JunkSource(path: xcode + "/\($0) DeviceSupport", listsChildren: true)
            }
        case .xcodeArchives:
            return [JunkSource(path: xcode + "/Archives", listsChildren: true)]
        case .developerCaches:
            let home = NSHomeDirectory()
            return [
                JunkSource(path: home + "/.npm/_cacache", listsChildren: false),
                JunkSource(path: home + "/.gradle/caches", listsChildren: false),
                JunkSource(path: home + "/.cache", listsChildren: true),
                JunkSource(path: xcode + "/UserData/Previews", listsChildren: false),
                JunkSource(path: library + "/Developer/CoreSimulator/Devices/.cache", listsChildren: false)
            ]
        case .trash:
            return [JunkSource(path: NSHomeDirectory() + "/.Trash", listsChildren: true)]
        }
    }
}

struct JunkItem: Identifiable, Hashable, Sendable {
    let path: String
    let identity: InodeKey
    let displayName: String
    let appPath: String?
    var size: Int64
    var isSelected: Bool

    var id: String { path }
}

enum SelectionState {
    case none
    case partial
    case all
}

struct JunkGroup: Identifiable, Sendable {
    let kind: JunkKind
    var items: [JunkItem]
    var isAccessible: Bool

    var id: String { kind.id }

    var totalSize: Int64 { items.reduce(0) { $0 + $1.size } }

    var selectedSize: Int64 { items.reduce(0) { $1.isSelected ? $0 + $1.size : $0 } }

    var selectedCount: Int { items.filter(\.isSelected).count }

    var selectionState: SelectionState {
        let selected = selectedCount
        if selected == 0 { return .none }
        return selected == items.count ? .all : .partial
    }
}

enum JunkScanner {
    private static let excludedNames: Set<String> = [".DS_Store", ".localized", "com.dogaerdemir.DiskGlade", "huggingface", "lm-studio", "torch"]

    static func scan() -> [JunkGroup] {
        IOPolicy.disableDatalessMaterialization()
        let fm = FileManager.default
        var pending: [(kind: JunkKind, path: String, name: String)] = []
        var accessibility: [JunkKind: Bool] = [:]

        for kind in JunkKind.allCases {
            var accessible = true
            for source in kind.sources {
                guard fm.fileExists(atPath: source.path) else { continue }
                guard PathTools.hasSafeParents(source.path), !PathTools.isSymbolicLink(source.path) else { continue }
                if source.listsChildren {
                    do {
                        let names = try fm.contentsOfDirectory(atPath: source.path)
                        for name in names where !excludedNames.contains(name) {
                            let path = source.path + "/" + name
                            guard !PathTools.isSymbolicLink(path) else { continue }
                            pending.append((kind, path, name))
                        }
                    } catch {
                        accessible = false
                    }
                } else {
                    pending.append((kind, source.path, Fmt.path(source.path)))
                }
            }
            accessibility[kind] = accessible
        }

        var sizes = [Int64](repeating: 0, count: pending.count)
        sizes.withUnsafeMutableBufferPointer { buffer in
            let target = buffer
            DispatchQueue.concurrentPerform(iterations: pending.count) { index in
                target[index] = DirectorySizer.size(of: pending[index].path)
            }
        }

        var itemsByKind: [JunkKind: [JunkItem]] = [:]
        for (index, entry) in pending.enumerated() where sizes[index] > 0 {
            guard let identity = PathTools.identity(entry.path) else { continue }
            let info = displayInfo(for: entry.name, kind: entry.kind)
            itemsByKind[entry.kind, default: []].append(JunkItem(
                path: entry.path,
                identity: identity,
                displayName: info.name,
                appPath: info.appPath,
                size: sizes[index],
                isSelected: false
            ))
        }

        return JunkKind.allCases.compactMap { kind in
            let items = (itemsByKind[kind] ?? []).sorted { $0.size > $1.size }
            let accessible = accessibility[kind] ?? true
            guard !items.isEmpty || !accessible else { return nil }
            return JunkGroup(kind: kind, items: items, isAccessible: accessible)
        }
    }

    private static func displayInfo(for name: String, kind: JunkKind) -> (name: String, appPath: String?) {
        switch kind {
        case .derivedData:
            if let dash = name.lastIndex(of: "-") {
                let suffix = name[name.index(after: dash)...]
                if suffix.count >= 20, suffix.allSatisfy({ $0.isLowercase }) {
                    return (String(name[..<dash]), nil)
                }
            }
            return (name, nil)
        case .userCaches, .logs:
            if name.contains("."), !name.contains(" "),
               let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: name) {
                let appName = (url.lastPathComponent as NSString).deletingPathExtension
                return (appName, url.path)
            }
            return (name, nil)
        default:
            return (name, nil)
        }
    }
}
