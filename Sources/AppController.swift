import AppKit
import Foundation

final class AppController: NSObject {
    private let logger: AppLogger
    private let coordinator: ModeCoordinator
    private let observer: DisplayObserver
    private let launchAtLoginManager: LaunchAtLoginManager

    private let statusItem: NSStatusItem
    private let menu: NSMenu

    private let stateItem = NSMenuItem(title: "Starting...", action: nil, keyEquivalent: "")
    private let toggleItem = NSMenuItem(title: "Toggle Display Mode", action: nil, keyEquivalent: "")
    private let internalOnlyItem = NSMenuItem(title: "Switch to Internal Only", action: nil, keyEquivalent: "")
    private let restoreExtendedItem = NSMenuItem(title: "Restore Extended", action: nil, keyEquivalent: "")
    private let rebuildItem = NSMenuItem(title: "Re-detect and rebuild profiles", action: nil, keyEquivalent: "")
    private let autoRestoreItem = NSMenuItem(title: "Auto-restore when external returns", action: nil, keyEquivalent: "")
    private let launchAtLoginItem = NSMenuItem(title: "Launch at login", action: nil, keyEquivalent: "")
    private let openLogsItem = NSMenuItem(title: "Open Logs", action: nil, keyEquivalent: "")
    private let installHintItem = NSMenuItem(title: "Copy install command (brew install displayplacer)", action: nil, keyEquivalent: "")
    private let quitItem = NSMenuItem(title: "Quit", action: nil, keyEquivalent: "q")

    private var currentState: RuntimeState = .initial
    private var launchAtLoginEnabled = false

    static func make() throws -> AppController {
        let core = try CoreFactory.makeCoreComponents()
        let observer = DisplayObserver(debounceInterval: 1.25)
        let launchAtLoginManager = LaunchAtLoginManager(logger: core.logger)

        return AppController(
            logger: core.logger,
            coordinator: core.coordinator,
            observer: observer,
            launchAtLoginManager: launchAtLoginManager
        )
    }

    private init(
        logger: AppLogger,
        coordinator: ModeCoordinator,
        observer: DisplayObserver,
        launchAtLoginManager: LaunchAtLoginManager
    ) {
        self.logger = logger
        self.coordinator = coordinator
        self.observer = observer
        self.launchAtLoginManager = launchAtLoginManager
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.menu = NSMenu()
        super.init()
        self.coordinator.delegate = self
        self.observer.onChange = { [weak self] in
            self?.coordinator.perform(.topologyChanged)
        }
    }

    func start() {
        logger.info("Starting MonitorToggleApp")
        setupStatusItem()
        setupMenu()
        refreshLaunchAtLoginState()
        coordinator.start()
        observer.start()
    }

    func stop() {
        observer.stop()
    }

    private func setupStatusItem() {
        guard let button = statusItem.button else { return }
        button.imagePosition = .imageOnly
        button.image = imageForState(.initial)
        button.toolTip = "Monitor Toggle"
    }

    private func setupMenu() {
        stateItem.isEnabled = false
        menu.addItem(stateItem)
        menu.addItem(.separator())

        toggleItem.target = self
        toggleItem.action = #selector(toggleMode)
        menu.addItem(toggleItem)

        internalOnlyItem.target = self
        internalOnlyItem.action = #selector(setInternalOnly)
        menu.addItem(internalOnlyItem)

        restoreExtendedItem.target = self
        restoreExtendedItem.action = #selector(restoreExtended)
        menu.addItem(restoreExtendedItem)

        rebuildItem.target = self
        rebuildItem.action = #selector(rebuildProfiles)
        menu.addItem(rebuildItem)

        menu.addItem(.separator())

        autoRestoreItem.target = self
        autoRestoreItem.action = #selector(toggleAutoRestore)
        menu.addItem(autoRestoreItem)

        launchAtLoginItem.target = self
        launchAtLoginItem.action = #selector(toggleLaunchAtLogin)
        menu.addItem(launchAtLoginItem)

        openLogsItem.target = self
        openLogsItem.action = #selector(openLogs)
        menu.addItem(openLogsItem)

        installHintItem.target = self
        installHintItem.action = #selector(copyInstallCommand)
        menu.addItem(installHintItem)

        menu.addItem(.separator())

        quitItem.target = self
        quitItem.action = #selector(quitApp)
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func updateUI(with state: RuntimeState) {
        currentState = state

        guard let button = statusItem.button else { return }
        button.image = imageForState(state)
        button.toolTip = tooltipForState(state)

        if let errorMessage = state.lastError {
            stateItem.title = "Error: \(errorMessage)"
        } else if let detail = state.statusDetail {
            stateItem.title = detail
        } else {
            stateItem.title = state.mode.rawValue
        }

        let canTriggerModeActions = state.displayplacerAvailable && !state.isBusy
        toggleItem.isEnabled = canTriggerModeActions
        internalOnlyItem.isEnabled = canTriggerModeActions
        restoreExtendedItem.isEnabled = canTriggerModeActions
        rebuildItem.isEnabled = !state.isBusy
        autoRestoreItem.isEnabled = !state.isBusy
        launchAtLoginItem.isEnabled = !state.isBusy

        autoRestoreItem.state = state.autoRestore ? .on : .off
        launchAtLoginItem.state = launchAtLoginEnabled ? .on : .off
        installHintItem.isHidden = state.displayplacerAvailable

        if state.isBusy {
            toggleItem.title = "Applying..."
        } else {
            toggleItem.title = "Toggle Display Mode"
        }
    }

    private func imageForState(_ state: RuntimeState) -> NSImage? {
        let symbolName: String
        switch state.mode {
        case .internalOnly:
            symbolName = "laptopcomputer"
        case .extended:
            symbolName = "display.2"
        case .applying:
            symbolName = "arrow.triangle.2.circlepath"
        case .error:
            symbolName = "exclamationmark.triangle"
        case .unknown:
            symbolName = "display"
        }
        return NSImage(systemSymbolName: symbolName, accessibilityDescription: "Monitor Toggle")
    }

    private func tooltipForState(_ state: RuntimeState) -> String {
        if let error = state.lastError {
            return "Monitor Toggle: \(error)"
        }

        let modeText: String
        switch state.mode {
        case .internalOnly:
            modeText = "Internal Only"
        case .extended:
            modeText = "Extended"
        case .applying:
            modeText = "Applying..."
        case .error:
            modeText = "Error"
        case .unknown:
            modeText = "Unknown"
        }

        if let lastActionAt = state.lastActionAt {
            let formatter = DateFormatter()
            formatter.timeStyle = .medium
            return "Monitor Toggle: \(modeText) (Last action: \(formatter.string(from: lastActionAt)))"
        }
        return "Monitor Toggle: \(modeText)"
    }

    @objc private func toggleMode() {
        coordinator.perform(.toggle)
    }

    @objc private func setInternalOnly() {
        coordinator.perform(.switchInternalOnly)
    }

    @objc private func restoreExtended() {
        coordinator.perform(.restoreExtended)
    }

    @objc private func rebuildProfiles() {
        coordinator.perform(.rebuildProfiles)
    }

    @objc private func toggleAutoRestore() {
        coordinator.perform(.setAutoRestore(!currentState.autoRestore))
    }

    @objc private func toggleLaunchAtLogin() {
        let shouldEnable = !launchAtLoginEnabled
        do {
            try launchAtLoginManager.setEnabled(shouldEnable)
            launchAtLoginEnabled = launchAtLoginManager.isEnabled()
            launchAtLoginItem.state = launchAtLoginEnabled ? .on : .off
        } catch {
            logger.error("Launch at login toggle failed: \(error.localizedDescription)")
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = "Launch at login failed"
            alert.informativeText = error.localizedDescription
            alert.addButton(withTitle: "OK")
            alert.runModal()
        }
    }

    @objc private func openLogs() {
        NSWorkspace.shared.activateFileViewerSelecting([logger.logFileURL])
    }

    @objc private func copyInstallCommand() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("brew install displayplacer", forType: .string)
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }

    private func refreshLaunchAtLoginState() {
        launchAtLoginEnabled = launchAtLoginManager.isEnabled()
        launchAtLoginItem.state = launchAtLoginEnabled ? .on : .off
    }
}

extension AppController: ModeCoordinatorDelegate {
    func modeCoordinator(_ coordinator: ModeCoordinator, didUpdate state: RuntimeState) {
        updateUI(with: state)
    }
}
