//
//  Components.swift
//  DiskGlade
//
//  Created by Doğa Erdemir on 19.10.2026.
//

import SwiftUI

struct AuroraBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        LinearGradient(
            colors: scheme == .dark
                ? [Color(hex: 0x111426), Color(hex: 0x19182D), Color(hex: 0x0D1D29)]
                : [Color(hex: 0xF5F6FC), Color(hex: 0xF0F1FA), Color(hex: 0xEDF6FA)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

struct CardBackground: ViewModifier {
    var padding: CGFloat
    var radius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .padding(padding)
            .background(Theme.cardFill, in: shape)
            .overlay(shape.strokeBorder(Theme.cardStroke, lineWidth: 1))
    }
}

extension View {
    func card(padding: CGFloat = 20, radius: CGFloat = 22) -> some View {
        modifier(CardBackground(padding: padding, radius: radius))
    }
}

struct IconBadge: View {
    let symbol: String
    let tint: Color
    var size: CGFloat = 32

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
            .fill(LinearGradient(
                colors: [tint, tint.mix(with: .black, by: 0.28)],
                startPoint: .top,
                endPoint: .bottom
            ))
            .overlay(
                RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                    .strokeBorder(.white.opacity(0.18), lineWidth: 0.5)
            )
            .overlay(
                Image(systemName: symbol)
                    .font(.system(size: size * 0.46, weight: .semibold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.2), radius: 1, y: 1)
            )
            .frame(width: size, height: size)
            .shadow(color: tint.opacity(0.35), radius: size * 0.2, y: size * 0.08)
    }
}

struct ScreenHeader<Trailing: View>: View {
    let title: String
    let subtitle: String
    let symbol: String
    let tint: Color
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            IconBadge(symbol: symbol, tint: tint, size: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(Theme.titleFont)
                Text(subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 12)
            trailing
        }
    }
}

extension ScreenHeader where Trailing == EmptyView {
    init(title: String, subtitle: String, symbol: String, tint: Color) {
        self.init(title: title, subtitle: subtitle, symbol: symbol, tint: tint) { EmptyView() }
    }
}

struct SizeBar: View {
    let fraction: Double
    var tint: Color
    var height: CGFloat = 6

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule()
                    .fill(tint.gradient)
                    .frame(width: proxy.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(height: height)
    }
}

struct InfoChip: View {
    let symbol: String
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .foregroundStyle(.secondary)
            Text(text)
        }
        .font(.caption.weight(.medium))
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(.white.opacity(0.07), in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.06)))
    }
}

struct StatBlock: View {
    let value: String
    let label: String
    var alignment: HorizontalAlignment = .center

    var body: some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .contentTransition(.numericText())
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct LegendDot: View {
    let color: Color
    var size: CGFloat = 9

    var body: some View {
        Circle()
            .fill(color.gradient)
            .frame(width: size, height: size)
    }
}

struct CheckToggle: View {
    let state: SelectionState
    let action: () -> Void

    init(isOn: Bool, action: @escaping () -> Void) {
        self.state = isOn ? .all : .none
        self.action = action
    }

    init(state: SelectionState, action: @escaping () -> Void) {
        self.state = state
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(state == .none ? Color.primary.opacity(0.06) : Theme.violet)
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(state == .none ? Color.primary.opacity(0.32) : Color.white.opacity(0.2), lineWidth: 1)
                if state != .none {
                    Image(systemName: state == .all ? "checkmark" : "minus")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 18, height: 18)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct HoverCardButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HoverCardBody(configuration: configuration)
    }

    private struct HoverCardBody: View {
        let configuration: ButtonStyleConfiguration
        @State private var hovering = false

        var body: some View {
            configuration.label
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(.white.opacity(hovering ? 0.22 : 0), lineWidth: 1)
                )
                .scaleEffect(configuration.isPressed ? 0.985 : (hovering ? 1.01 : 1))
                .animation(.spring(duration: 0.25), value: hovering)
                .animation(.spring(duration: 0.2), value: configuration.isPressed)
                .onHover { hovering = $0 }
        }
    }
}

struct RowHoverStyle: ViewModifier {
    var isHighlighted: Bool
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(isHighlighted ? 0.10 : (hovering ? 0.06 : 0)))
            )
            .onHover { hovering = $0 }
    }
}

extension View {
    func rowHover(highlighted: Bool = false) -> some View {
        modifier(RowHoverStyle(isHighlighted: highlighted))
    }
}

struct FileIcon: View {
    let image: NSImage
    var size: CGFloat = 20

    var body: some View {
        Image(nsImage: image)
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
    }
}

struct ScanRequiredView: View {
    @Environment(AppStore.self) private var store
    let item: SidebarItem

    var body: some View {
        VStack(spacing: 20) {
            IconBadge(symbol: item.symbol, tint: item.tint, size: 76)
            VStack(spacing: 8) {
                Text(item.title)
                    .font(Theme.titleFont)
                Text(item.summary)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }
            if store.isScanning {
                ScanProgressInline()
            } else {
                VStack(spacing: 10) {
                    Button {
                        store.startScan()
                    } label: {
                        Label(String(localized: "Start Scan"), systemImage: "sparkles")
                            .font(.headline)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(Theme.violet)
                    .controlSize(.large)
                    Text(String(localized: "Scan location — \(Fmt.path(store.scanRoot))"))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct ScanProgressInline: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        VStack(spacing: 10) {
            ProgressView()
                .controlSize(.regular)
            Text(String(localized: "\(Fmt.count(store.progressFiles)) files · \(Fmt.bytes(store.progressBytes))"))
                .font(.callout.weight(.medium))
                .monospacedDigit()
            Text(Fmt.path(store.progressPath))
                .font(.caption)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: 420)
        }
    }
}

struct EmptyStateView: View {
    let symbol: String
    let tint: Color
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 14) {
            IconBadge(symbol: symbol, tint: tint, size: 60)
            Text(title)
                .font(.title3.weight(.bold))
            Text(message)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct FilterChip: View {
    let title: String
    var symbol: String?
    var tint: Color = Theme.violet
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isSelected ? .white : tint)
                }
                Text(title)
                    .font(.caption.weight(.semibold))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(
                Capsule().fill(isSelected ? AnyShapeStyle(tint.gradient) : AnyShapeStyle(Color.primary.opacity(0.06)))
            )
            .overlay(Capsule().strokeBorder(.white.opacity(isSelected ? 0.2 : 0.08)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
