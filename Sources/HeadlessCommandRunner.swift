import Foundation

enum HeadlessActionCommand: String {
    case toggle
    case internalOnly = "internal-only"
    case restoreExtended = "restore-extended"
    case rebuild
    case status
}

enum HeadlessCommandRunner {
    static func runIfRequested(arguments: [String]) -> Int32? {
        switch parseAction(arguments: arguments) {
        case .notRequested:
            return nil
        case .invalid(let rawAction):
            fputs("Unknown action '\(rawAction)'. Supported actions: toggle, internal-only, restore-extended, rebuild, status.\n", stderr)
            return 64
        case .command(let action):
            return run(action: action)
        }
    }

    private static func run(action: HeadlessActionCommand) -> Int32 {
        do {
            let core = try CoreFactory.makeCoreComponents()
            let coordinator = core.coordinator
            let startupState = coordinator.startBlocking()

            if action == .status {
                printState(startupState)
                return startupState.lastError == nil ? 0 : 1
            }

            let mappedAction: AppAction
            switch action {
            case .toggle:
                mappedAction = .toggle
            case .internalOnly:
                mappedAction = .switchInternalOnly
            case .restoreExtended:
                mappedAction = .restoreExtended
            case .rebuild:
                mappedAction = .rebuildProfiles
            case .status:
                mappedAction = .rebuildProfiles
            }

            let finalState = coordinator.performBlocking(mappedAction)
            printState(finalState)
            return finalState.lastError == nil ? 0 : 1
        } catch {
            fputs("MonitorToggleApp headless mode failed: \(error.localizedDescription)\n", stderr)
            return 1
        }
    }

    private static func parseAction(arguments: [String]) -> ParsedAction {
        guard let actionIndex = arguments.firstIndex(of: "--action"),
              actionIndex + 1 < arguments.count else {
            return .notRequested
        }

        let rawAction = arguments[actionIndex + 1]
        guard let action = HeadlessActionCommand(rawValue: rawAction) else {
            return .invalid(rawAction)
        }

        return .command(action)
    }

    private static func printState(_ state: RuntimeState) {
        let dateFormatter = ISO8601DateFormatter()
        var payload: [String: Any] = [
            "mode": state.mode.rawValue,
            "isBusy": state.isBusy,
            "displayplacerAvailable": state.displayplacerAvailable,
            "autoRestore": state.autoRestore,
        ]

        if let lastError = state.lastError {
            payload["lastError"] = lastError
        }
        if let statusDetail = state.statusDetail {
            payload["statusDetail"] = statusDetail
        }
        if let lastActionAt = state.lastActionAt {
            payload["lastActionAt"] = dateFormatter.string(from: lastActionAt)
        }

        do {
            let data = try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
            if let text = String(data: data, encoding: .utf8) {
                print(text)
            }
        } catch {
            print("{\"mode\":\"\(state.mode.rawValue)\",\"serializationError\":\"\(error.localizedDescription)\"}")
        }
    }
}

private enum ParsedAction {
    case notRequested
    case invalid(String)
    case command(HeadlessActionCommand)
}
