//
//  RemovalPlanner.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 20.10.2026.
//

import Foundation

enum RemovalPlanner {
    static func plan(for source: RemovalSource) -> RemovalPlan {
        IOPolicy.disableDatalessMaterialization()
        switch source {
        case .files(let candidates):
            return filesPlan(candidates)
        case .duplicates(let groups, let selected):
            return duplicatesPlan(groups, selected: selected)
        case .junk(let groups):
            return junkPlan(groups)
        case .app(let app):
            return app.bundleID == XcodeSupport.bundleID ? AppCleanupPlanner.xcodePlan(for: app) : AppCleanupPlanner.plan(for: app)
        }
    }

    private static func filesPlan(_ candidates: [RemovalCandidate]) -> RemovalPlan {
        let byPath = Dictionary(candidates.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
        let items = PathTools.removingNested(candidates.map(\.path))
            .compactMap { path -> RemovalItem? in
                guard let candidate = byPath[path] else { return nil }
                var item = RemovalItem.file(path, size: candidate.size)
                item.identity = candidate.identity
                return item
            }
            .sorted { $0.size > $1.size }
        var plan = RemovalPlan()
        plan.kind = .files
        plan.groups = [RemovalGroup(
            id: "files",
            title: items.count == 1 ? String(localized: "Selected item") : String(localized: "Selected items"),
            symbol: "doc.fill",
            tint: Theme.pink,
            items: items
        )]
        return plan
    }

    private static func duplicatesPlan(_ groups: [DuplicateGroup], selected: Set<String>) -> RemovalPlan {
        var plan = RemovalPlan()
        plan.kind = .duplicates
        plan.duplicateGroups = groups
        plan.groups = groups.compactMap { group in
            let chosen = group.files.filter { selected.contains($0.path) }
            guard !chosen.isEmpty, chosen.count < group.files.count else { return nil }
            return RemovalGroup(
                id: group.id,
                title: group.files[0].name,
                symbol: "doc.on.doc.fill",
                tint: Theme.mint,
                items: chosen.map { item in
                    RemovalItem.file(item.path, size: item.size, title: Fmt.path(item.path), detail: String(localized: "Modified \(Fmt.date(item.modified))"))
                },
                note: group.files.first(where: { !selected.contains($0.path) }).map { String(localized: "Kept copy — \(Fmt.path($0.path))") }
            )
        }
        return plan
    }

    private static func junkPlan(_ groups: [JunkGroup]) -> RemovalPlan {
        var plan = RemovalPlan()
        plan.kind = .junk
        plan.groups = groups.compactMap { group in
            guard group.isAccessible else { return nil }
            let selected = group.items.filter(\.isSelected)
            guard !selected.isEmpty else { return nil }
            let method: RemovalMethod = group.kind.deletesPermanently ? .delete : .trash
            return RemovalGroup(
                id: group.id,
                title: group.kind.title,
                symbol: group.kind.symbol,
                tint: group.kind.tint,
                items: selected.map { junk in
                    var item = RemovalItem.file(junk.path, size: junk.size, title: junk.displayName, method: method)
                    item.identity = junk.identity
                    return item
                },
                note: group.kind.deletesPermanently ? String(localized: "Files in the Trash are deleted permanently.") : nil
            )
        }
        return plan
    }
}
