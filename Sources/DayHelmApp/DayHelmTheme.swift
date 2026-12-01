import AppKit
import SwiftUI

enum DayHelmColors {
    static let primaryBlue = Color(hex: "#3B82F6")
    static let successEmerald = Color(hex: "#10B981")
    static let warningAmber = Color(hex: "#F59E0B")
    static let amberButtonInk = Color(hex: "#0F172A")
    static let destructiveRed = Color(hex: "#EF4444")
    static let violetAccent = Color(hex: "#8B5CF6")

    // Adaptive surface tokens for Light & Dark macOS appearances
    static let cardBackground = Color(nsColor: .controlBackgroundColor).opacity(0.68)
    static let cardBorder = Color.primary.opacity(0.09)
    static let subtleSurface = Color.primary.opacity(0.04)
    static let subtleSurfaceHover = Color.primary.opacity(0.085)
    static let subtleBorder = Color.primary.opacity(0.08)

    static let taskPalette: [(hex: String, name: String)] = [
        ("#3B82F6", "推进蓝"),
        ("#10B981", "达标绿"),
        ("#F59E0B", "琥珀橙"),
        ("#8B5CF6", "紫罗兰"),
        ("#EC4899", "玫瑰红"),
        ("#06B6D4", "仪表青")
    ]
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (59, 130, 246)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}

struct TelemetrySectionCard<Content: View>: View {
    var fillHeight: Bool = false
    var padding: CGFloat = 14
    var cornerRadius: CGFloat = 10
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, maxHeight: fillHeight ? .infinity : nil, alignment: .topLeading)
            .background(
                DayHelmColors.cardBackground,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(DayHelmColors.cardBorder, lineWidth: 0.75)
            )
    }
}

struct TelemetryProgressBar: View {
    let ratio: Double
    let color: Color
    var trackColor: Color? = nil
    var height: CGFloat = 6
    var cornerRadius: CGFloat = 3
    var minWidthWhenPositive: CGFloat = 4
    var isPositive: Bool = true
    var targetMarkerRatio: Double? = nil

    var body: some View {
        let clampedRatio = min(1.0, max(0.0, ratio))
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(trackColor ?? color.opacity(0.13))

                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(color)
                    .frame(width: isPositive && clampedRatio > 0
                           ? max(minWidthWhenPositive, geo.size.width * clampedRatio)
                           : 0)

                if let marker = targetMarkerRatio {
                    let clampedMarker = min(1.0, max(0.0, marker))
                    Rectangle()
                        .fill(Color.primary.opacity(0.36))
                        .frame(width: 1.5, height: height)
                        .offset(x: max(0, min(geo.size.width - 1.5, geo.size.width * clampedMarker - 0.75)))
                }
            }
        }
        .frame(height: height)
    }
}

struct TelemetryHoverButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = 6
    var normalBackground: Color = Color.primary.opacity(0.055)
    var hoverBackground: Color = Color.primary.opacity(0.11)
    var borderColor: Color = Color.primary.opacity(0.08)
    var hoverBorderColor: Color? = Color.primary.opacity(0.16)

    @State private var isHovered: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                configuration.isPressed
                    ? hoverBackground.opacity(1.15)
                    : (isHovered ? hoverBackground : normalBackground),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        isHovered ? (hoverBorderColor ?? borderColor) : borderColor,
                        lineWidth: 0.5
                    )
            )
            .opacity(configuration.isPressed ? 0.86 : 1.0)
            .animation(.easeOut(duration: 0.12), value: isHovered)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

struct TelemetryHoverHighlightModifier: ViewModifier {
    var cornerRadius: CGFloat = 7
    var normalBackground: Color = Color.clear
    var hoverBackground: Color = Color.primary.opacity(0.05)
    var normalBorder: Color = Color.clear
    var hoverBorder: Color = Color.primary.opacity(0.10)

    @State private var isHovered: Bool = false

    func body(content: Content) -> some View {
        content
            .background(
                isHovered ? hoverBackground : normalBackground,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(isHovered ? hoverBorder : normalBorder, lineWidth: 0.75)
            )
            .animation(.easeOut(duration: 0.12), value: isHovered)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

extension View {
    func telemetryHoverHighlight(
        cornerRadius: CGFloat = 7,
        normalBackground: Color = Color.clear,
        hoverBackground: Color = Color.primary.opacity(0.05),
        normalBorder: Color = Color.clear,
        hoverBorder: Color = Color.primary.opacity(0.10)
    ) -> some View {
        modifier(TelemetryHoverHighlightModifier(
            cornerRadius: cornerRadius,
            normalBackground: normalBackground,
            hoverBackground: hoverBackground,
            normalBorder: normalBorder,
            hoverBorder: hoverBorder
        ))
    }
}
