//
//  RemovalSafety.swift
//  DiskGlade
//
//  Created by Doğa Erdemir
//

import Foundation

enum RemovalSafety {
    private static let protectedPaths: Set<String> = {
        let home = NSHomeDirectory()
        let userPaths = ["", "/Library", "/Documents", "/Desktop", "/Downloads", "/Pictures", "/Movies", "/Music", "/.Trash", "/Applications", "/Library/Developer", "/Library/Containers", "/Library/Application Support"]
        return Set(userPaths.map { home + $0 } + ["/", "/Users", "/Applications", "/System", "/Library", "/Volumes", "/private", "/usr", "/bin", "/sbin", "/opt", "/Library/Developer"])
    }()

    static func canRemove(_ item: RemovalItem) -> Bool {
        guard let path = item.path, let identity = item.identity, !protectedPaths.contains(path),
              !path.hasPrefix("/System/"), !path.hasPrefix("/usr/"), !path.hasPrefix("/bin/"),
              !path.hasPrefix("/sbin/"), !path.hasPrefix("/private/etc/"),
              item.method == .delete || !path.hasPrefix(NSHomeDirectory() + "/.Trash/"),
              !path.hasPrefix(NSHomeDirectory() + "/Library/Keychains/"),
              path != NSHomeDirectory() + "/Library/Keychains",
              !path.hasPrefix("/Volumes/") || path.split(separator: "/").count > 2,
              !Bundle.main.bundlePath.hasPrefix(path + "/"), !path.hasPrefix(Bundle.main.bundlePath + "/"),
              path != Bundle.main.bundlePath, PathTools.hasSafeParents(path),
              PathTools.identity(path) == identity else { return false }
        if item.method == .delete {
            return (path as NSString).deletingLastPathComponent == NSHomeDirectory() + "/.Trash"
        }
        return item.method == .trash
    }

    static func validateDuplicates(_ plan: RemovalPlan) -> Bool {
        let selected = Set(plan.selectedItems.compactMap(\.path))
        var verified = Set<String>()
        for group in plan.duplicateGroups {
            let targets = group.files.filter { selected.contains($0.path) }
            guard !targets.isEmpty else { continue }
            let kept = group.files.filter { !selected.contains($0.path) }
            guard kept.contains(where: { DuplicateFinder.stillMatches($0, digest: group.id) }),
                  targets.allSatisfy({ DuplicateFinder.stillMatches($0, digest: group.id) }) else { return false }
            verified.formUnion(targets.map(\.path))
        }
        return selected == verified
    }
}
