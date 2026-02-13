import CoreGraphics
import Foundation

protocol ModeCoordinatorDelegate: AnyObject {
    func modeCoordinator(_ coordinator: ModeCoordinator, didUpdate state: RuntimeState)
}

final class ModeCoordinator {
    weak var delegate: ModeCoordinatorDelegate?

    private let queue = DispatchQueue(label: "com.monitortoggle.mode-coordinator", qos: .userInitiated)
    private let engine: DisplayEngine
    private let store: ProfileStore
    private let profileManager: ProfileManager
    private let logger: AppLogger

    private var config: AppConfig = AppConfig()
    private var state: RuntimeState = .initial

    init(
        engine: DisplayEngine,
        store: ProfileStore,
        profileManager: ProfileManager,
        logger: AppLogger
    ) {
        self.engine = engine
        self.store = store
        self.profileManager = profileManager
        self.logger = logger
    }

    func start() {
        queue.async { [weak self] in
            self?.bootstrap()
        }
    }

    func startBlocking(timeout: TimeInterval = 30) -> RuntimeState {
        let semaphore = DispatchSemaphore(value: 0)
        var snapshot = RuntimeState.initial

        queue.async { [weak self] in
            guard let self else {
                semaphore.signal()
                return
            }
            self.bootstrap()
            snapshot = self.state
            semaphore.signal()
        }

        if semaphore.wait(timeout: .now() + timeout) == .timedOut {
            return RuntimeState(
                mode: .error,
                isBusy: false,
                lastError: "Coordinator start timed out.",
                displayplacerAvailable: false,
                autoRestore: false,
                lastActionAt: nil,
                statusDetail: "Timeout"
            )
        }

        return snapshot
    }

    func perform(_ action: AppAction) {
        queue.async { [weak self] in
            self?.handle(action)
        }
    }

    func performBlocking(_ action: AppAction, timeout: TimeInterval = 45) -> RuntimeState {
        let semaphore = DispatchSemaphore(value: 0)
        var snapshot = RuntimeState.initial

        queue.async { [weak self] in
            guard let self else {
                semaphore.signal()
                return
            }
            self.handle(action)
            snapshot = self.state
            semaphore.signal()
        }

        if semaphore.wait(timeout: .now() + timeout) == .timedOut {
            return RuntimeState(
                mode: .error,
                isBusy: false,
                lastError: "Action timed out.",
                displayplacerAvailable: false,
                autoRestore: false,
                lastActionAt: nil,
                statusDetail: "Timeout"
            )
        }

        return snapshot
    }

    func stateSnapshotBlocking(timeout: TimeInterval = 10) -> RuntimeState {
        let semaphore = DispatchSemaphore(value: 0)
        var snapshot = RuntimeState.initial

        queue.async { [weak self] in
            guard let self else {
                semaphore.signal()
                return
            }
            snapshot = self.state
            semaphore.signal()
        }

        _ = semaphore.wait(timeout: .now() + timeout)
        return snapshot
    }

    func logFileURL() -> URL {
        logger.logFileURL
    }

    private func bootstrap() {
        logger.info("Bootstrapping mode coordinator")

        config = store.load()
        state.autoRestore = config.settings.autoRestore

        refreshEngineAvailability()
        if !state.displayplacerAvailable {
            state.mode = .error
            state.lastError = missingBinaryMessage()
            state.statusDetail = "Install required dependency"
            publishState()
            return
        }

        if config.extendedProfile == nil || config.internalOnlyProfile == nil {
            do {
                try rebuildProfilesInternal()
                if config.lastKnownMode == .unknown {
                    config.lastKnownMode = .extended
                    store.save(config)
                }
            } catch {
                state.mode = .error
                state.lastError = "Unable to build display profiles: \(error.localizedDescription)"
                state.statusDetail = "Profile bootstrap failed"
                logger.error(state.lastError ?? "Unknown bootstrap error")
                publishState()
                return
            }
        }

        do {
            try healDegradedExtendedProfileIfPossible()
        } catch {
            logger.warning("Extended profile auto-heal failed: \(error.localizedDescription)")
        }

        state.mode = config.lastKnownMode
        state.lastError = nil
        state.statusDetail = "Ready"
        publishState()
    }

    private func handle(_ action: AppAction) {
        switch action {
        case .setAutoRestore(let enabled):
            config.settings.autoRestore = enabled
            config.updatedAt = Date()
            store.save(config)
            state.autoRestore = enabled
            state.statusDetail = enabled ? "Auto-restore enabled" : "Auto-restore disabled"
            publishState()
            logger.info("Auto-restore updated to \(enabled)")
            return
        case .topologyChanged:
            handleTopologyChange()
            return
        default:
            break
        }

        if state.isBusy {
            logger.warning("Ignoring action while busy: \(action)")
            return
        }

        refreshEngineAvailability()
        if !state.displayplacerAvailable {
            state.mode = .error
            state.lastError = missingBinaryMessage()
            state.statusDetail = "Dependency missing"
            publishState()
            return
        }

        switch action {
        case .toggle:
            if state.mode == .internalOnly {
                executeRestoreExtended(trigger: "toggle")
            } else {
                executeSwitchInternalOnly(trigger: "toggle")
            }
        case .switchInternalOnly:
            executeSwitchInternalOnly(trigger: "manual")
        case .restoreExtended:
            executeRestoreExtended(trigger: "manual")
        case .rebuildProfiles:
            executeRebuild(trigger: "manual")
        case .setAutoRestore, .topologyChanged:
            break
        }
    }

    private func executeSwitchInternalOnly(trigger: String) {
        beginOperation("Switching to Internal Only")
        defer { endOperationIfNeeded() }

        do {
            try ensureProfiles()
        } catch {
            failOperation("Unable to prepare profiles: \(error.localizedDescription)")
            logger.error("Profile preparation failed for internal-only switch: \(error.localizedDescription)")
            return
        }

        do {
            try refreshProfilesFromCurrentTopologyIfExternalOnline()
        } catch {
            logger.warning("Could not refresh profiles before internal-only switch: \(error.localizedDescription)")
        }

        do {
            try applyInternalOnlyByMirroringToBuiltin()
            state.mode = .internalOnly
            state.lastError = nil
            state.statusDetail = "Switching to Internal Only complete"
            state.lastActionAt = Date()

            config.lastKnownMode = .internalOnly
            config.updatedAt = Date()
            store.save(config)

            logger.info("Switching to Internal Only succeeded via mirroring (\(trigger))")
        } catch {
            failOperation("Switching to Internal Only failed: \(error.localizedDescription)")
            logger.error("Switching to Internal Only failed (\(trigger)): \(error.localizedDescription)")
        }
    }

    private func refreshProfilesFromCurrentTopologyIfExternalOnline() throws {
        guard hasOnlineExternalDisplay() else {
            return
        }

        let listOutput = try engine.listDisplays()
        let rebuilt = try profileManager.buildProfiles(from: listOutput)
        let idCount = profileManager.displayIDCount(in: rebuilt.extended)

        guard idCount > 1 else {
            return
        }

        config.extendedProfile = rebuilt.extended
        config.internalOnlyProfile = rebuilt.internalOnly
        config.lastRebuildAt = Date()
        config.updatedAt = Date()
        store.save(config)
    }

    private func applyInternalOnlyByMirroringToBuiltin() throws {
        var displayCount: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &displayCount) == .success else {
            throw NSError(
                domain: "MonitorToggleApp.ModeCoordinator",
                code: 3001,
                userInfo: [NSLocalizedDescriptionKey: "Unable to read online display list."]
            )
        }

        if displayCount <= 1 {
            return
        }

        var displayIDs = [CGDirectDisplayID](repeating: 0, count: Int(displayCount))
        guard CGGetOnlineDisplayList(displayCount, &displayIDs, &displayCount) == .success else {
            throw NSError(
                domain: "MonitorToggleApp.ModeCoordinator",
                code: 3002,
                userInfo: [NSLocalizedDescriptionKey: "Unable to read online display ids."]
            )
        }

        guard let builtinDisplay = displayIDs.first(where: { CGDisplayIsBuiltin($0) != 0 }) else {
            throw NSError(
                domain: "MonitorToggleApp.ModeCoordinator",
                code: 3003,
                userInfo: [NSLocalizedDescriptionKey: "Built-in display not found for mirroring."]
            )
        }

        var configRef: CGDisplayConfigRef?
        var cgError = CGBeginDisplayConfiguration(&configRef)
        guard cgError == .success, let configRef else {
            throw NSError(
                domain: "MonitorToggleApp.ModeCoordinator",
                code: Int(cgError.rawValue),
                userInfo: [NSLocalizedDescriptionKey: "Unable to begin display configuration (\(cgError.rawValue))."]
            )
        }

        for displayID in displayIDs where displayID != builtinDisplay {
            cgError = CGConfigureDisplayMirrorOfDisplay(configRef, displayID, builtinDisplay)
            if cgError != .success {
                CGCancelDisplayConfiguration(configRef)
                throw NSError(
                    domain: "MonitorToggleApp.ModeCoordinator",
                    code: Int(cgError.rawValue),
                    userInfo: [NSLocalizedDescriptionKey: "Failed to mirror display \(displayID) to built-in display (\(cgError.rawValue))."]
                )
            }
        }

        cgError = CGCompleteDisplayConfiguration(configRef, .forSession)
        if cgError != .success {
            throw NSError(
                domain: "MonitorToggleApp.ModeCoordinator",
                code: Int(cgError.rawValue),
                userInfo: [NSLocalizedDescriptionKey: "Failed to commit mirrored display configuration (\(cgError.rawValue))."]
            )
        }
    }

    private func executeRestoreExtended(trigger: String) {
        executeModeChange(
            targetMode: .extended,
            actionLabel: "Restoring Extended",
            trigger: trigger
        ) { [weak self] in
            self?.config.extendedProfile
        }
    }

    private func executeRebuild(trigger: String) {
        let recoveredMode = config.lastKnownMode == .unknown ? .extended : config.lastKnownMode
        beginOperation("Rebuilding display profiles")
        defer { endOperationIfNeeded() }

        do {
            try rebuildProfilesInternal()
            state.statusDetail = "Profiles rebuilt"
            state.mode = recoveredMode
            state.lastError = nil
            logger.info("Profiles rebuilt by trigger: \(trigger)")
        } catch {
            failOperation("Failed to rebuild profiles: \(error.localizedDescription)")
            logger.error("Profile rebuild failed (\(trigger)): \(error.localizedDescription)")
        }
    }

    private func executeModeChange(
        targetMode: AppMode,
        actionLabel: String,
        trigger: String,
        profileProvider: () -> DisplayProfile?
    ) {
        beginOperation(actionLabel)
        defer { endOperationIfNeeded() }

        do {
            try ensureProfiles()
        } catch {
            failOperation("Unable to prepare profiles: \(error.localizedDescription)")
            logger.error("Profile preparation failed for \(actionLabel): \(error.localizedDescription)")
            return
        }

        if targetMode == .extended {
            do {
                try ensureExtendedProfileUsableForRestore()
            } catch {
                failOperation(error.localizedDescription)
                logger.error("Extended restore readiness check failed: \(error.localizedDescription)")
                return
            }
        }

        guard let profile = profileProvider() else {
            failOperation("Missing profile required for \(actionLabel). Rebuild profiles and try again.")
            return
        }

        do {
            try engine.applyProfileSegments(profile.segments)

            if targetMode == .extended, !waitForOnlineExternalDisplay(timeout: 3.0, pollInterval: 0.25) {
                throw NSError(
                    domain: "MonitorToggleApp.ModeCoordinator",
                    code: 2001,
                    userInfo: [NSLocalizedDescriptionKey: "Restore command completed but no external display became active."]
                )
            }

            state.mode = targetMode
            state.lastError = nil
            state.statusDetail = "\(actionLabel) complete"
            state.lastActionAt = Date()

            config.lastKnownMode = targetMode
            config.updatedAt = Date()
            store.save(config)

            logger.info("\(actionLabel) succeeded (\(trigger))")
            return
        } catch {
            logger.warning("\(actionLabel) failed on first attempt (\(trigger)): \(error.localizedDescription)")
        }

        do {
            try rebuildProfilesInternal()
            if targetMode == .extended {
                try ensureExtendedProfileUsableForRestore()
            }
            guard let rebuiltProfile = profileProvider() else {
                throw NSError(
                    domain: "MonitorToggleApp.ModeCoordinator",
                    code: 1002,
                    userInfo: [NSLocalizedDescriptionKey: "Rebuilt profile missing."]
                )
            }

            try engine.applyProfileSegments(rebuiltProfile.segments)

            if targetMode == .extended, !waitForOnlineExternalDisplay(timeout: 3.0, pollInterval: 0.25) {
                throw NSError(
                    domain: "MonitorToggleApp.ModeCoordinator",
                    code: 2002,
                    userInfo: [NSLocalizedDescriptionKey: "Restore retry completed but no external display became active."]
                )
            }

            state.mode = targetMode
            state.lastError = nil
            state.statusDetail = "\(actionLabel) complete (after recovery)"
            state.lastActionAt = Date()

            config.lastKnownMode = targetMode
            config.updatedAt = Date()
            store.save(config)

            logger.info("\(actionLabel) recovered after rebuild")
        } catch {
            failOperation("\(actionLabel) failed after recovery: \(error.localizedDescription)")
            logger.error("\(actionLabel) failed after recovery: \(error.localizedDescription)")
        }
    }

    private func beginOperation(_ detail: String) {
        state.isBusy = true
        state.mode = .applying
        state.statusDetail = detail
        state.lastError = nil
        publishState()
    }

    private func endOperationIfNeeded() {
        if state.isBusy {
            state.isBusy = false
            publishState()
        } else {
            publishState()
        }
    }

    private func failOperation(_ message: String) {
        state.isBusy = false
        state.mode = .error
        state.lastError = message
        state.statusDetail = "Action failed"
        publishState()
    }

    private func ensureProfiles() throws {
        if config.extendedProfile != nil, config.internalOnlyProfile != nil {
            return
        }
        try rebuildProfilesInternal()
    }

    private func rebuildProfilesInternal() throws {
        let listOutput = try engine.listDisplays()
        let profiles = try profileManager.buildProfiles(from: listOutput)
        if shouldPreserveExistingExtendedProfile(newExtended: profiles.extended) {
            logger.warning("Preserving existing extended profile because rebuilt snapshot appears to be single-display only.")
        } else {
            config.extendedProfile = profiles.extended
        }
        config.internalOnlyProfile = profiles.internalOnly
        config.lastRebuildAt = Date()
        config.updatedAt = Date()
        store.save(config)
    }

    private func refreshEngineAvailability() {
        state.displayplacerAvailable = engine.isAvailable()
    }

    private func missingBinaryMessage() -> String {
        "displayplacer is not installed. Install it with: brew install displayplacer"
    }

    private func handleTopologyChange() {
        guard config.settings.autoRestore else { return }
        guard state.mode == .internalOnly else { return }
        guard !state.isBusy else { return }

        if hasOnlineExternalDisplay() {
            logger.info("Auto-restore triggered after display topology change")
            executeRestoreExtended(trigger: "auto-restore")
        }
    }

    private func hasOnlineExternalDisplay() -> Bool {
        var displayCount: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &displayCount) == .success, displayCount > 0 else {
            return false
        }

        var displayIDs = [CGDirectDisplayID](repeating: 0, count: Int(displayCount))
        guard CGGetOnlineDisplayList(displayCount, &displayIDs, &displayCount) == .success else {
            return false
        }

        for displayID in displayIDs {
            if CGDisplayIsBuiltin(displayID) == 0 && CGDisplayIsOnline(displayID) != 0 {
                return true
            }
        }

        return false
    }

    private func waitForOnlineExternalDisplay(timeout: TimeInterval, pollInterval: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if hasOnlineExternalDisplay() {
                return true
            }
            Thread.sleep(forTimeInterval: pollInterval)
        }
        return hasOnlineExternalDisplay()
    }

    private func shouldPreserveExistingExtendedProfile(newExtended: DisplayProfile) -> Bool {
        guard let existingExtended = config.extendedProfile else {
            return false
        }

        let existingCount = profileManager.displayIDCount(in: existingExtended)
        let newCount = profileManager.displayIDCount(in: newExtended)

        return existingCount > 1 && newCount <= 1
    }

    private func ensureExtendedProfileUsableForRestore() throws {
        guard let currentExtended = config.extendedProfile else {
            throw NSError(
                domain: "MonitorToggleApp.ModeCoordinator",
                code: 2101,
                userInfo: [NSLocalizedDescriptionKey: "Extended profile is missing. Rebuild profiles with external display connected."]
            )
        }

        if profileManager.displayIDCount(in: currentExtended) > 1 {
            return
        }

        logger.warning("Extended profile appears single-display only. Attempting rebuild before restore.")
        try rebuildProfilesInternal()

        guard let rebuilt = config.extendedProfile, profileManager.displayIDCount(in: rebuilt) > 1 else {
            throw NSError(
                domain: "MonitorToggleApp.ModeCoordinator",
                code: 2102,
                userInfo: [NSLocalizedDescriptionKey: "No external display profile is currently available. Connect external display and run 'Re-detect and rebuild profiles'."]
            )
        }
    }

    private func healDegradedExtendedProfileIfPossible() throws {
        guard let extended = config.extendedProfile, let internalOnly = config.internalOnlyProfile else {
            return
        }

        let extendedCount = profileManager.displayIDCount(in: extended)
        let internalCount = profileManager.displayIDCount(in: internalOnly)

        guard extendedCount <= 1, internalCount <= 1 else {
            return
        }

        guard hasOnlineExternalDisplay() else {
            return
        }

        logger.info("Detected degraded extended profile with external display online. Attempting auto-heal rebuild.")
        try rebuildProfilesInternal()
    }

    private func publishState() {
        let snapshot = state
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.delegate?.modeCoordinator(self, didUpdate: snapshot)
        }
    }
}
