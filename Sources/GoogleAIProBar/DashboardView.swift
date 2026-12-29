import SwiftUI

/// Main dashboard window with sidebar: Overview + 4 logged-in live usage tabs + tool directory.
struct DashboardView: View {
    @ObservedObject var state: AppState

    var body: some View {
        NavigationSplitView {
            List(NavSection.allCases, selection: Binding(
                get: { state.selectedSection },
                set: { if let v = $0 { state.selectedSection = v } }
            )) { section in
                HStack(spacing: 10) {
                    Image(systemName: section.icon)
                        .foregroundStyle(section.tint)
                        .frame(width: 20)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(section.rawValue)
                            .font(.body.weight(.medium))
                        Text(section.subtitle)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .padding(.vertical, 3)
                .tag(section)
            }
            .navigationSplitViewColumnWidth(min: 225, ideal: 250, max: 295)
            .safeAreaInset(edge: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    Divider()
                    HStack {
                        Image(systemName: "clock.arrow.circlepath")
                            .foregroundStyle(.purple)
                        Text("Monthly reset: \(state.resetLabel)")
                            .font(.caption.weight(.medium))
                        Spacer()
                    }
                    Text("Sign in to Google once — all live tabs share the same session.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(12)
                .background(.bar)
            }
        } detail: {
            switch state.selectedSection {
            case .overview:
                OverviewContentView(state: state)
            case .tools:
                ToolsDirectoryView(state: state)
            case .flow, .aiCredits, .colab, .cloudBilling, .aiStudio, .storage:
                LiveTabView(section: state.selectedSection, state: state)
            }
        }
        .frame(minWidth: 980, minHeight: 660)
    }
}

private struct OverviewContentView: View {
    @ObservedObject var state: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Google AI Pro · Overview")
                            .font(.largeTitle.bold())
                        Text("All allowances, live usage tabs, expiry rules, and AI-readable status in one place.")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 6) {
                        Stepper("Billing day: \(state.billingDayLabel)", value: $state.billingDay, in: 0...31)
                            .help("Day of the month your plan renews. Read from Google Flow; set it here only to override.")
                        SyncStatusLine(state: state)
                    }
                    .font(.caption)
                }

                // Live Highlight Cards
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], spacing: 14) {
                    LiveHighlightCard(
                        title: "Google Flow",
                        value: state.liveValue(for: .flow) ?? "1,000 / month",
                        detail: state.liveDetail(for: .flow) ?? "Video & image generation",
                        note: state.problem(for: .flow) ?? "Unused plan credits expire monthly",
                        icon: "film.stack.fill",
                        tint: .pink,
                        actionTitle: "Open Flow"
                    ) { state.selectedSection = .flow }

                    LiveHighlightCard(
                        title: "Google Colab",
                        value: state.liveValue(for: .colab) ?? "Compute units",
                        detail: "GPU & accelerator time",
                        note: state.problem(for: .colab) ?? "Runtime → View resources",
                        icon: "bolt.horizontal.circle.fill",
                        tint: .yellow,
                        actionTitle: "Open Colab"
                    ) { state.selectedSection = .colab }

                    LiveHighlightCard(
                        title: "Google Vids",
                        value: "No balance shown",
                        detail: "500 s video + 25 avatars / month",
                        note: "\(state.vidsResetLabel) · Google only warns near the limit",
                        icon: "video.badge.waveform.fill",
                        tint: .mint,
                        actionTitle: "Open Vids"
                    ) { if let u = URL(string: "https://vids.google.com") { NSWorkspace.shared.open(u) } }

                    LiveHighlightCard(
                        title: "Cloud / Gemini API",
                        value: state.liveValue(for: .cloudBilling) ?? "$10 / month",
                        detail: state.liveDetail(for: .cloudBilling) ?? "Rollover · 12-month validity each",
                        note: state.problem(for: .cloudBilling) ?? (state.hasClaimedCloudCredits ? "$10 / month claimed" : "Claim $10 / month once in Google AI Studio"),
                        icon: "dollarsign.circle.fill",
                        tint: .green,
                        actionTitle: "Open Live Credits"
                    ) { state.selectedSection = .cloudBilling }

                    LiveHighlightCard(
                        title: "Google AI Credits",
                        value: state.liveValue(for: .aiCredits) ?? "Top-up",
                        detail: "Extra credits beyond plan limits",
                        note: state.problem(for: .aiCredits) ?? "Separate from the monthly Flow credits",
                        icon: "sparkles",
                        tint: .purple,
                        actionTitle: "Open Live Balance"
                    ) { state.selectedSection = .aiCredits }

                    LiveHighlightCard(
                        title: "Google AI Studio",
                        value: state.liveValue(for: .aiStudio) ?? "Paid API & Build",
                        detail: state.liveDetail(for: .aiStudio) ?? "Spend & linking your $10 credits",
                        note: state.problem(for: .aiStudio) ?? "Custom apps, scripts & CLI",
                        icon: "cpu.fill",
                        tint: .orange,
                        actionTitle: "Open Usage"
                    ) { state.selectedSection = .aiStudio }

                    LiveHighlightCard(
                        title: "Google One Storage",
                        value: state.liveValue(for: .storage) ?? "5 TB",
                        detail: state.liveDetail(for: .storage) ?? "Drive, Gmail & Google Photos",
                        note: state.problem(for: .storage) ?? "Shareable with up to 5 family members",
                        icon: "externaldrive.fill.badge.icloud",
                        tint: .cyan,
                        actionTitle: "Open Storage"
                    ) { state.selectedSection = .storage }
                }

                // Expiry & Reset Rules at a Glance
                GroupBox {
                    VStack(alignment: .leading, spacing: 8) {
                        ExpiryRuleRow(
                            kind: .monthlyReset,
                            title: "Google Flow (1,000 credits)",
                            when: "Expires monthly · \(state.resetLabel)",
                            detail: "Unused monthly credits do not roll over. Purchased top-up packs have separate validity (typically 12 months)."
                        )
                        Divider()
                        ExpiryRuleRow(
                            kind: .monthlyReset,
                            title: "Google Vids (500s Veo clips + 25 AI avatars)",
                            when: "Expires monthly · \(state.vidsResetLabel)",
                            detail: "Counted per calendar month (Pacific Time), not by billing day. Google shows no remaining amount."
                        )
                        Divider()
                        ExpiryRuleRow(
                            kind: .rollover90Days,
                            title: "Google Colab (200 Compute Units)",
                            when: "90-day validity per monthly grant (Rollover)",
                            detail: "GPU/accelerator allowance for notebooks. Unused units carry over until they are 90 days old."
                        )
                        Divider()
                        ExpiryRuleRow(
                            kind: .rollover12Months,
                            title: "$10/mo Cloud / Gemini API Credits",
                            when: "12-month validity per monthly grant (Rollover)",
                            detail: "Accumulates month to month; oldest credits are spent first. View exact expiry dates in Cloud Credits → Credits."
                        )
                        Divider()
                        ExpiryRuleRow(
                            kind: .rollingQuota,
                            title: "Antigravity, Gemini App, NotebookLM, CLI & Jules",
                            when: "No expiry · rolling limits (5h / daily / weekly)",
                            detail: "Quotas refresh continuously; nothing is permanently lost."
                        )
                        Divider()
                        ExpiryRuleRow(
                            kind: .ongoing,
                            title: "Google One Storage (5 TB), Workspace AI, Home, Meet & Firebase Studio",
                            when: "No expiry (while subscribed)",
                            detail: "Active continuously for the duration of your Google AI Pro membership."
                        )
                    }
                    .padding(6)
                } label: {
                    Label("Expiry & Reset Rules at a Glance", systemImage: "calendar.badge.exclamationmark")
                        .font(.headline)
                }

                // AI Assistant Integration & Quick Status
                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        Toggle("$10/mo developer credits already claimed in Google AI Studio", isOn: $state.cloudCreditsClaimed)
                            .font(.subheadline.weight(.medium))

                        Divider()

                        HStack(spacing: 14) {
                            Text("Menu bar quick notes:")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            LabeledField(label: "AI Credits", text: $state.lastAiCreditsText, width: 85)
                            LabeledField(label: "Cloud $", text: $state.lastCloudCreditsText, width: 85)
                            LabeledField(label: "Storage", text: $state.lastStorageText, width: 95)
                            Spacer()
                        }

                        Divider()

                        HStack(spacing: 10) {
                            Image(systemName: "wand.and.stars")
                                .foregroundStyle(.purple)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("AI-Readable Snapshot: ~/.google-ai-pro-bar/status.json (\(state.readableSections)/\(AppState.liveSections.count) live pages read)")
                                    .font(.caption.monospaced())
                                Text("Syncs on launch & hourly. AI assistants can request a fresh sync with ~/.google-ai-pro-bar/sync.")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button {
                                Task { await state.sync(trigger: .manual) }
                            } label: {
                                Label(state.isSyncing ? "Syncing…" : "Sync All Live Tabs", systemImage: "arrow.triangle.2.circlepath")
                                    .font(.caption)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(state.isSyncing)

                            Button {
                                state.copySnapshotForAI()
                            } label: {
                                Label(state.copiedToast ? "Copied!" : "Copy JSON for ChatGPT", systemImage: state.copiedToast ? "checkmark" : "doc.on.doc")
                                    .font(.caption)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                    .padding(6)
                } label: {
                    Label("Quick Status & AI Assistant Export", systemImage: "checklist")
                        .font(.headline)
                }

                // All Benefits by Category
                ForEach(BenefitItem.Category.allCases, id: \.self) { category in
                    let items = GoogleAIProCatalog.all.filter { $0.category == category }
                    VStack(alignment: .leading, spacing: 10) {
                        Text(category.rawValue)
                            .font(.title3.bold())

                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 320), spacing: 12)], spacing: 12) {
                            ForEach(items) { item in
                                BenefitRowCard(item: item) {
                                    if let sec = item.targetSection {
                                        state.selectedSection = sec
                                    } else if let url = item.externalURL {
                                        NSWorkspace.shared.open(url)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

private struct LabeledField: View {
    let label: String
    @Binding var text: String
    let width: CGFloat

    var body: some View {
        HStack(spacing: 5) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            TextField("", text: $text)
                .textFieldStyle(.roundedBorder)
                .font(.caption)
                .frame(width: width)
        }
    }
}

private struct ExpiryRuleRow: View {
    let kind: BenefitItem.ExpiryKind
    let title: String
    let when: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: kind.icon)
                .foregroundStyle(kind.color)
                .frame(width: 18)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(when)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(kind.color)
                }
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct LiveHighlightCard: View {
    let title: String
    let value: String
    let detail: String
    let note: String
    let icon: String
    let tint: Color
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundStyle(tint)
                Spacer()
                Text(value)
                    .font(.headline)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(tint.opacity(0.14), in: Capsule())
                    .foregroundStyle(tint)
            }
            Text(title)
                .font(.headline)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(note)
                .font(.caption2)
                .foregroundStyle(.tertiary)
            Spacer(minLength: 4)
            Button(action: action) {
                HStack {
                    Text(actionTitle)
                    Spacer()
                    Image(systemName: "arrow.right")
                }
                .font(.caption.weight(.semibold))
            }
            .buttonStyle(.borderedProminent)
            .tint(tint)
            .controlSize(.small)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 165, alignment: .topLeading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(tint.opacity(0.25), lineWidth: 1)
        )
    }
}

private struct BenefitRowCard: View {
    let item: BenefitItem
    let onOpen: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.icon)
                .font(.title3)
                .foregroundStyle(item.tint)
                .frame(width: 28, height: 28)
                .background(item.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(item.badge)
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(item.tint.opacity(0.14), in: Capsule())
                        .foregroundStyle(item.tint)
                }
                Text(item.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Label(item.expiryKind.label, systemImage: item.expiryKind.icon)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(item.expiryKind.color)
                    Spacer()
                    Button(item.targetSection != nil ? "Live Tab" : "Open") {
                        onOpen()
                    }
                    .buttonStyle(.link)
                    .font(.caption2.weight(.medium))
                }
                .padding(.top, 2)
                Text(item.expiryNote)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct ToolsDirectoryView: View {
    @ObservedObject var state: AppState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("All Google AI Pro Tools & Direct Links")
                    .font(.title.bold())
                Text("Click any card to open the tool in your browser or jump to its embedded live tab.")
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 12)], spacing: 12) {
                    ForEach(GoogleAIProCatalog.all) { item in
                        BenefitRowCard(item: item) {
                            if let sec = item.targetSection {
                                state.selectedSection = sec
                            } else if let url = item.externalURL {
                                NSWorkspace.shared.open(url)
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
    }
}
