import Foundation

enum LogLevel: String {
    case info = "INFO"
    case warning = "WARN"
    case error = "ERROR"
    case debug = "DEBUG"
}

final class AppLogger {
    private let queue = DispatchQueue(label: "com.monitortoggle.logger", qos: .utility)
    private let formatter: ISO8601DateFormatter
    let logFileURL: URL

    init(appSupportURL: URL) throws {
        let logsURL = try AppPaths.logsDirectory(appSupportURL: appSupportURL)
        self.logFileURL = AppPaths.logFileURL(logsDirectoryURL: logsURL)
        self.formatter = ISO8601DateFormatter()
        self.formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        if !FileManager.default.fileExists(atPath: logFileURL.path) {
            FileManager.default.createFile(atPath: logFileURL.path, contents: nil)
        }
    }

    func info(_ message: String) {
        log(.info, message)
    }

    func warning(_ message: String) {
        log(.warning, message)
    }

    func error(_ message: String) {
        log(.error, message)
    }

    func debug(_ message: String) {
        log(.debug, message)
    }

    func log(_ level: LogLevel, _ message: String) {
        queue.async { [logFileURL, formatter] in
            let timestamp = formatter.string(from: Date())
            let line = "\(timestamp) [\(level.rawValue)] \(message)\n"

            guard let data = line.data(using: .utf8) else {
                return
            }

            do {
                let handle = try FileHandle(forWritingTo: logFileURL)
                defer { try? handle.close() }
                try handle.seekToEnd()
                try handle.write(contentsOf: data)
            } catch {
                fputs("MonitorToggleApp logger failure: \(error.localizedDescription)\n", stderr)
            }
        }
    }
}
