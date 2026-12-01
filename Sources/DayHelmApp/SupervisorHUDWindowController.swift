import AppKit
import Combine
import DayHelmCapture
import DayHelmCore
import SwiftUI

private final class NonActivatingPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class SupervisorHUDWindowController {
    private let panelWidth: CGFloat = 350
    private var panel: NonActivatingPanel?
    private var cancellable: AnyCancellable?
    private weak var coordinator: HybridActivityCoordinator?

    init(coordinator: HybridActivityCoordinator) {
        self.coordinator = coordinator
        self.cancellable = coordinator.$activeAlert
            .receive(on: DispatchQueue.main)
            .sink { [weak self] alert in
                if let alert {
                    self?.show(alert: alert)
                } else {
                    self?.hide()
                }
            }
    }

    func show(alert: SupervisorAlert) {
        guard let coordinator else { return }

        let contentView = SupervisorHUDToastView(
            alert: alert,
            onAction: { [weak coordinator] action in
                coordinator?.handleAlertAction(action)
            },
            onClose: { [weak coordinator] in
                coordinator?.handleAlertAction(.dismiss(label: "关闭"))
            }
        )

        let hosting = NSHostingView(rootView: contentView)
        hosting.setFrameSize(NSSize(width: panelWidth, height: 10))
        let fittingSize = hosting.fittingSize
        let height = max(96, fittingSize.height)
        hosting.frame = NSRect(x: 0, y: 0, width: panelWidth, height: height)

        let wasVisible = panel?.isVisible ?? false
        let targetPanel: NonActivatingPanel
        if let existing = panel {
            targetPanel = existing
        } else {
            let created = NonActivatingPanel(
                contentRect: NSRect(x: 0, y: 0, width: panelWidth, height: height),
                styleMask: [.nonactivatingPanel, .borderless],
                backing: .buffered,
                defer: false
            )
            created.level = .floating
            created.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            created.isOpaque = false
            created.backgroundColor = .clear
            created.hasShadow = true
            created.hidesOnDeactivate = false
            created.becomesKeyOnlyIfNeeded = true
            self.panel = created
            targetPanel = created
        }

        targetPanel.contentView = hosting
        guard let finalFrame = targetFrame(size: NSSize(width: panelWidth, height: height)) else {
            targetPanel.orderFrontRegardless()
            return
        }

        if !wasVisible {
            var startFrame = finalFrame
            startFrame.origin.x += 16
            targetPanel.setFrame(startFrame, display: false)
            targetPanel.alphaValue = 0.0
            targetPanel.orderFrontRegardless()

            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.22
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                targetPanel.animator().alphaValue = 1.0
                targetPanel.animator().setFrame(finalFrame, display: true)
            }
        } else {
            targetPanel.alphaValue = 1.0
            targetPanel.setFrame(finalFrame, display: true)
            targetPanel.orderFrontRegardless()
        }
    }

    func hide() {
        guard let panel, panel.isVisible else {
            panel?.orderOut(nil)
            return
        }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let currentPanel = self?.panel, currentPanel.alphaValue <= 0.05 else { return }
                currentPanel.orderOut(nil)
                currentPanel.alphaValue = 1.0
            }
        })
    }

    private func targetFrame(size: NSSize) -> NSRect? {
        let screen = NSScreen.main ?? NSScreen.screens.first
        guard let visibleFrame = screen?.visibleFrame else { return nil }
        let originX = visibleFrame.maxX - size.width - 16
        let originY = visibleFrame.maxY - size.height - 12
        return NSRect(origin: NSPoint(x: originX, y: originY), size: size)
    }
}

struct SupervisorHUDToastView: View {
    let alert: SupervisorAlert
    let onAction: (SupervisorAction) -> Void
    let onClose: () -> Void

    private var accentColor: Color {
        switch alert.kind {
        case .quotaCapReached:
            return DayHelmColors.warningAmber
        case .quotaTargetMet:
            return DayHelmColors.successEmerald
        case .taskDrift, .highFrequencySwitch, .unassignedActivePrompt:
            return DayHelmColors.primaryBlue
        }
    }

    private var primaryButtonForeground: Color {
        switch alert.kind {
        case .quotaCapReached:
            return DayHelmColors.amberButtonInk
        case .quotaTargetMet, .taskDrift, .highFrequencySwitch, .unassignedActivePrompt:
            return .white
        }
    }

    private var badgeInfo: (text: String, icon: String) {
        switch alert.kind {
        case .quotaCapReached:
            return ("配额到点", "clock.badge.exclamationmark")
        case .quotaTargetMet:
            return ("保底达标", "checkmark.circle.fill")
        case .taskDrift:
            return ("项目偏离", "arrow.triangle.turn.up.right.diamond")
        case .highFrequencySwitch:
            return ("高频切换", "arrow.triangle.branch")
        case .unassignedActivePrompt:
            return ("未指定专注", "scope")
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            Rectangle()
                .fill(accentColor)
                .frame(width: 4)

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3.5) {
                        HStack(spacing: 6) {
                            HStack(spacing: 4) {
                                Image(systemName: badgeInfo.icon)
                                    .font(.system(size: 9.5, weight: .semibold))
                                Text(badgeInfo.text)
                                    .font(.system(size: 10, weight: .semibold))
                            }
                            .foregroundStyle(accentColor)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2)
                            .background(accentColor.opacity(0.14), in: Capsule())

                            Spacer()

                            Button(action: onClose) {
                                Image(systemName: "xmark")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 20, height: 20)
                            }
                            .buttonStyle(TelemetryHoverButtonStyle(cornerRadius: 5, normalBackground: .clear, borderColor: .clear))
                            .help("关闭提醒")
                        }

                        Text(alert.title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Text(alert.message)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if !alert.actions.isEmpty {
                    HStack(spacing: 6) {
                        ForEach(Array(alert.actions.enumerated()), id: \.offset) { index, action in
                            Button(action: { onAction(action) }) {
                                Text(actionLabel(action))
                                    .font(.system(size: 11, weight: index == 0 ? .semibold : .medium))
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .foregroundStyle(index == 0 ? primaryButtonForeground : Color.primary)
                            }
                            .buttonStyle(TelemetryHoverButtonStyle(
                                cornerRadius: 6,
                                normalBackground: index == 0 ? accentColor : Color.primary.opacity(0.075),
                                hoverBackground: index == 0 ? accentColor.opacity(0.88) : Color.primary.opacity(0.13),
                                borderColor: index == 0 ? Color.clear : Color.primary.opacity(0.08),
                                hoverBorderColor: index == 0 ? Color.clear : Color.primary.opacity(0.16)
                            ))
                        }
                    }
                    .padding(.top, 2)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 11)
        }
        .frame(width: 350)
        .background(.ultraThickMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
        )
        .shadow(color: Color.black.opacity(0.22), radius: 14, x: 0, y: 6)
    }

    private func actionLabel(_ action: SupervisorAction) -> String {
        switch action {
        case .switchTask(_, let label),
             .snooze(_, let label),
             .pauseFocus(let label),
             .dismiss(let label):
            return label
        }
    }
}
