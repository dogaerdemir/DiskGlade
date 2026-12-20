//
//  RemovalExecutor.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 20.10.2026.
//

import AppKit
import Darwin
import Foundation

enum RunningApps {
    static func matching(bundlePaths: [String], identifiers: [String]) -> [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter { app in
            guard app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return false }
            if let identifier = app.bundleIdentifier, identifiers.contains(identifier) { return true }
            guard let path = app.bundleURL?.path else { return false }
            return bundlePaths.contains { path == $0 || path.hasPrefix($0 + "/") }
        }
    }

    static func quit(_ apps: [NSRunningApplication]) -> [String] {
        DispatchQueue.main.sync {
            apps.forEach { $0.terminate() }
        }
        let deadline = Date().addingTimeInterval(30)
        while Date() < deadline, apps.contains(where: { !$0.isTerminated }) {
            Thread.sleep(forTimeInterval: 0.5)
        }
        return apps.filter { !$0.isTerminated }.map { $0.localizedName ?? String(localized: "Application") }
    }
}

enum RemovalExecutor {
    typealias Emit = @Sendable (RemovalEvent) -> Void

    static func execute(_ plan: RemovalPlan, emit: Emit) -> RemovalReport {
        IOPolicy.disableDatalessMaterialization()
        let fm = FileManager.default
        let items = plan.selectedItems
        var report = RemovalReport()

        func record(_ item: RemovalItem, size: Int64? = nil, error: String? = nil) {
            let entry = RemovalLogEntry(
                id: item.id,
                title: item.title,
                path: item.path,
                size: size ?? item.size,
                permanent: item.method.isPermanent,
                error: error
            )
            report.entries.append(entry)
            emit(.itemFinished(entry))
        }

        let changed = String(localized: "The selection changed or includes a protected location. Scan again.")
        guard items.allSatisfy({ $0.method.isSimulator || RemovalSafety.canRemove($0) }) else {
            report.abortReason = changed
            return report
        }
        if plan.kind == .duplicates {
            emit(.status(String(localized: "Verifying copies…")))
            guard RemovalSafety.validateDuplicates(plan) else {
                report.abortReason = changed
                return report
            }
        }

        for hook in plan.hooks {
            guard case let .quitApps(paths, identifiers) = hook else { continue }
            let selectedPaths = Set(items.compactMap(\.path))
            let chosen = paths.filter { selectedPaths.contains($0) }
            let sharedData = items.contains { item in
                item.method.isSimulator || item.path.map { !paths.contains($0) } == true
            }
            let running = RunningApps.matching(bundlePaths: chosen, identifiers: sharedData ? identifiers : [])
            guard !running.isEmpty else { continue }
            let names = Set(running.map { $0.localizedName ?? String(localized: "Application") }).sorted().joined(separator: ", ")
            emit(.status(String(localized: "Quitting \(names)")))
            let stillRunning = RunningApps.quit(running)
            if !stillRunning.isEmpty {
                report.abortReason = String(localized: "Could not quit \(stillRunning.joined(separator: ", ")). Save your work, quit the app and try again. No files were removed.")
                return report
            }
        }

        for item in items {
            guard case let .simulatorDevices(developerDir) = item.method else { continue }
            emit(.itemStarted(title: item.title, path: nil))
            let before = PathTools.size(XcodeSupport.devicesPath)
            emit(.status(String(localized: "Shutting down simulators")))
            let shutdown = XcodeSupport.simctl(developerDir, ["shutdown", "all"], timeout: 180)
            guard shutdown.succeeded else {
                record(item, error: XcodeSupport.summary(of: shutdown.output))
                continue
            }
            emit(.status(String(localized: "Deleting simulators")))
            let result = XcodeSupport.simctl(developerDir, ["delete", "all"], timeout: 600)
            let freed = max(before - PathTools.size(XcodeSupport.devicesPath), 0)
            record(item, size: freed, error: result.succeeded ? nil : XcodeSupport.summary(of: result.output))
        }

        let runtimeItems = items.filter {
            if case .simulatorRuntime = $0.method { return true }
            return false
        }
        if let first = runtimeItems.first, case let .simulatorRuntime(developerDir, _) = first.method {
            var errors: [String: String] = [:]
            var targets = Set<String>()
            for item in runtimeItems {
                guard case let .simulatorRuntime(_, identifier) = item.method else { continue }
                targets.insert(identifier)
                emit(.itemStarted(title: item.title, path: nil))
                let result = XcodeSupport.simctl(developerDir, ["runtime", "delete", identifier], timeout: 300)
                if !result.succeeded {
                    errors[item.id] = XcodeSupport.summary(of: result.output)
                    targets.remove(identifier)
                }
            }
            let deadline = Date().addingTimeInterval(300)
            var remaining = targets.intersection(XcodeSupport.listRuntimes(developerDir: developerDir).map(\.id))
            while !remaining.isEmpty, Date() < deadline {
                let images = XcodeSupport.remainingDiskImages(developerDir: developerDir).map { String(localized: " · Disk images remaining \($0)") } ?? ""
                emit(.status(String(localized: "Waiting for disk images (\(remaining.count) left)\(images)")))
                Thread.sleep(forTimeInterval: 3)
                remaining = targets.intersection(XcodeSupport.listRuntimes(developerDir: developerDir).map(\.id))
            }
            for item in runtimeItems {
                guard case let .simulatorRuntime(_, identifier) = item.method else { continue }
                let error = errors[item.id] ?? (remaining.contains(identifier) ? String(localized: "Removal is incomplete. It may finish after restarting your Mac.") : nil)
                record(item, error: error)
            }
        }

        if plan.hooks.contains(.unmountDeviceFS), items.contains(where: { $0.path == XcodeSupport.userDeveloperPath + "/CoreDevice" }) {
            let mounts = XcodeSupport.deviceFSMounts()
            if !mounts.isEmpty {
                emit(.status(String(localized: "Unmounting DeviceFS")))
                for mountPoint in mounts {
                    let result = Shell.run("/sbin/umount", [mountPoint])
                    if !result.succeeded {
                        report.deviceFSBusy = true
                        report.warnings.append(String(localized: "Could not unmount DeviceFS (\(Fmt.path(mountPoint))) — \(XcodeSupport.summary(of: result.output))"))
                    }
                }
            }
        }

        var adminQueue: [RemovalItem] = []
        for item in items where !item.method.isSimulator {
            guard let path = item.path else { continue }
            guard RemovalSafety.canRemove(item) else {
                record(item, error: changed)
                continue
            }
            if item.requiresAdmin {
                adminQueue.append(item)
                continue
            }
            emit(.itemStarted(title: item.title, path: path))
            do {
                if item.method == .delete {
                    try fm.removeItem(atPath: path)
                } else {
                    try fm.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: nil)
                }
                record(item)
            } catch {
                if item.method == .trash, isPermissionError(error) {
                    adminQueue.append(item)
                } else {
                    record(item, error: error.localizedDescription)
                }
            }
        }

        if !adminQueue.isEmpty {
            emit(.itemStarted(title: String(localized: "Moving \(adminQueue.count) items with administrator permission"), path: nil))
            emit(.status(String(localized: "Finder may ask for an administrator password.")))
            let valid = adminQueue.filter(RemovalSafety.canRemove)
            let cancelled = AdminMover.moveWithFinder(valid.compactMap(\.path))
            for item in adminQueue {
                guard valid.contains(item), let path = item.path else {
                    record(item, error: changed)
                    continue
                }
                var info = stat()
                let gone = lstat(path, &info) != 0 && errno == ENOENT
                record(item, error: gone ? nil : (cancelled ? String(localized: "Administrator permission denied") : String(localized: "Could not move item")))
            }
        }

        for hook in plan.hooks {
            guard case let .inspectDeveloperLeftovers(xcodePaths) = hook else { continue }
            emit(.status(String(localized: "Checking for active system processes")))
            report.lingeringProcesses = XcodeSupport.lingeringSystemProcesses(currentUser: NSUserName(), xcodePaths: xcodePaths)
            if let selected = try? fm.destinationOfSymbolicLink(atPath: XcodeSupport.xcodeSelectLink),
               report.removedPaths.contains(where: { selected.hasPrefix($0 + "/") }) {
                report.warnings.append(String(localized: "xcode-select still points to the removed Xcode. Select the new installation with “sudo xcode-select -s”."))
            }
        }
        return report
    }

    private static func isPermissionError(_ error: Error) -> Bool {
        let nsError = error as NSError
        if nsError.domain == NSCocoaErrorDomain, nsError.code == NSFileWriteNoPermissionError || nsError.code == NSFileReadNoPermissionError {
            return true
        }
        let candidates = [nsError] + [nsError.userInfo[NSUnderlyingErrorKey] as? NSError].compactMap { $0 }
        return candidates.contains { $0.domain == NSPOSIXErrorDomain && ($0.code == Int(EACCES) || $0.code == Int(EPERM)) }
    }
}
