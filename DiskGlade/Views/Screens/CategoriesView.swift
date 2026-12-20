//
//  CategoriesView.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import Charts
import SwiftUI

struct CategoriesView: View {
    @Environment(AppStore.self) private var store
    @State private var angleSelection: Double?
    @State private var hoveredCategory: FileCategory?

    var body: some View {
        if let result = store.result {
            let stats = result.categories
            let total = max(result.categorizedTotal, 1)
            let selected = stats.first(where: { $0.category == store.selectedCategory })?.category ?? stats.first?.category
            if stats.isEmpty {
                EmptyStateView(
                    symbol: "folder",
                    tint: SidebarItem.categories.tint,
                    title: String(localized: "Categories"),
                    message: String(localized: "No content to display.")
                )
            } else {
                categoryOverview(result: result, stats: stats, total: total, selected: selected)
            }
        } else {
            ScanRequiredView(item: .categories)
        }
    }

    private func categoryOverview(result: ScanResult, stats: [CategoryStat], total: Int64, selected: FileCategory?) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                ScreenHeader(
                    title: String(localized: "Categories"),
                    subtitle: String(localized: "\(Fmt.path(result.rootPath)) · \(Fmt.bytes(result.categorizedTotal)) by file type"),
                    symbol: SidebarItem.categories.symbol,
                    tint: SidebarItem.categories.tint
                )
                HStack(alignment: .top, spacing: 18) {
                    donut(stats: stats, selected: selected)
                        .frame(width: 340)
                    legend(stats: stats, total: total, selected: selected)
                }
                .fixedSize(horizontal: false, vertical: true)
                if let selected {
                    CategoryFilesCard(category: selected, result: result)
                }
            }
            .padding(28)
            .frame(maxWidth: 1200)
            .frame(maxWidth: .infinity)
        }
        .onChange(of: angleSelection) { _, value in
            guard let value else { return }
            var cumulative = 0.0
            for stat in stats {
                cumulative += Double(stat.size)
                if value <= cumulative {
                    withAnimation(.snappy) { store.selectedCategory = stat.category }
                    break
                }
            }
        }
    }

    private func donut(stats: [CategoryStat], selected: FileCategory?) -> some View {
        let focused = hoveredCategory ?? selected
        let focusedStat = stats.first { $0.category == focused }
        return VStack(spacing: 12) {
            Chart(stats) { stat in
                SectorMark(
                    angle: .value(String(localized: "Size"), Double(stat.size)),
                    innerRadius: .ratio(0.64),
                    outerRadius: .ratio(stat.category == focused ? 1 : 0.93),
                    angularInset: 1.6
                )
                .cornerRadius(5)
                .foregroundStyle(stat.category.color.gradient)
                .opacity(focused == nil || stat.category == focused ? 1 : 0.45)
            }
            .chartLegend(.hidden)
            .chartAngleSelection(value: $angleSelection)
            .chartBackground { proxy in
                GeometryReader { geometry in
                    if let frame = proxy.plotFrame {
                        let rect = geometry[frame]
                        VStack(spacing: 4) {
                            if let focusedStat {
                                Image(systemName: focusedStat.category.symbol)
                                    .font(.title2)
                                    .foregroundStyle(focusedStat.category.color)
                                Text(Fmt.bytes(focusedStat.size))
                                    .font(.system(size: 24, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                Text(focusedStat.category.title)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                        }
                        .frame(width: rect.width * 0.55)
                        .position(x: rect.midX, y: rect.midY)
                    }
                }
            }
            .frame(height: 280)
            .animation(.spring(duration: 0.35), value: focused)
        }
        .frame(maxHeight: .infinity)
        .card(padding: 22)
    }

    private func legend(stats: [CategoryStat], total: Int64, selected: FileCategory?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(stats) { stat in
                Button {
                    withAnimation(.snappy) { store.selectedCategory = stat.category }
                } label: {
                    HStack(spacing: 12) {
                        IconBadge(symbol: stat.category.symbol, tint: stat.category.color, size: 30)
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(stat.category.title)
                                    .font(.callout.weight(.semibold))
                                Text(String(localized: "\(Fmt.count(stat.count)) files"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(Fmt.bytes(stat.size))
                                    .font(.callout.weight(.semibold))
                                    .monospacedDigit()
                                Text(Fmt.percent(Double(stat.size) / Double(total)))
                                    .font(.caption)
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                                    .frame(width: 38, alignment: .trailing)
                            }
                            SizeBar(fraction: Double(stat.size) / Double(stats.first?.size ?? 1), tint: stat.category.color, height: 5)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                    .rowHover(highlighted: stat.category == selected)
                }
                .buttonStyle(.plain)
                .onHover { inside in
                    if inside { hoveredCategory = stat.category } else if hoveredCategory == stat.category { hoveredCategory = nil }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .card(padding: 12)
    }
}

private struct CategoryFilesCard: View {
    @Environment(AppStore.self) private var store
    let category: FileCategory
    let result: ScanResult

    var body: some View {
        let files = result.topFiles(in: category, limit: 40)
        let maxSize = max(files.first?.size ?? 1, 1)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                IconBadge(symbol: category.symbol, tint: category.color, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(localized: "Largest \(category.title.lowercased(with: Fmt.locale))"))
                        .font(.headline)
                    Text(category.detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    store.showLargeFiles(category: category, threshold: .mb1)
                } label: {
                    Label(String(localized: "Show Files"), systemImage: "list.bullet")
                }
                .buttonStyle(.glass)
                .controlSize(.small)
            }
            if files.isEmpty {
                Text(String(localized: "No files of at least 1 MB in this category."))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
            } else {
                LazyVStack(spacing: 2) {
                    ForEach(files) { item in
                        HStack(spacing: 12) {
                            FileIcon(image: IconProvider.icon(forPath: item.path, isBundle: item.isPackage), size: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.callout.weight(.medium))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Text(item.displayDirectory)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            .frame(minWidth: 200, maxWidth: .infinity, alignment: .leading)
                            Text(Fmt.date(item.modified))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(width: 90, alignment: .trailing)
                            SizeBar(fraction: Double(item.size) / Double(maxSize), tint: category.color, height: 6)
                                .frame(width: 140)
                            Text(Fmt.bytes(item.size))
                                .font(.callout.weight(.semibold))
                                .monospacedDigit()
                                .frame(width: 80, alignment: .trailing)
                            Button {
                                FileActions.reveal([item.path])
                            } label: {
                                Image(systemName: "magnifyingglass")
                            }
                            .buttonStyle(.borderless)
                            .help(String(localized: "Reveal in Finder"))
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .contentShape(Rectangle())
                        .rowHover()
                        .contextMenu {
                            Button(String(localized: "Show in Finder")) { FileActions.reveal([item.path]) }
                            Button(String(localized: "Open")) { FileActions.open(item.path) }
                            Button(String(localized: "Copy Path")) { FileActions.copyPath(item.path) }
                            Divider()
                            Button(String(localized: "Move to Trash…"), role: .destructive) {
                                store.beginRemoval(.files([item.removalCandidate]))
                            }
                        }
                    }
                }
            }
        }
        .card(padding: 20)
    }
}
