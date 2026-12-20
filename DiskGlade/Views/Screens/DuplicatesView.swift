//
//  DuplicatesView.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI

struct DuplicatesView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        if store.result != nil {
            VStack(alignment: .leading, spacing: 18) {
                ScreenHeader(
                    title: String(localized: "Duplicates"),
                    subtitle: String(localized: "Files are compared using SHA-256."),
                    symbol: SidebarItem.duplicates.symbol,
                    tint: SidebarItem.duplicates.tint
                ) {
                    if store.duplicates.phase == .loaded {
                        Button {
                            store.duplicates.reset()
                        } label: {
                            Label(String(localized: "Search Options"), systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(.glass)
                    }
                }
                switch store.duplicates.phase {
                case .idle:
                    intro
                case .loading:
                    progress
                case .loaded:
                    if store.duplicates.groups.isEmpty {
                        EmptyStateView(
                            symbol: "checkmark.seal.fill",
                            tint: Theme.mint,
                            title: String(localized: "No duplicates found"),
                            message: String(localized: "No matching contents among the files checked.")
                        )
                        .card()
                    } else {
                        results
                    }
                }
            }
            .padding(24)
        } else {
            ScanRequiredView(item: .duplicates)
        }
    }

    private var intro: some View {
        @Bindable var duplicates = store.duplicates
        return VStack(spacing: 22) {
            ZStack {
                Circle()
                    .fill(Theme.mint.opacity(0.18))
                    .frame(width: 150, height: 150)
                    .blur(radius: 30)
                Image(systemName: "doc.on.doc.fill")
                    .font(.system(size: 64, weight: .semibold))
                    .foregroundStyle(LinearGradient(colors: [Theme.mint, Theme.cyan], startPoint: .top, endPoint: .bottom))
            }
            VStack(spacing: 8) {
                Text(String(localized: "Find extra copies"))
                    .font(.title2.weight(.bold))
                Text(String(localized: "Files of at least 1 MB are compared by size, samples and a full content hash."))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 520)
            }
            Toggle(String(localized: "Exclude Library, cache and developer files"), isOn: $duplicates.excludeSystem)
                .toggleStyle(.switch)
            Button {
                if let result = store.result { store.duplicates.find(in: result) }
            } label: {
                Label(String(localized: "Find Duplicates"), systemImage: "sparkle.magnifyingglass")
                    .font(.headline)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.glassProminent)
            .tint(Theme.mint)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .card(padding: 40)
    }

    private var progress: some View {
        VStack(spacing: 18) {
            ProgressView(value: store.duplicates.progress)
                .progressViewStyle(.linear)
                .tint(Theme.mint)
                .frame(maxWidth: 420)
            Text(String(localized: "Comparing files… \(Fmt.percent(store.duplicates.progress))"))
                .font(.headline)
                .monospacedDigit()
            Button(String(localized: "Stop")) { store.duplicates.cancel() }
                .buttonStyle(.glass)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .card(padding: 40)
    }

    private var results: some View {
        VStack(spacing: 14) {
            HStack(spacing: 16) {
                summaryTile(value: Fmt.count(store.duplicates.groups.count), label: String(localized: "groups"), tint: Theme.mint)
                summaryTile(value: Fmt.count(store.duplicates.groups.reduce(0) { $0 + $1.files.count - 1 }), label: String(localized: "extra copies"), tint: Theme.cyan)
                summaryTile(value: Fmt.bytes(store.duplicates.wasted), label: String(localized: "extra space"), tint: Theme.pink)
            }
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(store.duplicates.groups) { group in
                        DuplicateGroupCard(group: group)
                    }
                }
            }
            HStack(spacing: 12) {
                Button(String(localized: "Auto-Select")) { store.duplicates.autoSelect() }
                    .buttonStyle(.glass)
                    .help(String(localized: "Keep the oldest file in each group"))
                Button(String(localized: "Clear Selection")) { store.duplicates.clearSelection() }
                    .buttonStyle(.glass)
                Spacer()
                Text(String(localized: "\(Fmt.count(store.duplicates.selection.count)) files selected · \(Fmt.bytes(store.duplicates.selectedSize))"))
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
                Button {
                    store.beginRemoval(.duplicates(store.duplicates.groups, selected: store.duplicates.selection))
                } label: {
                    Label(String(localized: "Move to Trash"), systemImage: "trash")
                }
                .buttonStyle(.glassProminent)
                .tint(Theme.pink)
                .disabled(store.duplicates.selection.isEmpty)
            }
        }
    }

    private func summaryTile(value: String, label: String, tint: Color) -> some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 3)
                .fill(tint.gradient)
                .frame(width: 5, height: 34)
            StatBlock(value: value, label: label, alignment: .leading)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .card(padding: 14, radius: 16)
    }
}

private struct DuplicateGroupCard: View {
    @Environment(AppStore.self) private var store
    let group: DuplicateGroup

    var body: some View {
        let first = group.files[0]
        let selectedInGroup = group.files.filter { store.duplicates.selection.contains($0.path) }.count
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                FileIcon(image: IconProvider.icon(forPath: first.path), size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(first.name)
                        .font(.headline)
                        .lineLimit(1)
                    Text(String(localized: "\(group.files.count) copies · \(Fmt.bytes(group.byteCount)) each"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(Fmt.bytes(group.wasted))
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .foregroundStyle(Theme.pink)
                    .monospacedDigit()
            }
            VStack(spacing: 2) {
                ForEach(group.files) { item in
                    let isSelected = store.duplicates.selection.contains(item.path)
                    HStack(spacing: 10) {
                        CheckToggle(isOn: isSelected) {
                            store.duplicates.toggle(item, in: group)
                        }
                        .disabled(!isSelected && selectedInGroup == group.files.count - 1)
                        Text(Fmt.path(item.path))
                            .help(item.path)
                            .font(.callout)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .foregroundStyle(isSelected ? .secondary : .primary)
                        if item.path == group.files.first?.path {
                            Text(String(localized: "OLDEST"))
                                .font(.caption2.weight(.heavy))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Theme.mint.opacity(0.2), in: Capsule())
                                .foregroundStyle(Theme.mint)
                        }
                        Spacer()
                        Text(Fmt.date(item.modified))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button {
                            FileActions.reveal([item.path])
                        } label: {
                            Image(systemName: "magnifyingglass")
                        }
                        .buttonStyle(.borderless)
                        .help(String(localized: "Reveal in Finder"))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .rowHover()
                }
            }
        }
        .card(padding: 16, radius: 18)
    }
}
