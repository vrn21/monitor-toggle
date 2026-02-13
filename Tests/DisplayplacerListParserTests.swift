import XCTest
@testable import MonitorToggleApp

final class DisplayplacerListParserTests: XCTestCase {
    func testParsesCandidatesAndPrefersPersistent() throws {
        let parser = DisplayplacerListParser()
        let output = """
        Persistent screen ids:
        displayplacer "id:111 res:3456x2234 hz:120 color_depth:8 scaling:on origin:(0,0) degree:0" "id:222 res:2560x1440 hz:60 color_depth:8 scaling:on origin:(3456,0) degree:0"

        Contextual screen ids:
        displayplacer "id:aaa res:3456x2234 scaling:on origin:(0,0) degree:0" "id:bbb res:2560x1440 scaling:on origin:(3456,0) degree:0"
        """

        let candidates = parser.parseCandidates(from: output)
        XCTAssertEqual(candidates.count, 2)

        let preferred = try parser.preferredCandidate(from: output)
        XCTAssertEqual(preferred.kind, .persistent)
        XCTAssertEqual(preferred.segments.count, 2)
        XCTAssertEqual(parser.extractID(from: preferred.segments[0]), "111")
    }

    func testIgnoresHelperLinesAndParsesActualArrangementCommand() throws {
        let parser = DisplayplacerListParser()
        let output = """
        Rotation: 0 - rotate internal screen example (may crash computer, but will be rotated after rebooting): `displayplacer "id:BAD-ID degree:90"`
        Execute the command below to set your screens to the current arrangement.
        displayplacer "id:111 res:3456x2234 scaling:on origin:(1728,0) degree:0" "id:222 res:2560x1440 scaling:on origin:(0,0) degree:0"
        """

        let candidate = try parser.preferredCandidate(from: output)
        XCTAssertEqual(candidate.segments.count, 2)
        XCTAssertEqual(parser.extractID(from: candidate.segments[0]), "111")
        XCTAssertEqual(parser.extractID(from: candidate.segments[1]), "222")
    }

    func testParsesMultilineCommand() {
        let parser = DisplayplacerListParser()
        let output = """
        Persistent screen ids:
        displayplacer "id:111 res:3456x2234 scaling:on origin:(0,0) degree:0" \\
          "id:222 res:2560x1440 scaling:on origin:(3456,0) degree:0"
        """

        let candidates = parser.parseCandidates(from: output)
        XCTAssertEqual(candidates.count, 1)
        XCTAssertEqual(candidates[0].segments.count, 2)
        XCTAssertEqual(parser.extractID(from: candidates[0].segments[1]), "222")
    }

    func testExtractBuiltinIDs() {
        let parser = DisplayplacerListParser()
        let output = """
        Persistent screen id: BUILTIN-UUID
        Contextual screen id: 123
        Serial screen id: s456
        Type: MacBook built in screen
        Resolution: 3456x2234

        Persistent screen id: EXTERNAL-UUID
        Contextual screen id: 789
        Serial screen id: s999
        Type: 27 inch external screen
        """

        let builtinIDs = parser.extractBuiltinIDs(from: output)
        XCTAssertTrue(builtinIDs.contains("BUILTIN-UUID"))
        XCTAssertTrue(builtinIDs.contains("123"))
        XCTAssertTrue(builtinIDs.contains("s456"))
        XCTAssertFalse(builtinIDs.contains("EXTERNAL-UUID"))
    }
}
