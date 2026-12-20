//
//  FileItem.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import Foundation

struct FileItem: Identifiable, Hashable, Sendable {
    let path: String
    let name: String
    let size: Int64
    let byteCount: Int64
    let modified: Date
    let category: FileCategory
    let isPackage: Bool
    let inode: UInt64
    let device: Int32

    var id: String { path }

    var removalCandidate: RemovalCandidate {
        RemovalCandidate(path: path, size: size, identity: InodeKey(device: device, inode: inode))
    }

    var directory: String { (path as NSString).deletingLastPathComponent }

    var displayDirectory: String { (directory as NSString).abbreviatingWithTildeInPath }

    var categoryTitle: String { category.title }

    var isInLibrary: Bool { path.contains("/Library/") || path.hasPrefix("/System/") || path.hasPrefix("/private/") || path.hasPrefix("/usr/") }
}
