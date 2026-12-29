import XCTest
@testable import UsageCore

/// All figures and identifiers here are made up; only the page structure is real.
final class UsageParserTests: XCTestCase {

    func testAICreditsReadsTheBalanceNotTheTopUpOffers() {
        XCTAssertEqual(UsageParser.aiCredits(["KI-Guthaben-Übersicht", "KI-Guthaben", "0", "add", "Hinzufügen"])?.balance, 0)
        XCTAssertEqual(UsageParser.aiCredits(["AI credits", "1,250", "Add"])?.balance, 1250)
        XCTAssertNil(UsageParser.aiCredits(["KI-Guthaben erhalten", "500", "Guthaben", "5,49 €"]))
    }

    func testFlowReadsBalanceAndResetDay() {
        let today = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 20))!
        XCTAssertEqual(UsageParser.flow(["1.234 Google Flow-Guthabenpunkte", "Wird am 3. Feb. um 9:15 zurückgesetzt", "Upgrade ausführen"], today: today),
                       .init(credits: 1234, resetDateISO: "2027-02-03"))
        XCTAssertEqual(UsageParser.flow(["77 Google Flow credits", "Resets Dec 3 at 9:15 AM"], today: today), .init(credits: 77, resetDateISO: "2026-12-03"))
        XCTAssertEqual(UsageParser.flow(["0 Google Flow credits"], today: today), .init(credits: 0, resetDateISO: nil))
        XCTAssertNil(UsageParser.flow(["Google Flow", "Upgrade ausführen"], today: today))
    }

    func testResetDayIsTodayOrLaterAndMustBeAMonth() {
        let today = Calendar.current.date(from: DateComponents(year: 2026, month: 5, day: 7, hour: 18))!
        XCTAssertEqual(UsageParser.nextDate(in: "Wird am 7. Mai um 9:15 zurückgesetzt", today: today), "2026-05-07")
        XCTAssertEqual(UsageParser.nextDate(in: "Wird am 6. Mai um 9:15 zurückgesetzt", today: today), "2027-05-06")
        XCTAssertEqual(UsageParser.nextDate(in: "Wird am 1. März zurückgesetzt", today: today), "2027-03-01")
        XCTAssertNil(UsageParser.nextDate(in: "Resets in 12 hours", today: today))
    }

    func testColabReadsUnitsIncludingZeroAsAWord() {
        XCTAssertEqual(UsageParser.colab(["You currently have zero compute units available. Resources offered free of charge are not guaranteed."])?.computeUnits, 0)
        XCTAssertEqual(UsageParser.colab(["You currently have 87.5 compute units available."])?.computeUnits, 87.5)
        XCTAssertEqual(UsageParser.colab(["Sie haben derzeit 87,5 Recheneinheiten."])?.computeUnits, 87.5)
        XCTAssertNil(UsageParser.colab(["Sie haben Google AI Pro abonniert.", "Weitere Informationen"]))
    }

    func testAIStudio() {
        let page = ["Preisstufe 1", "Zeitraum", "28 Tage", "Eingabetokens insgesamt", "123.456", "Ausgabetokens insgesamt", "7.890",
                    "Gesamtzahl der Anfragen", "42", "API-Anfragen insgesamt", "Alle API-Schlüssel"]
        XCTAssertEqual(UsageParser.aiStudio(page), .init(requests: 42, inputTokens: 123_456, outputTokens: 7_890, timeRange: "28 Tage", tier: "Preisstufe 1"))
        XCTAssertNil(UsageParser.aiStudio(["Gemini API – Nutzung", "Zeitraum", "28 Tage"]))
    }

    func testStorageGermanAndEnglish() {
        let de = UsageParser.storage(["12,50 GB von 5 TB belegt", "Google Drive", "10,25 GB", "Gmail", "0 GB", "Google Fotos", "2,25 GB"])
        XCTAssertEqual(de?.used, "12,50 GB")
        XCTAssertEqual(de?.total, "5 TB")
        XCTAssertEqual(de?.percentUsed, 0.2)
        XCTAssertEqual(de?.breakdown, ["drive": "10,25 GB", "gmail": "0 GB", "photos": "2,25 GB"])
        XCTAssertEqual(UsageParser.storage(["2.5 TB of 5 TB used"])?.percentUsed, 50)
        XCTAssertNil(UsageParser.storage(["Du hast 5 TB Speicherplatz"]))
    }

    func testBillingOverviewPrefersTheActiveAccount() {
        let page = ["Altes Konto", "Direkt", "0 €", "AAAAAA-111111-BBBBBB", "Geschlossen", "—", "Direkt", "7 €", "CCCCCC-222222-DDDDDD", "Aktiv", "—"]
        let found = UsageParser.billingOverview(page)
        XCTAssertEqual(found?.accountID, "CCCCCC-222222-DDDDDD")
        XCTAssertEqual(found?.spend, "7 €")
        XCTAssertNil(UsageParser.billingOverview(["Meine Rechnungskonten"]))
    }

    func testCreditsTableKeepsRowsApartAndSkipsUsedUpCredits() {
        let page = PageText.tokens("""
        Guthabenname\tStatus\tProzent verbleibend\tRestwert
        Startguthaben
        Verfügbar\t60 %
        120,00 €
        200,00 €\tEinmal
        Bestimmte Nutzung
        1. März 2026\t30. Mai 2026\tNettopreis
        Altes Guthaben
        Abgelaufen\t0 %
        0,00 €
        5,00 €\tEinmal
        1. Januar 2025\t1. Januar 2026
        Google Developer Program premium benefit
        Verfügbar\t100 %
        8,50 €
        8,50 €\tEinmal
        2. März 2026\t2. März 2027
        """)
        XCTAssertEqual(UsageParser.availableCredits(page), [
            .init(name: "Startguthaben", percentRemaining: 60, remaining: "120,00 €", original: "200,00 €", startDateISO: "2026-03-01", endDateISO: "2026-05-30"),
            .init(name: "Google Developer Program premium benefit", percentRemaining: 100, remaining: "8,50 €", original: "8,50 €", startDateISO: "2026-03-02", endDateISO: "2027-03-02")
        ])
    }

    func testExpiredCreditWithoutPercentageDoesNotLeakIntoTheRowAbove() {
        let page = ["Credit name", "Trial", "Available", "100 %", "$5.00", "One-time", "Trial", "Expired", "—", "$300.00", "January 1, 2025", "January 2, 2025"]
        XCTAssertEqual(UsageParser.availableCredits(page), [.init(name: "Trial", percentRemaining: 100, remaining: "$5.00")])
    }

    func testMissingCreditsTableIsUnknownNotEmpty() {
        XCTAssertNil(UsageParser.availableCredits(["Abrechnung", "Guthaben"]))
        XCTAssertEqual(UsageParser.availableCredits(["Credit name", "Status"]), [])
    }

    func testNumbers() {
        XCTAssertEqual(UsageParser.integer("123.456"), 123_456)
        XCTAssertEqual(UsageParser.integer("123,456"), 123_456)
        XCTAssertNil(UsageParser.integer("1,5"))
        XCTAssertNil(UsageParser.integer("8 €"))
        XCTAssertEqual(UsageParser.money("1.234,56 €")?.amount, 1234.56)
        XCTAssertEqual(UsageParser.money("$1,234.56")?.amount, 1234.56)
        XCTAssertEqual(UsageParser.money("$10")?.currency, "$")
        XCTAssertEqual(UsageParser.isoDate("3. Mai 2026"), "2026-05-03")
        XCTAssertEqual(UsageParser.isoDate("May 3, 2026"), "2026-05-03")
        XCTAssertNil(UsageParser.isoDate("Nettopreis"))
    }

    func testCreditSummary() {
        let a = UsageMetrics.CloudCredit(name: "A", percentRemaining: 50, remaining: "100,50 €", endDateISO: "2027-02-01")
        let b = UsageMetrics.CloudCredit(name: "B", percentRemaining: 100, remaining: "8,50 €", endDateISO: "2027-01-01")
        let used = UsageMetrics.CloudCredit(name: "C", percentRemaining: 0, remaining: "0,00 €", endDateISO: "2026-12-30")
        XCTAssertEqual(CreditSummary.remaining([a, b]), "109,00 €")
        XCTAssertEqual(CreditSummary.remaining([.init(name: "E", remaining: "$1,000.50"), .init(name: "F", remaining: "$2.00")]), "1002.50 $")
        XCTAssertEqual(CreditSummary.remaining([a]), "100,50 €")
        XCTAssertEqual(CreditSummary.remaining([a, .init(name: "D")]), "100,50 €+")
        XCTAssertNil(CreditSummary.remaining([]))
        XCTAssertEqual(CreditSummary.nextExpiry([a, b, used]), "2027-01-01")
    }
}

final class PageTextTests: XCTestCase {
    func testTokensDropIconNamesAndNormalizeSpaces() {
        XCTAssertEqual(PageText.tokens("open_in_new\nVerfügbar\t60\u{00A0}%\n\n  8\u{202F}€ "), ["Verfügbar", "60 %", "8 €"])
    }

    func testPrivateIdentifiersAreRemoved() {
        XCTAssertEqual(PageText.redact("max@example.com · ABCDEF-123456-ABCDEF"), "[email] · [billing-account]")
        XCTAssertEqual(PageText.redactedURL(URL(string: "https://example.com/billing/ABCDEF-123456-ABCDEF/credits?project=secret#x")!),
                       "https://example.com/billing/[billing-account]/credits")
        XCTAssertFalse(PageText.summary(["Guthaben", "max@example.com"]).contains("example.com"))
    }

    func testSummaryKeepsValuesNextToTheirLabel() {
        XCTAssertTrue(PageText.summary(["x", "y", "z", "Restwert Guthaben", "12"]).hasSuffix("Restwert Guthaben | 12"))
        XCTAssertEqual(PageText.summary(["Restwert", "9 €", "9 €", "Einmal", "Einmal"]), "Restwert | 9 € | 9 € | Einmal")
        XCTAssertLessThanOrEqual(PageText.summary(Array(repeating: ["Guthaben", "1"], count: 5000).flatMap { $0 }).count, 4000)
    }
}

final class ResetCalculatorTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return c
    }()

    private func day(_ y: Int, _ m: Int, _ d: Int) -> Date { calendar.date(from: DateComponents(year: y, month: m, day: d))! }

    func testNextReset() {
        XCTAssertEqual(ResetCalculator.nextReset(billingDay: 1, today: day(2026, 12, 27), calendar: calendar), day(2027, 1, 1))
        XCTAssertEqual(ResetCalculator.nextReset(billingDay: 15, today: day(2026, 3, 15), calendar: calendar), day(2026, 4, 15))
        XCTAssertEqual(ResetCalculator.nextReset(billingDay: 31, today: day(2026, 1, 31), calendar: calendar), day(2026, 2, 28))
        XCTAssertEqual(ResetCalculator.nextReset(billingDay: 31, today: day(2026, 2, 28), calendar: calendar), day(2026, 3, 31))
        XCTAssertNil(ResetCalculator.nextReset(billingDay: 0, today: day(2026, 1, 1), calendar: calendar))
    }

    func testDaysAcrossDaylightSaving() {
        XCTAssertEqual(ResetCalculator.days(from: day(2026, 3, 28), to: day(2026, 3, 30), calendar: calendar), 2)
    }
}

final class SnapshotTests: XCTestCase {
    func testReadingsFromTheOldFormatSurviveTheUpdate() throws {
        let old = """
        {"schemaVersion":1,"app":"GoogleAIProBar","liveCaptures":{"storage":{"section":"S","url":"https://x","capturedAtISO":"2026-01-01T00:00:00Z","extractedSummary":"1 GB"}}}
        """
        let state = try JSONDecoder().decode(PersistedState.self, from: Data(old.utf8))
        XCTAssertEqual(state.liveCaptures["storage"]?.extractedSummary, "1 GB")
        XCTAssertNil(state.liveCaptures["storage"]?.status)
        XCTAssertNil(state.sync)
    }

    func testFailedAttemptKeepsTheLastFiguresAndTheirTime() {
        var c = AIStatusSnapshot.LiveTabCapture(section: "Storage", url: "", capturedAtISO: nil, extractedSummary: "", metrics: nil,
                                                status: nil, lastAttemptAtISO: nil, problem: nil)
        let url = URL(string: "https://one.google.com/storage")!
        c.apply(.page(url: url, tokens: ["1 GB von 5 TB belegt"]), atISO: "T1") { UsageParser.storage($0).map { .init(storage: $0) } }
        XCTAssertEqual(c.status, .ok)
        for (outcome, status) in [(PageOutcome.failed("offline"), CaptureStatus.failed), (.loginRequired, .loginRequired), (.unexpectedPage(url: url), .unexpectedPage)] {
            c.apply(outcome, atISO: "T2") { _ in nil }
            XCTAssertEqual(c.status, status)
            XCTAssertEqual(c.capturedAtISO, "T1")
            XCTAssertEqual(c.lastAttemptAtISO, "T2")
            XCTAssertEqual(c.metrics?.storage?.used, "1 GB")
            XCTAssertNotNil(c.problem)
        }
    }

    func testUnknownBillingDayIsExplicitNull() throws {
        let json = String(decoding: try JSONEncoder().encode(AIStatusSnapshot.ResetInfo(billingDayOfMonth: nil, daysUntilMonthlyReset: nil, nextResetDateISO: nil)), as: UTF8.self)
        XCTAssertTrue(json.contains("\"nextResetDateISO\":null"))
    }
}
