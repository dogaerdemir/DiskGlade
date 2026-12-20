//
//  FileCategory.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI

enum FileCategory: Int, CaseIterable, Identifiable, Sendable {
    case applications = 1
    case videos
    case images
    case audio
    case documents
    case archives
    case developer
    case caches
    case other

    static let slotCount = 10

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .applications: String(localized: "Applications")
        case .videos: String(localized: "Videos")
        case .images: String(localized: "Images")
        case .audio: String(localized: "Music & Audio")
        case .documents: String(localized: "Documents")
        case .archives: String(localized: "Archives & Disk Images")
        case .developer: String(localized: "Development")
        case .caches: String(localized: "Caches & Logs")
        case .other: String(localized: "Other")
        }
    }

    var detail: String {
        switch self {
        case .applications: String(localized: "App bundles and extensions")
        case .videos: String(localized: "Movies, screen recordings and clips")
        case .images: String(localized: "Photos, design files and photo libraries")
        case .audio: String(localized: "Music, podcasts and audio projects")
        case .documents: String(localized: "PDFs, office documents and text files")
        case .archives: String(localized: "ZIP archives, disk images and installers")
        case .developer: String(localized: "Source code, dependencies and build products")
        case .caches: String(localized: "Temporary files, caches and logs")
        case .other: String(localized: "App data and uncategorized files")
        }
    }

    var symbol: String {
        switch self {
        case .applications: "square.grid.2x2.fill"
        case .videos: "film.fill"
        case .images: "photo.fill"
        case .audio: "music.note"
        case .documents: "doc.text.fill"
        case .archives: "archivebox.fill"
        case .developer: "hammer.fill"
        case .caches: "clock.arrow.circlepath"
        case .other: "square.stack.3d.up.fill"
        }
    }

    var color: Color {
        switch self {
        case .applications: Color(hex: 0x4F8BFF)
        case .videos: Color(hex: 0xFF5C8A)
        case .images: Color(hex: 0xFF9F43)
        case .audio: Color(hex: 0xB37FEB)
        case .documents: Color(hex: 0x2ED3B7)
        case .archives: Color(hex: 0xF7C948)
        case .developer: Color(hex: 0x5AC8FA)
        case .caches: Color(hex: 0x8E9BB5)
        case .other: Color(hex: 0x5D6478)
        }
    }

    static func category(forExtension ext: String) -> FileCategory? {
        extensionMap[ext]
    }

    static func packageCategory(forExtension ext: String) -> FileCategory? {
        packageMap[ext]
    }

    static func directoryOverride(forName name: String) -> FileCategory? {
        if developerDirectoryNames.contains(name) { return .developer }
        if cacheDirectoryNames.contains(name) { return .caches }
        return nil
    }

    private static let developerDirectoryNames: Set<String> = [
        "node_modules", "DerivedData", ".git", "Pods", ".build", ".dart_tool", ".gradle",
        ".pub-cache", ".npm", ".cargo", ".rustup", "Carthage", ".swiftpm", "CoreSimulator",
        ".android", ".cocoapods", ".m2", ".yarn", ".pnpm-store", ".venv", "venv", "__pycache__",
        ".next", ".nuxt", ".expo", ".terraform"
    ]

    private static let cacheDirectoryNames: Set<String> = [
        "Caches", "Logs", ".cache", "DiagnosticReports", "CrashReporter"
    ]

    private static let packageMap: [String: FileCategory] = [
        "app": .applications, "prefpane": .applications, "saver": .applications, "qlgenerator": .applications,
        "photoslibrary": .images, "photolibrary": .images, "aplibrary": .images, "migratedphotolibrary": .images,
        "musiclibrary": .audio, "logicx": .audio, "band": .audio,
        "tvlibrary": .videos, "imovielibrary": .videos, "fcpbundle": .videos, "theater": .videos,
        "pages": .documents, "numbers": .documents, "key": .documents, "rtfd": .documents,
        "xcarchive": .developer, "xcodeproj": .developer, "xcworkspace": .developer, "framework": .developer,
        "xcframework": .developer, "dsym": .developer, "playground": .developer,
        "sparsebundle": .archives, "bundle": .other, "plugin": .other, "kext": .other
    ]

    private static let extensionMap: [String: FileCategory] = {
        let groups: [(FileCategory, [String])] = [
            (.videos, ["mp4", "mov", "m4v", "mkv", "avi", "wmv", "flv", "webm", "mpg", "mpeg", "3gp", "mts", "m2ts", "hevc", "vob"]),
            (.images, ["jpg", "jpeg", "png", "heic", "heif", "gif", "tif", "tiff", "bmp", "webp", "raw", "cr2", "cr3", "nef", "arw", "dng", "orf", "raf", "psd", "ai", "svg", "ico", "icns", "sketch", "fig", "avif", "exr", "hdr", "xcf"]),
            (.audio, ["mp3", "m4a", "aac", "wav", "aif", "aiff", "flac", "alac", "ogg", "opus", "wma", "caf", "mid", "midi", "m4b", "m4p", "m4r"]),
            (.documents, ["pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "txt", "rtf", "md", "csv", "epub", "odt", "ods", "odp", "tex", "html", "htm", "mobi", "azw3"]),
            (.archives, ["zip", "rar", "7z", "tar", "gz", "tgz", "bz2", "xz", "zst", "dmg", "iso", "pkg", "mpkg", "xip", "img", "sparseimage", "cpgz", "lz4", "ipsw"]),
            (.developer, ["swift", "m", "mm", "h", "hpp", "c", "cc", "cpp", "cs", "java", "kt", "kts", "dart", "js", "jsx", "ts", "tsx", "mjs", "cjs", "py", "pyc", "rb", "go", "rs", "php", "sh", "zsh", "gradle", "json", "yaml", "yml", "xml", "toml", "lock", "o", "a", "dylib", "so", "class", "jar", "wasm", "map", "ipa", "apk", "aab", "nib", "storyboard", "xib", "xcstrings", "pbxproj", "sqlite-wal"]),
            (.caches, ["log", "cache", "tmp", "temp", "ips", "crash", "diag", "spin", "hang"])
        ]
        var map: [String: FileCategory] = [:]
        for (category, extensions) in groups {
            for ext in extensions { map[ext] = category }
        }
        return map
    }()
}

struct CategoryStat: Identifiable, Sendable, Hashable {
    let category: FileCategory
    var size: Int64
    var count: Int

    var id: Int { category.rawValue }
}
