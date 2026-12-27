import Foundation

public enum ResetCalculator {
    /// Next reset strictly after `today`. Days 29–31 fall back to the last day of shorter months.
    public static func nextReset(billingDay: Int, today: Date, calendar: Calendar = .current) -> Date? {
        guard (1...31).contains(billingDay) else { return nil }
        let start = calendar.startOfDay(for: today)
        guard let monthStart = calendar.date(from: calendar.dateComponents([.year, .month], from: start)) else { return nil }
        for offset in 0...1 {
            guard let month = calendar.date(byAdding: .month, value: offset, to: monthStart),
                  let length = calendar.range(of: .day, in: .month, for: month)?.count,
                  let candidate = calendar.date(byAdding: .day, value: min(billingDay, length) - 1, to: month) else { continue }
            if candidate > start { return candidate }
        }
        return nil
    }

    public static func days(from today: Date, to date: Date, calendar: Calendar = .current) -> Int {
        max(0, calendar.dateComponents([.day], from: calendar.startOfDay(for: today), to: calendar.startOfDay(for: date)).day ?? 0)
    }
}
