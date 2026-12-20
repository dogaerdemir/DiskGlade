//
//  FullDiskAccessGuide.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import Combine
import SwiftUI

struct FullDiskAccessGuide: View {
    static let windowID = "full-disk-access"

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private let ticker = Timer.publish(every: 1.5, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack(spacing: 14) {
                IconBadge(symbol: "lock.shield.fill", tint: Theme.yellow, size: 52)
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(localized: "Full Disk Access"))
                        .font(.title2.weight(.bold))
                    Text(String(localized: "Optional access lets DiskGlade scan protected locations such as Mail, Safari and the Trash."))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(alignment: .leading, spacing: 16) {
                GuideStep(
                    number: 1,
                    title: String(localized: "Open System Settings"),
                    detail: String(localized: "Open Full Disk Access in Privacy & Security.")
                ) {
                    Button(String(localized: "Open Settings")) { Permissions.openFullDiskAccessSettings() }
                        .buttonStyle(.glass)
                }
                GuideStep(
                    number: 2,
                    title: String(localized: "Add DiskGlade to the list"),
                    detail: String(localized: "If DiskGlade is missing, select it with the + button or drag it from Finder.")
                ) {
                    Button(String(localized: "Show in Finder")) { Permissions.revealInstalledApp() }
                        .buttonStyle(.glass)
                }
                GuideStep(
                    number: 3,
                    title: String(localized: "Enable access"),
                    detail: String(localized: "Choose “Quit & Reopen” if macOS asks you to restart DiskGlade.")
                ) {
                    EmptyView()
                }
            }
            Divider().overlay(.white.opacity(0.08))
            HStack {
                Label(
                    store.hasFullDiskAccess ? String(localized: "Access detected") : String(localized: "Access not detected"),
                    systemImage: store.hasFullDiskAccess ? "checkmark.circle.fill" : "hourglass"
                )
                .font(.callout.weight(.semibold))
                .foregroundStyle(store.hasFullDiskAccess ? Theme.mint : .secondary)
                .contentTransition(.symbolEffect(.replace))
                Spacer()
                Button(store.hasFullDiskAccess ? String(localized: "Done") : String(localized: "Close")) { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(26)
        .frame(width: 540)
        .environment(\.locale, Fmt.locale)
        .onAppear { store.refreshPermissions() }
        .onReceive(ticker) { _ in store.refreshPermissions() }
    }
}

private struct GuideStep<Accessory: View>: View {
    let number: Int
    let title: String
    let detail: String
    @ViewBuilder var accessory: Accessory

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Text("\(number)")
                .font(.system(.callout, design: .rounded).weight(.bold))
                .frame(width: 28, height: 28)
                .background(Theme.accentGradient, in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                Text(detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            accessory
        }
    }
}
