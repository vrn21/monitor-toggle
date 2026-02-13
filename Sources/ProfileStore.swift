import Foundation

final class ProfileStore {
    private let configURL: URL
    private let logger: AppLogger
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(appSupportURL: URL, logger: AppLogger) {
        self.configURL = AppPaths.configFileURL(appSupportURL: appSupportURL)
        self.logger = logger

        self.encoder = JSONEncoder()
        self.encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder.dateEncodingStrategy = .iso8601

        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
    }

    func load() -> AppConfig {
        guard FileManager.default.fileExists(atPath: configURL.path) else {
            return AppConfig()
        }

        do {
            let data = try Data(contentsOf: configURL)
            let config = try decoder.decode(AppConfig.self, from: data)
            return config
        } catch {
            logger.error("Failed to read config at \(configURL.path): \(error.localizedDescription). Using defaults.")
            return AppConfig()
        }
    }

    func save(_ config: AppConfig) {
        do {
            let data = try encoder.encode(config)
            try data.write(to: configURL, options: .atomic)
        } catch {
            logger.error("Failed to save config at \(configURL.path): \(error.localizedDescription)")
        }
    }
}
