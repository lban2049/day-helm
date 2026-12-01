import DayHelmCore
import SwiftUI

struct SpectrumRibbonCanvas: View {
    let segments: [SpectrumSegment]
    let height: CGFloat
    let cornerRadius: CGFloat
    @Binding var hoveredSegmentId: String?

    private static let segmentGap: CGFloat = 1.0

    var body: some View {
        GeometryReader { geo in
            let width = max(1.0, geo.size.width)
            let rects = Self.computeSegmentRects(
                segments: segments,
                totalWidth: width,
                height: height,
                gap: Self.segmentGap
            )

            Canvas { context, _ in
                for (segment, rect) in zip(segments, rects) {
                    guard rect.width > 0 else { continue }
                    switch segment.kind {
                    case .task(_, _, let colorHex):
                        context.fill(Path(rect), with: .color(Color(hex: colorHex)))
                    case .activityMode(let rawValue):
                        let hex = ActivityMode(rawValue: rawValue)?.colorHex ?? "#64748B"
                        context.fill(Path(rect), with: .color(Color(hex: hex)))
                    case .thrashing:
                        context.fill(Path(rect), with: .color(DayHelmColors.destructiveRed.opacity(0.28)))
                        context.drawLayer { layerCtx in
                            layerCtx.clip(to: Path(rect))
                            var hatch = Path()
                            var hx = rect.minX - rect.height
                            while hx < rect.maxX + rect.height {
                                hatch.move(to: CGPoint(x: hx, y: rect.maxY))
                                hatch.addLine(to: CGPoint(x: hx + rect.height, y: rect.minY))
                                hx += 6.0
                            }
                            layerCtx.stroke(
                                hatch,
                                with: .color(DayHelmColors.destructiveRed.opacity(0.88)),
                                lineWidth: 1.5
                            )
                        }
                    case .idle:
                        context.fill(Path(rect), with: .color(Color.secondary.opacity(0.22)))
                    case .unassigned:
                        context.fill(Path(rect), with: .color(Color.secondary.opacity(0.45)))
                    }

                    if hoveredSegmentId == segment.id {
                        context.stroke(
                            Path(rect.insetBy(dx: 0.5, dy: 0.5)),
                            with: .color(Color.white.opacity(0.92)),
                            lineWidth: 1.5
                        )
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.09), lineWidth: 0.5)
            )
            .onContinuousHover { phase in
                switch phase {
                case .active(let location):
                    hoveredSegmentId = Self.segmentId(
                        atX: location.x,
                        segments: segments,
                        rects: rects,
                        gap: Self.segmentGap
                    )
                case .ended:
                    hoveredSegmentId = nil
                }
            }
        }
        .frame(height: height)
    }

    /// Computes non-overflowing segment rectangles normalized to `totalWidth`.
    static func computeSegmentRects(
        segments: [SpectrumSegment],
        totalWidth: CGFloat,
        height: CGFloat,
        gap: CGFloat = 1.0
    ) -> [CGRect] {
        guard !segments.isEmpty else { return [] }
        let count = segments.count
        let totalGap = CGFloat(max(0, count - 1)) * gap
        let usableWidth = max(1.0, totalWidth - totalGap)
        let totalMinutes = max(0.001, segments.reduce(0.0) { $0 + max(0.0, $1.durationMinutes) })

        let minWidth = min(2.0, usableWidth / CGFloat(count))
        var widths = segments.map { seg -> CGFloat in
            let fraction = max(0.0, seg.durationMinutes) / totalMinutes
            return usableWidth * fraction
        }

        // Guarantee minimum visibility for tiny slices without overflowing totalWidth.
        var deficit: CGFloat = 0.0
        var surplusTotal: CGFloat = 0.0
        for i in 0..<count {
            if widths[i] < minWidth {
                deficit += (minWidth - widths[i])
                widths[i] = minWidth
            } else {
                surplusTotal += (widths[i] - minWidth)
            }
        }
        if deficit > 0 && surplusTotal > 0 {
            let scale = max(0.0, (surplusTotal - deficit) / surplusTotal)
            for i in 0..<count where widths[i] > minWidth {
                widths[i] = minWidth + (widths[i] - minWidth) * scale
            }
        }

        var rects: [CGRect] = []
        rects.reserveCapacity(count)
        var x: CGFloat = 0.0
        for i in 0..<count {
            let w = max(0.5, widths[i])
            rects.append(CGRect(x: x, y: 0, width: w, height: height))
            x += w + gap
        }
        return rects
    }

    static func segmentId(
        atX targetX: CGFloat,
        segments: [SpectrumSegment],
        rects: [CGRect],
        gap: CGFloat = 1.0
    ) -> String? {
        for (segment, rect) in zip(segments, rects) {
            if targetX >= rect.minX && targetX <= rect.maxX + gap {
                return segment.id
            }
        }
        return nil
    }
}

struct DaySpectrumRibbonView: View {
    let segments: [SpectrumSegment]
    let budgets: [TaskBudget]

    @State private var hoveredSegmentId: String?

    private var totalDurationMinutes: Double {
        let sum = segments.reduce(0.0) { $0 + max(0.0, $1.durationMinutes) }
        return max(sum, 1.0)
    }

    private var hoveredSegment: SpectrumSegment? {
        guard let hoveredSegmentId else { return nil }
        return segments.first(where: { $0.id == hoveredSegmentId })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("今日时间光谱")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: true, vertical: false)

                Spacer(minLength: 4)

                if let seg = hoveredSegment {
                    Text(Self.tooltipText(for: seg))
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Color.primary.opacity(0.065), in: Capsule())
                } else if let first = segments.first, let last = segments.last {
                    Text("\(Self.formatHHMM(first.startedAt)) – \(Self.formatHHMM(last.endedAt))")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(.tertiary)
                }
            }

            Group {
                if segments.isEmpty {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color.secondary.opacity(0.14))
                        .frame(height: 22)
                        .overlay(
                            Text("尚无活动轨迹")
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                        )
                } else {
                    SpectrumRibbonCanvas(
                        segments: segments,
                        height: 22,
                        cornerRadius: 4,
                        hoveredSegmentId: $hoveredSegmentId
                    )
                    .help(summaryTooltipText)
                }
            }

            legendRow
        }
    }

    private var summaryTooltipText: String {
        guard let first = segments.first, let last = segments.last else { return "" }
        let thrashCount = segments.filter {
            if case .thrashing = $0.kind { return true }
            return false
        }.count
        let totalMins = Int(totalDurationMinutes.rounded())
        return "\(Self.formatHHMM(first.startedAt))–\(Self.formatHHMM(last.endedAt)) · \(segments.count) 段 · \(totalMins)m"
            + (thrashCount > 0 ? " · 乱切 \(thrashCount) 段" : "")
    }

    private var legendModes: [ActivityMode] {
        var present = Set<ActivityMode>()
        for segment in segments {
            if case .activityMode(let rawValue) = segment.kind,
               let mode = ActivityMode(rawValue: rawValue) {
                present.insert(mode)
            }
        }
        return ActivityMode.allCases.filter { present.contains($0) }
    }

    private var hasUnassignedSegments: Bool {
        segments.contains {
            if case .unassigned = $0.kind { return true }
            return false
        }
    }

    private var hasThrashingSegments: Bool {
        segments.contains {
            if case .thrashing = $0.kind { return true }
            return false
        }
    }

    private var hasIdleSegments: Bool {
        segments.contains {
            if case .idle = $0.kind { return true }
            return false
        }
    }

    private var legendRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(budgets) { budget in
                    HStack(spacing: 3) {
                        Circle()
                            .fill(Color(hex: budget.colorHex))
                            .frame(width: 6, height: 6)
                        Text(shortLabel(for: budget))
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                ForEach(legendModes, id: \.rawValue) { mode in
                    HStack(spacing: 3) {
                        Circle()
                            .fill(Color(hex: mode.colorHex))
                            .frame(width: 6, height: 6)
                        Text(mode.compactLabel)
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                if hasUnassignedSegments {
                    HStack(spacing: 3) {
                        Circle()
                            .fill(Color.secondary.opacity(0.45))
                            .frame(width: 6, height: 6)
                        Text("未指定")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                if hasThrashingSegments || segments.isEmpty {
                    HStack(spacing: 3) {
                        ThrashingHatchView()
                            .frame(width: 8, height: 8)
                            .clipShape(RoundedRectangle(cornerRadius: 1.5))
                        Text("乱切")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                    }
                }
                if hasIdleSegments || segments.isEmpty {
                    HStack(spacing: 3) {
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(Color.secondary.opacity(0.28))
                            .frame(width: 8, height: 8)
                        Text("空闲")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func shortLabel(for budget: TaskBudget) -> String {
        if let short = budget.shortName?.trimmingCharacters(in: .whitespacesAndNewlines), !short.isEmpty {
            return short
        }
        let name = budget.displayName
        // Preserve leading ASCII word (e.g. "Hermes", "Infra") when followed by space + CJK
        if let spaceIdx = name.firstIndex(of: " "), spaceIdx > name.startIndex {
            let firstToken = String(name[..<spaceIdx])
            if firstToken.count <= 8 && firstToken.allSatisfy({ $0.isASCII }) {
                return firstToken
            }
        }
        if name.count <= 5 { return name }
        return String(name.prefix(4))
    }

    private static let hhmmFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = DayHelmDateFormatting.shanghaiTimeZone
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    static func formatHHMM(_ date: Date) -> String {
        hhmmFormatter.string(from: date)
    }

    static func tooltipText(for segment: SpectrumSegment) -> String {
        let range = "\(formatHHMM(segment.startedAt))–\(formatHHMM(segment.endedAt))"
        let mins = String(format: "%.0fm", segment.durationMinutes)
        switch segment.kind {
        case .task(_, let displayName, _):
            return "\(displayName) · \(mins) (\(range))"
        case .activityMode(let rawValue):
            let label = ActivityMode(rawValue: rawValue)?.displayName ?? rawValue
            return "\(label) · \(mins) (\(range))"
        case .thrashing(let switchCount):
            return "高频乱切 (\(switchCount)次) · \(mins) (\(range))"
        case .idle:
            return "空闲/离开 · \(mins) (\(range))"
        case .unassigned:
            return "未指定专注 · \(mins) (\(range))"
        }
    }
}

struct ThrashingHatchView: View {
    var body: some View {
        Canvas { context, size in
            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .color(DayHelmColors.destructiveRed.opacity(0.28))
            )
            var path = Path()
            let step: CGFloat = 5
            var x: CGFloat = -size.height
            while x < size.width + size.height {
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                x += step
            }
            context.stroke(
                path,
                with: .color(DayHelmColors.destructiveRed.opacity(0.9)),
                lineWidth: 1.5
            )
        }
    }
}
