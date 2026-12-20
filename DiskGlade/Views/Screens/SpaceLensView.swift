//
//  SpaceLensView.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI

enum LensMode: String, CaseIterable, Identifiable {
    case sunburst
    case treemap

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sunburst: String(localized: "Rings")
        case .treemap: String(localized: "Map")
        }
    }

    var symbol: String {
        switch self {
        case .sunburst: "chart.pie"
        case .treemap: "square.grid.2x2"
        }
    }
}

struct SpaceLensView: View {
    @Environment(AppStore.self) private var store
    @AppStorage("lensMode") private var mode: LensMode = .sunburst
    @State private var hovered: FileNode?

    var body: some View {
        if let result = store.result {
            let focus = store.lensFocus ?? result.root
            VStack(alignment: .leading, spacing: 18) {
                LensToolbar(focus: focus, mode: $mode)
                HStack(alignment: .top, spacing: 18) {
                    ZStack {
                        if focus.children.isEmpty {
                            EmptyStateView(
                                symbol: "folder",
                                tint: Theme.cyan,
                                title: String(localized: "Empty folder"),
                                message: focus.isRestricted ? String(localized: "macOS denied access to this folder.") : String(localized: "No content to display.")
                            )
                        } else if mode == .sunburst {
                            SunburstChart(root: focus, hovered: $hovered, onOpen: open, onBack: goUp)
                                .padding(10)
                        } else {
                            TreemapChart(root: focus, hovered: $hovered, onOpen: open)
                        }
                    }
                    .id(focus.id)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .card(padding: mode == .sunburst ? 16 : 12)
                    LensChildList(focus: focus, hovered: $hovered, onOpen: open, onTrash: { node in
                        guard let identity = node.identity else { return }
                        store.beginRemoval(.files([RemovalCandidate(path: node.path, size: node.size, identity: identity)]))
                    })
                        .frame(width: 340)
                }
            }
            .padding(24)
            .onChange(of: store.lensFocus) { _, _ in hovered = nil }
            .onChange(of: store.selection) { _, _ in hovered = nil }
            .onChange(of: mode) { _, _ in hovered = nil }
        } else {
            ScanRequiredView(item: .spaceLens)
        }
    }

    private func open(_ node: FileNode) {
        hovered = nil
        if node.canDrillDown {
            withAnimation(.spring(duration: 0.35)) { store.lensFocus = node }
        } else if node.isRemovable {
            FileActions.reveal([node.path])
        }
    }

    private func goUp() {
        guard let parent = store.lensFocus?.parent else { return }
        hovered = nil
        withAnimation(.spring(duration: 0.35)) { store.lensFocus = parent }
    }
}

private struct LensToolbar: View {
    @Environment(AppStore.self) private var store
    let focus: FileNode
    @Binding var mode: LensMode

    var body: some View {
        HStack(spacing: 12) {
            Button {
                if let parent = focus.parent { store.lensFocus = parent }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.glass)
            .disabled(focus.parent == nil)
            .help(String(localized: "Parent folder"))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(Array(focus.ancestry.enumerated()), id: \.element.id) { index, node in
                        if index > 0 {
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.tertiary)
                        }
                        Button {
                            store.lensFocus = node
                        } label: {
                            HStack(spacing: 5) {
                                if index == 0 {
                                    Image(systemName: node.name == NSHomeDirectory() ? "house.fill" : "internaldrive.fill")
                                        .font(.caption)
                                }
                                Text(index == 0 ? node.displayName : node.name)
                                    .lineLimit(1)
                            }
                            .font(.callout.weight(node === focus ? .bold : .medium))
                            .foregroundStyle(node === focus ? .primary : .secondary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(node === focus ? Color.white.opacity(0.09) : .clear, in: Capsule())
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .defaultScrollAnchor(.trailing)

            Spacer(minLength: 8)

            Text(Fmt.bytes(focus.size))
                .font(.system(.title3, design: .rounded).weight(.bold))
                .monospacedDigit()

            Picker(String(localized: "View"), selection: $mode) {
                ForEach(LensMode.allCases) { mode in
                    Label(mode.title, systemImage: mode.symbol).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 170)

            Button {
                FileActions.reveal([focus.path])
            } label: {
                Image(systemName: "folder")
                    .frame(width: 18, height: 18)
            }
            .buttonStyle(.glass)
            .help(String(localized: "Reveal in Finder"))
        }
    }
}

private struct LensChildList: View {
    let focus: FileNode
    @Binding var hovered: FileNode?
    let onOpen: (FileNode) -> Void
    let onTrash: (FileNode) -> Void

    @State private var limit = 400

    var body: some View {
        let children = focus.children
        let maxSize = max(children.first?.size ?? 1, 1)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(localized: "Contents"))
                        .font(.headline)
                    Text(String(localized: "\(Fmt.count(children.count)) items · \(Fmt.count(focus.fileCount)) files"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 10)
            Divider().overlay(.white.opacity(0.06))
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(children.prefix(limit).enumerated()), id: \.element.id) { index, node in
                            LensChildRow(
                                node: node,
                                color: LensPalette.color(forChildAt: index, of: focus),
                                fraction: Double(node.size) / Double(maxSize),
                                share: Double(node.size) / Double(max(focus.size, 1)),
                                isHighlighted: hovered.map { node === $0 || $0.isDescendant(of: node) } ?? false
                            )
                            .id(node.id)
                            .onHover { inside in
                                if inside { hovered = node } else if hovered === node { hovered = nil }
                            }
                            .onTapGesture { onOpen(node) }
                            .contextMenu {
                                if node.canDrillDown {
                                    Button(String(localized: "Open Folder")) { onOpen(node) }
                                }
                                Button(String(localized: "Show in Finder")) { FileActions.reveal([node.path]) }
                                if node.isRemovable {
                                    Button(String(localized: "Open")) { FileActions.open(node.path) }
                                    Button(String(localized: "Copy Path")) { FileActions.copyPath(node.path) }
                                    Divider()
                                    Button(String(localized: "Move to Trash…"), role: .destructive) { onTrash(node) }
                                }
                            }
                        }
                        if children.count > limit {
                            Button(String(localized: "+\(Fmt.count(children.count - limit)) more items")) { limit += 400 }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .padding(10)
                        }
                    }
                    .padding(8)
                }
                .onChange(of: hovered) { _, newValue in
                    guard let newValue, let target = children.first(where: { newValue.isDescendant(of: $0) }) else { return }
                    reader.scrollTo(target.id)
                }
            }
        }
        .card(padding: 0)
    }
}

private struct LensChildRow: View {
    let node: FileNode
    let color: Color
    let fraction: Double
    let share: Double
    let isHighlighted: Bool

    var body: some View {
        HStack(spacing: 10) {
            ZStack(alignment: .bottomTrailing) {
                if node.kind == .aggregate {
                    Image(systemName: "ellipsis.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                } else {
                    FileIcon(image: IconProvider.icon(for: node), size: 24)
                }
                if node.isRestricted {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 8, weight: .bold))
                        .padding(2)
                        .background(Theme.orange, in: Circle())
                        .offset(x: 3, y: 3)
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    LegendDot(color: color, size: 7)
                    Text(node.name)
                        .font(.callout.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 4)
                    Text(Fmt.bytes(node.size))
                        .font(.callout.weight(.semibold))
                        .monospacedDigit()
                }
                HStack(spacing: 8) {
                    SizeBar(fraction: fraction, tint: color, height: 4)
                    Text(Fmt.percent(share))
                        .font(.caption2)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 34, alignment: .trailing)
                }
            }
            if node.canDrillDown {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .contentShape(Rectangle())
        .rowHover(highlighted: isHighlighted)
    }
}
