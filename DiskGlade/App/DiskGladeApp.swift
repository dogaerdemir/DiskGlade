//
//  DiskGladeApp.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI
import AppKit

@MainActor
final class DiskGladeAppDelegate: NSObject, NSApplicationDelegate {
    weak var store: AppStore?

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        store?.isRemoving == true ? .terminateCancel : .terminateNow
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct DiskGladeApp: App {
    @NSApplicationDelegateAdaptor(DiskGladeAppDelegate.self) private var appDelegate
    @State private var store = AppStore()

#if DISKGLADE_SPARKLE
    @StateObject private var updates = UpdateController()
#endif

    var body: some Scene {
        Window("DiskGlade", id: "main") {
            ContentView()
                .environment(store)
                .environment(\.locale, Fmt.locale)
                .onAppear { appDelegate.store = store }
                .frame(minWidth: 1060, minHeight: 700)
        }
        .defaultSize(width: 1320, height: 860)
        .windowResizability(.contentMinSize)
        .commands {
#if DISKGLADE_SPARKLE
            CommandGroup(after: .appInfo) {
                Button(String(localized: "Check for Updates…")) { updates.check() }
                    .disabled(!updates.canCheck || store.removalRequest != nil)
                Toggle(String(localized: "Check for Updates Automatically"), isOn: $updates.checks)
                Toggle(String(localized: "Install Updates Automatically"), isOn: $updates.downloads)
                    .disabled(!updates.checks)
            }
#endif
            CommandGroup(replacing: .newItem) {
                Button(String(localized: "Start Scan")) { store.startScan() }
                    .keyboardShortcut("r", modifiers: .command)
                    .disabled(store.isScanning || store.removalRequest != nil)
                Button(String(localized: "Stop Scan")) { store.cancelScan() }
                    .keyboardShortcut(".", modifiers: .command)
                    .disabled(!store.isScanning)
                Divider()
                Button(String(localized: "Choose Folder…")) { store.chooseScanRoot() }
                    .keyboardShortcut("o", modifiers: .command)
                    .disabled(store.isScanning || store.removalRequest != nil)
            }
            CommandMenu(String(localized: "Go")) {
                ForEach(Array(SidebarItem.allCases.enumerated()), id: \.element) { index, item in
                    Button(item.title) { store.selection = item }
                        .disabled(store.removalRequest != nil)
                        .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                }
            }
            SidebarCommands()
        }

        Window("Full Disk Access", id: FullDiskAccessGuide.windowID) {
            FullDiskAccessGuide()
                .environment(store)
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
        .defaultPosition(.center)
        .restorationBehavior(.disabled)
    }
}
