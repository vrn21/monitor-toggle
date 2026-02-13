import Foundation

enum ProfileManagerError: LocalizedError, Equatable {
    case noSegments
    case unsafePrimaryDisplaySelection

    var errorDescription: String? {
        switch self {
        case .noSegments:
            return "No display segments were available for profile construction."
        case .unsafePrimaryDisplaySelection:
            return "Unable to safely identify the built-in display for internal-only profile generation."
        }
    }
}

final class ProfileManager {
    private let parser: DisplayplacerListParser
    private let logger: AppLogger

    init(parser: DisplayplacerListParser, logger: AppLogger) {
        self.parser = parser
        self.logger = logger
    }

    func buildProfiles(from listOutput: String) throws -> (extended: DisplayProfile, internalOnly: DisplayProfile) {
        let candidate = try parser.preferredCandidate(from: listOutput)
        let segments = candidate.segments
        guard !segments.isEmpty else {
            throw ProfileManagerError.noSegments
        }

        let extended = DisplayProfile(
            name: "extended",
            idKind: candidate.kind,
            segments: segments,
            createdAt: Date()
        )

        let builtinIDs = parser.extractBuiltinIDs(from: listOutput)
        let internalOnlySegments = try buildInternalOnlySegments(
            from: segments,
            builtinIDs: builtinIDs
        )
        let internalOnly = DisplayProfile(
            name: "internalOnly",
            idKind: candidate.kind,
            segments: internalOnlySegments,
            createdAt: Date()
        )

        return (extended: extended, internalOnly: internalOnly)
    }

    func displayIDCount(in profile: DisplayProfile) -> Int {
        var ids = Set<String>()
        for segment in profile.segments {
            for id in parser.extractIDs(from: segment) {
                ids.insert(id)
            }
        }
        return ids.count
    }

    private func buildInternalOnlySegments(
        from extendedSegments: [String],
        builtinIDs: Set<String>
    ) throws -> [String] {
        guard !extendedSegments.isEmpty else {
            throw ProfileManagerError.noSegments
        }

        guard let selection = selectPrimarySelection(
            in: extendedSegments,
            builtinIDs: builtinIDs
        ) else {
            throw ProfileManagerError.unsafePrimaryDisplaySelection
        }

        var result: [String] = []
        result.reserveCapacity(max(extendedSegments.count, 2))

        result.append(
            normalizedPrimarySegment(
                from: extendedSegments[selection.index],
                primaryID: selection.primaryID
            )
        )

        var disabledIDs = Set<String>()

        for (index, segment) in extendedSegments.enumerated() {
            if index == selection.index {
                continue
            }

            let ids = parser.extractIDs(from: segment)
            if ids.isEmpty {
                logger.warning("Skipping external segment without parsable id while building internal profile: \(segment)")
                continue
            }

            for id in ids where !disabledIDs.contains(id) {
                disabledIDs.insert(id)
                result.append("id:\(id) enabled:false")
            }
        }

        guard !result.isEmpty else {
            throw ProfileManagerError.noSegments
        }
        return result
    }

    private func selectPrimarySelection(
        in segments: [String],
        builtinIDs: Set<String>
    ) -> (index: Int, primaryID: String)? {
        if !builtinIDs.isEmpty {
            for (index, segment) in segments.enumerated() {
                let ids = parser.extractIDs(from: segment)
                if let builtin = ids.first(where: { builtinIDs.contains($0) }) {
                    return (index, builtin)
                }
            }
        }

        if segments.count == 1, let id = parser.extractID(from: segments[0]) {
            return (0, id)
        }

        return nil
    }

    private func normalizedPrimarySegment(from segment: String, primaryID: String) -> String {
        guard !primaryID.isEmpty else {
            return segment
        }

        var normalized = segment

        normalized = normalized.replacingOccurrences(
            of: #"\bid:[^ ]+"#,
            with: "id:\(primaryID)",
            options: .regularExpression
        )

        normalized = normalized.replacingOccurrences(
            of: #"\borigin:\([^)]+\)"#,
            with: "origin:(0,0)",
            options: .regularExpression
        )

        if !normalized.contains("origin:") {
            normalized += " origin:(0,0)"
        }

        normalized = normalized.replacingOccurrences(
            of: #"\benabled:false\b"#,
            with: "enabled:true",
            options: .regularExpression
        )

        if !normalized.contains("enabled:") {
            normalized += " enabled:true"
        }

        return normalized
    }
}
