//
//  RemovalModels.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 20.10.2026.
//

import SwiftUI

enum RemovalMethod: Hashable, Sendable {
    case trash
    case delete
    case simulatorDevices(developerDir: String)
    case simulatorRuntime(developerDir: String, identifier: String)

    var isPermanent: Bool {
        if case .trash = self { return false }
        return true
    }

    var isSimulator: Bool {
        switch self {
        case .simulatorDevices, .simulatorRuntime: true
        case .trash, .delete: false
        }
    }
}

struct RemovalItem: Identifiable, Hashable, Sendable {
    let id: String
    let path: String?
    let title: String
    let detail: String
    let size: Int64
    let method: RemovalMethod
    var symbol: String?
    var requiresAdmin = false
    var note: String?
    var confirmation: String?
    var isSelected = true
    var identity: InodeKey?

    static func file(
        _ path: String,
        size: Int64,
        title: String? = nil,
        detail: String? = nil,
        method: RemovalMethod = .trash,
        selected: Bool = true,
        note: String? = nil,
        confirmation: String? = nil
    ) -> RemovalItem {
        RemovalItem(
            id: path,
            path: path,
            title: title ?? (path as NSString).lastPathComponent,
            detail: detail ?? Fmt.path((path as NSString).deletingLastPathComponent),
            size: size,
            method: method,
            requiresAdmin: method == .trash && PathTools.needsAdmin(path),
            note: note,
            confirmation: confirmation,
            isSelected: selected,
            identity: PathTools.identity(path)
        )
    }
}

struct RemovalGroup: Identifiable, Sendable {
    let id: String
    let title: String
    let symbol: String
    let tint: Color
    var items: [RemovalItem]
    var note: String?

    var selectedItems: [RemovalItem] { items.filter(\.isSelected) }

    var selectedSize: Int64 { selectedItems.reduce(0) { $0 + $1.size } }

    var selectionState: SelectionState {
        let count = selectedItems.count
        if count == 0 { return .none }
        return count == items.count ? .all : .partial
    }

    var isPermanent: Bool { items.contains { $0.method.isPermanent } }

    var needsAdmin: Bool { items.contains(where: \.requiresAdmin) }
}

enum RemovalHook: Hashable, Sendable {
    case quitApps(bundlePaths: [String], bundleIdentifiers: [String])
    case unmountDeviceFS
    case inspectDeveloperLeftovers(xcodePaths: [String])
}

enum RemovalKind: Sendable {
    case files
    case duplicates
    case junk
    case app
    case xcode
}

struct RemovalPlan: Sendable {
    var kind: RemovalKind = .files
    var groups: [RemovalGroup] = []
    var hooks: [RemovalHook] = []
    var notices: [String] = []
    var duplicateGroups: [DuplicateGroup] = []

    var isEmpty: Bool { groups.allSatisfy { $0.items.isEmpty } }

    var selectedItems: [RemovalItem] { groups.flatMap(\.selectedItems) }

    var selectedSize: Int64 { groups.reduce(0) { $0 + $1.selectedSize } }

    var selectedCount: Int { groups.reduce(0) { $0 + $1.selectedItems.count } }

    var hasPermanentSelection: Bool { selectedItems.contains { $0.method.isPermanent } }

    var hasAdminSelection: Bool { selectedItems.contains(where: \.requiresAdmin) }

    mutating func setItem(_ id: String, selected: Bool) {
        for groupIndex in groups.indices {
            if let itemIndex = groups[groupIndex].items.firstIndex(where: { $0.id == id }) {
                groups[groupIndex].items[itemIndex].isSelected = selected
                return
            }
        }
    }

    mutating func setGroup(_ id: String, selected: Bool) {
        guard let groupIndex = groups.firstIndex(where: { $0.id == id }) else { return }
        for itemIndex in groups[groupIndex].items.indices {
            let item = groups[groupIndex].items[itemIndex]
            if selected, item.confirmation != nil, !item.isSelected { continue }
            groups[groupIndex].items[itemIndex].isSelected = selected
        }
    }
}

struct RemovalCandidate: Hashable, Sendable {
    let path: String
    let size: Int64
    let identity: InodeKey
}

enum RemovalSource: Sendable {
    case files([RemovalCandidate])
    case duplicates([DuplicateGroup], selected: Set<String>)
    case junk([JunkGroup])
    case app(AppInfo)
}

struct RemovalRequest: Identifiable {
    let id = UUID()
    let source: RemovalSource

    var eyebrow: String {
        switch source {
        case .files: String(localized: "Move to Trash")
        case .duplicates: String(localized: "Remove Duplicates")
        case .junk: String(localized: "Review Cleanup")
        case .app: String(localized: "Uninstall Application")
        }
    }

    var title: String {
        switch source {
        case .files(let candidates):
            candidates.count == 1 ? (candidates[0].path as NSString).lastPathComponent : String(localized: "\(Fmt.count(candidates.count)) items")
        case .duplicates(_, let selected):
            String(localized: "\(Fmt.count(selected.count)) duplicate files")
        case .junk:
            String(localized: "Caches, logs and development files")
        case .app(let app):
            app.name
        }
    }

    var preparingMessage: String {
        switch source {
        case .app(let app): String(localized: "Finding files related to \(app.name)…")
        default: String(localized: "Preparing selection…")
        }
    }

    var actionTitle: String {
        switch source {
        case .files, .duplicates: String(localized: "Move to Trash")
        case .junk: String(localized: "Clean Up")
        case .app: String(localized: "Uninstall")
        }
    }

    var runningTitle: String {
        switch source {
        case .app(let app): String(localized: "Uninstalling \(app.name)")
        case .junk: String(localized: "Cleaning up")
        case .files, .duplicates: String(localized: "Moving to Trash")
        }
    }

    var finishedTitle: String {
        switch source {
        case .app(let app): String(localized: "Uninstalled \(app.name)")
        case .junk: String(localized: "Cleanup complete")
        case .files, .duplicates: String(localized: "Move complete")
        }
    }

    var symbol: String {
        switch source {
        case .files: "trash.fill"
        case .duplicates: "doc.on.doc.fill"
        case .junk: "sparkles"
        case .app: "square.grid.2x2.fill"
        }
    }

    var tint: Color {
        switch source {
        case .files: Theme.pink
        case .duplicates: Theme.mint
        case .junk: Theme.pink
        case .app: Theme.blue
        }
    }

    var iconPath: String? {
        switch source {
        case .app(let app): app.path
        case .files(let candidates): candidates.count == 1 ? candidates[0].path : nil
        default: nil
        }
    }
}

enum RemovalEvent: Sendable {
    case status(String)
    case itemStarted(title: String, path: String?)
    case itemFinished(RemovalLogEntry)
}

struct RemovalLogEntry: Identifiable, Sendable {
    let id: String
    let title: String
    let path: String?
    let size: Int64
    let permanent: Bool
    let error: String?

    var succeeded: Bool { error == nil }
}

struct RemovalReport: Sendable {
    var entries: [RemovalLogEntry] = []
    var warnings: [String] = []
    var lingeringProcesses: [String] = []
    var deviceFSBusy = false
    var abortReason: String?

    var removed: [RemovalLogEntry] { entries.filter(\.succeeded) }

    var failed: [RemovalLogEntry] { entries.filter { !$0.succeeded } }

    var trashedBytes: Int64 { removed.filter { !$0.permanent }.reduce(0) { $0 + $1.size } }

    var deletedBytes: Int64 { removed.filter(\.permanent).reduce(0) { $0 + $1.size } }

    var processedBytes: Int64 { trashedBytes + deletedBytes }

    var removedPaths: [String] { removed.compactMap(\.path) }

    var needsRestart: Bool { !lingeringProcesses.isEmpty || deviceFSBusy }

    var wasAborted: Bool { abortReason != nil }
}
