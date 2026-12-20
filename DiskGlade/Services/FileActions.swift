//
//  FileActions.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import AppKit
import UniformTypeIdentifiers

@MainActor
enum FileActions {
    static func reveal(_ paths: [String]) {
        let urls = paths.map { URL(fileURLWithPath: $0) }
        guard !urls.isEmpty else { return }
        NSWorkspace.shared.activateFileViewerSelecting(urls)
    }

    static func open(_ path: String) {
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }

    static func copyPath(_ path: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(path, forType: .string)
    }
}

@MainActor
enum IconProvider {
    private static let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 384
        return cache
    }()

    static func icon(forPath path: String, isBundle: Bool = false) -> NSImage {
        let ext = (path as NSString).pathExtension.lowercased()
        let usesPath = isBundle || ext.isEmpty
        let key = (usesPath ? path : "ext:" + ext) as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let image: NSImage
        if usesPath {
            image = NSWorkspace.shared.icon(forFile: path)
        } else {
            image = NSWorkspace.shared.icon(for: UTType(filenameExtension: ext) ?? .data)
        }
        cache.setObject(image, forKey: key)
        return image
    }

    static func icon(for node: FileNode) -> NSImage {
        switch node.kind {
        case .directory:
            return folder
        case .package:
            return icon(forPath: node.path, isBundle: true)
        case .file:
            return icon(forPath: node.name)
        case .aggregate:
            return documents
        }
    }

    static let folder = NSWorkspace.shared.icon(for: .folder)

    static let documents = NSWorkspace.shared.icon(for: .data)
}
