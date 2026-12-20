//
//  Theme.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

enum Theme {
    static let violet = Color(hex: 0x7C6CFF)
    static let cyan = Color(hex: 0x2BD4F0)
    static let pink = Color(hex: 0xFF5C8A)
    static let mint = Color(hex: 0x34E0A1)
    static let orange = Color(hex: 0xFF9F43)
    static let yellow = Color(hex: 0xF7C948)
    static let blue = Color(hex: 0x4F8BFF)

    static let background = Color(nsColor: .windowBackgroundColor)
    static let cardFill = Color(nsColor: .controlBackgroundColor).opacity(0.56)
    static let cardStroke = Color.primary.opacity(0.09)
    static let track = Color.primary.opacity(0.09)

    static let accentGradient = LinearGradient(
        colors: [violet, cyan],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let orbGradient = AngularGradient(
        colors: [cyan, violet, pink, orange, cyan],
        center: .center
    )

    static let titleFont = Font.system(size: 26, weight: .bold, design: .rounded)
    static let bigNumberFont = Font.system(size: 28, weight: .bold, design: .rounded)
}

enum LensPalette {
    static let hues: [Double] = [0.58, 0.75, 0.92, 0.07, 0.14, 0.40, 0.49, 0.67, 0.84, 0.01, 0.53, 0.25]

    static func hue(at index: Int) -> Double {
        hues[index % hues.count]
    }

    static func color(hue: Double, depth: Int, variant: Int = 0) -> Color {
        let saturation = max(0.28, 0.66 - Double(depth - 1) * 0.12)
        let brightness = min(1, max(0.45, 0.97 - Double(depth - 1) * 0.11 - (variant % 2 == 0 ? 0 : 0.06)))
        return Color(hue: hue, saturation: saturation, brightness: brightness)
    }

    static func color(for node: FileNode, hue: Double, depth: Int, variant: Int = 0) -> Color {
        if node.kind == .aggregate { return Color.secondary.opacity(0.32) }
        if node.isRestricted && node.size == 0 { return Color(white: 0.32) }
        return color(hue: hue, depth: depth, variant: variant)
    }

    static func color(forChildAt index: Int, of node: FileNode) -> Color {
        guard node.children.indices.contains(index) else { return .gray }
        return color(for: node.children[index], hue: hue(at: index), depth: 1)
    }
}
