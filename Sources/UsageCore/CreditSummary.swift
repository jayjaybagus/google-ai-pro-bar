import Foundation

/// One-line totals over several Cloud credits.
public enum CreditSummary {
    /// Sum of what is left. A trailing `+` marks credits whose amount Google did not show.
    public static func remaining(_ credits: [UsageMetrics.CloudCredit]) -> String? {
        let known = credits.compactMap(\.remaining)
        guard let first = known.first else { return nil }
        let suffix = known.count < credits.count ? "+" : ""
        if known.count == 1 { return first + suffix }
        let amounts = known.compactMap(UsageParser.money)
        guard amounts.count == known.count, Set(amounts.map(\.currency)).count == 1 else { return first + "+" }
        var sum = String(format: "%.2f", amounts.reduce(0) { $0 + $1.amount })
        // Same decimal sign as on the page, next to figures copied from it.
        if first.range(of: ",\\d{2}(\\D|$)", options: .regularExpression) != nil { sum = sum.replacingOccurrences(of: ".", with: ",") }
        return "\(sum) \(amounts[0].currency)\(suffix)"
    }

    public static func nextExpiry(_ credits: [UsageMetrics.CloudCredit]) -> String? {
        credits.filter { $0.percentRemaining != 0 }.compactMap(\.endDateISO).min()
    }
}
