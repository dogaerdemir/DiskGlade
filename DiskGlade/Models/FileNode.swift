//
//  FileNode.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import Foundation

final class FileNode: Identifiable, Hashable, @unchecked Sendable {
    enum Kind: Sendable {
        case directory
        case package
        case file
        case aggregate
    }

    let name: String
    let kind: Kind
    weak var parent: FileNode?
    var size: Int64 = 0
    var fileCount = 0
    var children: [FileNode] = []
    var smallFileSize: Int64 = 0
    var smallFileCount = 0
    var category: FileCategory?
    var modified: Date?
    var isRestricted = false
    var identity: InodeKey?

    init(name: String, kind: Kind, parent: FileNode?) {
        self.name = name
        self.kind = kind
        self.parent = parent
    }

    var id: ObjectIdentifier { ObjectIdentifier(self) }

    static func == (lhs: FileNode, rhs: FileNode) -> Bool { lhs === rhs }

    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }

    var path: String {
        guard let parent else { return name }
        if kind == .aggregate { return parent.path }
        let base = parent.path
        return base == "/" ? "/" + name : base + "/" + name
    }

    var displayName: String {
        guard parent == nil else { return name }
        if name == NSHomeDirectory() { return String(localized: "Home") }
        if name == "/" { return "Macintosh HD" }
        return (name as NSString).lastPathComponent
    }

    var canDrillDown: Bool {
        kind == .directory && children.contains { $0.kind != .aggregate }
    }

    var isRemovable: Bool {
        parent != nil && kind != .aggregate
    }

    var ancestry: [FileNode] {
        var chain: [FileNode] = []
        var current: FileNode? = self
        while let node = current {
            chain.append(node)
            current = node.parent
        }
        return chain.reversed()
    }

    func isDescendant(of other: FileNode) -> Bool {
        var current: FileNode? = self
        while let node = current {
            if node === other { return true }
            current = node.parent
        }
        return false
    }

    func finalizeTree() {
        var stack: [FileNode] = [self]
        while let node = stack.popLast() {
            if node.kind == .directory, node.smallFileSize > 0 {
                let aggregate = FileNode(name: String(localized: "\(Fmt.count(node.smallFileCount)) small files"), kind: .aggregate, parent: node)
                aggregate.size = node.smallFileSize
                aggregate.fileCount = node.smallFileCount
                node.children.append(aggregate)
            }
            node.children.sort { $0.size > $1.size }
            for child in node.children where child.kind == .directory {
                stack.append(child)
            }
        }
    }
}
