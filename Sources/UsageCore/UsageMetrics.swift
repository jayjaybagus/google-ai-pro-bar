import Foundation

/// Numbers recognised on the live pages. Anything not recognised stays `nil` — never a default.
public struct UsageMetrics: Codable, Equatable {
    public struct AICredits: Codable, Equatable {
        public var balance: Int
        public init(balance: Int) { self.balance = balance }
    }

    /// Balance as shown in the Flow account panel. Can exceed the monthly plan credits.
    public struct Flow: Codable, Equatable {
        public var credits: Int
        /// Day the monthly credits are renewed, which is also the billing day of the plan.
        public var resetDateISO: String?
        public init(credits: Int, resetDateISO: String?) {
            self.credits = credits
            self.resetDateISO = resetDateISO
        }
    }

    public struct Colab: Codable, Equatable {
        public var computeUnits: Double
        public init(computeUnits: Double) { self.computeUnits = computeUnits }
    }

    public struct CloudCredit: Codable, Equatable {
        public var name: String
        public var percentRemaining: Int?
        public var remaining: String?
        public var original: String?
        public var startDateISO: String?
        public var endDateISO: String?

        public init(name: String, percentRemaining: Int? = nil, remaining: String? = nil, original: String? = nil,
                    startDateISO: String? = nil, endDateISO: String? = nil) {
            self.name = name
            self.percentRemaining = percentRemaining
            self.remaining = remaining
            self.original = original
            self.startDateISO = startDateISO
            self.endDateISO = endDateISO
        }
    }

    public struct Cloud: Codable, Equatable {
        /// As shown in the billing account list, for the last 30 days.
        public var spendLast30Days: String?
        /// Credits that Google lists as available.
        public var availableCredits: [CloudCredit]?
        public init(spendLast30Days: String? = nil, availableCredits: [CloudCredit]? = nil) {
            self.spendLast30Days = spendLast30Days
            self.availableCredits = availableCredits
        }
    }

    public struct AIStudio: Codable, Equatable {
        public var requests: Int?
        public var inputTokens: Int?
        public var outputTokens: Int?
        public var timeRange: String?
        public var tier: String?
        public init(requests: Int? = nil, inputTokens: Int? = nil, outputTokens: Int? = nil, timeRange: String? = nil, tier: String? = nil) {
            self.requests = requests
            self.inputTokens = inputTokens
            self.outputTokens = outputTokens
            self.timeRange = timeRange
            self.tier = tier
        }
    }

    public struct Storage: Codable, Equatable {
        public var used: String
        public var total: String
        public var percentUsed: Double?
        public var breakdown: [String: String]
        public init(used: String, total: String, percentUsed: Double?, breakdown: [String: String]) {
            self.used = used
            self.total = total
            self.percentUsed = percentUsed
            self.breakdown = breakdown
        }
    }

    public var flow: Flow?
    public var aiCredits: AICredits?
    public var colab: Colab?
    public var cloud: Cloud?
    public var aiStudio: AIStudio?
    public var storage: Storage?

    public init(flow: Flow? = nil, aiCredits: AICredits? = nil, colab: Colab? = nil, cloud: Cloud? = nil, aiStudio: AIStudio? = nil, storage: Storage? = nil) {
        self.flow = flow
        self.aiCredits = aiCredits
        self.colab = colab
        self.cloud = cloud
        self.aiStudio = aiStudio
        self.storage = storage
    }
}
