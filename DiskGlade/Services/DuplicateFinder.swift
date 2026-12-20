//
//  DuplicateFinder.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import Foundation
import CryptoKit
import Darwin

struct DuplicateGroup: Identifiable, Sendable {
    let id: String
    let byteCount: Int64
    var files: [FileItem]

    var wasted: Int64 { files.dropFirst().reduce(0) { $0 + $1.size } }

    var suggestedRemovals: [String] { files.dropFirst().map(\.path) }
}

enum DuplicateFinder {
    static func find(in candidates: [FileItem], progress: ProgressBox, cancel: CancelFlag) -> [DuplicateGroup] {
        var bySize: [Int64: [FileItem]] = [:]
        for item in candidates where !item.isPackage && item.byteCount >= TreeWalker.keepThreshold {
            bySize[item.byteCount, default: []].append(item)
        }
        let sizeGroups = bySize.values
            .map(uniqueInodes)
            .filter { $0.count > 1 }
            .sorted { $0[0].byteCount > $1[0].byteCount }

        var groups: [DuplicateGroup] = []
        for (index, group) in sizeGroups.enumerated() {
            if cancel.isCancelled { return [] }
            var bySample: [Data: [FileItem]] = [:]
            for item in group {
                if cancel.isCancelled { return [] }
                if let key = sampleHash(of: item) { bySample[key, default: []].append(item) }
            }
            for candidates in bySample.values where candidates.count > 1 {
                var byDigest: [Data: [FileItem]] = [:]
                for item in candidates {
                    if cancel.isCancelled { return [] }
                    if let key = fullHash(of: item, cancel: cancel) { byDigest[key, default: []].append(item) }
                }
                for (digest, matches) in byDigest where matches.count > 1 {
                    groups.append(DuplicateGroup(
                        id: digest.map { String(format: "%02x", $0) }.joined(),
                        byteCount: matches[0].byteCount,
                        files: matches.sorted { $0.modified == $1.modified ? $0.path < $1.path : $0.modified < $1.modified }
                    ))
                }
            }
            progress.set(Double(index + 1) / Double(sizeGroups.count))
        }
        progress.set(1)
        return groups.sorted { $0.wasted > $1.wasted }
    }

    private static func uniqueInodes(_ items: [FileItem]) -> [FileItem] {
        var seen = Set<InodeKey>()
        return items.filter { $0.inode == 0 || seen.insert(InodeKey(device: $0.device, inode: $0.inode)).inserted }
    }

    private static func sampleHash(of item: FileItem) -> Data? {
        guard let handle = openFile(item) else { return nil }
        defer { try? handle.close() }
        let chunk: Int64 = 65_536
        let offsets = [0, max(0, item.byteCount / 2 - chunk / 2), max(0, item.byteCount - chunk)]
        var hasher = SHA256()
        do {
            for offset in offsets {
                try handle.seek(toOffset: UInt64(offset))
                guard let data = try handle.read(upToCount: Int(chunk)), data.count == Int(chunk) else { return nil }
                hasher.update(data: data)
            }
        } catch {
            return nil
        }
        return Data(hasher.finalize())
    }

    private static func openFile(_ item: FileItem) -> FileHandle? {
        let fd = open(item.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0 else { return nil }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        guard matches(handle, item) else { return nil }
        return handle
    }

    private static func matches(_ handle: FileHandle, _ item: FileItem) -> Bool {
        var info = stat()
        return fstat(handle.fileDescriptor, &info) == 0 &&
            info.st_mode & S_IFMT == S_IFREG && info.st_flags & 0x4000_0000 == 0 &&
            info.st_ino == item.inode && info.st_dev == item.device && info.st_nlink == 1 &&
            info.st_size == item.byteCount && TreeWalker.date(info.st_mtimespec) == item.modified
    }

    static func stillMatches(_ item: FileItem, digest: String) -> Bool {
        guard let hash = fullHash(of: item, cancel: CancelFlag()) else { return false }
        return hash.map { String(format: "%02x", $0) }.joined() == digest
    }

    private static func fullHash(of item: FileItem, cancel: CancelFlag) -> Data? {
        guard let handle = openFile(item) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        var remaining = item.byteCount
        do {
            while remaining > 0 {
                if cancel.isCancelled { return nil }
                let count = Int(min(remaining, 4 << 20))
                guard let data = try autoreleasepool(invoking: { try handle.read(upToCount: count) }), !data.isEmpty else { return nil }
                remaining -= Int64(data.count)
                hasher.update(data: data)
            }
        } catch {
            return nil
        }
        guard matches(handle, item) else { return nil }
        return Data(hasher.finalize())
    }
}
