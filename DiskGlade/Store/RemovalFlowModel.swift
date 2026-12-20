//
//  RemovalFlowModel.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 20.10.2026.
//

import SwiftUI

@MainActor
@Observable
final class RemovalFlowModel {
    enum Phase {
        case preparing
        case review
        case running
        case finished
    }

    let request: RemovalRequest
    private(set) var phase: Phase = .preparing
    var plan = RemovalPlan()
    var acknowledged = false
    var expandedGroups: Set<String> = []
    var pendingConfirmation: RemovalItem?
    private(set) var status = ""
    private(set) var currentTitle: String?
    private(set) var currentPath: String?
    private(set) var log: [RemovalLogEntry] = []
    private(set) var processedBytes: Int64 = 0
    private(set) var processedCount = 0
    private(set) var successCount = 0
    private(set) var totalBytes: Int64 = 0
    private(set) var totalCount = 0
    private(set) var report: RemovalReport?
    private(set) var startedAt: Date?

    init(request: RemovalRequest) {
        self.request = request
    }

    var needsAcknowledgement: Bool { plan.hasPermanentSelection }

    var canStart: Bool {
        plan.selectedCount > 0 && (!needsAcknowledgement || acknowledged)
    }

    var progress: Double {
        if totalBytes > 0 { return min(Double(processedBytes) / Double(totalBytes), 1) }
        guard totalCount > 0 else { return 0 }
        return min(Double(processedCount) / Double(totalCount), 1)
    }

    func prepare() {
        guard phase == .preparing else { return }
        let source = request.source
        Task {
            let built = await Task.detached(priority: .userInitiated) { RemovalPlanner.plan(for: source) }.value
            plan = built
            phase = .review
        }
    }

    func toggle(_ item: RemovalItem) {
        if !item.isSelected, item.confirmation != nil {
            pendingConfirmation = item
            return
        }
        acknowledged = false
        plan.setItem(item.id, selected: !item.isSelected)
    }

    func confirmPendingSelection() {
        if let item = pendingConfirmation {
            acknowledged = false
            plan.setItem(item.id, selected: true)
        }
        pendingConfirmation = nil
    }

    func toggleGroup(_ group: RemovalGroup) {
        acknowledged = false
        plan.setGroup(group.id, selected: group.selectionState != .all)
    }

    func toggleExpansion(_ groupID: String) {
        if expandedGroups.contains(groupID) {
            expandedGroups.remove(groupID)
        } else {
            expandedGroups.insert(groupID)
        }
    }

    func start(onFinish: @escaping @MainActor (RemovalReport) -> Void) {
        guard canStart, phase == .review else { return }
        let plan = plan
        totalBytes = plan.selectedSize
        totalCount = plan.selectedCount
        startedAt = Date()
        phase = .running
        let emit: RemovalExecutor.Emit = { [weak self] event in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self?.handle(event)
                }
            }
        }
        Task {
            let result = await Task.detached(priority: .userInitiated) {
                RemovalExecutor.execute(plan, emit: emit)
            }.value
            report = result
            currentTitle = nil
            currentPath = nil
            phase = .finished
            onFinish(result)
        }
    }

    private func handle(_ event: RemovalEvent) {
        switch event {
        case .status(let text):
            status = text
        case .itemStarted(let title, let path):
            currentTitle = title
            currentPath = path
            status = ""
        case .itemFinished(let entry):
            log.append(entry)
            if log.count > 100 { log.removeFirst() }
            if entry.succeeded { successCount += 1 }
            processedBytes += entry.size
            processedCount += 1
        }
    }
}
