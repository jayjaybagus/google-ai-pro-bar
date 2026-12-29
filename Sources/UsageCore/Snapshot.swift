import Foundation

/// Result of the last attempt to read a live page.
public enum CaptureStatus: String, Codable, Sendable {
    case ok
    case loginRequired = "login_required"
    case unexpectedPage = "unexpected_page"
    case failed
}

/// Machine-readable snapshot exported to `~/.google-ai-pro-bar/status.json` for AI assistants.
public struct AIStatusSnapshot: Codable {
    public struct ResetInfo: Codable {
        /// All `null` while the billing day is neither read from Google nor entered by the user.
        public let billingDayOfMonth: Int?
        public let daysUntilMonthlyReset: Int?
        public let nextResetDateISO: String?
        /// `user` (typed in) or `google_flow` (read from the Flow account panel).
        public let source: String?

        public init(billingDayOfMonth: Int?, daysUntilMonthlyReset: Int?, nextResetDateISO: String?, source: String? = nil) {
            self.source = source
            self.billingDayOfMonth = billingDayOfMonth
            self.daysUntilMonthlyReset = daysUntilMonthlyReset
            self.nextResetDateISO = nextResetDateISO
        }

        // Written by hand so unknown values appear as explicit `null` instead of vanishing.
        public func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(billingDayOfMonth, forKey: .billingDayOfMonth)
            try c.encode(daysUntilMonthlyReset, forKey: .daysUntilMonthlyReset)
            try c.encode(nextResetDateISO, forKey: .nextResetDateISO)
            try c.encode(source, forKey: .source)
        }
    }

    /// Notes typed in by the user. Never live values.
    public struct Balances: Codable {
        public let aiCreditsLabel: String
        public let cloudCreditsLabel: String
        public let storageLabel: String
        public let cloudCreditsClaimedInAIStudio: Bool

        public init(aiCreditsLabel: String, cloudCreditsLabel: String, storageLabel: String, cloudCreditsClaimedInAIStudio: Bool) {
            self.aiCreditsLabel = aiCreditsLabel
            self.cloudCreditsLabel = cloudCreditsLabel
            self.storageLabel = storageLabel
            self.cloudCreditsClaimedInAIStudio = cloudCreditsClaimedInAIStudio
        }
    }

    public struct LiveTabCapture: Codable {
        public var section: String
        public var url: String
        /// When `extractedSummary` and `metrics` were really read. Not touched by failed attempts.
        public var capturedAtISO: String?
        public var extractedSummary: String
        public var metrics: UsageMetrics?
        /// Outcome of the latest attempt; older data is kept when it is not `ok`.
        public var status: CaptureStatus?
        public var lastAttemptAtISO: String?
        public var problem: String?

        public init(section: String, url: String, capturedAtISO: String?, extractedSummary: String, metrics: UsageMetrics?,
                    status: CaptureStatus?, lastAttemptAtISO: String?, problem: String?) {
            self.section = section
            self.url = url
            self.capturedAtISO = capturedAtISO
            self.extractedSummary = extractedSummary
            self.metrics = metrics
            self.status = status
            self.lastAttemptAtISO = lastAttemptAtISO
            self.problem = problem
        }
    }

    public struct SyncInfo: Codable, Equatable {
        public enum State: String, Codable, Sendable { case idle, running }
        public var state: State
        public var trigger: String?
        public var startedAtISO: String?
        public var finishedAtISO: String?
        /// Counts finished syncs, so a waiting caller can tell a new result from an old one.
        public var completedCount: Int

        public init(state: State = .idle, trigger: String? = nil, startedAtISO: String? = nil, finishedAtISO: String? = nil, completedCount: Int = 0) {
            self.state = state
            self.trigger = trigger
            self.startedAtISO = startedAtISO
            self.finishedAtISO = finishedAtISO
            self.completedCount = completedCount
        }
    }

    public struct BenefitRecord: Codable {
        public let id: String
        public let category: String
        public let title: String
        public let allowance: String
        public let expiryPolicy: String
        public let expiryDetails: String
        public let url: String?

        public init(id: String, category: String, title: String, allowance: String, expiryPolicy: String, expiryDetails: String, url: String?) {
            self.id = id
            self.category = category
            self.title = title
            self.allowance = allowance
            self.expiryPolicy = expiryPolicy
            self.expiryDetails = expiryDetails
            self.url = url
        }
    }

    public static let currentSchemaVersion = 2

    public let schemaVersion: Int
    public let app: String
    public let updatedAtISO: String
    public let plan: String
    public let sync: SyncInfo
    public let reset: ResetInfo
    public let balances: Balances
    public let liveCaptures: [String: LiveTabCapture]
    public var benefits: [BenefitRecord]

    public init(app: String, updatedAtISO: String, plan: String, sync: SyncInfo, reset: ResetInfo, balances: Balances,
                liveCaptures: [String: LiveTabCapture], benefits: [BenefitRecord]) {
        self.schemaVersion = Self.currentSchemaVersion
        self.app = app
        self.updatedAtISO = updatedAtISO
        self.plan = plan
        self.sync = sync
        self.reset = reset
        self.balances = balances
        self.liveCaptures = liveCaptures
        self.benefits = benefits
    }
}

/// The part of `status.json` that must survive a restart. Decoded on its own, so a change
/// elsewhere in the format never throws away the last good readings.
public struct PersistedState: Decodable {
    public let sync: AIStatusSnapshot.SyncInfo?
    public let liveCaptures: [String: AIStatusSnapshot.LiveTabCapture]

    enum CodingKeys: String, CodingKey { case sync, liveCaptures }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sync = try? c.decodeIfPresent(AIStatusSnapshot.SyncInfo.self, forKey: .sync)
        liveCaptures = (try? c.decodeIfPresent([String: AIStatusSnapshot.LiveTabCapture].self, forKey: .liveCaptures)) ?? [:]
    }
}
