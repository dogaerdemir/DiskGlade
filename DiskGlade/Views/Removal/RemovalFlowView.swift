//
//  RemovalFlowView.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 20.10.2026.
//

import SwiftUI

struct RemovalFlowView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var model: RemovalFlowModel

    init(request: RemovalRequest) {
        _model = State(initialValue: RemovalFlowModel(request: request))
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().overlay(.white.opacity(0.08))
            Group {
                switch model.phase {
                case .preparing: preparing
                case .review: review
                case .running: running
                case .finished: finished
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider().overlay(.white.opacity(0.08))
            footer
        }
        .frame(width: 760, height: min(700, (NSScreen.main?.visibleFrame.height ?? 820) - 120))
        .background(Theme.background)
        .interactiveDismissDisabled(model.phase == .running)
        .onAppear { model.prepare() }
        .alert(
            String(localized: "Include this item?"),
            isPresented: Binding(
                get: { model.pendingConfirmation != nil },
                set: { if !$0 { model.pendingConfirmation = nil } }
            ),
            presenting: model.pendingConfirmation
        ) { _ in
            Button(String(localized: "Include"), role: .destructive) { model.confirmPendingSelection() }
            Button(String(localized: "Cancel"), role: .cancel) { model.pendingConfirmation = nil }
        } message: { item in
            Text(item.confirmation ?? "")
        }
    }

    private var request: RemovalRequest { model.request }

    private var header: some View {
        HStack(spacing: 16) {
            if let iconPath = request.iconPath {
                FileIcon(image: IconProvider.icon(forPath: iconPath, isBundle: true), size: 56)
            } else {
                IconBadge(symbol: request.symbol, tint: request.tint, size: 52)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(eyebrow.uppercased(with: Fmt.locale))
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(request.tint)
                Text(request.title)
                    .font(Theme.titleFont)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer(minLength: 12)
            headerTrailing
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 20)
    }

    private var eyebrow: String {
        switch model.phase {
        case .preparing, .review: request.eyebrow
        case .running: request.runningTitle
        case .finished: String(localized: "Result")
        }
    }

    @ViewBuilder
    private var headerTrailing: some View {
        switch model.phase {
        case .review:
            VStack(alignment: .trailing, spacing: 2) {
                Text(String(localized: "Selected"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(Fmt.bytes(model.plan.selectedSize))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(.snappy, value: model.plan.selectedSize)
                Text(String(localized: "\(Fmt.count(model.plan.selectedCount)) items"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .running:
            if let started = model.startedAt {
                TimelineView(.periodic(from: started, by: 1)) { context in
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(String(localized: "Elapsed"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(Fmt.duration(context.date.timeIntervalSince(started)))
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .monospacedDigit()
                    }
                }
            }
        case .preparing, .finished:
            EmptyView()
        }
    }

    private var preparing: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            Text(request.preparingMessage)
                .font(.headline)
            Text(String(localized: "Measuring file sizes and preparing the list."))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var review: some View {
        if model.plan.isEmpty {
            EmptyStateView(
                symbol: "checkmark.seal.fill",
                tint: Theme.mint,
                title: String(localized: "Nothing to remove"),
                message: String(localized: "The selected items are no longer on disk.")
            )
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(model.plan.notices, id: \.self) { notice in
                        NoticeBox(symbol: "exclamationmark.triangle.fill", tint: Theme.yellow, text: notice)
                    }
                    ForEach(model.plan.groups) { group in
                        RemovalGroupCard(
                            group: group,
                            isExpanded: model.expandedGroups.contains(group.id),
                            onToggleGroup: { model.toggleGroup(group) },
                            onToggleItem: { model.toggle($0) },
                            onToggleExpansion: { model.toggleExpansion(group.id) }
                        )
                    }
                }
                .padding(22)
            }
        }
    }

    private var running: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(Fmt.percent(model.progress))
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Spacer()
                    Text(String(localized: "\(Fmt.count(model.processedCount)) / \(Fmt.count(model.totalCount)) items"))
                        .font(.callout.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                ProgressView(value: model.progress)
                    .progressViewStyle(.linear)
                    .tint(request.tint)
                    .animation(.easeOut(duration: 0.3), value: model.progress)
                Text("\(Fmt.bytes(model.processedBytes)) / \(Fmt.bytes(model.totalBytes))")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .card(padding: 18, radius: 16)

            VStack(alignment: .leading, spacing: 8) {
                Text(String(localized: "CURRENT ITEM"))
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(request.tint)
                HStack(alignment: .top, spacing: 12) {
                    ProgressView()
                        .controlSize(.small)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(model.status.isEmpty ? (model.currentTitle ?? String(localized: "Preparing…")) : model.status)
                            .font(.callout.weight(.semibold))
                            .lineLimit(2)
                        if model.status.isEmpty, let path = model.currentPath {
                            Text(Fmt.path(path))
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(padding: 16, radius: 16)

            HStack {
                Text(String(localized: "Completed"))
                    .font(.headline)
                Spacer()
                Text(String(localized: "\(Fmt.count(model.successCount)) successful"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(model.log.reversed()) { entry in
                        LogRow(entry: entry)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .padding(6)
            }
            .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                if model.log.isEmpty {
                    Text(String(localized: "Completed items appear here."))
                        .font(.callout)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(22)
    }

    @ViewBuilder
    private var finished: some View {
        if let report = model.report {
            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 8) {
                        Image(systemName: resultSymbol(report))
                            .font(.system(size: 48))
                            .foregroundStyle(resultTint(report))
                        Text(resultTitle(report))
                            .font(Theme.titleFont)
                        if !report.wasAborted, !report.removed.isEmpty {
                            Text(Fmt.bytes(report.processedBytes))
                                .font(.system(size: 46, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(LinearGradient(colors: [Theme.cyan, Theme.violet], startPoint: .leading, endPoint: .trailing))
                            Text(String(localized: "processed"))
                                .font(.callout)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.top, 6)

                    if !report.wasAborted, !report.removed.isEmpty {
                        HStack(spacing: 12) {
                            ResultTile(value: Fmt.bytes(report.trashedBytes), label: String(localized: "moved to Trash"), tint: Theme.cyan)
                            if report.deletedBytes > 0 {
                                ResultTile(value: Fmt.bytes(report.deletedBytes), label: String(localized: "permanently deleted"), tint: Theme.pink)
                            }
                            ResultTile(value: Fmt.count(report.removed.count), label: String(localized: "items removed"), tint: Theme.mint)
                        }
                        if report.trashedBytes > 0 {
                            Text(String(localized: "Space becomes available after you empty the Trash."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let reason = report.abortReason {
                        NoticeBox(symbol: "xmark.octagon.fill", tint: Theme.pink, text: reason)
                    }
                    if report.needsRestart {
                        NoticeBox(
                            symbol: "arrow.clockwise.circle.fill",
                            tint: Theme.yellow,
                            text: String(localized: "Restart your Mac before emptying the Trash. Still active — \(report.lingeringProcesses.isEmpty ? "DeviceFS" : report.lingeringProcesses.prefix(4).joined(separator: ", "))")
                        )
                    }
                    ForEach(report.warnings, id: \.self) { warning in
                        NoticeBox(symbol: "exclamationmark.circle.fill", tint: Theme.yellow, text: warning)
                    }

                    if !report.removed.isEmpty {
                        ResultSection(title: String(localized: "Removed"), count: report.removed.count) {
                            ForEach(report.removed.sorted { $0.size > $1.size }) { entry in
                                LogRow(entry: entry)
                            }
                        }
                    }
                    if !report.failed.isEmpty {
                        ResultSection(title: String(localized: "Could Not Remove"), count: report.failed.count) {
                            ForEach(report.failed) { entry in
                                LogRow(entry: entry)
                            }
                        }
                    }
                }
                .padding(24)
            }
        }
    }

    @ViewBuilder
    private var footer: some View {
        switch model.phase {
        case .preparing:
            HStack {
                Spacer()
                Button(String(localized: "Cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding(18)
        case .review:
            VStack(alignment: .leading, spacing: 12) {
                if model.needsAcknowledgement {
                    Toggle(isOn: $model.acknowledged) {
                        Text(String(localized: "I understand that permanent removal skips the Trash and cannot be undone."))
                            .font(.callout)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .toggleStyle(.checkbox)
                }
                HStack(spacing: 14) {
                    if model.plan.selectedItems.contains(where: { $0.method == .trash }) {
                        Label(String(localized: "Move to Trash"), systemImage: "trash")
                    }
                    if model.plan.hasPermanentSelection {
                        Label(String(localized: "Delete permanently"), systemImage: "flame.fill")
                            .foregroundStyle(Theme.pink)
                    }
                    if model.plan.hasAdminSelection {
                        Label(String(localized: "Admin access"), systemImage: "lock.fill")
                            .foregroundStyle(Theme.yellow)
                    }
                    Spacer()
                    Button(String(localized: "Cancel")) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                    Button {
                        store.isRemoving = true
                        model.start { report in
                            store.removalFinished(report)
                        }
                    } label: {
                        Label("\(request.actionTitle) · \(Fmt.bytes(model.plan.selectedSize))", systemImage: "trash.fill")
                            .padding(.horizontal, 6)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Theme.pink)
                    .disabled(!model.canStart)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(18)
        case .running:
            HStack(spacing: 8) {
                Image(systemName: "info.circle")
                Text(String(localized: "Keep this window open until the operation finishes."))
                Spacer()
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(18)
        case .finished:
            HStack {
                if (model.report?.trashedBytes ?? 0) > 0 {
                    Button {
                        NSWorkspace.shared.open(URL(fileURLWithPath: NSHomeDirectory() + "/.Trash"))
                    } label: {
                        Label(String(localized: "Open Trash"), systemImage: "trash")
                    }
                    .buttonStyle(.glass)
                }
                Spacer()
                Button(String(localized: "Done")) { dismiss() }
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.glassProminent)
                    .tint(Theme.violet)
            }
            .padding(18)
        }
    }

    private func resultTitle(_ report: RemovalReport) -> String {
        if report.wasAborted { return String(localized: "Operation stopped") }
        if !report.failed.isEmpty { return report.removed.isEmpty ? String(localized: "Operation failed") : String(localized: "Some items could not be removed") }
        if case .app(let app) = request.source, !report.removedPaths.contains(app.path) { return String(localized: "Cleanup complete") }
        return request.finishedTitle
    }

    private func resultSymbol(_ report: RemovalReport) -> String {
        if report.wasAborted { return "xmark.octagon.fill" }
        return report.failed.isEmpty ? "checkmark.seal.fill" : "exclamationmark.triangle.fill"
    }

    private func resultTint(_ report: RemovalReport) -> Color {
        if report.wasAborted { return Theme.pink }
        return report.failed.isEmpty ? Theme.mint : Theme.orange
    }
}

private struct ResultSection<Content: View>: View {
    let title: String
    let count: Int
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.headline)
                Text(Fmt.count(count))
                    .font(.caption.weight(.bold))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(.white.opacity(0.08), in: Capsule())
                Spacer()
            }
            LazyVStack(spacing: 2) {
                content
            }
            .padding(6)
            .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}

private struct ResultTile: View {
    let value: String
    let label: String
    let tint: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .card(padding: 14, radius: 16)
    }
}

struct NoticeBox: View {
    let symbol: String
    let tint: Color
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
            Text(text)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(tint.opacity(0.3)))
    }
}

struct MiniBadge: View {
    let text: String
    let tint: Color

    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .heavy))
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(tint.opacity(0.18), in: Capsule())
            .foregroundStyle(tint)
    }
}
