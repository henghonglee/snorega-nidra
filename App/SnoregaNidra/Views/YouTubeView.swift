import SwiftUI
import WebKit

/// In-app YouTube player. Uses the shared persistent data store, so a login
/// performed here (Open YouTube mode) survives app relaunches and playlists
/// stay reachable. Google occasionally blocks web-view logins; pasting a
/// plain video URL always works without an account.
struct YouTubeView: UIViewRepresentable {
    let urlString: String

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard let url = resolvedURL(), webView.url != url else { return }
        webView.load(URLRequest(url: url))
    }

    private func resolvedURL() -> URL? {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return URL(string: "https://m.youtube.com") }
        if let videoID = Self.videoID(from: trimmed) {
            return URL(string: "https://www.youtube.com/embed/\(videoID)?playsinline=1&autoplay=1")
        }
        return URL(string: trimmed) ?? URL(string: "https://m.youtube.com")
    }

    static func videoID(from urlString: String) -> String? {
        guard let url = URL(string: urlString), let host = url.host() else { return nil }
        if host.contains("youtu.be") {
            let id = url.lastPathComponent
            return id.isEmpty ? nil : id
        }
        if host.contains("youtube.com") {
            if url.path().hasPrefix("/watch"),
               let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
               let id = items.first(where: { $0.name == "v" })?.value {
                return id
            }
            if url.path().hasPrefix("/embed/") || url.path().hasPrefix("/live/") {
                let id = url.lastPathComponent
                return id.isEmpty ? nil : id
            }
        }
        return nil
    }
}
