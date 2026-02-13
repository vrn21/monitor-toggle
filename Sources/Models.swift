import Foundation

enum AppMode: String, Codable {
    case unknown
    case internalOnly
    case extended
    case applying
    case error
}

enum ScreenIDKind: String, Codable {
    case persistent
    case contextual
    case serial
    case unknown
}

enum AppAction {
    case toggle
    case switchInternalOnly
    case restoreExtended
    case rebuildProfiles
    case setAutoRestore(Bool)
    case topologyChanged
}

struct DisplayProfile: Codable, Equatable {
    var name: String
    var idKind: ScreenIDKind
    var segments: [String]
    var createdAt: Date
}

struct AppSettings: Codable, Equatable {
    var autoRestore: Bool = false
}

struct AppConfig: Codable {
    var schemaVersion: Int = 1
    var settings: AppSettings = .init()
    var extendedProfile: DisplayProfile?
    var internalOnlyProfile: DisplayProfile?
    var lastKnownMode: AppMode = .unknown
    var lastRebuildAt: Date?
    var updatedAt: Date = Date()
}

struct RuntimeState {
    var mode: AppMode
    var isBusy: Bool
    var lastError: String?
    var displayplacerAvailable: Bool
    var autoRestore: Bool
    var lastActionAt: Date?
    var statusDetail: String?

    static var initial: RuntimeState {
        RuntimeState(
            mode: .unknown,
            isBusy: false,
            lastError: nil,
            displayplacerAvailable: false,
            autoRestore: false,
            lastActionAt: nil,
            statusDetail: "Starting up"
        )
    }
}
