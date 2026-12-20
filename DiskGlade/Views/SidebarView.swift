//
//  SidebarView.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI

struct SidebarView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        @Bindable var store = store
        List(selection: $store.selection) {
            Section(String(localized: "General")) {
                row(.dashboard)
            }
            Section(String(localized: "Explore")) {
                row(.spaceLens)
                row(.categories)
                row(.largeFiles)
                row(.duplicates)
            }
            Section(String(localized: "Clean Up")) {
                row(.junk)
                row(.apps)
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .top, spacing: 0) {
            BrandHeader()
                .padding(.horizontal, 18)
                .padding(.top, 4)
                .padding(.bottom, 10)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            SidebarFooter()
                .padding(12)
        }
    }

    private func row(_ item: SidebarItem) -> some View {
        HStack(spacing: 10) {
            IconBadge(symbol: item.symbol, tint: item.tint, size: 24)
            Text(item.title)
                .lineLimit(1)
            Spacer(minLength: 4)
            if store.isBusy(item) {
                ProgressView()
                    .controlSize(.mini)
            } else if let badge = store.badge(for: item) {
                Text(badge)
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
        .tag(item)
    }
}

private struct BrandHeader: View {
    var body: some View {
        HStack(spacing: 10) {
            FileIcon(image: NSApp.applicationIconImage, size: 38)
            Text("DiskGlade")
                .font(.system(.title3, design: .rounded).weight(.bold))
            Spacer()
        }
    }
}

private struct SidebarFooter: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let disk = store.disk
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "internaldrive.fill")
                    .foregroundStyle(Theme.cyan)
                Text(disk.name)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Spacer()
                Text(Fmt.percent(disk.usedFraction))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            SizeBar(fraction: disk.usedFraction, tint: disk.usedFraction > 0.85 ? Theme.pink : Theme.cyan, height: 5)
            Text(String(localized: "\(Fmt.bytes(disk.free)) free · \(Fmt.bytes(disk.total)) total"))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            if !store.hasFullDiskAccess {
                Button {
                    openWindow(id: FullDiskAccessGuide.windowID)
                } label: {
                    Label(String(localized: "Manage Full Disk Access"), systemImage: "lock.shield.fill")
                        .font(.caption.weight(.medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                .padding(.top, 2)
                .help(String(localized: "Manage access to protected folders in System Settings"))
            }
        }
        .padding(12)
        .background(Theme.track, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.white.opacity(0.07)))
    }
}
