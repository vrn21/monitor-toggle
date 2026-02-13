import Foundation

struct ProcessResult {
    let exitCode: Int32
    let stdout: String
    let stderr: String
    let duration: TimeInterval
}

enum ProcessRunnerError: LocalizedError {
    case launchFailed(String)
    case timedOut(TimeInterval)

    var errorDescription: String? {
        switch self {
        case .launchFailed(let message):
            return "Process launch failed: \(message)"
        case .timedOut(let seconds):
            return "Process timed out after \(Int(seconds)) seconds."
        }
    }
}

final class ProcessRunner {
    private let logger: AppLogger

    init(logger: AppLogger) {
        self.logger = logger
    }

    func run(
        executableURL: URL,
        arguments: [String],
        timeout: TimeInterval = 10
    ) throws -> ProcessResult {
        let process = Process()
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        let start = Date()

        process.executableURL = executableURL
        process.arguments = arguments
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        let completed = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in
            completed.signal()
        }

        do {
            try process.run()
        } catch {
            throw ProcessRunnerError.launchFailed(error.localizedDescription)
        }

        let waitResult = completed.wait(timeout: .now() + timeout)
        if waitResult == .timedOut {
            logger.warning("Timeout running command: \(executableURL.path) \(arguments.joined(separator: " "))")
            process.terminate()
            _ = completed.wait(timeout: .now() + 1)
            throw ProcessRunnerError.timedOut(timeout)
        }

        let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
        let duration = Date().timeIntervalSince(start)

        let stdout = String(data: stdoutData, encoding: .utf8) ?? ""
        let stderr = String(data: stderrData, encoding: .utf8) ?? ""

        return ProcessResult(
            exitCode: process.terminationStatus,
            stdout: stdout,
            stderr: stderr,
            duration: duration
        )
    }
}
