//
//  TreemapChart.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI

struct TreemapTile {
    let node: FileNode
    let rect: CGRect
    let color: Color
    let depth: Int
    let parent: FileNode?
}

enum TreemapLayout {
    private static let headerHeight: CGFloat = 22

    static func make(root: FileNode, size: CGSize) -> [TreemapTile] {
        guard size.width > 20, size.height > 20 else { return [] }
        let bounds = CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2)
        let children = root.children.filter { $0.size > 0 }.prefix(80)
        let rects = squarify(children.map { Double($0.size) }, in: bounds)
        var tiles: [TreemapTile] = []
        for (index, pair) in zip(children, rects).enumerated() {
            let (child, rect) = pair
            let hue = LensPalette.hue(at: index)
            let color = LensPalette.color(for: child, hue: hue, depth: 1)
            tiles.append(TreemapTile(node: child, rect: rect, color: color, depth: 1, parent: nil))
            guard child.kind == .directory, rect.width > 70, rect.height > 56 else { continue }
            let innerArea = CGRect(
                x: rect.minX + 4,
                y: rect.minY + headerHeight,
                width: rect.width - 8,
                height: rect.height - headerHeight - 4
            )
            let grandchildren = child.children.filter { $0.size > 0 }.prefix(40)
            guard !grandchildren.isEmpty, innerArea.width > 10, innerArea.height > 10 else { continue }
            let scale = Double(grandchildren.reduce(0) { $0 + $1.size }) / Double(max(child.size, 1))
            let filled = shrink(innerArea, toFraction: scale)
            let innerRects = squarify(grandchildren.map { Double($0.size) }, in: filled)
            for (innerIndex, innerPair) in zip(grandchildren, innerRects).enumerated() {
                let (grandchild, innerRect) = innerPair
                tiles.append(TreemapTile(
                    node: grandchild,
                    rect: innerRect,
                    color: LensPalette.color(for: grandchild, hue: hue, depth: 2, variant: innerIndex),
                    depth: 2,
                    parent: child
                ))
            }
        }
        return tiles
    }

    private static func shrink(_ rect: CGRect, toFraction fraction: Double) -> CGRect {
        let clamped = min(max(fraction, 0.05), 1)
        if rect.width >= rect.height {
            return CGRect(x: rect.minX, y: rect.minY, width: rect.width * clamped, height: rect.height)
        }
        return CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height * clamped)
    }

    static func squarify(_ values: [Double], in rect: CGRect) -> [CGRect] {
        let total = values.reduce(0, +)
        guard total > 0, rect.width > 0, rect.height > 0 else { return values.map { _ in .zero } }
        let scale = Double(rect.width * rect.height) / total
        let areas = values.map { $0 * scale }
        var result: [CGRect] = []
        var remaining = rect
        var index = 0
        while index < areas.count {
            let side = Double(min(remaining.width, remaining.height))
            guard side > 0 else {
                result.append(contentsOf: Array(repeating: .zero, count: areas.count - index))
                break
            }
            var row = [areas[index]]
            var next = index + 1
            while next < areas.count {
                let candidate = row + [areas[next]]
                if worstRatio(candidate, side: side) <= worstRatio(row, side: side) {
                    row = candidate
                    next += 1
                } else {
                    break
                }
            }
            let rowSum = row.reduce(0, +)
            if remaining.width >= remaining.height {
                let width = CGFloat(rowSum / Double(remaining.height))
                var y = remaining.minY
                for area in row {
                    let height = CGFloat(area) / width
                    result.append(CGRect(x: remaining.minX, y: y, width: width, height: height))
                    y += height
                }
                remaining = CGRect(x: remaining.minX + width, y: remaining.minY, width: max(remaining.width - width, 0), height: remaining.height)
            } else {
                let height = CGFloat(rowSum / Double(remaining.width))
                var x = remaining.minX
                for area in row {
                    let width = CGFloat(area) / height
                    result.append(CGRect(x: x, y: remaining.minY, width: width, height: height))
                    x += width
                }
                remaining = CGRect(x: remaining.minX, y: remaining.minY + height, width: remaining.width, height: max(remaining.height - height, 0))
            }
            index = next
        }
        return result
    }

    private static func worstRatio(_ row: [Double], side: Double) -> Double {
        let sum = row.reduce(0, +)
        guard let largest = row.max(), let smallest = row.min(), sum > 0, smallest > 0 else { return .infinity }
        let sideSquared = side * side
        let sumSquared = sum * sum
        return max(sideSquared * largest / sumSquared, sumSquared / (sideSquared * smallest))
    }
}

struct TreemapChart: View {
    let root: FileNode
    @Binding var hovered: FileNode?
    let onOpen: (FileNode) -> Void

    @State private var tiles: [TreemapTile] = []
    @State private var layoutSize: CGSize = .zero
    @State private var appeared = false

    var body: some View {
        GeometryReader { proxy in
            Canvas { context, _ in
                for tile in tiles {
                    let rect = tile.rect.insetBy(dx: tile.depth == 1 ? 1.5 : 1, dy: tile.depth == 1 ? 1.5 : 1)
                    guard rect.width > 0.5, rect.height > 0.5 else { continue }
                    let radius: CGFloat = tile.depth == 1 ? 8 : 4
                    let shape = Path(roundedRect: rect, cornerRadius: min(radius, rect.width / 3, rect.height / 3), style: .continuous)
                    let isHovered = hovered === tile.node
                    let isDimmed = hovered.map { !tile.node.isDescendant(of: $0) && !$0.isDescendant(of: tile.node) } ?? false
                    if tile.depth == 1 {
                        context.fill(shape, with: .color(tile.color.mix(with: .black, by: isDimmed ? 0.64 : 0.48)))
                    } else {
                        context.fill(shape, with: .linearGradient(
                            Gradient(colors: [
                                tile.color.mix(with: .black, by: isDimmed ? 0.56 : 0.30),
                                tile.color.mix(with: .black, by: isDimmed ? 0.68 : 0.42)
                            ]),
                            startPoint: CGPoint(x: rect.minX, y: rect.minY),
                            endPoint: CGPoint(x: rect.maxX, y: rect.maxY)
                        ))
                    }
                    if isHovered {
                        context.stroke(shape, with: .color(.white), lineWidth: 2)
                    } else {
                        context.stroke(shape, with: .color(.black.opacity(0.35)), lineWidth: 0.8)
                    }
                    drawLabel(for: tile, in: rect, context: &context)
                }
            }
            .opacity(appeared ? 1 : 0)
            .scaleEffect(appeared ? 1 : 0.97)
            .onAppear {
                rebuild(size: proxy.size)
                withAnimation(.spring(duration: 0.4)) { appeared = true }
            }
            .onChange(of: proxy.size) { _, newSize in rebuild(size: newSize) }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    let node = hitTest(location)?.node
                    if hovered !== node { hovered = node }
                case .ended:
                    hovered = nil
                }
            }
            .onTapGesture(coordinateSpace: .local) { location in
                guard let tile = hitTest(location) else { return }
                if tile.node.canDrillDown {
                    onOpen(tile.node)
                } else if let parent = tile.parent, parent.canDrillDown {
                    onOpen(parent)
                } else {
                    onOpen(tile.node)
                }
            }
        }
    }

    private func rebuild(size: CGSize) {
        guard size != layoutSize else { return }
        layoutSize = size
        tiles = TreemapLayout.make(root: root, size: size)
    }

    private func hitTest(_ point: CGPoint) -> TreemapTile? {
        if let inner = tiles.last(where: { $0.depth == 2 && $0.rect.contains(point) }) { return inner }
        return tiles.first { $0.depth == 1 && $0.rect.contains(point) }
    }

    private func drawLabel(for tile: TreemapTile, in rect: CGRect, context: inout GraphicsContext) {
        if tile.depth == 1 {
            guard rect.width > 64, rect.height > 20 else { return }
            let title = Text(tile.node.name).font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
            let size = Text(Fmt.bytes(tile.node.size)).font(.system(size: 10, weight: .medium)).foregroundStyle(.white.opacity(0.75))
            let labelRect = CGRect(x: rect.minX + 7, y: rect.minY + 4, width: rect.width - 14, height: 14)
            context.draw(Text("\(title)  \(size)"), in: labelRect)
        } else {
            guard rect.width > 58, rect.height > 30 else { return }
            let title = Text(tile.node.name).font(.system(size: 10, weight: .semibold)).foregroundStyle(.white)
            let size = Text(Fmt.bytes(tile.node.size)).font(.system(size: 9, weight: .medium)).foregroundStyle(.white.opacity(0.8))
            context.draw(title, in: CGRect(x: rect.minX + 6, y: rect.minY + 4, width: rect.width - 12, height: 13))
            context.draw(size, in: CGRect(x: rect.minX + 6, y: rect.minY + 17, width: rect.width - 12, height: 12))
        }
    }
}
