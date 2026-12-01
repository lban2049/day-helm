import AppKit
import DayHelmCapture
import DayHelmCore
import SwiftUI

@MainActor
enum ShowcaseRenderer {
    static func runIfRequested(arguments: [String]) -> Bool {
        guard let flagIdx = arguments.firstIndex(of: "--render-showcase") else {
            return false
        }
        let outputPath: String
        if flagIdx + 1 < arguments.count, !arguments[flagIdx + 1].hasPrefix("-") {
            outputPath = arguments[flagIdx + 1]
        } else {
            outputPath = FileManager.default.currentDirectoryPath + "/branding/screenshots"
        }
        let isLight = arguments.contains("--light")
        renderAll(to: URL(fileURLWithPath: outputPath, isDirectory: true), lightMode: isLight)
        return true
    }

    private static func renderAll(to dir: URL, lightMode: Bool) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)

        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let coordinator = HybridActivityCoordinator.makeSyntheticDemo()
        coordinator.setPopoverVisible(true)
        let appearance = NSAppearance(named: lightMode ? .aqua : .darkAqua)
        app.appearance = appearance

        // 1. MenuBar Popover (330pt wide, natural height)
        let popoverView = MenuBarPopoverView(coordinator: coordinator)
            .environment(\.colorScheme, lightMode ? .light : .dark)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.75)
            )
            .padding(18)

        render(
            view: popoverView,
            fixedWidth: 366,
            fixedHeight: nil,
            appearance: appearance,
            waitSeconds: 0.25,
            to: dir.appendingPathComponent("menubar-popover.png")
        )

        // 2. Floating Non-Activating HUD Toast
        let demoAlert = SupervisorAlert(
            id: "demo-showcase-alert",
            timestamp: Date(),
            kind: .quotaCapReached(taskId: "ecommerce-ops", minutes: 30, cap: 30),
            title: "【电商日常运营】已达到今日 30m 上限",
            message: "今天「电商做深」还差 38 分钟达标，建议现在换挡推进主线任务。",
            actions: [
                .switchTask(taskId: "ecommerce", label: "切到「电商做深」"),
                .snooze(minutes: 15, label: "+15m 收尾"),
                .pauseFocus(label: "转入休息")
            ]
        )
        let hudView = SupervisorHUDToastView(
            alert: demoAlert,
            onAction: { _ in },
            onClose: {}
        )
        .environment(\.colorScheme, lightMode ? .light : .dark)
        .padding(20)

        render(
            view: hudView,
            fixedWidth: 390,
            fixedHeight: nil,
            appearance: appearance,
            waitSeconds: 0.2,
            to: dir.appendingPathComponent("hud-toast.png")
        )

        // 3. Daily Stats Dashboard (with Unified Toolbar header)
        let statsNav = ActivityRecorderNavigationState()
        statsNav.activeSection = .dailyStats
        let statsWindowView = showcaseWindowShell(
            coordinator: coordinator,
            navState: statsNav,
            lightMode: lightMode
        )
        render(
            view: statsWindowView,
            fixedWidth: 960,
            fixedHeight: 820,
            appearance: appearance,
            waitSeconds: 0.55,
            to: dir.appendingPathComponent("daily-stats.png")
        )

        // 4. Tasks & Quota Settings View (with Unified Toolbar header)
        let tasksNav = ActivityRecorderNavigationState()
        tasksNav.activeSection = .tasks
        let tasksWindowView = showcaseWindowShell(
            coordinator: coordinator,
            navState: tasksNav,
            lightMode: lightMode
        )
        render(
            view: tasksWindowView,
            fixedWidth: 960,
            fixedHeight: 770,
            appearance: appearance,
            waitSeconds: 0.3,
            to: dir.appendingPathComponent("settings-tasks.png")
        )

        print("[DayHelm] Rendered showcase screenshots to \(dir.path)")
    }

    private static func showcaseWindowShell(
        coordinator: HybridActivityCoordinator,
        navState: ActivityRecorderNavigationState,
        lightMode: Bool
    ) -> some View {
        VStack(spacing: 0) {
            HStack {
                ActivityRecorderTitlebarNavView(coordinator: coordinator, navState: navState)
                Spacer()
                ActivityRecorderTitlebarStatusView(coordinator: coordinator, navState: navState)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color(nsColor: .windowBackgroundColor))

            Divider()

            ActivityRecorderView(coordinator: coordinator, navState: navState)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .environment(\.colorScheme, lightMode ? .light : .dark)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.75)
        )
    }

    private static func render<V: View>(
        view: V,
        fixedWidth: CGFloat,
        fixedHeight: CGFloat?,
        appearance: NSAppearance?,
        waitSeconds: TimeInterval,
        to url: URL
    ) {
        let hosting = NSHostingView(rootView: view)
        hosting.appearance = appearance

        let measuredHeight: CGFloat
        if let fixedHeight {
            measuredHeight = fixedHeight
        } else {
            hosting.setFrameSize(NSSize(width: fixedWidth, height: 10))
            measuredHeight = max(100, ceil(hosting.fittingSize.height))
        }

        let size = NSSize(width: fixedWidth, height: measuredHeight)
        hosting.frame = NSRect(origin: .zero, size: size)

        let window = NSWindow(
            contentRect: NSRect(origin: NSPoint(x: -10_000, y: -10_000), size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.appearance = appearance
        window.isOpaque = false
        window.backgroundColor = .clear
        window.contentView = hosting
        window.orderBack(nil)

        hosting.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: waitSeconds))
        hosting.layoutSubtreeIfNeeded()

        let scale = 2
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(size.width) * scale,
            pixelsHigh: Int(size.height) * scale,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        )!
        rep.size = size

        if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = ctx
            hosting.displayIgnoringOpacity(hosting.bounds, in: ctx)
            NSGraphicsContext.restoreGraphicsState()
        }

        if let pngData = rep.representation(using: .png, properties: [:]) {
            try? pngData.write(to: url, options: .atomic)
        }
        window.orderOut(nil)
    }
}
