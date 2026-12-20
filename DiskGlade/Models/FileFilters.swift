//
//  FileFilters.swift
//  DiskGlade
//
//  Created by Doğa Erdemir
//

import Foundation

struct LargeFileFilter {
    let threshold: SizeThreshold
    let category: FileCategory?
}

enum SizeThreshold: Int, CaseIterable, Identifiable {
    case mb1 = 1_000_000
    case mb10 = 10_000_000
    case mb50 = 50_000_000
    case mb100 = 100_000_000
    case mb500 = 500_000_000
    case gb1 = 1_000_000_000

    var id: Int { rawValue }

    var bytes: Int64 { Int64(rawValue) }

    var title: String { "≥ \(Fmt.bytes(bytes))" }
}

enum AgeFilter: Int, CaseIterable, Identifiable {
    case any = 0
    case sixMonths = 180
    case oneYear = 365
    case twoYears = 730

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .any: String(localized: "Any date")
        case .sixMonths: String(localized: "Older than 6 months")
        case .oneYear: String(localized: "Older than 1 year")
        case .twoYears: String(localized: "Older than 2 years")
        }
    }

    var cutoff: Date? {
        rawValue == 0 ? nil : Date().addingTimeInterval(-Double(rawValue) * 24 * 3600)
    }
}
