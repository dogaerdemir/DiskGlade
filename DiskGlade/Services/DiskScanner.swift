//
//  DiskScanner.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import Foundation
import Darwin

enum DiskScanner {
    static func scan(rootPath: String, counter: ScanCounter) async -> ScanResult? {
        IOPolicy.disableDatalessMaterialization()
        let started = Date()
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: rootPath) else { return nil }
        let base = TreeWalker.baseNumber(for: rootPath)
        let prefix = rootPath == "/" ? "/" : rootPath + "/"
        let paths = names
            .sorted { ($0 == "Library" ? 0 : 1) < ($1 == "Library" ? 0 : 1) }
            .map { prefix + $0 }

        let collector = WalkCollector()
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = min(8, max(2, ProcessInfo.processInfo.activeProcessorCount))
        queue.qualityOfService = .userInitiated
        for path in paths {
            queue.addOperation {
                guard !counter.isCancelled else { return }
                let walker = TreeWalker(counter: counter, baseNumber: base)
                collector.append(walker.walk(path: path))
            }
        }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.addBarrierBlock { continuation.resume() }
        }
        if counter.isCancelled { return nil }

        let root = FileNode(name: rootPath, kind: .directory, parent: nil)
        var rootStat = stat()
        if lstat(rootPath, &rootStat) == 0 {
            root.size = Int64(rootStat.st_blocks) * 512
            root.modified = TreeWalker.date(rootStat.st_mtimespec)
        }
        var sizes = [Int64](repeating: 0, count: FileCategory.slotCount)
        var counts = [Int](repeating: 0, count: FileCategory.slotCount)
        var files: [FileItem] = []
        var restricted = 0

        for output in collector.outputs {
            for child in output.holder.children {
                child.parent = root
                root.children.append(child)
            }
            root.size += output.holder.size
            root.fileCount += output.holder.fileCount
            root.smallFileSize += output.holder.smallFileSize
            root.smallFileCount += output.holder.smallFileCount
            for index in 0..<FileCategory.slotCount {
                sizes[index] += output.categorySizes[index]
                counts[index] += output.categoryCounts[index]
            }
            files.append(contentsOf: output.files)
            restricted += output.restrictedCount
        }

        root.finalizeTree()
        files.sort { $0.size > $1.size }
        let stats = FileCategory.allCases
            .compactMap { category -> CategoryStat? in
                let size = sizes[category.rawValue]
                return size > 0 ? CategoryStat(category: category, size: size, count: counts[category.rawValue]) : nil
            }
            .sorted { $0.size > $1.size }

        return ScanResult(
            rootPath: rootPath,
            root: root,
            files: files,
            categories: stats,
            restrictedCount: restricted,
            duration: Date().timeIntervalSince(started),
            date: Date()
        )
    }
}

struct WalkOutput {
    let holder: FileNode
    let categorySizes: [Int64]
    let categoryCounts: [Int]
    let files: [FileItem]
    let restrictedCount: Int
}

final class WalkCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [WalkOutput] = []

    func append(_ output: WalkOutput) {
        lock.withLock { storage.append(output) }
    }

    var outputs: [WalkOutput] {
        lock.withLock { storage }
    }
}
