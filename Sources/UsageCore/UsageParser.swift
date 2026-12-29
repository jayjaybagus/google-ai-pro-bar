import Foundation

/// Reads known figures out of the page text (German and English Google pages).
public enum UsageParser {

    // MARK: Pages

    public static func flow(_ t: [String], today: Date = Date()) -> UsageMetrics.Flow? {
        guard let credits = t.lazy.compactMap({ groups($0, "^([\\d.,]+) (?:google )?flow[ -](?:guthaben|credit|punkte)") }).first.flatMap({ integer($0[0]) })
        else { return nil }
        let reset = t.first { matches($0, "zurückgesetzt|\\breset") }
        return .init(credits: credits, resetDateISO: reset.flatMap { nextDate(in: $0, today: today) })
    }

    /// The sentence is partly English on German pages; an empty balance is written out as a word.
    public static func colab(_ t: [String]) -> UsageMetrics.Colab? {
        let unit = "(?:compute units?|recheneinheit(?:en)?)\\b"
        for line in t {
            guard let g = groups(line, "(?:^|\\s)(zero|no|keine|null|\\d[\\d.,]*) (?:verfügbaren? )?\(unit)") else { continue }
            if let n = decimal(g[0]) { return .init(computeUnits: n) }
            return .init(computeUnits: 0)
        }
        return nil
    }

    public static func aiCredits(_ t: [String]) -> UsageMetrics.AICredits? {
        value(after: ["ki-guthaben", "ai credits"], in: t).flatMap(integer).map { .init(balance: $0) }
    }

    public static func aiStudio(_ t: [String]) -> UsageMetrics.AIStudio? {
        var m = UsageMetrics.AIStudio()
        m.requests = value(after: ["gesamtzahl der anfragen", "total requests", "total number of requests"], in: t).flatMap(integer)
        m.inputTokens = value(after: ["eingabetokens insgesamt", "total input tokens"], in: t).flatMap(integer)
        m.outputTokens = value(after: ["ausgabetokens insgesamt", "total output tokens"], in: t).flatMap(integer)
        guard m.requests != nil || m.inputTokens != nil || m.outputTokens != nil else { return nil }
        m.timeRange = t.first { matches($0, "^(last )?\\d+ (tage|days|stunden|hours)$") }
        m.tier = t.first { matches($0, "^((paid )?tier \\d|preisstufe \\d|free tier|kostenlose stufe)$") }
        return m
    }

    public static func storage(_ t: [String]) -> UsageMetrics.Storage? {
        let size = "([\\d.,]+ ?(?:B|KB|MB|GB|TB))"
        guard let g = t.lazy.compactMap({ groups($0, "\(size) (?:von|of) \(size) (?:belegt|used)") }).first else { return nil }
        var breakdown: [String: String] = [:]
        for (key, labels) in [("drive", ["google drive"]), ("gmail", ["gmail"]), ("photos", ["google fotos", "google photos"])] {
            breakdown[key] = value(after: labels, in: t) { matches($0, "^\(size)$") }
        }
        var percent: Double?
        if let used = bytes(g[0]), let total = bytes(g[1]), total > 0 { percent = (used / total * 1000).rounded() / 10 }
        return .init(used: g[0], total: g[1], percentUsed: percent, breakdown: breakdown)
    }

    /// Billing account list: account ID and 30-day spend of the first active account.
    public static func billingOverview(_ t: [String]) -> (accountID: String, spend: String?)? {
        let ids = t.indices.filter { matches(t[$0], "^\(PageText.billingAccountPattern)$") }
        guard let first = ids.first else { return nil }
        let isActive = { (i: Int) in t[(i + 1)..<min(i + 3, t.count)].contains { ["aktiv", "active"].contains($0.lowercased()) } }
        let i = ids.first(where: isActive) ?? first
        return (t[i], i > 0 && isMoney(t[i - 1]) ? t[i - 1] : nil)
    }

    /// Credits table: `name, status, percent, remaining, original, …, start date, end date, …` per row.
    /// `nil` means the table was not there; an empty list means it was there without available credits.
    public static func availableCredits(_ t: [String]) -> [UsageMetrics.CloudCredit]? {
        guard t.contains(where: { ["guthabenname", "credit name"].contains($0.lowercased()) }) else { return nil }
        let statuses: Set = ["verfügbar", "available", "abgelaufen", "expired", "aufgebraucht", "exhausted", "used", "depleted"]
        let rows = t.indices.filter { i in
            i > 0 && i + 1 < t.count && statuses.contains(t[i].lowercased()) && (percent(t[i + 1]) != nil || ["—", "–", "-"].contains(t[i + 1]))
        }
        return rows.enumerated().compactMap { n, i in
            guard ["verfügbar", "available"].contains(t[i].lowercased()) else { return nil }
            let end = n + 1 < rows.count ? rows[n + 1] - 1 : t.count
            let row = Array(t[(i + 1)..<max(i + 1, end)])
            let money = row.filter(isMoney)
            let dates = row.compactMap(isoDate)
            return .init(name: name(at: i - 1, in: t), percentRemaining: percent(t[i + 1]), remaining: money.first,
                         original: money.dropFirst().first, startDateISO: dates.first, endDateISO: dates.dropFirst().first)
        }
    }

    private static func name(at i: Int, in t: [String]) -> String { PageText.redact(t[i]) }

    // MARK: Values

    static func value(after labels: [String], in t: [String], where accept: (String) -> Bool = { integer($0) != nil }) -> String? {
        for i in t.indices.dropLast() where labels.contains(t[i].lowercased()) && accept(t[i + 1]) { return t[i + 1] }
        return nil
    }

    /// `123.456`, `123,456` and `42` — but not `1,5`, `8 €` or `3 of 5`.
    static func integer(_ s: String) -> Int? {
        guard matches(s, "^(\\d+|\\d{1,3}([.,' ]\\d{3})+)$") else { return nil }
        return Int(s.filter(\.isNumber))
    }

    static func percent(_ s: String) -> Int? {
        groups(s, "^(\\d{1,3}) ?%$").flatMap { Int($0[0]) }
    }

    static func isMoney(_ s: String) -> Bool {
        matches(s, "^[-−]?[\\d.,]+ ?(€|\\$|£|EUR|USD|GBP|CHF)$") || matches(s, "^[-−]?(€|US\\$|\\$|£|CHF) ?[\\d.,]+$")
    }

    /// Amount and currency of a money string, for adding up credits.
    public static func money(_ s: String) -> (amount: Double, currency: String)? {
        guard isMoney(s), let amount = decimal(s.filter { $0.isNumber || $0 == "." || $0 == "," }) else { return nil }
        let currency = s.filter { !$0.isNumber && !".,-− ".contains($0) }
        return (s.contains("-") || s.contains("−") ? -amount : amount, currency)
    }

    /// The last separator is the decimal one, unless exactly three digits follow a lone separator.
    static func decimal(_ s: String) -> Double? {
        guard let last = s.lastIndex(where: { ".,".contains($0) }) else { return Double(s) }
        let tail = s[s.index(after: last)...]
        let separators = s.filter { ".,".contains($0) }
        let digits = { (x: Substring) in x.filter(\.isNumber) }
        if tail.count == 3, Set(separators).count == 1 { return Double(digits(s[...])) }
        return Double("\(digits(s[..<last])).\(tail)")
    }

    static func bytes(_ s: String) -> Double? {
        guard let g = groups(s, "^([\\d.,]+) ?(B|KB|MB|GB|TB)$"), let n = decimal(g[0]) else { return nil }
        let powers = ["B": 0, "KB": 1, "MB": 2, "GB": 3, "TB": 4]
        return powers[g[1].uppercased()].map { n * pow(1024, Double($0)) }
    }

    static func isoDate(_ s: String) -> String? {
        guard matches(s, "^(\\d{1,2}\\. ?\\p{L}+\\.? \\d{4}|\\p{L}+\\.? \\d{1,2}, \\d{4}|\\d{1,2} \\p{L}+ \\d{4}|\\d{4}-\\d{2}-\\d{2}|\\d{2}\\.\\d{2}\\.\\d{4})$") else { return nil }
        let out = formatter("en_US_POSIX", "yyyy-MM-dd")
        for (locale, formats) in [("de_DE", ["d. MMMM yyyy", "d. MMM yyyy", "dd.MM.yyyy"]),
                                  ("en_US_POSIX", ["MMMM d, yyyy", "MMM d, yyyy", "d MMMM yyyy", "d MMM yyyy", "yyyy-MM-dd"])] {
            for format in formats {
                if let date = formatter(locale, format).date(from: s) { return out.string(from: date) }
            }
        }
        return nil
    }

    /// Next occurrence of a day and month given without a year, such as `3. Mai um 9:15` or `May 3 at 9:15 AM`.
    static func nextDate(in s: String, today: Date) -> String? {
        let months = ["jan": 1, "feb": 2, "mär": 3, "mrz": 3, "mar": 3, "apr": 4, "mai": 5, "may": 5, "jun": 6, "jul": 7, "aug": 8,
                      "sep": 9, "okt": 10, "oct": 10, "nov": 11, "dez": 12, "dec": 12]
        let candidates = [groups(s, "\\b(\\d{1,2})\\.? (\\p{L}{3,})"), groups(s, "(\\p{L}{3,})\\.? (\\d{1,2})\\b(?!:)").map { [$0[1], $0[0]] }]
        guard let (day, month) = candidates.lazy.compactMap({ g -> (Int, Int)? in
            guard let g, let day = Int(g[0]), let month = months[String(g[1].lowercased().prefix(3))] else { return nil }
            return (day, month)
        }).first else { return nil }
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: today)
        let year = calendar.component(.year, from: start)
        for y in [year, year + 1] {
            guard let date = calendar.date(from: DateComponents(year: y, month: month, day: day)), calendar.component(.month, from: date) == month else { continue }
            if date >= start { return String(format: "%04d-%02d-%02d", y, month, day) }
        }
        return nil
    }

    private static func formatter(_ locale: String, _ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: locale)
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = format
        return f
    }

    static func matches(_ s: String, _ pattern: String) -> Bool {
        s.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    static func groups(_ s: String, _ pattern: String) -> [String]? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
        return (1..<m.numberOfRanges).map { Range(m.range(at: $0), in: s).map { String(s[$0]) } ?? "" }
    }
}
