import Foundation

struct CoreComponents {
    let logger: AppLogger
    let coordinator: ModeCoordinator
}

enum CoreFactory {
    static func makeCoreComponents() throws -> CoreComponents {
        let appSupportURL = try AppPaths.appSupportDirectory()
        let logger = try AppLogger(appSupportURL: appSupportURL)

        let store = ProfileStore(appSupportURL: appSupportURL, logger: logger)
        let parser = DisplayplacerListParser()
        let profileManager = ProfileManager(parser: parser, logger: logger)
        let runner = ProcessRunner(logger: logger)
        let engine = DisplayplacerEngine(runner: runner, logger: logger)

        let coordinator = ModeCoordinator(
            engine: engine,
            store: store,
            profileManager: profileManager,
            logger: logger
        )

        return CoreComponents(logger: logger, coordinator: coordinator)
    }
}
