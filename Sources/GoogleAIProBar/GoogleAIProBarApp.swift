import SwiftUI

@main
enum Main {
    static func main() {
        let arguments = CommandLine.arguments
        if arguments.contains("--sync") { exit(SyncCommand.run(arguments: arguments)) }
        GoogleAIProBarApp.main()
    }
}

struct GoogleAIProBarApp: App {
    @StateObject private var state = AppState.shared

    var body: some Scene {
        MenuBarExtra("Google AI Pro", systemImage: "sparkles") {
            MenuBarPopoverView(state: state)
        }
        .menuBarExtraStyle(.window)

        Window("Google AI Pro Overview", id: "dashboard") {
            DashboardView(state: state)
        }
        .defaultSize(width: 1120, height: 740)
    }
}
