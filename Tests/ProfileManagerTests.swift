import XCTest
@testable import MonitorToggleApp

final class ProfileManagerTests: XCTestCase {
    func testBuildProfilesUsesBuiltinMappingEvenWhenExternalIsOriginZero() throws {
        let logger = try makeLogger()
        let parser = DisplayplacerListParser()
        let manager = ProfileManager(parser: parser, logger: logger)

        let output = """
        Persistent screen id: 111
        Contextual screen id: 7001
        Serial screen id: s7001
        Type: 27 inch external screen
        Resolution: 2560x1440

        Persistent screen id: 222
        Contextual screen id: 7002
        Serial screen id: s7002
        Type: MacBook built in screen
        Resolution: 3456x2234

        Execute the command below to set your screens to the current arrangement.
        displayplacer "id:111 res:2560x1440 hz:60 color_depth:8 scaling:on origin:(0,0) degree:0" "id:222 res:3456x2234 hz:120 color_depth:8 scaling:on origin:(2560,0) degree:0"
        """

        let profiles = try manager.buildProfiles(from: output)
        XCTAssertEqual(profiles.extended.segments.count, 2)
        XCTAssertEqual(profiles.internalOnly.segments.count, 2)
        XCTAssertTrue(profiles.internalOnly.segments[0].contains("id:222"))
        XCTAssertTrue(profiles.internalOnly.segments[0].contains("origin:(0,0)"))
        XCTAssertTrue(profiles.internalOnly.segments[0].contains("enabled:true"))
        XCTAssertTrue(profiles.internalOnly.segments[1].contains("id:111 enabled:false"))
    }

    func testBuildProfilesThrowsWhenBuiltinCannotBeIdentifiedSafely() throws {
        let logger = try makeLogger()
        let parser = DisplayplacerListParser()
        let manager = ProfileManager(parser: parser, logger: logger)

        let output = """
        Execute the command below to set your screens to the current arrangement.
        displayplacer "id:999 res:1920x1080 scaling:on origin:(100,0) degree:0" "id:888 res:1512x982 scaling:on origin:(0,0) degree:0"
        """

        XCTAssertThrowsError(try manager.buildProfiles(from: output)) { error in
            guard let profileError = error as? ProfileManagerError else {
                XCTFail("Unexpected error type: \(error)")
                return
            }
            XCTAssertEqual(profileError, .unsafePrimaryDisplaySelection)
        }
    }

    func testBuildProfilesSingleSegmentStillBuildsInternalProfile() throws {
        let logger = try makeLogger()
        let parser = DisplayplacerListParser()
        let manager = ProfileManager(parser: parser, logger: logger)

        let output = """
        Execute the command below to set your screens to the current arrangement.
        displayplacer "id:999 res:1920x1080 scaling:on origin:(0,0) degree:0"
        """

        let profiles = try manager.buildProfiles(from: output)
        XCTAssertEqual(profiles.internalOnly.segments.count, 1)
        XCTAssertTrue(profiles.internalOnly.segments[0].contains("id:999"))
        XCTAssertTrue(profiles.internalOnly.segments[0].contains("origin:(0,0)"))
    }

    private func makeLogger() throws -> AppLogger {
        let tempRoot = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            .appendingPathComponent("MonitorToggleAppTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        return try AppLogger(appSupportURL: tempRoot)
    }
}
