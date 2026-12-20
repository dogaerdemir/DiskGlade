//
//  SunburstChart.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI

struct SunburstSegment {
    let node: FileNode
    let depth: Int
    let start: Double
    let end: Double
    let color: Color
}

enum SunburstLayout {
    static let maxDepth = 3
    private static let minimumSpan = 0.006

    static func make(root: FileNode) -> [SunburstSegment] {
        var segments: [SunburstSegment] = []
        visit(root, depth: 1, start: 0, span: 2 * .pi, hue: nil, into: &segments)
        return segments
    }

    private static func visit(_ node: FileNode, depth: Int, start: Double, span: Double, hue: Double?, into segments: inout [SunburstSegment]) {
        let total = Double(max(node.size, 1))
        var cursor = start
        for (index, child) in node.children.enumerated() {
            let childSpan = span * Double(child.size) / total
            if childSpan < minimumSpan { break }
            let childHue = hue ?? LensPalette.hue(at: index)
            segments.append(SunburstSegment(
                node: child,
                depth: depth,
                start: cursor,
                end: cursor + childSpan,
                color: LensPalette.color(for: child, hue: childHue, depth: depth, variant: index)
            ))
            if depth < maxDepth, child.kind == .directory, !child.children.isEmpty {
                visit(child, depth: depth + 1, start: cursor, span: childSpan, hue: childHue, into: &segments)
            }
            cursor += childSpan
        }
    }
}

struct SunburstChart: View {
    let root: FileNode
    @Binding var hovered: FileNode?
    let onOpen: (FileNode) -> Void
    let onBack: () -> Void

    @State private var segments: [SunburstSegment] = []
    @State private var hoveringCenter = false
    @State private var appeared = false

    var body: some View {
        GeometryReader { proxy in
            let geometry = RingGeometry(size: proxy.size)
            ZStack {
                Canvas { context, _ in
                    for segment in segments {
                        let path = geometry.path(for: segment)
                        let isActive = hovered.map { segment.node === $0 || segment.node.isDescendant(of: $0) } ?? true
                        context.fill(path, with: .color(segment.color.opacity(isActive ? 1 : 0.38)))
                        context.stroke(path, with: .color(Color(hex: 0x0E0F1F, opacity: 0.85)), lineWidth: 1.2)
                    }
                    let hole = Path(ellipseIn: CGRect(
                        x: geometry.center.x - geometry.inner + 4,
                        y: geometry.center.y - geometry.inner + 4,
                        width: (geometry.inner - 4) * 2,
                        height: (geometry.inner - 4) * 2
                    ))
                    context.fill(hole, with: .color(.white.opacity(hoveringCenter && root.parent != nil ? 0.10 : 0.05)))
                }
                CenterLabel(root: root, hovered: hovered, showsBack: hoveringCenter && root.parent != nil)
                    .frame(width: max(geometry.inner * 1.55, 60))
                    .allowsHitTesting(false)
            }
            .scaleEffect(appeared ? 1 : 0.92)
            .opacity(appeared ? 1 : 0)
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    let hit = geometry.hitTest(location, in: segments)
                    hoveringCenter = hit.isCenter
                    if hovered !== hit.segment?.node { hovered = hit.segment?.node }
                case .ended:
                    hoveringCenter = false
                    hovered = nil
                }
            }
            .onTapGesture(coordinateSpace: .local) { location in
                let hit = geometry.hitTest(location, in: segments)
                if hit.isCenter {
                    onBack()
                } else if let node = hit.segment?.node {
                    onOpen(node)
                }
            }
        }
        .onAppear {
            segments = SunburstLayout.make(root: root)
            withAnimation(.spring(duration: 0.45)) { appeared = true }
        }
    }
}

private struct RingGeometry {
    let center: CGPoint
    let radius: CGFloat
    let inner: CGFloat
    let ring: CGFloat

    init(size: CGSize) {
        center = CGPoint(x: size.width / 2, y: size.height / 2)
        radius = max(min(size.width, size.height) / 2 - 10, 40)
        inner = radius * 0.31
        ring = (radius - inner) / CGFloat(SunburstLayout.maxDepth)
    }

    func path(for segment: SunburstSegment) -> Path {
        let r0 = inner + ring * CGFloat(segment.depth - 1) + 1
        let r1 = inner + ring * CGFloat(segment.depth)
        let a0 = segment.start - .pi / 2
        let span = segment.end - segment.start
        var path = Path()
        path.addRelativeArc(center: center, radius: r1, startAngle: .radians(a0), delta: .radians(span))
        path.addLine(to: CGPoint(x: center.x + r0 * cos(a0 + span), y: center.y + r0 * sin(a0 + span)))
        path.addRelativeArc(center: center, radius: r0, startAngle: .radians(a0 + span), delta: .radians(-span))
        path.closeSubpath()
        return path
    }

    func hitTest(_ point: CGPoint, in segments: [SunburstSegment]) -> (segment: SunburstSegment?, isCenter: Bool) {
        let dx = point.x - center.x
        let dy = point.y - center.y
        let distance = sqrt(dx * dx + dy * dy)
        if distance < inner { return (nil, true) }
        guard distance <= radius else { return (nil, false) }
        let depth = Int((distance - inner) / ring) + 1
        var angle = atan2(Double(dy), Double(dx)) + .pi / 2
        if angle < 0 { angle += 2 * .pi }
        let segment = segments.first { $0.depth == depth && angle >= $0.start && angle < $0.end }
        return (segment, false)
    }
}

private struct CenterLabel: View {
    let root: FileNode
    let hovered: FileNode?
    let showsBack: Bool

    var body: some View {
        let node = hovered ?? root
        VStack(spacing: 4) {
            if showsBack {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(Theme.cyan)
                Text(String(localized: "Back to parent folder"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            } else {
                Text(node === root ? root.displayName : node.name)
                    .font(.system(.callout, design: .rounded).weight(.semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                Text(Fmt.bytes(node.size))
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .monospacedDigit()
                if node !== root, root.size > 0 {
                    Text(String(localized: "\(Fmt.percent(Double(node.size) / Double(root.size))) · \(Fmt.count(node.fileCount)) files"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text(String(localized: "\(Fmt.count(node.fileCount)) files"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
