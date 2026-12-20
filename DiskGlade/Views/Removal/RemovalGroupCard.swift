//
//  RemovalGroupCard.swift
//  DiskGlade
//
//  Created by Doğa Erdemir
//

import SwiftUI

struct RemovalGroupCard: View {
    let group: RemovalGroup
    let isExpanded: Bool
    let onToggleGroup: () -> Void
    let onToggleItem: (RemovalItem) -> Void
    let onToggleExpansion: () -> Void

    private let collapsedLimit = 5

    private var visibleItems: [RemovalItem] {
        guard !isExpanded, group.items.count > collapsedLimit + 1 else { return group.items }
        return Array(group.items.prefix(collapsedLimit))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                CheckToggle(state: group.selectionState, action: onToggleGroup)
                IconBadge(symbol: group.symbol, tint: group.tint, size: 28)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(group.title)
                            .font(.headline)
                            .lineLimit(1)
                        if group.isPermanent {
                            MiniBadge(text: String(localized: "PERMANENT"), tint: Theme.pink)
                        }
                        if group.needsAdmin {
                            MiniBadge(text: String(localized: "ADMIN"), tint: Theme.yellow)
                        }
                    }
                    Text(String(localized: "\(Fmt.count(group.selectedItems.count)) / \(Fmt.count(group.items.count)) items selected"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(Fmt.bytes(group.selectedSize))
                    .font(.callout.weight(.semibold))
                    .monospacedDigit()
            }
            .padding(12)
            if let note = group.note {
                Label(note, systemImage: group.isPermanent ? "flame.fill" : "info.circle")
                    .font(.caption)
                    .foregroundStyle(group.isPermanent ? Theme.pink : Theme.yellow)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
            }
            Divider().overlay(.white.opacity(0.05))
            VStack(spacing: 0) {
                ForEach(visibleItems) { item in
                    RemovalItemRow(item: item) { onToggleItem(item) }
                }
                if group.items.count > collapsedLimit + 1 {
                    Button(isExpanded ? String(localized: "Show less") : String(localized: "Show \(Fmt.count(group.items.count - collapsedLimit)) more items")) {
                        withAnimation(.snappy) { onToggleExpansion() }
                    }
                    .buttonStyle(.plain)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.cyan)
                    .padding(10)
                }
            }
            .padding(.vertical, 4)
        }
        .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.07)))
    }
}

private struct RemovalItemRow: View {
    let item: RemovalItem
    let onToggle: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            CheckToggle(isOn: item.isSelected, action: onToggle)
                .allowsHitTesting(false)
                .padding(.top, 3)
            Group {
                if let path = item.path {
                    FileIcon(image: IconProvider.icon(forPath: path, isBundle: true), size: 24)
                } else {
                    Image(systemName: item.symbol ?? "circle.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.mint)
                        .frame(width: 24, height: 24)
                        .background(Theme.mint.opacity(0.15), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(.callout.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if item.requiresAdmin {
                        MiniBadge(text: String(localized: "ADMIN"), tint: Theme.yellow)
                    }
                    if item.method.isPermanent {
                        MiniBadge(text: String(localized: "PERMANENT"), tint: Theme.pink)
                    }
                }
                Text(item.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if let note = item.note {
                    Label(note, systemImage: "info.circle")
                        .font(.caption2)
                        .foregroundStyle(Theme.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            Text(Fmt.bytes(item.size))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(item.isSelected ? .primary : .tertiary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .opacity(item.isSelected ? 1 : 0.6)
        .contentShape(Rectangle())
        .onTapGesture(perform: onToggle)
        .rowHover()
        .help(item.path ?? item.detail)
        .contextMenu {
            if let path = item.path {
                Button(String(localized: "Show in Finder")) { FileActions.reveal([path]) }
                Button(String(localized: "Copy Path")) { FileActions.copyPath(path) }
            }
        }
    }
}
