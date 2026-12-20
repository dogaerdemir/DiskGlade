//
//  TreeWalker.swift
//  DiskGlade
//
//  Created by Doğa Erdemir
//

import Darwin
import Foundation

final class TreeWalker {
    static let keepThreshold: Int64 = 1_000_000

    private enum Flag {
        static let categoryMask = 0xFF
        static let insidePackage = 1 << 9
        static let payloadMask = 0xFFFF
        static let marker = 0xF7A3
    }

    private static let datalessFlag: UInt32 = 0x4000_0000

    private let counter: ScanCounter
    private let baseNumber: Int
    private let holder = FileNode(name: "", kind: .directory, parent: nil)
    private var categorySizes = [Int64](repeating: 0, count: FileCategory.slotCount)
    private var categoryCounts = [Int](repeating: 0, count: FileCategory.slotCount)
    private var files: [FileItem] = []
    private var restrictedCount = 0
    private var pendingFiles = 0
    private var pendingBytes: Int64 = 0
    private var ticks = 0
    private var rootPath = ""
    private var rootName = ""

    init(counter: ScanCounter, baseNumber: Int) {
        self.counter = counter
        self.baseNumber = baseNumber
    }

    static func baseNumber(for path: String) -> Int {
        var number = 0
        for component in path.split(separator: "/") {
            let name = String(component)
            let ext = (name as NSString).pathExtension.lowercased()
            if let category = FileCategory.packageCategory(forExtension: ext) {
                number = category.rawValue
            } else if let category = FileCategory.directoryOverride(forName: name) {
                number = category.rawValue
            }
        }
        return number
    }

    static func date(_ spec: timespec) -> Date {
        Date(timeIntervalSince1970: TimeInterval(spec.tv_sec) + TimeInterval(spec.tv_nsec) / 1_000_000_000)
    }

    func walk(path: String) -> WalkOutput {
        rootPath = path
        rootName = (path as NSString).lastPathComponent
        var argv: [UnsafeMutablePointer<CChar>?] = [strdup(path), nil]
        defer { free(argv[0]) }
        if let stream = fts_open(&argv, FTS_PHYSICAL | FTS_NOCHDIR | FTS_XDEV, nil) {
            while let entry = fts_read(stream) {
                switch Int32(entry.pointee.fts_info) {
                case FTS_D:
                    enterDirectory(entry, stream: stream)
                case FTS_DP:
                    leaveDirectory(entry, unreadable: false)
                case FTS_DNR:
                    leaveDirectory(entry, unreadable: true)
                case FTS_F:
                    visitFile(entry)
                case FTS_ERR, FTS_NS, FTS_DC:
                    restrictedCount += 1
                default:
                    break
                }
                ticks &+= 1
                if ticks & 2047 == 0 {
                    flush(path: String(cString: entry.pointee.fts_path))
                    if counter.isCancelled { break }
                }
            }
            fts_close(stream)
        } else {
            restrictedCount += 1
        }
        flush(path: "")
        return WalkOutput(
            holder: holder,
            categorySizes: categorySizes,
            categoryCounts: categoryCounts,
            files: files,
            restrictedCount: restrictedCount
        )
    }

    private func flush(path: String) {
        counter.add(files: pendingFiles, bytes: pendingBytes, path: path)
        pendingFiles = 0
        pendingBytes = 0
    }

    @inline(__always)
    private func marked(_ number: Int) -> Int {
        (number & Flag.payloadMask) | (Flag.marker << 16)
    }

    @inline(__always)
    private func isMarked(_ number: Int) -> Bool {
        (number >> 16) & 0xFFFF == Flag.marker
    }

    @inline(__always)
    private func parent(of entry: UnsafeMutablePointer<FTSENT>) -> (node: FileNode, number: Int) {
        if entry.pointee.fts_level == 0 { return (holder, baseNumber) }
        guard let parentEntry = entry.pointee.fts_parent, let raw = parentEntry.pointee.fts_pointer else {
            return (holder, baseNumber)
        }
        return (Unmanaged<FileNode>.fromOpaque(raw).takeUnretainedValue(), parentEntry.pointee.fts_number & Flag.payloadMask)
    }

    @inline(__always)
    private func nameBytes(_ entry: UnsafeMutablePointer<FTSENT>) -> UnsafeBufferPointer<UInt8> {
        let length = Int(entry.pointee.fts_namelen)
        let pathLength = Int(entry.pointee.fts_pathlen)
        let base = UnsafeRawPointer(entry.pointee.fts_path!).assumingMemoryBound(to: UInt8.self)
        return UnsafeBufferPointer(start: base + (pathLength - length), count: length)
    }

    private func name(of entry: UnsafeMutablePointer<FTSENT>) -> String {
        if entry.pointee.fts_level == 0 { return rootName }
        return String(decoding: nameBytes(entry), as: UTF8.self)
    }

    private func entryPath(_ entry: UnsafeMutablePointer<FTSENT>) -> String {
        if entry.pointee.fts_level == 0 { return rootPath }
        return String(cString: entry.pointee.fts_path)
    }

    private func extensionKey(_ entry: UnsafeMutablePointer<FTSENT>) -> String? {
        if entry.pointee.fts_level == 0 {
            let ext = (rootName as NSString).pathExtension.lowercased()
            return ext.isEmpty ? nil : ext
        }
        let bytes = nameBytes(entry)
        let count = bytes.count
        guard count > 2 else { return nil }
        let lowerBound = max(1, count - 16)
        var index = count - 1
        while index >= lowerBound {
            if bytes[index] == 0x2E {
                let length = count - index - 1
                guard length > 0 else { return nil }
                let start = index + 1
                return withUnsafeTemporaryAllocation(of: UInt8.self, capacity: length) { buffer in
                    for offset in 0..<length {
                        var byte = bytes[start + offset]
                        if byte >= 0x41 && byte <= 0x5A { byte += 32 }
                        buffer[offset] = byte
                    }
                    return String(decoding: UnsafeBufferPointer(buffer), as: UTF8.self)
                }
            }
            index -= 1
        }
        return nil
    }

    private func enterDirectory(_ entry: UnsafeMutablePointer<FTSENT>, stream: UnsafeMutablePointer<FTS>) {
        let (parentNode, parentNumber) = parent(of: entry)
        let st = entry.pointee.fts_statp.pointee
        let blocks = Int64(st.st_blocks) * 512
        let isDataless = st.st_flags & Self.datalessFlag != 0

        if parentNumber & Flag.insidePackage != 0 || isDataless {
            if isDataless { fts_set(stream, entry, FTS_SKIP) }
            parentNode.size += blocks
            entry.pointee.fts_pointer = UnsafeMutableRawPointer(Unmanaged.passUnretained(parentNode).toOpaque())
            entry.pointee.fts_number = parentNumber & Flag.payloadMask
            return
        }

        let nodeName = name(of: entry)
        var number = parentNumber & Flag.categoryMask
        var kind = FileNode.Kind.directory
        if let ext = extensionKey(entry), let packageCategory = FileCategory.packageCategory(forExtension: ext) {
            kind = .package
            number = packageCategory.rawValue | Flag.insidePackage
        } else if let override = FileCategory.directoryOverride(forName: nodeName) {
            number = override.rawValue
        }

        let node = FileNode(name: nodeName, kind: kind, parent: parentNode)
        node.identity = InodeKey(device: st.st_dev, inode: st.st_ino)
        node.size = blocks
        node.modified = Self.date(st.st_mtimespec)
        if kind == .package {
            node.category = FileCategory(rawValue: number & Flag.categoryMask)
        }
        parentNode.children.append(node)
        entry.pointee.fts_pointer = UnsafeMutableRawPointer(Unmanaged.passUnretained(node).toOpaque())
        entry.pointee.fts_number = marked(number)
    }

    private func leaveDirectory(_ entry: UnsafeMutablePointer<FTSENT>, unreadable: Bool) {
        let number = entry.pointee.fts_number
        guard isMarked(number), let raw = entry.pointee.fts_pointer else { return }
        entry.pointee.fts_number = number & Flag.payloadMask
        let node = Unmanaged<FileNode>.fromOpaque(raw).takeUnretainedValue()
        if unreadable {
            node.isRestricted = true
            restrictedCount += 1
        }
        let parentNode = parent(of: entry).node
        parentNode.size += node.size
        parentNode.fileCount += node.fileCount
        if node.kind == .package, node.size >= Self.keepThreshold {
            files.append(FileItem(
                path: entryPath(entry),
                name: node.name,
                size: node.size,
                byteCount: node.size,
                modified: node.modified ?? .distantPast,
                category: node.category ?? .other,
                isPackage: true,
                inode: entry.pointee.fts_statp.pointee.st_ino, device: entry.pointee.fts_statp.pointee.st_dev
            ))
        }
    }

    private func visitFile(_ entry: UnsafeMutablePointer<FTSENT>) {
        let st = entry.pointee.fts_statp.pointee
        if st.st_nlink > 1, !counter.registerHardLink(device: st.st_dev, inode: st.st_ino) { return }
        let blocks = Int64(st.st_blocks) * 512
        let (parentNode, parentNumber) = parent(of: entry)
        parentNode.size += blocks
        parentNode.fileCount += 1

        let override = parentNumber & Flag.categoryMask
        let category: FileCategory
        if override != 0, let forced = FileCategory(rawValue: override) {
            category = forced
        } else if let ext = extensionKey(entry), let matched = FileCategory.category(forExtension: ext) {
            category = matched
        } else {
            category = .other
        }
        categorySizes[category.rawValue] += blocks
        categoryCounts[category.rawValue] += 1
        pendingFiles += 1
        pendingBytes += blocks

        guard parentNumber & Flag.insidePackage == 0 else { return }
        if blocks >= Self.keepThreshold, st.st_flags & Self.datalessFlag == 0 {
            let fileName = name(of: entry)
            let modified = Self.date(st.st_mtimespec)
            let leaf = FileNode(name: fileName, kind: .file, parent: parentNode)
            leaf.identity = InodeKey(device: st.st_dev, inode: st.st_ino)
            leaf.size = blocks
            leaf.fileCount = 1
            leaf.category = category
            leaf.modified = modified
            parentNode.children.append(leaf)
            files.append(FileItem(
                path: entryPath(entry),
                name: fileName,
                size: blocks,
                byteCount: Int64(st.st_size),
                modified: modified,
                category: category,
                isPackage: false,
                inode: st.st_ino, device: st.st_dev
            ))
        } else {
            parentNode.smallFileSize += blocks
            parentNode.smallFileCount += 1
        }
    }
}
