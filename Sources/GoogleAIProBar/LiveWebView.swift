import SwiftUI
import WebKit

/// Embedded cached `WKWebView` with a compact navigation toolbar and AI snapshot capture button.
struct LiveTabView: View {
    let section: NavSection
    @ObservedObject var state: AppState

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                HStack(spacing: 4) {
                    Button { state.goBack(section) } label: { Image(systemName: "chevron.left") }
                        .disabled(!(state.canGoBack[section] ?? false))
                        .help("Back")

                    Button { state.goForward(section) } label: { Image(systemName: "chevron.right") }
                        .disabled(!(state.canGoForward[section] ?? false))
                        .help("Forward")

                    Button { state.reload(section) } label: { Image(systemName: "arrow.clockwise") }
                        .help("Reload")

                    Button { state.goHome(section) } label: { Image(systemName: "house") }
                        .help("Go to tab home")
                }
                .buttonStyle(.borderless)

                HStack(spacing: 6) {
                    Image(systemName: section.icon)
                        .foregroundStyle(section.tint)
                    Text(state.currentURL[section] ?? state.effectiveLiveURL(for: section)?.absoluteString ?? "")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 7))

                if state.isLoading[section] == true {
                    ProgressView()
                        .controlSize(.small)
                }

                Button {
                    Task { await state.sync([section], trigger: .manual) }
                } label: {
                    Label(state.isSyncing ? "Syncing…" : "Sync AI JSON", systemImage: "doc.text.magnifyingglass")
                        .font(.caption)
                }
                .disabled(state.isSyncing)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Read this page in the background and update ~/.google-ai-pro-bar/status.json")

                Button {
                    state.openInExternalBrowser(section)
                } label: {
                    Label("Browser", systemImage: "arrow.up.right.square")
                        .font(.caption)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help("Open current page in default browser")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.bar)

            Divider()

            WebViewContainer(webView: state.webView(for: section))
                .id(section)
        }
    }
}

private struct WebViewContainer: NSViewRepresentable {
    let webView: WKWebView

    func makeNSView(context: Context) -> WKWebView { webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
