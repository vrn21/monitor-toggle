import Foundation

struct DisplayplacerCommandCandidate: Equatable {
    let kind: ScreenIDKind
    let segments: [String]
}

enum DisplayplacerListParserError: LocalizedError {
    case noCommandCandidates

    var errorDescription: String? {
        "Unable to parse any displayplacer command candidates from list output."
    }
}

final class DisplayplacerListParser {
    func preferredCandidate(from output: String) throws -> DisplayplacerCommandCandidate {
        let candidates = parseCandidates(from: output)
        guard !candidates.isEmpty else {
            throw DisplayplacerListParserError.noCommandCandidates
        }

        let priority: [ScreenIDKind] = [.persistent, .unknown, .serial, .contextual]
        for kind in priority {
            if let match = candidates.first(where: { $0.kind == kind }) {
                return match
            }
        }

        return candidates[0]
    }

    func parseCandidates(from output: String) -> [DisplayplacerCommandCandidate] {
        let lines = output.components(separatedBy: .newlines)

        var candidates: [DisplayplacerCommandCandidate] = []
        var index = 0

        while index < lines.count {
            let rawLine = lines[index]
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)

            // Only accept actual command lines emitted by printCurrentProfile.
            // This avoids helper/example lines that may also contain `displayplacer "..."`.
            if trimmed.hasPrefix("displayplacer "),
               trimmed.contains("\"id:") {
                var commandLine = trimmed
                var quoteCount = quoteCharacterCount(in: commandLine)

                while quoteCount % 2 != 0, index + 1 < lines.count {
                    index += 1
                    let nextLine = lines[index].trimmingCharacters(in: .whitespacesAndNewlines)
                    commandLine += " " + nextLine
                    quoteCount += quoteCharacterCount(in: nextLine)
                }

                let segments = extractQuotedSegments(from: commandLine)
                if !segments.isEmpty {
                    candidates.append(
                        DisplayplacerCommandCandidate(
                            kind: inferIDKind(from: segments),
                            segments: segments
                        )
                    )
                }
            }

            index += 1
        }

        var seen = Set<String>()
        return candidates.filter { candidate in
            let key = candidate.segments.joined(separator: "||")
            if seen.contains(key) {
                return false
            }
            seen.insert(key)
            return true
        }
    }

    func extractBuiltinIDs(from output: String) -> Set<String> {
        let lines = output.components(separatedBy: .newlines)

        var builtinIDs = Set<String>()
        var persistent: String?
        var contextual: String?
        var serial: String?

        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = line.lowercased()

            if lower.hasPrefix("persistent screen id:") {
                persistent = valueAfterColon(in: line)
                continue
            }
            if lower.hasPrefix("contextual screen id:") {
                contextual = valueAfterColon(in: line)
                continue
            }
            if lower.hasPrefix("serial screen id:") {
                serial = valueAfterColon(in: line)
                continue
            }

            if lower.hasPrefix("type:") {
                if lower.contains("macbook built in screen") {
                    if let persistent {
                        builtinIDs.insert(persistent)
                    }
                    if let contextual {
                        builtinIDs.insert(contextual)
                    }
                    if let serial {
                        builtinIDs.insert(serial)
                    }
                }

                persistent = nil
                contextual = nil
                serial = nil
            }
        }

        return builtinIDs
    }

    func extractID(from segment: String) -> String? {
        extractIDs(from: segment).first
    }

    func extractIDs(from segment: String) -> [String] {
        for token in segment.split(separator: " ") {
            if token.hasPrefix("id:") {
                let joined = String(token.dropFirst(3))
                return joined
                    .split(separator: "+")
                    .map { String($0) }
                    .filter { !$0.isEmpty }
            }
        }
        return []
    }

    private func quoteCharacterCount(in text: String) -> Int {
        text.reduce(0) { partial, character in
            partial + (character == "\"" ? 1 : 0)
        }
    }

    private func valueAfterColon(in line: String) -> String? {
        guard let index = line.firstIndex(of: ":") else { return nil }
        let value = line[line.index(after: index)...].trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private func inferIDKind(from segments: [String]) -> ScreenIDKind {
        guard let firstID = segments.first.flatMap(extractID(from:)) else {
            return .unknown
        }

        if firstID.contains("-") {
            return .persistent
        }
        if firstID.hasPrefix("s"), firstID.dropFirst().allSatisfy(\.isNumber) {
            return .serial
        }
        if firstID.allSatisfy(\.isNumber) {
            return .contextual
        }
        return .unknown
    }

    private func extractQuotedSegments(from text: String) -> [String] {
        var segments: [String] = []
        var current = ""
        var insideQuote = false

        for character in text {
            if character == "\"" {
                if insideQuote {
                    segments.append(current)
                    current = ""
                }
                insideQuote.toggle()
                continue
            }

            if insideQuote {
                current.append(character)
            }
        }

        return segments
    }
}
