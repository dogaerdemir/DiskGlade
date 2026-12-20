//
//  LogRow.swift
//  DiskGlade
//
//  Created by Doğa Erdemir
//

import SwiftUI

struct LogRow: View {
    let entry: RemovalLogEntry

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: entry.succeeded ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(entry.succeeded ? Theme.mint : Theme.pink)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(entry.title)
                        .font(.callout.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if entry.permanent, entry.succeeded {
                        MiniBadge(text: String(localized: "PERMANENT"), tint: Theme.pink)
                    }
                }
                if let error = entry.error {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(Theme.pink)
                        .lineLimit(2)
                } else if let path = entry.path {
                    Text(Fmt.path(path))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 8)
            Text(Fmt.bytes(entry.size))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(entry.succeeded ? .primary : .tertiary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .contextMenu {
            if let path = entry.path, !entry.succeeded {
                Button(String(localized: "Show in Finder")) { FileActions.reveal([path]) }
            }
        }
    }
}
