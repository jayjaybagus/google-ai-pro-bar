import Foundation

/// Cleans up the visible text of a live page: whitespace, icon names, private identifiers.
public enum PageText {
    public static func normalize(_ s: String) -> String {
        s.replacingOccurrences(of: "[\u{00A0}\u{202F}\u{2009}]", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "[\u{200B}-\u{200F}\u{202A}-\u{202E}\u{2066}-\u{2069}\u{FEFF}]", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// One entry per line or table cell, in reading order.
    public static func tokens(_ raw: String) -> [String] {
        raw.split(whereSeparator: { $0.isNewline || $0 == "\t" })
            .map { normalize(String($0)) }
            .filter { !$0.isEmpty && !isIconName($0) }
    }

    /// Material icon ligatures such as `open_in_new` are rendered as icons but read as text.
    static func isIconName(_ s: String) -> Bool {
        s.range(of: "^[a-z0-9]+(_[a-z0-9]+)+$", options: .regularExpression) != nil
    }

    static let billingAccountPattern = "\\b[0-9A-F]{6}-[0-9A-F]{6}-[0-9A-F]{6}\\b"

    /// The snapshot is meant to be pasted into chats, so account identifiers stay out of it.
    public static func redact(_ s: String) -> String {
        s.replacingOccurrences(of: "[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,}", with: "[email]", options: .regularExpression)
            .replacingOccurrences(of: billingAccountPattern, with: "[billing-account]", options: .regularExpression)
    }

    /// Drops query and fragment (project IDs, landing parameters) and hides account IDs in the path.
    public static func redactedURL(_ url: URL) -> String {
        var c = URLComponents(url: url, resolvingAgainstBaseURL: false)
        c?.query = nil
        c?.fragment = nil
        return redact(c?.string ?? url.host ?? "")
    }

    private static let keyword = try! NSRegularExpression(
        pattern: "credit|guthaben|balance|\\$|€|£|\\b[kmgt]b\\b|used|belegt|remaining|verbleibend|verfügbar|available|left|expire|ablauf|verfällt|billing|abrechnung|quota|kontingent|limit|storage|speicher|total|gesamt|month|monat|spend|spent|kosten|ausgaben|nutzung|usage|anfragen|requests|token|aktiv|active",
        options: .caseInsensitive
    )

    /// Readable fallback next to the parsed metrics: relevant lines with their neighbours, redacted.
    public static func summary(_ tokens: [String], limit: Int = 4000) -> String {
        let lines = tokens.filter { $0.count < 180 }
        var keep = IndexSet()
        for (i, line) in lines.enumerated()
        where keyword.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil {
            keep.insert(integersIn: max(0, i - 1)...min(lines.count - 1, i + 2))
        }
        let picked = keep.isEmpty ? lines : keep.map { lines[$0] }
        var out = "", previous = "", seenLong = Set<String>()
        // Equal neighbours are layout echoes, except for figures: "9 € | 9 €" is remaining and original value.
        for line in picked where line != previous || line.contains(where: \.isNumber) {
            // Long sentences repeat for every chart; short values may legitimately repeat.
            if line.count > 40, !seenLong.insert(line).inserted { continue }
            let next = out.isEmpty ? line : out + " | " + line
            if next.count > limit { break }
            out = next
            previous = line
        }
        return redact(out)
    }
}
