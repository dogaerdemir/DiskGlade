//
//  PathTools.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 20.10.2026.
//

import Darwin
import Foundation

enum PathTools {
    static func hasSafeParents(_ path: String) -> Bool {
        guard path.hasPrefix("/"), !path.contains("\0"), !path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." }) else { return false }
        let parent = (path as NSString).deletingLastPathComponent
        let resolved = URL(fileURLWithPath: parent).resolvingSymlinksInPath().path
        return parent == resolved || (parent.hasPrefix("/var/folders/") && resolved == "/private" + parent)
    }

    static func identity(_ path: String) -> InodeKey? {
        var info = stat()
        guard lstat(path, &info) == 0, [S_IFDIR, S_IFREG].contains(info.st_mode & S_IFMT) else { return nil }
        return InodeKey(device: info.st_dev, inode: info.st_ino)
    }

    static func exists(_ path: String) -> Bool {
        var info = stat()
        return lstat(path, &info) == 0
    }

    static func isSymbolicLink(_ path: String) -> Bool {
        var info = stat()
        return lstat(path, &info) == 0 && (info.st_mode & mode_t(S_IFMT)) == mode_t(S_IFLNK)
    }

    static func isDirectory(_ path: String) -> Bool {
        var info = stat()
        return lstat(path, &info) == 0 && (info.st_mode & mode_t(S_IFMT)) == mode_t(S_IFDIR)
    }

    static func size(_ path: String) -> Int64 {
        guard exists(path), !isSymbolicLink(path) else { return 0 }
        return DirectorySizer.size(of: path)
    }

    static func sizes(of paths: [String]) -> [String: Int64] {
        let unique = Array(Set(paths))
        var values = [Int64](repeating: 0, count: unique.count)
        values.withUnsafeMutableBufferPointer { buffer in
            let target = buffer
            DispatchQueue.concurrentPerform(iterations: unique.count) { index in
                target[index] = size(unique[index])
            }
        }
        return Dictionary(uniqueKeysWithValues: zip(unique, values))
    }

    static func needsAdmin(_ path: String) -> Bool {
        let parent = (path as NSString).deletingLastPathComponent
        if access(parent, W_OK) != 0 { return true }
        if isDirectory(path), access(path, W_OK) != 0 { return true }
        return false
    }

    static func entries(of directory: String) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: directory)) ?? [])
            .filter { $0 != ".DS_Store" && $0 != ".localized" }
            .sorted()
    }

    static func removingNested(_ paths: [String]) -> [String] {
        var result: [String] = []
        for path in Array(Set(paths)).sorted() where !result.contains(where: { path.hasPrefix($0 + "/") }) {
            result.append(path)
        }
        return result
    }

    static var darwinCacheDirectory: String? { darwinDirectory(_CS_DARWIN_USER_CACHE_DIR) }

    static var darwinTempDirectory: String? { darwinDirectory(_CS_DARWIN_USER_TEMP_DIR) }

    private static func darwinDirectory(_ name: Int32) -> String? {
        let length = confstr(name, nil, 0)
        guard length > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: length)
        guard confstr(name, &buffer, length) > 0 else { return nil }
        let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        let path = String(decoding: bytes, as: UTF8.self)
        return path.hasSuffix("/") ? String(path.dropLast()) : path
    }
}

enum AdminMover {
    private static let finderScript = [
        "on run argv",
        "set targets to {}",
        "repeat with itemPath in argv",
        "set end of targets to (POSIX file (contents of itemPath)) as alias",
        "end repeat",
        "tell application \"Finder\" to delete targets",
        "end run"
    ]

    static func moveWithFinder(_ paths: [String]) -> Bool {
        guard !paths.isEmpty else { return false }
        let result = Shell.run("/usr/bin/osascript", finderScript.flatMap { ["-e", $0] } + paths, timeout: 1800)
        return result.output.contains("-128")
    }
}
