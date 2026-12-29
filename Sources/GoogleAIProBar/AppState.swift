import Foundation
import SwiftUI
import UsageCore
import WebKit

/// Central app state for the menu bar popover, dashboard window, shared Google WebView session,
/// and the AI-readable JSON snapshot (`~/.google-ai-pro-bar/status.json`).
@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    nonisolated static let bundleID = Bundle.main.bundleIdentifier ?? "io.github.jayjaybagus.googleaiprobar"
    nonisolated static let snapshotDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".google-ai-pro-bar", isDirectory: true)
    nonisolated static let snapshotURL: URL = snapshotDirectory.appendingPathComponent("status.json")
    static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.3 Safari/605.1.15"

    enum SyncTrigger: String {
        case launch, hourly, retry, manual, external
        case signedIn = "signed_in"
    }

    @Published var selectedSection: NavSection = .overview

    /// Monthly billing day (1–31) entered by hand. 0 = use the day read from Google Flow.
    @AppStorage("billingDay") var billingDay: Int = 0 { didSet { scheduleExport() } }
    /// Checklist flag: have the $10/mo Cloud credits been claimed in Google AI Studio?
    @AppStorage("cloudCreditsClaimed") var cloudCreditsClaimed: Bool = false { didSet { scheduleExport() } }
    /// Optional user-entered quick notes (empty by default so AI assistants never mistake defaults for live values).
    @AppStorage("lastAiCreditsText") var lastAiCreditsText: String = "" { didSet { scheduleExport() } }
    @AppStorage("lastCloudCreditsText") var lastCloudCreditsText: String = "" { didSet { scheduleExport() } }
    @AppStorage("lastStorageText") var lastStorageText: String = "" { didSet { scheduleExport() } }
    /// Auto-detected active Google Cloud Billing Account ID (stored locally only) to jump straight to `/credits`.
    @AppStorage("detectedBillingAccountId") var detectedBillingAccountId: String = ""

    nonisolated static let liveSections: [NavSection] = [.flow, .aiCredits, .colab, .cloudBilling, .aiStudio, .storage]

    /// Cached web views of the visible tabs, sharing `WKWebsiteDataStore.default()` so one Google login covers all.
    private var webViews: [NavSection: WKWebView] = [:]
    private var delegates: [NavSection: WebCoordinator] = [:]
    private var urlObservers: [NavSection: NSKeyValueObservation] = [:]
    private var autoSyncTask: Task<Void, Never>?
    private var exportTask: Task<Void, Never>?
    private var syncAgainAfterSignIn = false
    private var requestObserver: SyncRequestObserver?

    @Published var isLoading: [NavSection: Bool] = [:]
    @Published var canGoBack: [NavSection: Bool] = [:]
    @Published var canGoForward: [NavSection: Bool] = [:]
    @Published var currentURL: [NavSection: String] = [:]
    @Published private(set) var liveCaptures: [String: AIStatusSnapshot.LiveTabCapture] = [:]
    @Published private(set) var syncInfo = AIStatusSnapshot.SyncInfo()
    @Published private(set) var exportError: String?
    @Published private(set) var copiedToast = false

    var isSyncing: Bool { syncInfo.state == .running }

    private init() {
        loadPersistedState()
        exportSnapshot()
        SyncCommand.installShortcut()
        requestObserver = SyncRequestObserver { [weak self] in
            Task { @MainActor in await self?.sync(trigger: .external) }
        }
        startAutoSyncLoop()
    }

    private func loadPersistedState() {
        guard let data = try? Data(contentsOf: Self.snapshotURL),
              let prev = try? JSONDecoder().decode(PersistedState.self, from: data) else { return }
        liveCaptures = prev.liveCaptures.mapValues {
            var c = $0
            c.extractedSummary = PageText.redact(c.extractedSummary)
            c.url = URL(string: c.url).map(PageText.redactedURL) ?? ""
            return c
        }
        syncInfo = prev.sync ?? .init()
        syncInfo.state = .idle  // a sync interrupted by quitting is not running any more
    }

    // MARK: Sync

    /// Syncs shortly after launch, then hourly. After a network failure it retries sooner, with growing pauses.
    private func startAutoSyncLoop() {
        autoSyncTask?.cancel()
        autoSyncTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(3))
            var trigger = SyncTrigger.launch
            var retryDelay = 300
            while !Task.isCancelled {
                guard let self else { return }
                await self.sync(trigger: trigger)
                let failed = self.liveCaptures.values.contains { $0.status == .failed }
                let delay = failed ? min(retryDelay, 3600) : 3600
                retryDelay = failed ? retryDelay * 2 : 300
                trigger = failed ? .retry : .hourly
                try? await Task.sleep(for: .seconds(delay))
            }
        }
    }

    /// Reads the live pages in hidden web views and returns when every page is done.
    /// Joins the running sync if there is one.
    func sync(_ sections: [NavSection] = AppState.liveSections, trigger: SyncTrigger) async {
        guard !isSyncing else {
            if trigger == .signedIn { syncAgainAfterSignIn = true }
            return
        }
        let activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "Reading Google AI Pro usage")
        defer { ProcessInfo.processInfo.endActivity(activity) }

        syncInfo.state = .running
        syncInfo.trigger = trigger.rawValue
        syncInfo.startedAtISO = Self.nowISO()
        exportSnapshot()

        await withTaskGroup(of: Void.self) { group in
            for section in sections {
                group.addTask { @MainActor in await self.refresh(section) }
            }
        }

        syncInfo.state = .idle
        syncInfo.finishedAtISO = Self.nowISO()
        syncInfo.completedCount += 1
        exportSnapshot()

        if syncAgainAfterSignIn {
            syncAgainAfterSignIn = false
            Task { await self.sync(trigger: .signedIn) }
        }
    }

    private func refresh(_ section: NavSection) async {
        guard let url = section.liveURL else { return }
        switch section {
        case .flow:
            let outcome = await PageReader.read(url, panel: Self.flowPanel, isExpected: { $0.host == url.host },
                                                isComplete: { UsageParser.flow($0) != nil })
            record(outcome, for: section) { UsageParser.flow($0).map { .init(flow: $0) } }
        case .colab:
            let outcome = await PageReader.read(url, panel: Self.colabPanel, isExpected: { $0.host == url.host },
                                                isComplete: { UsageParser.colab($0) != nil })
            record(outcome, for: section) { UsageParser.colab($0).map { .init(colab: $0) } }
        case .aiCredits:
            let outcome = await PageReader.read(url, isExpected: { $0.host == url.host && $0.path.contains("/ai/activity") },
                                                isComplete: { UsageParser.aiCredits($0) != nil })
            record(outcome, for: section) { UsageParser.aiCredits($0).map { .init(aiCredits: $0) } }
        case .storage:
            let outcome = await PageReader.read(url, isExpected: { $0.host == url.host && $0.path.contains("/storage") },
                                                isComplete: { UsageParser.storage($0) != nil })
            record(outcome, for: section) { UsageParser.storage($0).map { .init(storage: $0) } }
        case .aiStudio:
            let outcome = await PageReader.read(url, isExpected: { $0.host == url.host && $0.path.contains("/usage") },
                                                isComplete: { UsageParser.aiStudio($0)?.requests != nil })
            record(outcome, for: section) { UsageParser.aiStudio($0).map { .init(aiStudio: $0) } }
        case .cloudBilling:
            await refreshCloudBilling(url)
        case .overview, .tools:
            break
        }
    }

    private static let flowPanel = PageReader.Panel(
        open: """
        if (document.querySelector('flow-account-panel [role=dialog]')) return;
        document.querySelector('a[role=button][href*="SignOutOptions"]')?.click();
        """,
        text: """
        const link = document.querySelector('flow-account-panel a[href*="activity"]');
        return link?.closest('div[aria-label]')?.innerText ?? '';
        """
    )

    /// Runtime → View resources. The menu ignores a click at the position it was opened from, hence real coordinates.
    private static let colabPanel = PageReader.Panel(
        open: """
        if (document.querySelector('colab-paid-resources')) return;
        const press = (el) => {
            if (!el) return;
            const b = el.getBoundingClientRect(), x = b.left + b.width / 2, y = b.top + b.height / 2;
            for (const type of ['mouseover', 'mousemove', 'mousedown', 'mouseup', 'click'])
                el.dispatchEvent(new MouseEvent(type, { bubbles: true, cancelable: true, view: window, button: 0, clientX: x, clientY: y, screenX: x, screenY: y }));
        };
        press(document.querySelector('#runtime-menu-button'));
        setTimeout(() => press(document.querySelector('[command="open-resource-viewer"]')), 400);
        """,
        text: """
        const root = document.querySelector('colab-paid-resources')?.shadowRoot;
        return root ? [...root.children].map((c) => c.innerText ?? '').join('\\n') : '';
        """
    )

    /// Two pages: the account list has the 30-day spend and the account ID, the credits page has the balances.
    /// Both load at once when the account is already known.
    private func refreshCloudBilling(_ url: URL) async {
        let knownID = detectedBillingAccountId
        async let early = knownID.isEmpty ? nil : readCredits()
        let overview = await PageReader.read(url, isExpected: { $0.host == url.host && $0.path.contains("/billing") },
                                             isComplete: { UsageParser.billingOverview($0) != nil })
        var spend: String?
        if case .page(_, let tokens) = overview, let account = UsageParser.billingOverview(tokens) {
            detectedBillingAccountId = account.accountID
            spend = account.spend
        }
        var credits = await early
        if !detectedBillingAccountId.isEmpty, detectedBillingAccountId != knownID { credits = await readCredits() }

        record(credits ?? overview, for: .cloudBilling) { tokens in
            let available = UsageParser.availableCredits(tokens)
            guard spend != nil || available != nil else { return nil }
            return .init(cloud: .init(spendLast30Days: spend, availableCredits: available))
        }
    }

    private func readCredits() async -> PageOutcome? {
        guard let url = effectiveLiveURL(for: .cloudBilling) else { return nil }
        return await PageReader.read(url, isExpected: { $0.host == url.host && $0.path.contains("/credits") },
                                     isComplete: { !(UsageParser.availableCredits($0) ?? []).isEmpty })
    }

    private func record(_ outcome: PageOutcome, for section: NavSection, metrics: ([String]) -> UsageMetrics?) {
        var capture = liveCaptures[section.slug] ?? .init(section: section.rawValue, url: section.liveURL?.absoluteString ?? "", capturedAtISO: nil,
                                                          extractedSummary: "", metrics: nil, status: nil, lastAttemptAtISO: nil, problem: nil)
        capture.section = section.rawValue
        capture.apply(outcome, atISO: Self.nowISO(), metrics: metrics)
        liveCaptures[section.slug] = capture
        exportSnapshot()
    }

    /// Called when a visible tab returns from the Google sign-in page.
    func didLeaveSignInPage() {
        guard isSyncing || liveCaptures.values.contains(where: { $0.status == .loginRequired }) else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            await self.sync(trigger: .signedIn)
        }
    }

    // MARK: Derived values

    func capture(_ section: NavSection) -> AIStatusSnapshot.LiveTabCapture? { liveCaptures[section.slug] }

    var readableSections: Int { Self.liveSections.filter { capture($0)?.status == .ok }.count }

    /// Live figure for menu and cards; `nil` when nothing has been recognised yet.
    func liveValue(for section: NavSection) -> String? {
        guard let m = capture(section)?.metrics else { return nil }
        switch section {
        case .flow: return m.flow.map { "\($0.credits.formatted()) credits" }
        case .colab: return m.colab.map { "\($0.computeUnits.formatted(.number.precision(.fractionLength(0...1)))) units" }
        case .aiCredits: return m.aiCredits.map { "\($0.balance.formatted()) credits" }
        case .cloudBilling: return m.cloud?.availableCredits.flatMap(CreditSummary.remaining)
        case .aiStudio: return m.aiStudio?.requests.map { "\($0.formatted()) requests" }
        case .storage: return m.storage.map { "\($0.used) of \($0.total)" }
        case .overview, .tools: return nil
        }
    }

    func liveDetail(for section: NavSection) -> String? {
        guard let m = capture(section)?.metrics else { return nil }
        switch section {
        case .flow: return nextResetDate == nil ? nil : "Resets \(resetLabel)"
        case .cloudBilling:
            let expiry = m.cloud?.availableCredits.flatMap(CreditSummary.nextExpiry).map { "Next expiry \($0)" }
            let spend = m.cloud?.spendLast30Days.map { "\($0) in 30 days" }
            let parts = [expiry, spend].compactMap { $0 }
            return parts.isEmpty ? nil : parts.joined(separator: " · ")
        case .aiStudio:
            guard let s = m.aiStudio else { return nil }
            let tokens = s.inputTokens.flatMap { i in s.outputTokens.map { "\(i.formatted()) in / \($0.formatted()) out" } }
            return [tokens, s.timeRange].compactMap { $0 }.joined(separator: " · ")
        case .storage: return m.storage?.percentUsed.map { "\($0.formatted())% used" }
        case .aiCredits, .colab, .overview, .tools: return nil
        }
    }

    /// Short warning when the shown figures are not from the latest attempt.
    func problem(for section: NavSection) -> String? {
        switch capture(section)?.status {
        case .loginRequired: return "Sign-in needed"
        case .failed: return "Last sync failed"
        case .unexpectedPage: return "Page moved"
        case .ok, nil: return nil
        }
    }

    /// The monthly Developer Program credit only appears on the credits page once it has been claimed.
    var hasClaimedCloudCredits: Bool {
        cloudCreditsClaimed || (capture(.cloudBilling)?.metrics?.cloud?.availableCredits ?? []).contains {
            $0.name.localizedCaseInsensitiveContains("Google Developer Program")
        }
    }

    var lastSyncDate: Date? { syncInfo.finishedAtISO.flatMap { ISO8601DateFormatter().date(from: $0) } }

    /// Day read from Flow, so nobody has to look it up. A day entered by hand wins.
    var detectedBillingDay: Int? {
        (capture(.flow)?.metrics?.flow?.resetDateISO?.suffix(2)).flatMap { Int($0) }
    }

    var billingDayLabel: String {
        if billingDay > 0 { return String(billingDay) }
        return detectedBillingDay.map { "\($0) (from Flow)" } ?? "not set"
    }

    var nextResetDate: Date? { ResetCalculator.nextReset(billingDay: billingDay > 0 ? billingDay : detectedBillingDay ?? 0, today: Date()) }
    /// Google Vids counts by calendar month, not by billing day.
    var vidsResetLabel: String {
        ResetCalculator.nextReset(billingDay: 1, today: Date()).map { "Resets \(Self.dateString($0, "MMM d"))" } ?? ""
    }
    var daysUntilMonthlyReset: Int? { nextResetDate.map { ResetCalculator.days(from: Date(), to: $0) } }

    /// "in 5d (Jan 1)", or a hint while the billing day is unknown.
    var resetLabel: String {
        guard let date = nextResetDate, let days = daysUntilMonthlyReset else { return "billing day not set" }
        return "in \(days)d (\(Self.dateString(date, "MMM d")))"
    }

    // MARK: Visible tabs

    func effectiveLiveURL(for section: NavSection) -> URL? {
        if section == .cloudBilling, !detectedBillingAccountId.isEmpty {
            return URL(string: "https://console.cloud.google.com/billing/\(detectedBillingAccountId)/credits")
        }
        return section.liveURL
    }

    static func webConfiguration() -> WKWebViewConfiguration {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        return config
    }

    func webView(for section: NavSection) -> WKWebView {
        if let existing = webViews[section] { return existing }
        let config = Self.webConfiguration()
        config.preferences.javaScriptCanOpenWindowsAutomatically = true

        let wv = WKWebView(frame: NSRect(x: 0, y: 0, width: 1100, height: 760), configuration: config)
        wv.customUserAgent = Self.userAgent
        wv.allowsBackForwardNavigationGestures = true

        let coord = WebCoordinator(section: section, state: self)
        wv.navigationDelegate = coord
        wv.uiDelegate = coord
        delegates[section] = coord
        webViews[section] = wv

        urlObservers[section] = wv.observe(\.url, options: [.old, .new]) { [weak self] _, change in
            let old = change.oldValue ?? nil, new = change.newValue ?? nil
            Task { @MainActor in
                guard let self, let new else { return }
                self.currentURL[section] = new.absoluteString
                if old?.host == "accounts.google.com", new.host != "accounts.google.com" { self.didLeaveSignInPage() }
            }
        }

        if let url = effectiveLiveURL(for: section) { wv.load(URLRequest(url: url)) }
        return wv
    }

    func reload(_ section: NavSection) {
        let wv = webView(for: section)
        if wv.url == nil { goHome(section) } else { wv.reload() }
    }

    func goHome(_ section: NavSection) {
        guard let url = effectiveLiveURL(for: section) else { return }
        webView(for: section).load(URLRequest(url: url))
    }

    func goBack(_ section: NavSection) { webViews[section]?.goBack() }
    func goForward(_ section: NavSection) { webViews[section]?.goForward() }

    func openInExternalBrowser(_ section: NavSection) {
        if let url = webViews[section]?.url ?? effectiveLiveURL(for: section) { NSWorkspace.shared.open(url) }
    }

    // MARK: Snapshot

    /// For text fields: one write after typing instead of one per keystroke.
    private func scheduleExport() {
        exportTask?.cancel()
        exportTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
            self?.exportSnapshot()
        }
    }

    /// Writes `~/.google-ai-pro-bar/status.json` atomically, readable by this user only.
    private func exportSnapshot() {
        let snapshot = AIStatusSnapshot(
            app: "GoogleAIProBar",
            updatedAtISO: Self.nowISO(),
            plan: "Google AI Pro",
            sync: syncInfo,
            reset: .init(
                billingDayOfMonth: billingDay > 0 ? billingDay : detectedBillingDay,
                daysUntilMonthlyReset: daysUntilMonthlyReset,
                nextResetDateISO: nextResetDate.map { Self.dateString($0, "yyyy-MM-dd") },
                source: billingDay > 0 ? "user" : detectedBillingDay == nil ? nil : "google_flow"
            ),
            balances: .init(
                aiCreditsLabel: lastAiCreditsText,
                cloudCreditsLabel: lastCloudCreditsText,
                storageLabel: lastStorageText,
                cloudCreditsClaimedInAIStudio: hasClaimedCloudCredits
            ),
            liveCaptures: liveCaptures,
            benefits: GoogleAIProCatalog.all.map { b in
                .init(
                    id: b.id,
                    category: b.category.rawValue,
                    title: b.title,
                    allowance: b.badge,
                    expiryPolicy: b.expiryKind.rawValue,
                    expiryDetails: b.expiryNote,
                    url: (b.targetSection?.liveURL ?? b.externalURL)?.absoluteString
                )
            }
        )

        do {
            let fm = FileManager.default
            try fm.createDirectory(at: Self.snapshotDirectory, withIntermediateDirectories: true)
            try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: Self.snapshotDirectory.path)
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            try enc.encode(snapshot).write(to: Self.snapshotURL, options: .atomic)
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: Self.snapshotURL.path)
            exportError = nil
        } catch {
            exportError = "status.json could not be written: \(error.localizedDescription)"
        }
    }

    /// Copies the current JSON snapshot to the clipboard (handy for ChatGPT / Claude web).
    func copySnapshotForAI() {
        exportSnapshot()
        guard let text = try? String(contentsOf: Self.snapshotURL, encoding: .utf8) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copiedToast = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            copiedToast = false
        }
    }

    private static func nowISO() -> String { ISO8601DateFormatter().string(from: Date()) }

    private static func dateString(_ date: Date, _ format: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = format
        return f.string(from: date)
    }
}

/// Receives sync requests from `GoogleAIProBar --sync`. Selector-based because only that API can ask
/// for immediate delivery; otherwise macOS holds the message back while the app is in the background.
private final class SyncRequestObserver: NSObject {
    private let handler: () -> Void

    init(handler: @escaping () -> Void) {
        self.handler = handler
        super.init()
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(received), name: SyncCommand.requestName,
                                                            object: nil, suspensionBehavior: .deliverImmediately)
    }

    @objc private func received(_ note: Notification) { handler() }
}

@MainActor
final class WebCoordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
    let section: NavSection
    weak var state: AppState?

    init(section: NavSection, state: AppState) {
        self.section = section
        self.state = state
    }

    private func syncNav(_ webView: WKWebView, loading: Bool) {
        state?.isLoading[section] = loading
        state?.canGoBack[section] = webView.canGoBack
        state?.canGoForward[section] = webView.canGoForward
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) { syncNav(webView, loading: true) }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { syncNav(webView, loading: false) }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { syncNav(webView, loading: false) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { syncNav(webView, loading: false) }

    /// Without this a crashed page stays blank until the app is restarted.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.reload() }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
        }
        return nil
    }
}
