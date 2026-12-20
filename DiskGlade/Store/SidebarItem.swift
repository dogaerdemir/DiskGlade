//
//  SidebarItem.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI

enum SidebarItem: String, CaseIterable, Identifiable, Hashable {
    case dashboard
    case spaceLens
    case categories
    case largeFiles
    case duplicates
    case junk
    case apps

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: String(localized: "Overview")
        case .spaceLens: String(localized: "Disk Map")
        case .categories: String(localized: "Categories")
        case .largeFiles: String(localized: "Large Files")
        case .duplicates: String(localized: "Duplicates")
        case .junk: String(localized: "Cleanup")
        case .apps: String(localized: "Applications")
        }
    }

    var summary: String {
        switch self {
        case .dashboard: String(localized: "Storage and scan summary")
        case .spaceLens: String(localized: "Explore folder sizes in a sunburst or treemap.")
        case .categories: String(localized: "Storage by file type")
        case .largeFiles: String(localized: "Find large files by size and modification date.")
        case .duplicates: String(localized: "Find files with matching contents.")
        case .junk: String(localized: "Review caches, logs and Xcode files.")
        case .apps: String(localized: "Installed applications and related files")
        }
    }

    var symbol: String {
        switch self {
        case .dashboard: "gauge.with.dots.needle.67percent"
        case .spaceLens: "chart.pie.fill"
        case .categories: "square.grid.3x3.square"
        case .largeFiles: "doc.text.magnifyingglass"
        case .duplicates: "doc.on.doc.fill"
        case .junk: "trash.fill"
        case .apps: "square.grid.2x2.fill"
        }
    }

    var tint: Color {
        switch self {
        case .dashboard: Theme.violet
        case .spaceLens: Theme.cyan
        case .categories: Theme.orange
        case .largeFiles: Theme.yellow
        case .duplicates: Theme.mint
        case .junk: Theme.pink
        case .apps: Theme.blue
        }
    }
}
