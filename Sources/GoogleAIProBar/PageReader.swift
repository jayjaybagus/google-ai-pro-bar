import Foundation
import UsageCore
import WebKit

/// Loads one page in its own hidden web view, waits until the figures are there, and discards the view.
/// Separate from the visible tabs, so a sync never reloads a page (or sign-in) the user is working in.
@MainActor
final class PageReader: NSObject, WKNavigationDelegate {
    private let webView: WKWebView
    private var loadError: String?

    private init(configuration: WKWebViewConfiguration) {
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 1280, height: 1600), configuration: configuration)
        super.init()
        webView.customUserAgent = AppState.userAgent
        webView.navigationDelegate = self
    }

    /// - Parameters:
    ///   - isExpected: whether the final address is the page we asked for (Google redirects freely).
    ///   - isComplete: whether the text already contains the figures; otherwise we wait for the page to settle.
    static func read(_ url: URL, timeout: TimeInterval = 40,
                     isExpected: (URL) -> Bool, isComplete: ([String]) -> Bool) async -> PageOutcome {
        let reader = PageReader(configuration: AppState.webConfiguration())
        defer {
            reader.webView.navigationDelegate = nil
            reader.webView.stopLoading()
        }
        return await reader.run(url, timeout: timeout, isExpected: isExpected, isComplete: isComplete)
    }

    private func run(_ url: URL, timeout: TimeInterval, isExpected: (URL) -> Bool, isComplete: ([String]) -> Bool) async -> PageOutcome {
        webView.load(URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout))
        let start = Date()
        var last: [String] = [], unchanged = 0, loginPolls = 0

        while Date().timeIntervalSince(start) < timeout {
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return .failed("Cancelled") }
            if let loadError { return .failed(loadError) }
            guard let current = webView.url else { continue }

            // Signed-in sessions pass through accounts.google.com for a moment; only a lasting stop means "signed out".
            if current.host == "accounts.google.com" {
                loginPolls += 1
                if loginPolls >= 12, !webView.isLoading { return .loginRequired }
                continue
            }
            loginPolls = 0

            let tokens = await visibleTokens()
            unchanged = !tokens.isEmpty && tokens == last ? unchanged + 1 : 0
            last = tokens
            let settled = unchanged >= 16 && !webView.isLoading
            guard isExpected(current) else {
                if settled { return .unexpectedPage(url: current) }
                continue
            }
            if (isComplete(tokens) && unchanged >= 4) || settled { return .page(url: current, tokens: tokens) }
        }

        guard let current = webView.url else { return .failed("Timed out") }
        if current.host == "accounts.google.com" { return .loginRequired }
        guard isExpected(current) else { return .unexpectedPage(url: current) }
        return isComplete(last) ? .page(url: current, tokens: last) : .failed("Timed out before the page finished loading")
    }

    /// Visible text only, never cookies or form contents. `ShadowRoot` has no `innerText`, so its children are read.
    private func visibleTokens() async -> [String] {
        let js = """
        (() => {
            const out = [];
            const walk = (root) => {
                for (const el of root.querySelectorAll('*')) {
                    if (!el.shadowRoot) continue;
                    for (const child of el.shadowRoot.children) if (child.innerText) out.push(child.innerText);
                    walk(el.shadowRoot);
                }
            };
            if (document.body) { out.push(document.body.innerText); walk(document.body); }
            return out.join('\\n');
        })();
        """
        let raw = try? await webView.evaluateJavaScript(js) as? String
        return PageText.tokens(raw ?? "")
    }

    // MARK: WKNavigationDelegate

    private func note(_ error: Error) {
        let e = error as NSError
        // A redirect cancels the running request and an unloadable frame interrupts it; both are normal.
        if e.domain == NSURLErrorDomain, e.code == NSURLErrorCancelled { return }
        if e.domain == "WebKitErrorDomain", e.code == 102 { return }
        loadError = e.localizedDescription
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { note(error) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { note(error) }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { loadError = "The page crashed while loading" }
}
