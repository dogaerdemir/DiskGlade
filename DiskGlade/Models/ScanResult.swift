//
//  ScanResult.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import Foundation

struct ScanResult: Sendable {
    let rootPath: String
    let root: FileNode
    let files: [FileItem]
    let categories: [CategoryStat]
    let restrictedCount: Int
    let duration: TimeInterval
    let date: Date

    var totalSize: Int64 { root.size }

    var fileCount: Int { root.fileCount }

    var categorizedTotal: Int64 { categories.reduce(0) { $0 + $1.size } }

    func topFiles(in category: FileCategory, limit: Int) -> [FileItem] {
        var result: [FileItem] = []
        for item in files where item.category == category {
            result.append(item)
            if result.count == limit { break }
        }
        return result
    }
}
