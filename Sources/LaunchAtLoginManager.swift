import Darwin
import Foundation

enum LaunchAtLoginError: LocalizedError {
    case notRunningFromAppBundle
    case executableNotFound
    case plistSerializationFailed
    case launchctlFailed(String)

    var errorDescription: String? {
        switch self {
        case .notRunningFromAppBundle:
            return "Launch at login can only be enabled when running from the packaged .app."
        case .executableNotFound:
            return "Unable to resolve app executable path."
        case .plistSerializationFailed:
            return "Unable to create launch agent configuration."
        case .launchctlFailed(let detail):
            return "launchctl failed: \(detail)"
        }
    }
}

final class LaunchAtLoginManager {
    private let logger: AppLogger
    private let runner: ProcessRunner
    private let label = "com.vrn21.monitor-toggle-app"

    init(logger: AppLogger) {
        self.logger = logger
        self.runner = ProcessRunner(logger: logger)
    }

    func isEnabled() -> Bool {
        FileManager.default.fileExists(atPath: launchAgentPlistURL().path)
    }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try enable()
        } else {
            try disable()
        }
    }

    private func enable() throws {
        let executableURL = try currentAppExecutableURL()
        let plistURL = launchAgentPlistURL()
        let domain = launchDomain()
        let launchAgentsDir = launchAgentsDirectoryURL()

        try FileManager.default.createDirectory(at: launchAgentsDir, withIntermediateDirectories: true)

        let plist: [String: Any] = [
            "Label": label,
            "ProgramArguments": [executableURL.path],
            "RunAtLoad": true,
            "KeepAlive": false,
            "ProcessType": "Background",
            "LimitLoadToSessionType": ["Aqua"],
        ]

        guard PropertyListSerialization.propertyList(plist, isValidFor: .xml) else {
            throw LaunchAtLoginError.plistSerializationFailed
        }

        let data = try PropertyListSerialization.data(
            fromPropertyList: plist,
            format: .xml,
            options: 0
        )
        try data.write(to: plistURL, options: .atomic)

        do {
            _ = try? runLaunchctl(["bootout", domain, plistURL.path], allowFailure: true)
            _ = try runLaunchctl(["bootstrap", domain, plistURL.path], allowFailure: false)
            _ = try? runLaunchctl(["kickstart", "-k", "\(domain)/\(label)"], allowFailure: true)
        } catch {
            try? FileManager.default.removeItem(at: plistURL)
            throw error
        }

        logger.info("Launch at login enabled using launch agent \(plistURL.path)")
    }

    private func disable() throws {
        let plistURL = launchAgentPlistURL()
        let domain = launchDomain()

        _ = try? runLaunchctl(["bootout", domain, plistURL.path], allowFailure: true)
        _ = try? runLaunchctl(["bootout", "\(domain)/\(label)"], allowFailure: true)

        if FileManager.default.fileExists(atPath: plistURL.path) {
            try FileManager.default.removeItem(at: plistURL)
        }

        logger.info("Launch at login disabled")
    }

    private func currentAppExecutableURL() throws -> URL {
        let bundleURL = Bundle.main.bundleURL
        guard bundleURL.pathExtension.lowercased() == "app" else {
            throw LaunchAtLoginError.notRunningFromAppBundle
        }

        guard let executableURL = Bundle.main.executableURL else {
            throw LaunchAtLoginError.executableNotFound
        }
        return executableURL.standardizedFileURL
    }

    private func launchAgentsDirectoryURL() -> URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("LaunchAgents", isDirectory: true)
    }

    private func launchAgentPlistURL() -> URL {
        launchAgentsDirectoryURL().appendingPathComponent("\(label).plist", isDirectory: false)
    }

    private func launchDomain() -> String {
        "gui/\(getuid())"
    }

    private func runLaunchctl(_ arguments: [String], allowFailure: Bool) throws -> ProcessResult {
        let executable = URL(fileURLWithPath: "/bin/launchctl")
        let result = try runner.run(executableURL: executable, arguments: arguments, timeout: 8)

        if result.exitCode != 0 && !allowFailure {
            let stderr = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            let detail = stderr.isEmpty ? "exit code \(result.exitCode)" : stderr
            throw LaunchAtLoginError.launchctlFailed(detail)
        }

        return result
    }
}
