import AppKit
import Foundation
import UsageCore

/// Lets scripts and AI assistants ask the running app for a fresh sync:
/// `GoogleAIProBar --sync` (or the shortcut `~/.google-ai-pro-bar/sync`) starts the app if needed,
/// waits for the result and prints it as JSON.
enum SyncCommand {
    static let requestName = Notification.Name(AppState.bundleID + ".sync-request")

    /// Exit codes: 0 all pages read · 2 some pages not read (see `problem`) · 3 app did not respond.
    static func run(arguments: [String]) -> Int32 {
        let timeout = arguments.firstIndex(of: "--timeout")
            .flatMap { $0 + 1 < arguments.count ? TimeInterval(arguments[$0 + 1]) : nil } ?? 120
        let before = currentSync()?.completedCount ?? 0
        let deadline = Date().addingTimeInterval(timeout)

        if !isAppRunning {
            fputs("Starting GoogleAIProBar…\n", stderr)
            let open = Process()
            open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            open.arguments = ["-g", Bundle.main.bundleURL.path]
            do { try open.run(); open.waitUntilExit() } catch { return fail("Could not start the app: \(error.localizedDescription)") }
        }

        // The app may still be launching, so the request is repeated until a sync is visibly running.
        var acknowledged = false
        while Date() < deadline {
            if let sync = currentSync() {
                if sync.completedCount > before, sync.state == .idle { return report() }
                if sync.state == .running, isAppRunning { acknowledged = true }
            }
            if !acknowledged {
                DistributedNotificationCenter.default().postNotificationName(requestName, object: nil, userInfo: nil, deliverImmediately: true)
            }
            Thread.sleep(forTimeInterval: 1)
        }
        return fail(acknowledged ? "Sync did not finish within \(Int(timeout)) s" : "GoogleAIProBar did not respond")
    }

    private static var isAppRunning: Bool {
        let own = ProcessInfo.processInfo.processIdentifier
        return NSRunningApplication.runningApplications(withBundleIdentifier: AppState.bundleID).contains { $0.processIdentifier != own }
    }

    private static func currentSync() -> AIStatusSnapshot.SyncInfo? {
        guard let data = try? Data(contentsOf: AppState.snapshotURL) else { return nil }
        return try? JSONDecoder().decode(PersistedState.self, from: data).sync
    }

    private static func report() -> Int32 {
        guard let data = try? Data(contentsOf: AppState.snapshotURL),
              var snapshot = try? JSONDecoder().decode(AIStatusSnapshot.self, from: data) else { return fail("status.json is not readable") }
        snapshot.benefits = []  // static catalogue, still in status.json
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        if let out = try? encoder.encode(snapshot) { print(String(decoding: out, as: UTF8.self)) }
        let unread = snapshot.liveCaptures.filter { $0.value.status != .ok }
        for (slug, capture) in unread.sorted(by: { $0.key < $1.key }) { fputs("\(slug): \(capture.problem ?? "not read")\n", stderr) }
        return unread.isEmpty ? 0 : 2
    }

    private static func fail(_ message: String) -> Int32 {
        fputs(message + "\n", stderr)
        return 3
    }

    /// Writes `~/.google-ai-pro-bar/sync`, so callers need not know where the app is installed.
    static func installShortcut() {
        guard let executable = Bundle.main.executableURL?.path else { return }
        let quoted = "'" + executable.replacingOccurrences(of: "'", with: "'\\''") + "'"
        let script = "#!/bin/sh\n# Written by GoogleAIProBar on launch. Refreshes status.json and prints it.\nexec \(quoted) --sync \"$@\"\n"
        let url = AppState.snapshotDirectory.appendingPathComponent("sync")
        if (try? String(contentsOf: url, encoding: .utf8)) != script {
            try? script.write(to: url, atomically: true, encoding: .utf8)
        }
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
    }
}
