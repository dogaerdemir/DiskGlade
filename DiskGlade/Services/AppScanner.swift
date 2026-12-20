//
//  AppScanner.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import CoreServices
import Foundation

struct AppInfo: Identifiable, Hashable, Sendable {
    let path: String
    let name: String
    let bundleID: String?
    let version: String?
    let size: Int64
    let lastUsed: Date?
    let isAppStore: Bool

    var id: String { path }

    var isUnused: Bool {
        guard let lastUsed else { return false }
        return lastUsed < Date().addingTimeInterval(-180 * 24 * 3600)
    }
}

enum AppScanner {
    static func scan() -> [AppInfo] {
        let fm = FileManager.default
        let roots = ["/Applications", NSHomeDirectory() + "/Applications"]
        var paths: [String] = []
        for root in roots {
            guard let names = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for name in names where !name.hasPrefix(".") {
                let path = root + "/" + name
                if name.hasSuffix(".app") {
                    paths.append(path)
                    continue
                }
                guard !PathTools.isSymbolicLink(path) else { continue }
                var isDirectory: ObjCBool = false
                guard fm.fileExists(atPath: path, isDirectory: &isDirectory), isDirectory.boolValue,
                      let inner = try? fm.contentsOfDirectory(atPath: path) else { continue }
                for innerName in inner where innerName.hasSuffix(".app") {
                    paths.append(path + "/" + innerName)
                }
            }
        }

        var infos = [AppInfo?](repeating: nil, count: paths.count)
        infos.withUnsafeMutableBufferPointer { buffer in
            let target = buffer
            DispatchQueue.concurrentPerform(iterations: paths.count) { index in
                target[index] = makeInfo(path: paths[index])
            }
        }
        return infos.compactMap { $0 }.sorted { $0.size > $1.size }
    }

    private static func makeInfo(path: String) -> AppInfo? {
        guard PathTools.isDirectory(path) else { return nil }
        let info = Bundle(path: path)?.infoDictionary
        let name = ((path as NSString).lastPathComponent as NSString).deletingPathExtension
        let size = DirectorySizer.size(of: path)
        guard size > 0 else { return nil }
        return AppInfo(
            path: path,
            name: name,
            bundleID: info?["CFBundleIdentifier"] as? String,
            version: info?["CFBundleShortVersionString"] as? String,
            size: size,
            lastUsed: lastUsedDate(path: path),
            isAppStore: FileManager.default.fileExists(atPath: path + "/Contents/_MASReceipt")
        )
    }

    private static func lastUsedDate(path: String) -> Date? {
        guard let item = MDItemCreate(kCFAllocatorDefault, path as CFString) else { return nil }
        return MDItemCopyAttribute(item, kMDItemLastUsedDate) as? Date
    }
}
