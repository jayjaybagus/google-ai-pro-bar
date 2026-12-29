import SwiftUI

/// Compact menu bar popover with quick overview, expiry countdown, live tab shortcuts, and AI JSON copy.
struct MenuBarPopoverView: View {
    @ObservedObject var state: AppState
    @Environment(\.openWindow) private var openWindow

    private func openDashboard(on section: NavSection) {
        state.selectedSection = section
        openWindow(id: "dashboard")
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Live detail first, then the user's own note, then the general rule.
    private func subtitle(for section: NavSection) -> String {
        if let detail = state.liveDetail(for: section) { return detail }
        let note: String, rule: String
        switch section {
        case .aiCredits: (note, rule) = (state.lastAiCreditsText, "Extra credits beyond plan limits")
        case .cloudBilling: (note, rule) = (state.lastCloudCreditsText, state.hasClaimedCloudCredits ? "12-month rollover" : "Claim the $10 credits in AI Studio")
        case .storage: (note, rule) = (state.lastStorageText, "5 TB shared")
        default: (note, rule) = ("", section.subtitle)
        }
        return note.isEmpty ? rule : "\(rule) · Note: \(note)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .foregroundStyle(.purple)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Google AI Pro")
                        .font(.headline)
                    Text("Monthly reset: \(state.resetLabel)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    openDashboard(on: .overview)
                } label: {
                    Label("Dashboard", systemImage: "macwindow")
                        .font(.caption.weight(.medium))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }

            Divider()

            // Live Usage Tabs
            Text("Live Usage Views")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            VStack(spacing: 6) {
                ForEach(AppState.liveSections) { section in
                    QuickRow(
                        icon: section.icon, tint: section.tint, title: section.rawValue,
                        subtitle: subtitle(for: section),
                        value: state.liveValue(for: section),
                        problem: state.problem(for: section)
                    ) { openDashboard(on: section) }
                }
                // Google Vids shows no balance anywhere, so the row states the allowance and no figure.
                QuickRow(
                    icon: "video.badge.waveform.fill", tint: .mint, title: "Google Vids",
                    subtitle: "500 s + 25 avatars/mo · Google shows no balance",
                    value: nil, problem: nil
                ) { if let u = URL(string: "https://vids.google.com") { NSWorkspace.shared.open(u) } }
            }

            SyncStatusLine(state: state)

            Divider()

            // Quick App Shortcuts
            Text("Included Apps")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)

            HStack(spacing: 6) {
                MiniChip("Gemini", icon: "bubble.left.and.text.bubble.right.fill", tint: .blue) {
                    if let u = URL(string: "https://gemini.google.com") { NSWorkspace.shared.open(u) }
                }
                MiniChip("Flow", icon: "film.stack.fill", tint: .pink) {
                    if let u = URL(string: "https://flow.google.com") { NSWorkspace.shared.open(u) }
                }
                MiniChip("Vids", icon: "video.badge.waveform.fill", tint: .mint) {
                    if let u = URL(string: "https://vids.google.com") { NSWorkspace.shared.open(u) }
                }
                MiniChip("Colab", icon: "bolt.horizontal.circle.fill", tint: .yellow) {
                    if let u = URL(string: "https://colab.research.google.com") { NSWorkspace.shared.open(u) }
                }
            }

            Divider()

            HStack {
                Button(state.copiedToast ? "Copied JSON!" : "Copy for AI") {
                    state.copySnapshotForAI()
                }
                .buttonStyle(.link)
                .font(.caption)

                Spacer()

                Button(state.isSyncing ? "Syncing…" : "Sync Now") {
                    Task { await state.sync(trigger: .manual) }
                }
                .buttonStyle(.link)
                .font(.caption)
                .disabled(state.isSyncing)

                Spacer()

                Button("Quit") {
                    NSApp.terminate(nil)
                }
                .buttonStyle(.link)
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(width: 380)
    }
}

/// "Last sync 5 minutes ago", refreshed while visible. Also shows write errors.
struct SyncStatusLine: View {
    @ObservedObject var state: AppState

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            HStack(spacing: 5) {
                if let error = state.exportError {
                    Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                } else if state.isSyncing {
                    ProgressView().controlSize(.mini)
                    Text("Reading live pages…")
                } else if let date = state.lastSyncDate {
                    Text("Last sync \(Self.age(of: date, at: context.date)) · \(state.readableSections)/\(AppState.liveSections.count) pages read")
                } else {
                    Text("Not synced yet")
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
    }

    private static func age(of date: Date, at now: Date) -> String {
        guard now.timeIntervalSince(date) >= 60 else { return "just now" }
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "en_US")
        return f.localizedString(for: date, relativeTo: now)
    }
}

private struct QuickRow: View {
    let icon: String
    let tint: Color
    let title: String
    let subtitle: String
    let value: String?
    let problem: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundStyle(tint)
                    .frame(width: 24, height: 24)
                    .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 6))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                    if let problem {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                if let value {
                    Text(value)
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(problem == nil ? AnyShapeStyle(tint) : AnyShapeStyle(.secondary))
                        .lineLimit(1)
                }
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct MiniChip: View {
    let title: String
    let icon: String
    let tint: Color
    let action: () -> Void

    init(_ title: String, icon: String, tint: Color, action: @escaping () -> Void) {
        self.title = title; self.icon = icon; self.tint = tint; self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption2)
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(.quaternary.opacity(0.5), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}
