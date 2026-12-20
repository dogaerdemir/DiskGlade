//
//  Formatting.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import Foundation

enum Fmt {
    static let locale = Locale.autoupdatingCurrent

    static func bytes(_ value: Int64) -> String {
        let style = ByteCountFormatStyle(style: .file, allowedUnits: .all, spellsOutZero: false, includesActualByteCount: false, locale: locale)
        return style.format(max(value, 0))
    }

    static func count(_ value: Int) -> String {
        value.formatted(.number.locale(locale))
    }

    static func compactCount(_ value: Int) -> String {
        value.formatted(.number.notation(.compactName).locale(locale))
    }

    static func percent(_ fraction: Double) -> String {
        let clamped = max(0, min(fraction, 1))
        if clamped > 0, clamped < 0.01 { return "<" + 0.01.formatted(.percent.locale(locale)) }
        return clamped.formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }

    static func date(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year().locale(locale))
    }

    static func relative(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        formatter.unitsStyle = .full
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    static func duration(_ interval: TimeInterval) -> String {
        let seconds = Int(interval.rounded())
        if seconds < 60 { return String(localized: "\(max(seconds, 1)) sec") }
        let minutes = seconds / 60
        let rest = seconds % 60
        return rest == 0 ? String(localized: "\(minutes) min") : String(localized: "\(minutes) min \(rest) sec")
    }

    static func path(_ path: String) -> String {
        (path as NSString).abbreviatingWithTildeInPath
    }
}
