import Foundation

protocol DisplayEngine {
    func isAvailable() -> Bool
    func binaryURL() -> URL?
    func listDisplays() throws -> String
    func applyProfileSegments(_ segments: [String]) throws
}

enum DisplayEngineError: LocalizedError {
    case binaryNotFound
    case commandFailed(exitCode: Int32, stderr: String)
    case emptyProfile

    var errorDescription: String? {
        switch self {
        case .binaryNotFound:
            return "displayplacer binary not found."
        case .commandFailed(let exitCode, let stderr):
            if stderr.isEmpty {
                return "displayplacer failed with exit code \(exitCode)."
            }
            return "displayplacer failed with exit code \(exitCode): \(stderr)"
        case .emptyProfile:
            return "Display profile is empty."
        }
    }
}

final class DisplayplacerEngine: DisplayEngine {
    private let runner: ProcessRunner
    private let logger: AppLogger
    private let preferredBinaryPath: String?

    init(
        runner: ProcessRunner,
        logger: AppLogger,
        preferredBinaryPath: String? = nil
    ) {
        self.runner = runner
        self.logger = logger
        self.preferredBinaryPath = preferredBinaryPath
    }

    func isAvailable() -> Bool {
        binaryURL() != nil
    }

    func binaryURL() -> URL? {
        let fileManager = FileManager.default

        if let preferredBinaryPath,
           fileManager.isExecutableFile(atPath: preferredBinaryPath) {
            return URL(fileURLWithPath: preferredBinaryPath)
        }

        let fixedCandidates = [
            "/opt/homebrew/bin/displayplacer",
            "/usr/local/bin/displayplacer",
            "/opt/homebrew/sbin/displayplacer",
            "/usr/local/sbin/displayplacer",
        ]

        if let fixed = fixedCandidates.first(where: fileManager.isExecutableFile(atPath:)) {
            return URL(fileURLWithPath: fixed)
        }

        let pathEntries = (ProcessInfo.processInfo.environment["PATH"] ?? "")
            .split(separator: ":")
            .map(String.init)
        for entry in pathEntries {
            let candidate = URL(fileURLWithPath: entry).appendingPathComponent("displayplacer")
            if fileManager.isExecutableFile(atPath: candidate.path) {
                return candidate
            }
        }

        return nil
    }

    func listDisplays() throws -> String {
        guard let executable = binaryURL() else {
            throw DisplayEngineError.binaryNotFound
        }

        let result = try runner.run(executableURL: executable, arguments: ["list"])
        if result.exitCode != 0 {
            throw DisplayEngineError.commandFailed(exitCode: result.exitCode, stderr: result.stderr.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        logger.debug("displayplacer list completed in \(String(format: "%.3f", result.duration))s")
        return result.stdout
    }

    func applyProfileSegments(_ segments: [String]) throws {
        guard !segments.isEmpty else {
            throw DisplayEngineError.emptyProfile
        }
        guard let executable = binaryURL() else {
            throw DisplayEngineError.binaryNotFound
        }

        let result = try runner.run(executableURL: executable, arguments: segments)
        logger.debug("displayplacer apply completed in \(String(format: "%.3f", result.duration))s")

        if result.exitCode != 0 {
            throw DisplayEngineError.commandFailed(
                exitCode: result.exitCode,
                stderr: result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            )
        }
    }
}
