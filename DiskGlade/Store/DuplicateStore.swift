//
//  DuplicateStore.swift
//  DiskGlade
//
//  Created by Doğa Erdemir
//

import Foundation
import Observation

@MainActor
@Observable
final class DuplicateStore {
    @ObservationIgnored private var cancellation: CancelFlag?
    private(set) var groups: [DuplicateGroup] = []
    private(set) var phase: LoadPhase = .idle
    private(set) var progress = 0.0
    private(set) var selection: Set<String> = []
    var excludeSystem = true

    var wasted: Int64 { groups.reduce(0) { $0 + $1.wasted } }

    var selectedSize: Int64 {
        groups.reduce(0) { total, group in
            total + group.files.reduce(0) { $0 + (selection.contains($1.path) ? $1.size : 0) }
        }
    }

    func clearSelection() {
        selection.removeAll()
    }

    func toggle(_ item: FileItem, in group: DuplicateGroup) {
        if selection.remove(item.path) == nil, group.files.contains(where: { $0.id != item.id && !selection.contains($0.id) }) {
            selection.insert(item.path)
        }
    }

    func find(in result: ScanResult) {
        guard phase != .loading else { return }
        let excludeSystem = self.excludeSystem
        let candidates = result.files.filter { item in
            guard !item.isPackage else { return false }
            guard excludeSystem else { return true }
            return !item.isInLibrary && item.category != .developer && item.category != .caches
        }
        phase = .loading
        progress = 0
        let cancel = CancelFlag()
        let meter = ProgressBox()
        cancellation = cancel
        Task {
            let poller = Task { @MainActor in
                while !Task.isCancelled, cancellation === cancel {
                    progress = meter.value
                    try? await Task.sleep(for: .milliseconds(100))
                }
            }
            let groups = await Task.detached(priority: .userInitiated) {
                DuplicateFinder.find(in: candidates, progress: meter, cancel: cancel)
            }.value
            poller.cancel()
            guard cancellation === cancel else { return }
            cancellation = nil
            if cancel.isCancelled {
                phase = .idle
                return
            }
            self.groups = groups
            selection = Set(groups.flatMap(\.suggestedRemovals))
            progress = 1
            phase = .loaded
        }
    }

    func cancel() {
        cancellation?.cancel()
    }

    func reset() {
        cancellation?.cancel()
        cancellation = nil
        groups = []
        selection = []
        phase = .idle
        progress = 0
    }

    func autoSelect() {
        selection = Set(groups.flatMap(\.suggestedRemovals))
    }
}
