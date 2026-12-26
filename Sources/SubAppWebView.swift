import SwiftUI
import WebKit

/// Secondary WKWebView modal opened ONLY when the user explicitly taps "↗ Mở UI" on a running sub-dashboard.
/// The entire main app (ContentView + all 4 stages) is 100% pure native SwiftUI.
struct SubAppWebView: View {
    @Environment(\.dismiss) private var dismiss
    let url: URL
    let title: String
    let token: String
    let pal: GraphitePalette

    @State private var progress: Double = 0
    @State private var webRef: WKWebView? = nil

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                HubActionButton(title: "← Trạm Chỉ Huy", bg: pal.raised, fg: pal.ink, border: pal.borderStrong, fontSize: 12, padH: 10, padV: 5) {
                    dismiss()
                }
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(pal.ink)
                    .lineLimit(1)
                Spacer()
                HubActionButton(title: "‹", bg: pal.raised, fg: pal.ink, border: pal.border, fontSize: 15, padH: 9, padV: 4) {
                    webRef?.goBack()
                }
                HubActionButton(title: "↻", bg: pal.raised, fg: pal.ink, border: pal.border, fontSize: 14, padH: 9, padV: 4) {
                    webRef?.reload()
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(pal.sidebarBg)

            if progress > 0 && progress < 1.0 {
                ProgressView(value: progress)
                    .tint(pal.green)
            }

            AuthenticatedWKWebView(
                url: url,
                token: token,
                progress: $progress,
                webRef: $webRef
            )
            .ignoresSafeArea(edges: .bottom)
        }
        .background(pal.bg)
    }
}

private struct AuthenticatedWKWebView: UIViewRepresentable {
    let url: URL
    let token: String
    @Binding var progress: Double
    @Binding var webRef: WKWebView?

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []

        let webView = WKWebView(frame: .zero, configuration: cfg)
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 0x11 / 255.0, green: 0x11 / 255.0, blue: 0x13 / 255.0, alpha: 1.0)
        webView.navigationDelegate = context.coordinator

        context.coordinator.observation = webView.observe(\.estimatedProgress, options: [.new]) { wv, _ in
            DispatchQueue.main.async {
                context.coordinator.parent.progress = wv.estimatedProgress
            }
        }

        DispatchQueue.main.async {
            self.webRef = webView
        }

        var req = URLRequest(url: url)
        if !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            if let host = url.host {
                var props: [HTTPCookiePropertyKey: Any] = [
                    .name: "hub_remote_sess",
                    .value: token,
                    .domain: host,
                    .path: "/",
                    .secure: url.scheme == "https" ? "TRUE" : "FALSE"
                ]
                if let exp = Calendar.current.date(byAdding: .day, value: 14, to: Date()) {
                    props[.expires] = exp
                }
                if let cookie = HTTPCookie(properties: props) {
                    webView.configuration.websiteDataStore.httpCookieStore.setCookie(cookie) {
                        DispatchQueue.main.async {
                            webView.load(req)
                        }
                    }
                    return webView
                }
            }
        }
        webView.load(req)
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        let parent: AuthenticatedWKWebView
        var observation: NSKeyValueObservation? = nil

        init(_ parent: AuthenticatedWKWebView) {
            self.parent = parent
        }

        deinit {
            observation?.invalidate()
        }
    }
}
