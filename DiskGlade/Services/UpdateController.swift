//
//  UpdateController.swift
//  DiskGlade
//
//  Created by Doğa Erdemir
//

#if DISKGLADE_SPARKLE
import Combine
import Sparkle

@MainActor
final class UpdateController: ObservableObject {
    private let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    @Published private(set) var canCheck = false
    @Published var checks: Bool {
        didSet {
            if checks != controller.updater.automaticallyChecksForUpdates {
                controller.updater.automaticallyChecksForUpdates = checks
            }
        }
    }
    @Published var downloads: Bool {
        didSet {
            if downloads != controller.updater.automaticallyDownloadsUpdates {
                controller.updater.automaticallyDownloadsUpdates = downloads
            }
        }
    }

    init() {
        let updater = controller.updater
        checks = updater.automaticallyChecksForUpdates
        downloads = updater.automaticallyDownloadsUpdates
        updater.publisher(for: \.canCheckForUpdates).assign(to: &$canCheck)
        updater.publisher(for: \.automaticallyChecksForUpdates).removeDuplicates().assign(to: &$checks)
        updater.publisher(for: \.automaticallyDownloadsUpdates).removeDuplicates().assign(to: &$downloads)
    }

    func check() {
        controller.checkForUpdates(nil)
    }
}
#endif
