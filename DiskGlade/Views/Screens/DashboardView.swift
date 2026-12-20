//
//  DashboardView.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI

struct DashboardView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                DashboardHeader()
                HStack(alignment: .top, spacing: 20) {
                    ScanHeroCard()
                        .frame(width: 320)
                    DiskOverviewCard()
                }
                .fixedSize(horizontal: false, vertical: true)
                if let result = store.result {
                    let _ = store.revision
                    InsightGrid(result: result)
                    TopFoldersCard(result: result)
                }
            }
            .padding(28)
            .frame(maxWidth: 1200)
            .frame(maxWidth: .infinity)
        }
    }
}

private struct DashboardHeader: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 8) {
                Text(String(localized: "Overview"))
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .lineLimit(1)
                HStack(spacing: 8) {
                    InfoChip(symbol: "cpu", text: store.system.chip)
                    InfoChip(symbol: "memorychip", text: String(localized: "\(store.system.memory) memory"))
                    InfoChip(symbol: "apple.logo", text: store.system.osVersion)
                }
            }
            Spacer()
            if let result = store.result {
                VStack(alignment: .trailing, spacing: 4) {
                    Text(String(localized: "Last scan"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(Fmt.relative(result.date))
                        .font(.callout.weight(.semibold))
                }
            }
        }
    }
}

private struct ScanHeroCard: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        VStack(spacing: 18) {
            ScanOrb(isScanning: store.isScanning, isDone: store.result != nil) {
                store.toggleScan()
            }
            .padding(.top, 6)
            VStack(spacing: 8) {
                if store.isScanning {
                    Text(String(localized: "Scanning…"))
                        .font(.title3.weight(.bold))
                    HStack(spacing: 22) {
                        StatBlock(value: Fmt.compactCount(store.progressFiles), label: String(localized: "files"))
                        StatBlock(value: Fmt.bytes(store.progressBytes), label: String(localized: "data"))
                        if let started = store.scanStartedAt {
                            TimelineView(.periodic(from: started, by: 1)) { context in
                                StatBlock(value: Fmt.duration(context.date.timeIntervalSince(started)), label: String(localized: "time"))
                            }
                        }
                    }
                    Text(Fmt.path(store.progressPath))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                } else if let result = store.result {
                    Text(String(localized: "Scan complete"))
                        .font(.title3.weight(.bold))
                    HStack(spacing: 22) {
                        StatBlock(value: Fmt.compactCount(result.fileCount), label: String(localized: "files"))
                        StatBlock(value: Fmt.bytes(result.totalSize), label: String(localized: "data"))
                        StatBlock(value: Fmt.duration(result.duration), label: String(localized: "time"))
                    }
                } else {
                    Text(String(localized: "Disk Analysis"))
                        .font(.title3.weight(.bold))
                    Text(String(localized: "Measure the space used by files and folders."))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                Image(systemName: "folder.fill")
                    .foregroundStyle(Theme.violet)
                Text(store.scanRootDisplay)
                    .help(Fmt.path(store.scanRoot))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 4)
                Button(String(localized: "Change")) { store.chooseScanRoot() }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.violet)
                    .disabled(store.isScanning)
            }
            .font(.callout.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.white.opacity(0.06), in: Capsule())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .card(padding: 24)
    }
}

struct ScanOrb: View {
    let isScanning: Bool
    let isDone: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(Theme.orbGradient)
                    .blur(radius: 28)
                    .opacity(hovering || isScanning ? 0.75 : 0.5)
                Circle()
                    .fill(LinearGradient(
                        colors: [Color(hex: 0x7C6CFF), Color(hex: 0x5B4BE0), Color(hex: 0x1FB8D6)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                Circle()
                    .fill(RadialGradient(colors: [.white.opacity(0.35), .clear], center: .init(x: 0.3, y: 0.2), startRadius: 0, endRadius: 120))
                Circle()
                    .strokeBorder(.white.opacity(0.35), lineWidth: 1.5)
                if isScanning {
                    TimelineView(.animation) { context in
                        let angle = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.3) / 1.3 * 360
                        Circle()
                            .trim(from: 0, to: 0.28)
                            .stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                            .rotationEffect(.degrees(angle))
                            .padding(9)
                    }
                }
                VStack(spacing: 6) {
                    Image(systemName: isScanning ? "stop.fill" : (isDone ? "arrow.clockwise" : "sparkles"))
                        .font(.system(size: 40, weight: .semibold))
                        .symbolEffect(.pulse, isActive: isScanning)
                        .contentTransition(.symbolEffect(.replace))
                    Text(isScanning ? String(localized: "Stop") : (isDone ? String(localized: "Rescan") : String(localized: "Scan")))
                        .font(.system(.headline, design: .rounded))
                }
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
            }
            .frame(width: 176, height: 176)
            .scaleEffect(hovering ? 1.04 : 1)
            .animation(.spring(duration: 0.3), value: hovering)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

private struct DiskOverviewCard: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let disk = store.disk
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Label(disk.name, systemImage: "internaldrive.fill")
                    .font(.headline)
                Spacer()
                Text(String(localized: "\(Fmt.bytes(disk.total)) capacity"))
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 18) {
                DiskRing(fraction: disk.usedFraction)
                    .frame(width: 128, height: 128)
                VStack(alignment: .leading, spacing: 16) {
                    LegendValue(color: Theme.violet, title: String(localized: "Used"), value: Fmt.bytes(disk.used))
                    LegendValue(color: Theme.track, title: String(localized: "Available"), value: Fmt.bytes(disk.free))
                    if disk.purgeable > 0 {
                        LegendValue(color: Theme.mint, title: String(localized: "Purgeable"), value: Fmt.bytes(disk.purgeable))
                    }
                }
                Spacer(minLength: 0)
            }
            if let result = store.result {
                let _ = store.revision
                Divider().overlay(.white.opacity(0.06))
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(String(localized: "Contents of \(Fmt.path(result.rootPath))"))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Button(String(localized: "View categories")) { store.showCategory(nil) }
                            .buttonStyle(.plain)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.violet)
                    }
                    CategoryStackBar(stats: result.categories)
                        .frame(height: 14)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10, alignment: .leading)], alignment: .leading, spacing: 8) {
                        ForEach(result.categories.prefix(6)) { stat in
                            HStack(spacing: 6) {
                                LegendDot(color: stat.category.color, size: 8)
                                Text(stat.category.title)
                                    .lineLimit(1)
                                Text(Fmt.bytes(stat.size))
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            .font(.caption)
                        }
                    }
                }
            } else {
                Spacer(minLength: 0)
                Divider()
                ForEach([SidebarItem.junk, .apps]) { item in
                    Button {
                        store.selection = item
                    } label: {
                        HStack {
                            IconBadge(symbol: item.symbol, tint: item.tint, size: 24)
                            Text(item.title)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .card(padding: 24)
    }
}

struct DiskRing: View {
    let fraction: Double
    var lineWidth: CGFloat = 16

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(
                    AngularGradient(
                        colors: [Theme.cyan, Theme.violet, Theme.pink],
                        center: .center,
                        startAngle: .degrees(0),
                        endAngle: .degrees(360 * fraction)
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .shadow(color: Theme.violet.opacity(0.45), radius: 10)
            VStack(spacing: 0) {
                Text(Fmt.percent(fraction))
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text(String(localized: "full"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(lineWidth / 2)
    }
}

private struct LegendValue: View {
    let color: Color
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            LegendDot(color: color, size: 10)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                    .monospacedDigit()
            }
        }
    }
}

struct CategoryStackBar: View {
    let stats: [CategoryStat]

    var body: some View {
        let total = max(stats.reduce(0) { $0 + $1.size }, 1)
        GeometryReader { proxy in
            HStack(spacing: 2) {
                ForEach(stats) { stat in
                    let width = proxy.size.width * CGFloat(Double(stat.size) / Double(total))
                    if width >= 3 {
                        Rectangle()
                            .fill(stat.category.color.gradient)
                            .frame(width: width - 2)
                            .help("\(stat.category.title): \(Fmt.bytes(stat.size))")
                    }
                }
            }
        }
        .clipShape(Capsule())
    }
}

private struct InsightGrid: View {
    @Environment(AppStore.self) private var store
    @Environment(\.openWindow) private var openWindow
    let result: ScanResult

    var body: some View {
        let bigFiles = result.files.prefix { $0.size >= SizeThreshold.mb500.bytes }
        let bigTotal = bigFiles.reduce(0) { $0 + $1.size }
        let topCategory = result.categories.first
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 18)], spacing: 18) {
            InsightCard(
                symbol: "trash.fill",
                tint: Theme.pink,
                title: String(localized: "Cleanup"),
                value: store.junkPhase == .loaded ? Fmt.bytes(store.junkTotal) : String(localized: "Analyze"),
                caption: String(localized: "Review caches, logs and Xcode data."),
                isBusy: store.junkPhase == .loading
            ) { store.selection = .junk }
            InsightCard(
                symbol: "doc.text.magnifyingglass",
                tint: Theme.yellow,
                title: String(localized: "Large Files"),
                value: String(localized: "\(Fmt.count(bigFiles.count)) files"),
                caption: String(localized: "Files of at least 500 MB occupy \(Fmt.bytes(bigTotal)).")
            ) { store.showLargeFiles(threshold: .mb500) }
            InsightCard(
                symbol: topCategory?.category.symbol ?? "square.grid.3x3.square",
                tint: topCategory?.category.color ?? Theme.orange,
                title: String(localized: "Largest Category"),
                value: topCategory?.category.title ?? "—",
                caption: topCategory.map { String(localized: "\(Fmt.bytes($0.size)) · \(Fmt.count($0.count)) files") } ?? ""
            ) { store.showCategory(topCategory?.category) }
            InsightCard(
                symbol: "doc.on.doc.fill",
                tint: Theme.mint,
                title: String(localized: "Duplicates"),
                value: duplicateValue,
                caption: store.duplicates.phase == .loaded ? String(localized: "Space occupied by extra copies.") : String(localized: "Find files with identical contents."),
                isBusy: store.duplicates.phase == .loading
            ) { store.selection = .duplicates }
            InsightCard(
                symbol: "square.grid.2x2.fill",
                tint: Theme.blue,
                title: String(localized: "Applications"),
                value: store.appsPhase == .loaded ? Fmt.bytes(store.apps.reduce(0) { $0 + $1.size }) : String(localized: "Analyze"),
                caption: store.appsPhase == .loaded ? String(localized: "\(store.apps.count) apps · \(store.apps.filter(\.isUnused).count) unused for six months") : String(localized: "Review app sizes and last use."),
                isBusy: store.appsPhase == .loading
            ) { store.selection = .apps }
            InsightCard(
                symbol: result.restrictedCount > 0 ? "lock.fill" : "checkmark.shield.fill",
                tint: result.restrictedCount > 0 ? Theme.orange : Theme.mint,
                title: String(localized: "Access"),
                value: result.restrictedCount > 0 ? String(localized: "\(Fmt.count(result.restrictedCount)) folders") : String(localized: "Readable"),
                caption: result.restrictedCount > 0 ? String(localized: "Some locations were inaccessible. Check disk access.") : String(localized: "No access errors reported for this location.")
            ) {
                openWindow(id: FullDiskAccessGuide.windowID)
            }
        }
    }

    private var duplicateValue: String {
        switch store.duplicates.phase {
        case .idle: String(localized: "Analyze")
        case .loading: String(localized: "Searching…")
        case .loaded: Fmt.bytes(store.duplicates.wasted)
        }
    }
}

private struct InsightCard: View {
    let symbol: String
    let tint: Color
    let title: String
    let value: String
    let caption: String
    var isBusy = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    IconBadge(symbol: symbol, tint: tint, size: 36)
                    Spacer()
                    if isBusy {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "arrow.up.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.tertiary)
                    }
                }
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
                Text(value)
                    .font(Theme.bigNumberFont)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .contentTransition(.numericText())
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(padding: 18)
            .contentShape(RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(HoverCardButtonStyle())
    }
}

private struct TopFoldersCard: View {
    @Environment(AppStore.self) private var store
    let result: ScanResult

    var body: some View {
        let children = Array(result.root.children.prefix(8))
        let maxSize = max(children.first?.size ?? 1, 1)
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(String(localized: "Largest Items"))
                        .font(.headline)
                    Text(String(localized: "Largest items in \(Fmt.path(result.rootPath))"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    store.openInLens(result.root)
                } label: {
                    Label(String(localized: "Open in Disk Map"), systemImage: "chart.pie.fill")
                }
                .buttonStyle(.glass)
                .controlSize(.small)
            }
            VStack(spacing: 4) {
                ForEach(Array(children.enumerated()), id: \.element.id) { index, node in
                    Button {
                        if node.canDrillDown { store.openInLens(node) } else { FileActions.reveal([node.path]) }
                    } label: {
                        HStack(spacing: 12) {
                            FileIcon(image: IconProvider.icon(for: node), size: 22)
                            Text(node.name)
                                .lineLimit(1)
                                .frame(width: 220, alignment: .leading)
                            SizeBar(fraction: Double(node.size) / Double(maxSize), tint: LensPalette.color(forChildAt: index, of: result.root), height: 8)
                            Text(Fmt.bytes(node.size))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .frame(width: 84, alignment: .trailing)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .contentShape(Rectangle())
                        .rowHover()
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .card(padding: 22)
    }
}
