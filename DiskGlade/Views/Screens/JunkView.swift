//
//  JunkView.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI

struct JunkView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openWindow) private var openWindow
    @State private var focusedGroupID: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ScreenHeader(
                title: String(localized: "Cleanup"),
                subtitle: String(localized: "Local caches, logs and developer files"),
                symbol: SidebarItem.junk.symbol,
                tint: SidebarItem.junk.tint
            ) {
                Button {
                    store.scanJunk()
                } label: {
                    Label(String(localized: "Rescan"), systemImage: "arrow.clockwise")
                }
                .buttonStyle(.glass)
                .disabled(store.junkPhase == .loading)
            }
            if store.junkPhase != .loaded {
                VStack(spacing: 14) {
                    ProgressView()
                    Text(String(localized: "Looking for files to clean up…"))
                        .font(.headline)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .card()
            } else if store.junkGroups.isEmpty {
                EmptyStateView(
                    symbol: "sparkles",
                    tint: Theme.mint,
                    title: String(localized: "Nothing to clean up"),
                    message: String(localized: "No caches or log files were found.")
                )
                .card()
            } else {
                HStack(alignment: .top, spacing: 18) {
                    groupList
                        .frame(width: 320)
                    itemList
                }
                actionBar
            }
        }
        .padding(24)
        .onAppear {
            if store.junkPhase == .idle { store.scanJunk() }
        }
    }

    private var focusedGroup: JunkGroup? {
        store.junkGroups.first { $0.id == focusedGroupID } ?? store.junkGroups.first
    }

    private var groupList: some View {
        ScrollView {
            VStack(spacing: 8) {
                ForEach(store.junkGroups) { group in
                    JunkGroupRow(group: group, isFocused: group.id == focusedGroup?.id) {
                        focusedGroupID = group.id
                    } onToggle: {
                        store.setJunkGroup(group.id, selected: group.selectionState != .all)
                    }
                }
            }
            .padding(8)
        }
        .card(padding: 0)
    }

    @ViewBuilder
    private var itemList: some View {
        if let group = focusedGroup {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    IconBadge(symbol: group.kind.symbol, tint: group.kind.tint, size: 36)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(group.kind.title)
                            .font(.headline)
                        Text(group.kind.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                    Spacer()
                    Text(Fmt.bytes(group.totalSize))
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .monospacedDigit()
                }
                .padding(16)
                Divider().overlay(.white.opacity(0.06))
                if !group.isAccessible {
                    VStack(spacing: 12) {
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 36))
                            .foregroundStyle(Theme.yellow)
                        Text(String(localized: "Full Disk Access may be needed to read this location."))
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        Button(String(localized: "Manage Access…")) { openWindow(id: FullDiskAccessGuide.windowID) }
                            .buttonStyle(.glass)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    let maxSize = max(group.items.first?.size ?? 1, 1)
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(group.items) { item in
                                HStack(spacing: 10) {
                                    CheckToggle(isOn: item.isSelected) {
                                        store.setJunkItem(item.id, in: group.id, selected: !item.isSelected)
                                    }
                                    FileIcon(image: IconProvider.icon(forPath: item.appPath ?? item.path, isBundle: true), size: 22)
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack {
                                            Text(item.displayName)
                                                .font(.callout.weight(.medium))
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                            Spacer()
                                            Text(Fmt.bytes(item.size))
                                                .font(.callout.weight(.semibold))
                                                .monospacedDigit()
                                        }
                                        SizeBar(fraction: Double(item.size) / Double(maxSize), tint: group.kind.tint, height: 4)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 7)
                                .contentShape(Rectangle())
                                .rowHover()
                                .help(Fmt.path(item.path))
                                .contextMenu {
                                    Button(String(localized: "Show in Finder")) { FileActions.reveal([item.path]) }
                                    Button(String(localized: "Copy Path")) { FileActions.copyPath(item.path) }
                                }
                            }
                        }
                        .padding(8)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .card(padding: 0)
        }
    }

    private var actionBar: some View {
        let selectedCount = store.junkGroups.reduce(0) { $0 + $1.selectedCount }
        return HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(String(localized: "Selected for cleanup"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(Fmt.bytes(store.junkSelectedTotal))
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            Text(String(localized: "\(Fmt.count(selectedCount)) selected · \(Fmt.bytes(store.junkTotal)) found"))
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                store.beginRemoval(.junk(store.junkGroups))
            } label: {
                Label(String(localized: "Clean Up…"), systemImage: "sparkles")
                    .font(.headline)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .tint(Theme.pink)
            .controlSize(.large)
            .disabled(store.junkSelectedTotal == 0)
        }
        .card(padding: 16, radius: 20)
        .animation(.snappy, value: store.junkSelectedTotal)
    }
}

private struct JunkGroupRow: View {
    let group: JunkGroup
    let isFocused: Bool
    let onFocus: () -> Void
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            CheckToggle(state: group.selectionState, action: onToggle)
                .disabled(!group.isAccessible || group.items.isEmpty)
            IconBadge(symbol: group.kind.symbol, tint: group.kind.tint, size: 34)
            VStack(alignment: .leading, spacing: 3) {
                Text(group.kind.title)
                    .font(.callout.weight(.semibold))
                Text(group.isAccessible ? String(localized: "\(Fmt.count(group.items.count)) items") : String(localized: "Access required"))
                    .font(.caption)
                    .foregroundStyle(group.isAccessible ? Color.secondary : Theme.yellow)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(Fmt.bytes(group.totalSize))
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
                if group.selectedSize > 0, group.selectionState == .partial {
                    Text(String(localized: "\(Fmt.bytes(group.selectedSize)) selected"))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(isFocused ? group.kind.tint.opacity(0.16) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isFocused ? group.kind.tint.opacity(0.45) : .clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onFocus)
        .rowHover()
    }
}
