//
//  AppStore.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI
import AppKit

enum LoadPhase: Equatable {
    case idle
    case loading
    case loaded
}

struct AlertMessage: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

@MainActor
@Observable
final class AppStore {
    var selection: SidebarItem? = .dashboard
    var largeFileCategory: FileCategory?
    var largeFileThreshold: SizeThreshold?
    var isRemoving = false
    private var rescanAfterRemoval = false
    var scanRoot: String {
        didSet { UserDefaults.standard.set(scanRoot, forKey: Self.scanRootKey) }
    }

    private(set) var isScanning = false
    private(set) var progressFiles = 0
    private(set) var progressBytes: Int64 = 0
    private(set) var progressPath = ""
    private(set) var scanStartedAt: Date?
    private(set) var result: ScanResult?
    private(set) var revision = 0
    var lensFocus: FileNode?
    var selectedCategory: FileCategory?

    private(set) var junkGroups: [JunkGroup] = []
    private(set) var junkPhase: LoadPhase = .idle

    private(set) var apps: [AppInfo] = []
    private(set) var appsPhase: LoadPhase = .idle

    let duplicates = DuplicateStore()

    private(set) var disk = DiskInfo.current()
    let system = SystemInfo.current()
    private(set) var hasFullDiskAccess = Permissions.hasFullDiskAccess()
    var alert: AlertMessage?
    var removalRequest: RemovalRequest?

    @ObservationIgnored private var counter: ScanCounter?

    private static let scanRootKey = "scanRoot"

    init() {
        if let stored = UserDefaults.standard.string(forKey: Self.scanRootKey),
           PathTools.isDirectory(stored) {
            scanRoot = stored
        } else {
            scanRoot = NSHomeDirectory()
        }
        refreshDisk()
    }

    var scanRootDisplay: String {
        if scanRoot == NSHomeDirectory() { return String(localized: "Home") }
        if scanRoot == "/" { return "Macintosh HD" }
        return (scanRoot as NSString).lastPathComponent
    }

    var junkTotal: Int64 { junkGroups.reduce(0) { $0 + $1.totalSize } }

    var junkSelectedTotal: Int64 { junkGroups.reduce(0) { $0 + $1.selectedSize } }

    func badge(for item: SidebarItem) -> String? {
        switch item {
        case .dashboard, .categories:
            return nil
        case .spaceLens:
            return result.map { Fmt.bytes($0.totalSize) }
        case .largeFiles:
            guard let result else { return nil }
            let count = result.files.prefix { $0.size >= SizeThreshold.mb100.bytes }.count
            return count > 0 ? Fmt.count(count) : nil
        case .duplicates:
            return duplicates.groups.isEmpty ? nil : Fmt.bytes(duplicates.wasted)
        case .junk:
            return junkTotal > 0 ? Fmt.bytes(junkTotal) : nil
        case .apps:
            return apps.isEmpty ? nil : Fmt.count(apps.count)
        }
    }

    func isBusy(_ item: SidebarItem) -> Bool {
        switch item {
        case .junk: junkPhase == .loading
        case .apps: appsPhase == .loading
        case .duplicates: duplicates.phase == .loading
        case .spaceLens, .dashboard: isScanning
        default: false
        }
    }

    func startScan() {
        guard !isScanning, removalRequest == nil else { return }
        let counter = ScanCounter()
        self.counter = counter
        isScanning = true
        result = nil
        lensFocus = nil
        selectedCategory = nil
        largeFileCategory = nil
        largeFileThreshold = nil
        refreshDisk()
        progressFiles = 0
        progressBytes = 0
        progressPath = scanRoot
        scanStartedAt = Date()
        hasFullDiskAccess = Permissions.hasFullDiskAccess()
        duplicates.reset()
        let root = scanRoot
        Task {
            let poller = Task { @MainActor in
                while !Task.isCancelled {
                    let snapshot = counter.snapshot()
                    progressFiles = snapshot.files
                    progressBytes = snapshot.bytes
                    if !snapshot.path.isEmpty { progressPath = snapshot.path }
                    try? await Task.sleep(for: .milliseconds(120))
                }
            }
            let scanned = await Task.detached(priority: .userInitiated) {
                await DiskScanner.scan(rootPath: root, counter: counter)
            }.value
            poller.cancel()
            if scanned == nil && !counter.isCancelled {
                alert = AlertMessage(title: String(localized: "Scan failed"), message: String(localized: "Cannot read this folder. Check the location and access permissions."))
            }
            finishScan(counter.isCancelled ? nil : scanned)
        }
    }

    func cancelScan() {
        counter?.cancel()
    }

    func toggleScan() {
        isScanning ? cancelScan() : startScan()
    }

    private func finishScan(_ scanned: ScanResult?) {
        isScanning = false
        counter = nil
        if let scanned {
            result = scanned
            lensFocus = scanned.root
            revision += 1
        }
        refreshDisk()
    }

    func setScanRoot(_ path: String) {
        guard !isScanning, removalRequest == nil else { return }
        scanRoot = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
        startScan()
    }

    func chooseScanRoot() {
        guard !isScanning, removalRequest == nil else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: scanRoot)
        panel.prompt = String(localized: "Scan")
        panel.message = String(localized: "Choose a folder to analyze")
        if panel.runModal() == .OK, let url = panel.url {
            setScanRoot(url.path)
        }
    }

    func refreshDisk() {
        disk = DiskInfo.current(at: scanRoot)
    }

    func refreshPermissions() {
        hasFullDiskAccess = Permissions.hasFullDiskAccess()
    }

    func openInLens(_ node: FileNode) {
        lensFocus = node
        selection = .spaceLens
    }

    func showLargeFiles(category: FileCategory? = nil, threshold: SizeThreshold) {
        largeFileCategory = category
        largeFileThreshold = threshold
        selection = .largeFiles
    }

    func showCategory(_ category: FileCategory?) {
        selectedCategory = category
        selection = .categories
    }

    func beginRemoval(_ source: RemovalSource) {
        guard removalRequest == nil else { return }
        guard !isScanning, duplicates.phase != .loading, junkPhase != .loading, appsPhase != .loading else {
            alert = AlertMessage(title: String(localized: "Scan in progress"), message: String(localized: "Wait for the scan to finish before removing files."))
            return
        }
        removalRequest = RemovalRequest(source: source)
    }

    func removalFinished(_ report: RemovalReport) {
        isRemoving = false
        guard !report.wasAborted else { return }
        refreshDisk()
        let hadScan = result != nil
        result = nil
        lensFocus = nil
        selectedCategory = nil
        duplicates.reset()
        revision += 1
        junkGroups = []
        junkPhase = .idle
        apps = []
        appsPhase = .idle
        if selection == .apps { loadApps() }
        if selection == .junk { scanJunk() }
        if hadScan { rescanAfterRemoval = true }
    }

    func finishReview() {
        removalRequest = nil
        if rescanAfterRemoval {
            rescanAfterRemoval = false
            startScan()
        }
    }

    func scanJunk() {
        guard junkPhase != .loading else { return }
        junkPhase = .loading
        Task {
            let groups = await Task.detached(priority: .utility) { JunkScanner.scan() }.value
            junkGroups = groups
            junkPhase = .loaded
        }
    }

    func setJunkItem(_ itemID: String, in groupID: String, selected: Bool) {
        guard let groupIndex = junkGroups.firstIndex(where: { $0.id == groupID }),
              let itemIndex = junkGroups[groupIndex].items.firstIndex(where: { $0.id == itemID }) else { return }
        junkGroups[groupIndex].items[itemIndex].isSelected = selected
    }

    func setJunkGroup(_ groupID: String, selected: Bool) {
        guard let groupIndex = junkGroups.firstIndex(where: { $0.id == groupID }) else { return }
        for index in junkGroups[groupIndex].items.indices {
            junkGroups[groupIndex].items[index].isSelected = selected
        }
    }

    func loadApps(force: Bool = false) {
        guard appsPhase != .loading, force || appsPhase == .idle else { return }
        appsPhase = .loading
        Task {
            let list = await Task.detached(priority: .userInitiated) { AppScanner.scan() }.value
            apps = list
            appsPhase = .loaded
        }
    }
}
