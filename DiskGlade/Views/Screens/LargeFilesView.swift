//
//  LargeFilesView.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI

private struct FilterKey: Equatable {
    var threshold: SizeThreshold
    var age: AgeFilter
    var category: FileCategory?
    var hideLibrary: Bool
    var search: String
    var rootID: ObjectIdentifier
}

struct LargeFilesView: View {
    @Environment(AppStore.self) private var store
    @State private var threshold: SizeThreshold = .mb100
    @State private var age: AgeFilter = .any
    @State private var category: FileCategory?
    @State private var hideLibrary = false
    @State private var search = ""
    @State private var sortOrder = [KeyPathComparator(\FileItem.size, order: .reverse)]
    @State private var selection = Set<FileItem.ID>()
    @State private var rows: [FileItem] = []

    var body: some View {
        if let result = store.result {
            let filterKey = FilterKey(threshold: threshold, age: age, category: category, hideLibrary: hideLibrary, search: search, rootID: result.root.id)
            VStack(alignment: .leading, spacing: 16) {
                ScreenHeader(
                    title: String(localized: "Large & Old Files"),
                    subtitle: String(localized: "Filter by size, age and type."),
                    symbol: SidebarItem.largeFiles.symbol,
                    tint: SidebarItem.largeFiles.tint
                )
                filterBar(result: result)
                table
                    .card(padding: 0, radius: 18)
                footer
            }
            .padding(24)
            .onAppear {
                if let filter = store.largeFileFilter {
                    category = filter.category
                    threshold = filter.threshold
                    store.largeFileFilter = nil
                } else if let category, !result.categories.contains(where: { $0.category == category }) {
                    self.category = nil
                }
            }
            .task(id: filterKey) { refresh(result: result) }
            .onChange(of: sortOrder) { _, newOrder in
                rows.sort(using: newOrder)
            }
        } else {
            ScanRequiredView(item: .largeFiles)
        }
    }

    private func filterBar(result: ScanResult) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField(String(localized: "Search by name or location"), text: $search)
                        .textFieldStyle(.plain)
                    if !search.isEmpty {
                        Button {
                            search = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.white.opacity(0.06), in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.08)))
                .frame(maxWidth: 320)

                Picker(String(localized: "Size"), selection: $threshold) {
                    ForEach(SizeThreshold.allCases) { Text($0.title).tag($0) }
                }
                .frame(width: 136)

                Picker(String(localized: "Date"), selection: $age) {
                    ForEach(AgeFilter.allCases) { Text($0.title).tag($0) }
                }
                .frame(width: 160)

                Toggle(String(localized: "Hide Library"), isOn: $hideLibrary)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                Spacer()
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    FilterChip(title: String(localized: "All"), symbol: "square.stack.3d.up", isSelected: category == nil) {
                        category = nil
                    }
                    ForEach(result.categories) { stat in
                        FilterChip(title: stat.category.title, symbol: stat.category.symbol, tint: stat.category.color, isSelected: category == stat.category) {
                            category = category == stat.category ? nil : stat.category
                        }
                    }
                }
            }
        }
    }

    private var table: some View {
        Table(rows, selection: $selection, sortOrder: $sortOrder) {
            TableColumn(String(localized: "Name"), value: \.name) { item in
                HStack(spacing: 8) {
                    FileIcon(image: IconProvider.icon(forPath: item.path, isBundle: item.isPackage), size: 18)
                    Text(item.name)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .help(item.path)
            }
            .width(min: 180, ideal: 280)
            TableColumn(String(localized: "Kind"), value: \.categoryTitle) { item in
                HStack(spacing: 6) {
                    LegendDot(color: item.category.color, size: 7)
                    Text(item.category.title)
                        .lineLimit(1)
                }
                .foregroundStyle(.secondary)
            }
            .width(min: 100, ideal: 140)
            TableColumn(String(localized: "Size"), value: \.size) { item in
                Text(Fmt.bytes(item.size))
                    .monospacedDigit()
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .width(min: 70, ideal: 90)
            TableColumn(String(localized: "Modified"), value: \.modified) { item in
                Text(Fmt.date(item.modified))
                    .foregroundStyle(.secondary)
                    .help(Fmt.relative(item.modified))
            }
            .width(min: 90, ideal: 110)
            TableColumn(String(localized: "Location"), value: \.directory) { item in
                Text(item.displayDirectory)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(.secondary)
            }
            .width(min: 160, ideal: 320)
        }
        .scrollContentBackground(.hidden)
        .alternatingRowBackgrounds(.disabled)
        .contextMenu(forSelectionType: FileItem.ID.self) { ids in
            let items = rows.filter { ids.contains($0.id) }
            if !items.isEmpty {
                Button(String(localized: "Show in Finder")) { FileActions.reveal(items.map(\.path)) }
                if items.count == 1, let item = items.first {
                    Button(String(localized: "Open")) { FileActions.open(item.path) }
                    Button(String(localized: "Copy Path")) { FileActions.copyPath(item.path) }
                }
                Divider()
                Button(String(localized: "Move to Trash…"), role: .destructive) { requestRemoval(items) }
            }
        } primaryAction: { ids in
            FileActions.reveal(Array(ids))
        }
        .overlay {
            if rows.isEmpty {
                EmptyStateView(
                    symbol: "line.3.horizontal.decrease.circle",
                    tint: Theme.yellow,
                    title: String(localized: "No matching files"),
                    message: String(localized: "Try a different search or filter.")
                )
            }
        }
    }

    private var footer: some View {
        let selected = rows.filter { selection.contains($0.id) }
        let selectedSize = selected.reduce(0) { $0 + $1.size }
        let totalSize = rows.reduce(0) { $0 + $1.size }
        return HStack(spacing: 14) {
            Text(String(localized: "\(Fmt.count(rows.count)) files · \(Fmt.bytes(totalSize))"))
                .font(.callout)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Spacer()
            if !selected.isEmpty {
                Text(String(localized: "\(Fmt.count(selected.count)) selected · \(Fmt.bytes(selectedSize))"))
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
            }
            Button {
                FileActions.reveal(selected.map(\.path))
            } label: {
                Label(String(localized: "Show in Finder"), systemImage: "folder")
            }
            .buttonStyle(.glass)
            .disabled(selected.isEmpty)
            Button {
                requestRemoval(selected)
            } label: {
                Label(String(localized: "Move to Trash"), systemImage: "trash")
            }
            .buttonStyle(.glassProminent)
            .tint(Theme.pink)
            .disabled(selected.isEmpty)
        }
    }

    private func requestRemoval(_ items: [FileItem]) {
        store.beginRemoval(.files(items.map(\.removalCandidate)))
    }

    private func refresh(result: ScanResult) {
        let minimum = threshold.bytes
        let cutoff = age.cutoff
        let query = search.trimmingCharacters(in: .whitespaces).lowercased(with: Fmt.locale)
        var filtered = result.files.filter { item in
            guard item.size >= minimum else { return false }
            if let cutoff, item.modified > cutoff { return false }
            if let category, item.category != category { return false }
            if hideLibrary, item.isInLibrary { return false }
            if !query.isEmpty, !item.path.lowercased(with: Fmt.locale).contains(query) { return false }
            return true
        }
        filtered.sort(using: sortOrder)
        rows = filtered
        let visible = Set(filtered.map(\.id))
        selection = selection.intersection(visible)
    }
}
