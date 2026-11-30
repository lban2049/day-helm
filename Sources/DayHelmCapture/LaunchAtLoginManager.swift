import Foundation

public enum LaunchAtLoginState: Equatable, Sendable {
    case disabled
    case enabled(executablePath: String)
    case enabledTargetMissing(executablePath: String)
}

public enum LaunchAtLoginError: LocalizedError, Sendable {
    case appBundleNotInstalled
    case invalidPlistFormat
    case ioFailure(String)

    public var errorDescription: String? {
        switch self {
        case .appBundleNotInstalled:
            return "未找到已安装的 DayHelm.app（请先安装到 /Applications/DayHelm.app 后再开启开机自启动）。"
        case .invalidPlistFormat:
            return "无法生成或解析 LaunchAgent 配置文件。"
        case .ioFailure(let message):
            return "更新开机自启动配置失败：\(message)"
        }
    }
}

public protocol LaunchAtLoginManaging: AnyObject, Sendable {
    var plistURL: URL { get }
    func currentState() -> LaunchAtLoginState
    func isEnabled() -> Bool
    @discardableResult
    func setEnabled(_ enabled: Bool) throws -> LaunchAtLoginState
}

/// Safe in-memory implementation used by synthetic demo mode and unit tests that do not
/// explicitly inject a temporary-directory `LaunchAgentLoginManager`.
public final class NoOpLaunchAtLoginManager: LaunchAtLoginManaging, @unchecked Sendable {
    public let plistURL: URL
    private let lock = NSLock()
    private var state: LaunchAtLoginState
    private let simulatedExecutablePath: String

    public init(
        initialEnabled: Bool = false,
        simulatedExecutablePath: String = "/Applications/DayHelm.app/Contents/MacOS/DayHelm",
        plistURL: URL = FileManager.default.temporaryDirectory.appendingPathComponent("com.dayhelm.app.noop.plist")
    ) {
        self.plistURL = plistURL
        self.simulatedExecutablePath = simulatedExecutablePath
        self.state = initialEnabled ? .enabled(executablePath: simulatedExecutablePath) : .disabled
    }

    public func currentState() -> LaunchAtLoginState {
        lock.withLock { state }
    }

    public func isEnabled() -> Bool {
        if case .enabled = currentState() {
            return true
        }
        return false
    }

    @discardableResult
    public func setEnabled(_ enabled: Bool) throws -> LaunchAtLoginState {
        lock.withLock {
            state = enabled ? .enabled(executablePath: simulatedExecutablePath) : .disabled
            return state
        }
    }
}

/// Manages `~/Library/LaunchAgents/<bundle-id>.plist` for reliable Launch at Login with
/// ad-hoc or locally self-signed `/Applications/DayHelm.app` builds (see ADR 014).
public final class LaunchAgentLoginManager: LaunchAtLoginManaging, Sendable {
    public static let defaultBundleIdentifier = "com.dayhelm.app"

    public let bundleIdentifier: String
    public let launchAgentsDirectory: URL
    public let plistURL: URL
    private let executableResolver: @Sendable () -> String?
    private let makeFileManager: @Sendable () -> FileManager

    public init(
        bundleIdentifier: String = LaunchAgentLoginManager.defaultBundleIdentifier,
        launchAgentsDirectory: URL = LaunchAgentLoginManager.defaultLaunchAgentsDirectory,
        executableResolver: (@Sendable () -> String?)? = nil,
        fileManagerProvider: @escaping @Sendable () -> FileManager = { .default }
    ) {
        let trimmedId = bundleIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        self.bundleIdentifier = trimmedId.isEmpty ? Self.defaultBundleIdentifier : trimmedId
        self.launchAgentsDirectory = launchAgentsDirectory
        self.plistURL = launchAgentsDirectory.appendingPathComponent("\(self.bundleIdentifier).plist", isDirectory: false)
        self.makeFileManager = fileManagerProvider
        self.executableResolver = executableResolver ?? {
            Self.resolveExecutablePath()
        }
    }

    public static var defaultLaunchAgentsDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
    }

    public static var defaultCandidateExecutablePaths: [String] {
        let homeApps = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Applications/DayHelm.app/Contents/MacOS/DayHelm")
            .path
        return [
            "/Applications/DayHelm.app/Contents/MacOS/DayHelm",
            homeApps
        ]
    }

    /// Resolves the target executable inside a packaged `DayHelm.app` bundle.
    /// Prefers an installed non-build bundle (e.g. `/Applications/DayHelm.app` or `~/Applications/DayHelm.app`)
    /// over transient repository `build/DayHelm.app` artifacts or raw SwiftPM binaries.
    public static func resolveExecutablePath(
        currentBundleURL: URL = Bundle.main.bundleURL,
        currentExecutablePath: String? = Bundle.main.executableURL?.path,
        candidateExecutablePaths: [String] = defaultCandidateExecutablePaths,
        fileManager: FileManager = .default
    ) -> String? {
        let isRunningAppBundle = currentBundleURL.pathExtension.lowercased() == "app"
        let isBuildArtifact = isBuildArtifactAppBundle(currentBundleURL)

        if isRunningAppBundle,
           !isBuildArtifact,
           let execPath = currentExecutablePath,
           fileManager.isExecutableFile(atPath: execPath) {
            return execPath
        }

        for candidate in candidateExecutablePaths where fileManager.isExecutableFile(atPath: candidate) {
            return candidate
        }

        if isRunningAppBundle,
           let execPath = currentExecutablePath,
           fileManager.isExecutableFile(atPath: execPath) {
            return execPath
        }

        return nil
    }

    private static func isBuildArtifactAppBundle(_ bundleURL: URL) -> Bool {
        let standardized = bundleURL.standardizedFileURL.path
        if standardized.contains("/.build/") {
            return true
        }
        let parentName = bundleURL.deletingLastPathComponent().lastPathComponent
        return parentName == "build"
    }

    public func currentState() -> LaunchAtLoginState {
        let fm = makeFileManager()
        guard fm.fileExists(atPath: plistURL.path),
              let data = try? Data(contentsOf: plistURL),
              let raw = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let dict = raw as? [String: Any] else {
            return .disabled
        }

        if let runAtLoad = dict["RunAtLoad"] as? Bool, !runAtLoad {
            return .disabled
        }

        let execPath: String?
        if let args = dict["ProgramArguments"] as? [String], let first = args.first, !first.isEmpty {
            execPath = first
        } else if let program = dict["Program"] as? String, !program.isEmpty {
            execPath = program
        } else {
            execPath = nil
        }

        guard let execPath else {
            return .disabled
        }

        if fm.isExecutableFile(atPath: execPath) {
            return .enabled(executablePath: execPath)
        }
        return .enabledTargetMissing(executablePath: execPath)
    }

    public func isEnabled() -> Bool {
        switch currentState() {
        case .enabled, .enabledTargetMissing:
            return true
        case .disabled:
            return false
        }
    }

    @discardableResult
    public func setEnabled(_ enabled: Bool) throws -> LaunchAtLoginState {
        let fm = makeFileManager()
        if !enabled {
            if fm.fileExists(atPath: plistURL.path) {
                do {
                    try fm.removeItem(at: plistURL)
                } catch {
                    throw LaunchAtLoginError.ioFailure(error.localizedDescription)
                }
            }
            return .disabled
        }

        guard let executablePath = executableResolver(), !executablePath.isEmpty else {
            throw LaunchAtLoginError.appBundleNotInstalled
        }

        do {
            if !fm.fileExists(atPath: launchAgentsDirectory.path) {
                try fm.createDirectory(at: launchAgentsDirectory, withIntermediateDirectories: true)
            }
        } catch {
            throw LaunchAtLoginError.ioFailure(error.localizedDescription)
        }

        let plistDict: [String: Any] = [
            "Label": bundleIdentifier,
            "ProgramArguments": [executablePath],
            "AssociatedBundleIdentifiers": [bundleIdentifier],
            "RunAtLoad": true,
            "LimitLoadToSessionType": ["Aqua"],
            "ProcessType": "Interactive"
        ]

        let data: Data
        do {
            data = try PropertyListSerialization.data(fromPropertyList: plistDict, format: .xml, options: 0)
        } catch {
            throw LaunchAtLoginError.invalidPlistFormat
        }

        do {
            try data.write(to: plistURL, options: .atomic)
        } catch {
            throw LaunchAtLoginError.ioFailure(error.localizedDescription)
        }

        return .enabled(executablePath: executablePath)
    }
}
