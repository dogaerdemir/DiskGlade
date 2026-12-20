//
//  ContentView.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI

struct ContentView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 236, ideal: 256, max: 300)
        } detail: {
            ZStack {
                AuroraBackground()
                detail
                    .transition(.opacity)
                    .id(store.selection)
            }
            .animation(.easeOut(duration: 0.18), value: store.selection)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button {
                        store.setScanRoot(NSHomeDirectory())
                    } label: {
                        Label(String(localized: "Home"), systemImage: "house")
                    }
                    Button {
                        store.setScanRoot("/Applications")
                    } label: {
                        Label(String(localized: "Applications Folder"), systemImage: "square.grid.2x2")
                    }
                    Divider()
                    Button {
                        store.chooseScanRoot()
                    } label: {
                        Label(String(localized: "Choose Folder…"), systemImage: "folder.badge.plus")
                    }
                } label: {
                    Label(store.scanRootDisplay, systemImage: "folder")
                        .labelStyle(.titleAndIcon)
                }
                .disabled(store.isScanning)
                .help(String(localized: "Change scan location"))
            }
            ToolbarItem(placement: .primaryAction) {
                Button {
                    store.toggleScan()
                } label: {
                    Label(store.isScanning ? String(localized: "Stop") : String(localized: "Scan"), systemImage: store.isScanning ? "stop.fill" : "sparkles")
                        .labelStyle(.titleAndIcon)
                }
                .buttonStyle(.glassProminent)
                .tint(store.isScanning ? Theme.pink : Theme.violet)
                .help(store.isScanning ? String(localized: "Stop scan") : String(localized: "Scan selected folder"))
            }
        }
        .toolbar(removing: .title)
        .alert(
            store.alert?.title ?? "",
            isPresented: Binding(
                get: { store.alert != nil },
                set: { if !$0 { store.alert = nil } }
            ),
            presenting: store.alert
        ) { _ in
            Button(String(localized: "OK"), role: .cancel) {}
        } message: { alert in
            Text(alert.message)
        }
        .sheet(item: Binding(
            get: { store.removalRequest },
            set: { store.removalRequest = $0 }
        ), onDismiss: { store.finishReview() }) { request in
            RemovalFlowView(request: request)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.refreshPermissions()
            store.refreshDisk()
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch store.selection ?? .dashboard {
        case .dashboard: DashboardView()
        case .spaceLens: SpaceLensView()
        case .categories: CategoriesView()
        case .largeFiles: LargeFilesView()
        case .duplicates: DuplicatesView()
        case .junk: JunkView()
        case .apps: ApplicationsView()
        }
    }
}
