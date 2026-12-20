//
//  ApplicationsView.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI

enum AppSort: String, CaseIterable, Identifiable {
    case size
    case name
    case lastUsed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .size: String(localized: "Size")
        case .name: String(localized: "Name")
        case .lastUsed: String(localized: "Last Used")
        }
    }
}

struct ApplicationsView: View {
    @Environment(AppStore.self) private var store
    @State private var sort: AppSort = .size
    @State private var search = ""
    @State private var onlyUnused = false

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ScreenHeader(
                title: String(localized: "Applications"),
                subtitle: headerSubtitle,
                symbol: SidebarItem.apps.symbol,
                tint: SidebarItem.apps.tint
            ) {
                Button {
                    store.loadApps(force: true)
                } label: {
                    Label(String(localized: "Refresh"), systemImage: "arrow.clockwise")
                }
                .buttonStyle(.glass)
                .disabled(store.appsPhase == .loading)
            }
            if store.appsPhase != .loaded {
                VStack(spacing: 14) {
                    ProgressView()
                    Text(String(localized: "Measuring application sizes…"))
                        .font(.headline)
                    Text(String(localized: "Large applications such as Xcode may take a moment."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .card()
            } else {
                controls
                appList
            }
        }
        .padding(24)
        .onAppear { store.loadApps() }
    }

    private var headerSubtitle: String {
        guard store.appsPhase == .loaded else { return String(localized: "Applications by size and last use") }
        let total = store.apps.reduce(0) { $0 + $1.size }
        return String(localized: "\(store.apps.count) applications · \(Fmt.bytes(total))")
    }

    private var controls: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField(String(localized: "Search applications"), text: $search)
                    .textFieldStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.white.opacity(0.06), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.08)))
            .frame(maxWidth: 280)
            Picker(String(localized: "Sort"), selection: $sort) {
                ForEach(AppSort.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .frame(width: 260)
            FilterChip(title: String(localized: "Unused for 6 months"), symbol: "moon.zzz.fill", tint: Theme.orange, isSelected: onlyUnused) {
                onlyUnused.toggle()
            }
            Spacer()
        }
    }

    private var visibleApps: [AppInfo] {
        let query = search.lowercased(with: Fmt.locale)
        var list = store.apps.filter { app in
            if onlyUnused, !app.isUnused { return false }
            if !query.isEmpty, !app.name.lowercased(with: Fmt.locale).contains(query) { return false }
            return true
        }
        switch sort {
        case .size:
            list.sort { $0.size > $1.size }
        case .name:
            list.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .lastUsed:
            list.sort { ($0.lastUsed ?? .distantPast) > ($1.lastUsed ?? .distantPast) }
        }
        return list
    }

    private var appList: some View {
        let apps = visibleApps
        let maxSize = max(store.apps.first?.size ?? 1, 1)
        return ScrollView {
            LazyVStack(spacing: 2) {
                ForEach(apps) { app in
                    AppRow(app: app, maxSize: maxSize) {
                        store.beginRemoval(.app(app))
                    }
                }
            }
            .padding(8)
        }
        .card(padding: 0)
        .overlay {
            if apps.isEmpty {
                EmptyStateView(symbol: "magnifyingglass", tint: Theme.blue, title: String(localized: "No applications found"), message: String(localized: "Try a different search or filter."))
            }
        }
    }
}

private struct AppRow: View {
    let app: AppInfo
    let maxSize: Int64
    let onUninstall: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            FileIcon(image: IconProvider.icon(forPath: app.path, isBundle: true), size: 40)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(app.name)
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                    if app.isAppStore {
                        Image(systemName: "bag.fill")
                            .font(.caption2)
                            .foregroundStyle(Theme.blue)
                            .help(String(localized: "Installed from the App Store"))
                    }
                }
                Text([app.version.map { String(localized: "Version \($0)") }, app.bundleID].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(minWidth: 220, maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(String(localized: "Last Used"))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                Text(app.lastUsed.map(Fmt.relative) ?? String(localized: "Unknown"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(app.isUnused ? Theme.orange : .secondary)
            }
            .frame(width: 120, alignment: .leading)
            SizeBar(fraction: Double(app.size) / Double(maxSize), tint: Theme.blue, height: 6)
                .frame(minWidth: 50, maxWidth: 150)
            Text(Fmt.bytes(app.size))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .frame(width: 80, alignment: .trailing)
            Menu {
                Button(String(localized: "Open")) { FileActions.open(app.path) }
                Button(String(localized: "Show in Finder")) { FileActions.reveal([app.path]) }
                Divider()
                Button(String(localized: "Uninstall…"), role: .destructive, action: onUninstall)
                    .disabled(isSelf)
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.title3)
            }
            .menuStyle(.button)
            .buttonStyle(.borderless)
            .menuIndicator(.hidden)
            .frame(width: 30)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .rowHover()
        .contextMenu {
            Button(String(localized: "Open")) { FileActions.open(app.path) }
            Button(String(localized: "Show in Finder")) { FileActions.reveal([app.path]) }
            Divider()
            Button(String(localized: "Uninstall…"), role: .destructive, action: onUninstall)
                .disabled(isSelf)
        }
    }

    private var isSelf: Bool { app.bundleID == Bundle.main.bundleIdentifier }
}
