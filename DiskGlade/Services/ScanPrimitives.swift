//
//  ScanPrimitives.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import Darwin
import Foundation

struct InodeKey: Hashable, Sendable {
    let device: Int32
    let inode: UInt64
}

final class ScanCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var files = 0
    private var bytes: Int64 = 0
    private var currentPath = ""
    private var cancelled = false
    private var hardLinks = Set<InodeKey>()

    func add(files: Int, bytes: Int64, path: String) {
        lock.withLock {
            self.files += files
            self.bytes += bytes
            if !path.isEmpty { currentPath = path }
        }
    }

    func snapshot() -> (files: Int, bytes: Int64, path: String) {
        lock.withLock { (files, bytes, currentPath) }
    }

    func cancel() {
        lock.withLock { cancelled = true }
    }

    var isCancelled: Bool {
        lock.withLock { cancelled }
    }

    func registerHardLink(device: Int32, inode: UInt64) -> Bool {
        lock.withLock { hardLinks.insert(InodeKey(device: device, inode: inode)).inserted }
    }
}

final class CancelFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false

    func cancel() { lock.withLock { value = true } }

    var isCancelled: Bool { lock.withLock { value } }
}

final class ProgressBox: @unchecked Sendable {
    private let lock = NSLock()
    private var current = 0.0

    func set(_ newValue: Double) { lock.withLock { current = newValue } }

    var value: Double { lock.withLock { current } }
}

enum IOPolicy {
    static func disableDatalessMaterialization() {
        _ = setiopolicy_np(IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES, IOPOL_SCOPE_PROCESS, IOPOL_MATERIALIZE_DATALESS_FILES_OFF)
    }
}

enum DirectorySizer {
    private static let datalessFlag: UInt32 = 0x4000_0000

    static func size(of path: String) -> Int64 {
        var argv: [UnsafeMutablePointer<CChar>?] = [strdup(path), nil]
        defer { free(argv[0]) }
        guard let stream = fts_open(&argv, FTS_PHYSICAL | FTS_NOCHDIR | FTS_XDEV, nil) else { return 0 }
        defer { fts_close(stream) }
        var total: Int64 = 0
        var seen = Set<UInt64>()
        while let entry = fts_read(stream) {
            switch Int32(entry.pointee.fts_info) {
            case FTS_D:
                let st = entry.pointee.fts_statp.pointee
                if st.st_flags & datalessFlag != 0 { fts_set(stream, entry, FTS_SKIP) }
                total += Int64(st.st_blocks) * 512
            case FTS_F, FTS_SL, FTS_SLNONE, FTS_DEFAULT:
                let st = entry.pointee.fts_statp.pointee
                if st.st_nlink > 1, !seen.insert(st.st_ino).inserted { continue }
                total += Int64(st.st_blocks) * 512
            default:
                break
            }
        }
        return total
    }
}
