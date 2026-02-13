import Foundation

enum AppPaths {
    static let appDirectoryName = "MonitorToggleApp"

    static func appSupportDirectory() throws -> URL {
        guard let base = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first else {
            throw NSError(
                domain: "MonitorToggleApp.Paths",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Unable to find Application Support directory."]
            )
        }

        let appSupport = base.appendingPathComponent(appDirectoryName, isDirectory: true)
        try FileManager.default.createDirectory(
            at: appSupport,
            withIntermediateDirectories: true
        )
        return appSupport
    }

    static func logsDirectory(appSupportURL: URL) throws -> URL {
        let logs = appSupportURL.appendingPathComponent("logs", isDirectory: true)
        try FileManager.default.createDirectory(at: logs, withIntermediateDirectories: true)
        return logs
    }

    static func configFileURL(appSupportURL: URL) -> URL {
        appSupportURL.appendingPathComponent("config.json", isDirectory: false)
    }

    static func logFileURL(logsDirectoryURL: URL) -> URL {
        logsDirectoryURL.appendingPathComponent("app.log", isDirectory: false)
    }
}
