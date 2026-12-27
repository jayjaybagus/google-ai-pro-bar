import Foundation

/// How an attempt to read a live page ended.
public enum PageOutcome {
    case page(url: URL, tokens: [String])
    case loginRequired
    case unexpectedPage(url: URL)
    case failed(String)
}

extension AIStatusSnapshot.LiveTabCapture {
    /// Records an attempt. A failed one only updates the status; the last good figures keep their own time.
    public mutating func apply(_ outcome: PageOutcome, atISO now: String, metrics: ([String]) -> UsageMetrics?) {
        lastAttemptAtISO = now
        switch outcome {
        case .page(let url, let tokens):
            self.url = PageText.redactedURL(url)
            capturedAtISO = now
            extractedSummary = PageText.summary(tokens)
            self.metrics = metrics(tokens)
            status = .ok
            problem = self.metrics == nil ? "Page read, but no known figures recognised. See extractedSummary." : nil
        case .loginRequired:
            status = .loginRequired
            problem = "Sign in to Google in the \"\(section)\" tab of GoogleAIProBar."
        case .unexpectedPage(let url):
            status = .unexpectedPage
            problem = "Google redirected to \(PageText.redactedURL(url))."
        case .failed(let message):
            status = .failed
            problem = message
        }
    }
}
