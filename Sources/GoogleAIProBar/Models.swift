import Foundation
import SwiftUI

/// Navigation sections for the dashboard window and live usage tabs.
enum NavSection: String, CaseIterable, Identifiable, Codable {
    case overview = "Overview"
    case flow = "Flow Credits (1,000/mo)"
    case aiCredits = "AI Credits (top-up)"
    case colab = "Colab Compute Units"
    case cloudBilling = "Cloud Credits ($10/mo)"
    case aiStudio = "AI Studio Usage"
    case storage = "Google One Storage"
    case tools = "All Tools & Links"

    var id: String { rawValue }

    var slug: String {
        switch self {
        case .overview: return "overview"
        case .flow: return "flow"
        case .aiCredits: return "ai_credits"
        case .colab: return "colab"
        case .cloudBilling: return "cloud_billing"
        case .aiStudio: return "ai_studio"
        case .storage: return "storage"
        case .tools: return "tools"
        }
    }

    var icon: String {
        switch self {
        case .overview: return "square.grid.2x2.fill"
        case .flow: return "film.stack.fill"
        case .aiCredits: return "sparkles"
        case .colab: return "bolt.horizontal.circle.fill"
        case .cloudBilling: return "dollarsign.circle.fill"
        case .aiStudio: return "cpu.fill"
        case .storage: return "externaldrive.fill.badge.icloud"
        case .tools: return "safari.fill"
        }
    }

    var tint: Color {
        switch self {
        case .overview: return .blue
        case .flow: return .pink
        case .aiCredits: return .purple
        case .colab: return .yellow
        case .cloudBilling: return .green
        case .aiStudio: return .orange
        case .storage: return .cyan
        case .tools: return .indigo
        }
    }

    var liveURL: URL? {
        switch self {
        case .flow: return URL(string: "https://flow.google.com/")
        case .aiCredits: return URL(string: "https://one.google.com/ai/activity")
        // Public welcome notebook: opening it neither creates a file nor starts a runtime.
        case .colab: return URL(string: "https://colab.research.google.com/notebooks/intro.ipynb")
        case .cloudBilling: return URL(string: "https://console.cloud.google.com/billing")
        case .aiStudio: return URL(string: "https://aistudio.google.com/usage")
        case .storage: return URL(string: "https://one.google.com/storage")
        case .overview, .tools: return nil
        }
    }

    var subtitle: String {
        switch self {
        case .overview: return "All benefits, balances & expiry rules"
        case .flow: return "Video & image generation in Google Flow"
        case .aiCredits: return "Bought credits for use beyond plan limits"
        case .colab: return "GPU & accelerator time in notebooks"
        case .cloudBilling: return "Google Cloud Console · Credits & expiry"
        case .aiStudio: return "Gemini API usage & billing"
        case .storage: return "Drive, Gmail & Google Photos"
        case .tools: return "Quick access to all included apps"
        }
    }
}

struct BenefitItem: Identifiable, Hashable {
    enum Category: String, CaseIterable {
        case credits = "Monthly Credits & Allowances"
        case coding = "Developer & Agent Platforms"
        case creative = "AI Apps, Creative & Research"
        case cloud = "Storage, Home & Perks"
    }

    enum ExpiryKind: String, Hashable, Codable {
        case monthlyReset = "monthly_reset"
        case rollover90Days = "rollover_90_days"
        case rollover12Months = "rollover_12_months"
        case rollingQuota = "rolling_quota"
        case ongoing = "ongoing"

        var label: String {
            switch self {
            case .monthlyReset: return "Expires monthly"
            case .rollover90Days: return "90-day rollover"
            case .rollover12Months: return "12-mo rollover"
            case .rollingQuota: return "Rolling quota"
            case .ongoing: return "No expiry"
            }
        }

        var color: Color {
            switch self {
            case .monthlyReset: return .red
            case .rollover90Days, .rollover12Months: return .orange
            case .rollingQuota: return .blue
            case .ongoing: return .green
            }
        }

        var icon: String {
            switch self {
            case .monthlyReset: return "exclamationmark.triangle.fill"
            case .rollover90Days, .rollover12Months: return "calendar.badge.clock"
            case .rollingQuota: return "arrow.triangle.2.circlepath"
            case .ongoing: return "checkmark.shield.fill"
            }
        }
    }

    let id: String
    let category: Category
    let title: String
    let badge: String
    let summary: String
    let expiryKind: ExpiryKind
    let expiryNote: String
    let icon: String
    let tint: Color
    let targetSection: NavSection?
    let externalURL: URL?
}

enum GoogleAIProCatalog {
    static let all: [BenefitItem] = [
        // Monthly Credits & Allowances
        BenefitItem(
            id: "cloud-10",
            category: .credits,
            title: "Google Cloud / Gemini API",
            badge: "$10 / month",
            summary: "Paid Gemini API calls, Cloud Run, Vertex AI, Firestore, and custom apps.",
            expiryKind: .rollover12Months,
            expiryNote: "Does NOT expire at month end: each $10 monthly grant rolls over and stays valid for 12 months (oldest spent first). Activate once in Google AI Studio.",
            icon: "dollarsign.circle.fill",
            tint: .green,
            targetSection: .cloudBilling,
            externalURL: URL(string: "https://console.cloud.google.com/billing")
        ),
        BenefitItem(
            id: "flow-credits-1000",
            category: .credits,
            title: "Google Flow Credits",
            badge: "1,000 / month",
            summary: "Video and image generation in Google Flow. The balance is shown in the Flow account panel.",
            expiryKind: .monthlyReset,
            expiryNote: "Renewed on the monthly billing day: unused plan credits do not roll over.",
            icon: "film.stack.fill",
            tint: .pink,
            targetSection: .flow,
            externalURL: URL(string: "https://flow.google.com")
        ),
        BenefitItem(
            id: "ai-credits",
            category: .credits,
            title: "Google AI Credits",
            badge: "Top-up",
            summary: "Bought credits to keep using AI models after reaching a plan limit. Separate from the monthly Flow credits.",
            expiryKind: .rollover12Months,
            expiryNote: "Purchased top-up packs have their own validity (typically 12 months).",
            icon: "sparkles",
            tint: .purple,
            targetSection: .aiCredits,
            externalURL: URL(string: "https://one.google.com/ai/activity")
        ),
        BenefitItem(
            id: "colab-200",
            category: .credits,
            title: "Google Colab Compute Units",
            badge: "200 units / mo",
            summary: "Faster GPUs/accelerators and longer runtimes in Python/ML notebooks.",
            expiryKind: .rollover90Days,
            expiryNote: "Granted monthly; unused units carry over and expire after 90 days.",
            icon: "bolt.horizontal.circle.fill",
            tint: .yellow,
            targetSection: .colab,
            externalURL: URL(string: "https://colab.research.google.com")
        ),

        // Developer & Agent Platforms
        BenefitItem(
            id: "antigravity",
            category: .coding,
            title: "Google Antigravity",
            badge: "Pro Quota",
            summary: "Gemini 4 Neon, Carbon, Hydrogen & Orchestrator with rolling 5-hour/weekly quota + Antigravity Apps.",
            expiryKind: .rollingQuota,
            expiryNote: "No credit expiry: base quota refreshes on a rolling 5-hour window (up to weekly cap). Optional AI credit overages can be enabled.",
            icon: "atom",
            tint: .blue,
            targetSection: nil,
            externalURL: URL(string: "https://antigravity.google/docs/plans")
        ),
        BenefitItem(
            id: "ai-studio",
            category: .coding,
            title: "Google AI Studio",
            badge: "API & Build",
            summary: "Paid API keys, Playground, Build mode, and claiming your $10/mo developer credits.",
            expiryKind: .rollover12Months,
            expiryNote: "Draws from your $10/mo Cloud credits (12-month validity each). View live spend in the AI Studio Usage tab.",
            icon: "cpu.fill",
            tint: .orange,
            targetSection: .aiStudio,
            externalURL: URL(string: "https://aistudio.google.com")
        ),
        BenefitItem(
            id: "dev-tools",
            category: .coding,
            title: "Gemini CLI, Code Assist & Jules",
            badge: "Higher Limits",
            summary: "Expanded quotas in the terminal (Gemini CLI), IDEs (Code Assist), and the Jules coding agent.",
            expiryKind: .rollingQuota,
            expiryNote: "Daily/rolling usage limits — automatically refresh, no rollover.",
            icon: "terminal.fill",
            tint: .teal,
            targetSection: nil,
            externalURL: URL(string: "https://developers.google.com/program")
        ),
        BenefitItem(
            id: "firebase-studio",
            category: .coding,
            title: "Firebase Studio",
            badge: "Up to 30 workspaces",
            summary: "Cloud development environment with expanded workspace allowance.",
            expiryKind: .ongoing,
            expiryNote: "No expiry — active as long as Google AI Pro is subscribed.",
            icon: "flame.fill",
            tint: .red,
            targetSection: nil,
            externalURL: URL(string: "https://studio.firebase.google.com")
        ),

        // AI Apps, Creative & Research
        BenefitItem(
            id: "gemini-app",
            category: .creative,
            title: "Gemini App, Deep Research & Tasks",
            badge: "~4× Limits",
            summary: "Gemini Neon/Omni Flash (1M token context), Deep Research, scheduled Tasks/Daily Brief + Gmail, Docs, Sheets, Slides & Drive.",
            expiryKind: .rollingQuota,
            expiryNote: "Rolling usage limits — continuously refreshed, no credit expiry.",
            icon: "bubble.left.and.text.bubble.right.fill",
            tint: .blue,
            targetSection: nil,
            externalURL: URL(string: "https://gemini.google.com")
        ),
        BenefitItem(
            id: "flow-whisk",
            category: .creative,
            title: "Google Flow & Whisk",
            badge: "Veo & Image/Video",
            summary: "AI creative studio for cinematic video scenes (Flow) and visual remixes (Whisk).",
            expiryKind: .monthlyReset,
            expiryNote: "Draws from your 1,000 monthly Flow credits, renewed on the billing day.",
            icon: "film.stack.fill",
            tint: .pink,
            targetSection: .flow,
            externalURL: URL(string: "https://flow.google.com")
        ),
        BenefitItem(
            id: "google-vids",
            category: .creative,
            title: "Google Vids",
            badge: "500s + 25 Avatars/mo",
            summary: "AI video creation in Workspace: up to 500 seconds of Veo video clips and 25 AI avatar generations per month.",
            expiryKind: .monthlyReset,
            expiryNote: "Resets on the 1st of each month (Pacific Time), no rollover. Google shows no remaining amount, only a warning near the limit.",
            icon: "video.badge.waveform.fill",
            tint: .mint,
            targetSection: nil,
            externalURL: URL(string: "https://vids.google.com")
        ),
        BenefitItem(
            id: "notebooklm",
            category: .creative,
            title: "NotebookLM Plus",
            badge: "Pro Limits",
            summary: "Higher limits for notebooks, sources, audio overviews, and deep document analysis.",
            expiryKind: .rollingQuota,
            expiryNote: "Daily/rolling Pro quotas — no credit expiry.",
            icon: "book.closed.fill",
            tint: .indigo,
            targetSection: nil,
            externalURL: URL(string: "https://notebooklm.google.com")
        ),
        BenefitItem(
            id: "google-photos-ai",
            category: .creative,
            title: "Google Photos AI (Remix & Photo-to-Video)",
            badge: "Higher Limits",
            summary: "Expanded generative photo editing, Remix generations, and Veo Photo-to-Video (regional).",
            expiryKind: .rollingQuota,
            expiryNote: "Rolling usage limits included in the plan.",
            icon: "photo.on.rectangle.angled",
            tint: .orange,
            targetSection: nil,
            externalURL: URL(string: "https://photos.google.com")
        ),

        // Storage, Home & Perks
        BenefitItem(
            id: "google-one-storage",
            category: .cloud,
            title: "Google One Storage & Family",
            badge: "5 TB · +5 members",
            summary: "Shared cloud storage across Drive, Gmail & Photos — shareable with up to 5 family members at no extra cost.",
            expiryKind: .ongoing,
            expiryNote: "No expiry — active for the duration of your Google AI Pro plan.",
            icon: "externaldrive.fill.badge.icloud",
            tint: .cyan,
            targetSection: .storage,
            externalURL: URL(string: "https://one.google.com/storage")
        ),
        BenefitItem(
            id: "google-home-premium",
            category: .cloud,
            title: "Google Home Premium (Standard)",
            badge: "30-day video",
            summary: "30 days of Nest event video history, intelligent alerts & Gemini automations (regional).",
            expiryKind: .ongoing,
            expiryNote: "No expiry — active while subscribed.",
            icon: "house.and.flag.fill",
            tint: .teal,
            targetSection: nil,
            externalURL: URL(string: "https://home.google.com")
        ),
        BenefitItem(
            id: "google-health",
            category: .cloud,
            title: "Google Health Coach / Premium",
            badge: "AI Coach",
            summary: "Personalized Gemini coaching for sleep, recovery, fitness & nutrition (regional).",
            expiryKind: .ongoing,
            expiryNote: "No expiry — active while subscribed.",
            icon: "heart.text.clipboard.fill",
            tint: .pink,
            targetSection: nil,
            externalURL: URL(string: "https://one.google.com/benefits")
        ),
        BenefitItem(
            id: "google-meet-premium",
            category: .cloud,
            title: "Google Meet Premium",
            badge: "Extended Calls",
            summary: "Longer group calls, enhanced noise cancellation, and meeting recordings.",
            expiryKind: .ongoing,
            expiryNote: "No expiry — included with Google One.",
            icon: "video.fill",
            tint: .green,
            targetSection: nil,
            externalURL: URL(string: "https://meet.google.com")
        ),
        BenefitItem(
            id: "google-store-cashback",
            category: .cloud,
            title: "Google Store Cashback",
            badge: "10% back",
            summary: "Up to 10% back in Google Store credit on eligible hardware purchases (regional).",
            expiryKind: .rollover12Months,
            expiryNote: "Issued store credit carries its own expiration date visible in Google Store.",
            icon: "bag.fill",
            tint: .indigo,
            targetSection: nil,
            externalURL: URL(string: "https://store.google.com")
        ),
        BenefitItem(
            id: "youtube-lite",
            category: .cloud,
            title: "YouTube Premium Lite",
            badge: "Regional",
            summary: "Ad-free videos, background play & offline downloads (excludes YouTube Music/Shorts, regional).",
            expiryKind: .ongoing,
            expiryNote: "No expiry — active while subscribed (check Google One benefits).",
            icon: "play.rectangle.fill",
            tint: .red,
            targetSection: nil,
            externalURL: URL(string: "https://one.google.com/benefits")
        )
    ]
}
