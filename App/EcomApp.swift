import UIKit
import SwiftUI
import WebKit
import WidgetKit

@main
struct EcomApp: App {
    @StateObject private var web = WebModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            ZStack {
                Color(uiColor: .systemBackground).ignoresSafeArea()
                WebView(model: web)
                if web.failed {
                    OfflineView { web.reload() }
                }
            }
            .onOpenURL { url in
                web.load(EcomLinks.siteURL(fromDeepLink: url))
            }
            // 앱을 떠날 때 관심 목록을 위젯 칸에 넘긴다(화면 안에서 담고 빼도 페이지가 다시 열리지 않아서).
            .onChange(of: phase) { _, now in
                if now != .active { web.shareWatch() }
            }
        }
    }
}

/// 연결이 안 될 때 보이는 화면.
struct OfflineView: View {
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text("ecom 에 연결하지 못했습니다")
                .font(.headline)
            Text("인터넷 연결을 확인한 뒤 다시 시도해 주세요.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Button("다시 시도", action: retry)
                .buttonStyle(.borderedProminent)
                .tint(Color(red: 0, green: 80 / 255, blue: 52 / 255))
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
    }
}

/// 웹 화면 하나를 앱 전체가 함께 쓴다(위젯으로 열어도 같은 화면에 주소만 바꿔 넣는다).
final class WebModel: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    @Published var failed = false
    let webView: WKWebView
    private var started = false

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        // 사이트가 앱 안에서 열렸는지 알 수 있게 표시를 붙인다(Safari 표시는 그대로 둔다).
        config.applicationNameForUserAgent = "Mobile/15E148 Safari/604.1 EcomiOS/0.1"
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground

        let refresh = UIRefreshControl()
        refresh.addTarget(self, action: #selector(pulled(_:)), for: .valueChanged)
        webView.scrollView.refreshControl = refresh
    }

    func startIfNeeded() {
        guard !started else { return }
        started = true
        load(EcomLinks.site)
    }

    func load(_ url: URL) {
        started = true
        failed = false
        webView.load(URLRequest(url: url))
    }

    func reload() {
        failed = false
        if webView.url == nil {
            load(EcomLinks.site)
        } else {
            webView.reload()
        }
    }

    @objc private func pulled(_ sender: UIRefreshControl) {
        reload()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { sender.endRefreshing() }
    }

    // ecom 밖 주소는 Safari 로 연다.
    func webView(_ webView: WKWebView,
                 decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { return decisionHandler(.cancel) }
        let isMainFrame = action.targetFrame?.isMainFrame ?? true
        // 사이트 안의 작은 틀(iframe)은 사이트가 정한 대로 둔다.
        guard isMainFrame else { return decisionHandler(.allow) }
        // 앱 화면 전체에는 ecom(https)과 빈 화면만 연다.
        if EcomLinks.isSite(url) || url.absoluteString == "about:blank" {
            return decisionHandler(.allow)
        }
        openOutside(url)
        decisionHandler(.cancel)
    }

    /// 앱 밖으로 넘기는 주소 — 웹 주소는 Safari, 전화 · 메일은 그 앱. 나머지(data: · blob: · javascript: · file: 등)는 버린다.
    private func openOutside(_ url: URL) {
        let allowed: Set<String> = ["https", "http", "mailto", "tel", "sms"]
        guard let scheme = url.scheme?.lowercased(), allowed.contains(scheme) else { return }
        UIApplication.shared.open(url)
    }

    // 새 창(target=_blank)으로 여는 링크.
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url {
            if EcomLinks.isSite(url) {
                webView.load(action.request)
            } else {
                openOutside(url)
            }
        }
        return nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        failed = false
        shareWatch()
    }

    /// 웹 화면의 관심 목록 · 그룹 → 위젯 칸(WatchShare). 바뀌었을 때만 쓰고 관심 위젯을 다시 그리게 한다.
    /// 칸이 안 열리면(서명에 App Group 이 없음) 아무것도 하지 않는다 — 위젯은 「종목 코드」 설정으로 쓴다.
    func shareWatch() {
        guard EcomLinks.isSite(webView.url) else { return }
        webView.evaluateJavaScript(WatchShare.readScript) { result, _ in
            struct Raw: Decodable { let watch: [String]; let groups: [WatchShare.Group] }
            guard let text = result as? String, let data = text.data(using: .utf8),
                  let raw = try? JSONDecoder().decode(Raw.self, from: data) else { return }
            let old = WatchShare.load()
            if old?.watch == raw.watch && old?.groups == raw.groups { return }
            if WatchShare.save(.init(watch: raw.watch, groups: raw.groups, savedAt: Date())) {
                WidgetCenter.shared.reloadTimelines(ofKind: WatchShare.widgetKind)
            }
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        markFailed(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        markFailed(error)
    }

    private func markFailed(_ error: Error) {
        let ns = error as NSError
        // 다른 주소로 넘어가며 취소된 것은 실패가 아니다.
        if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return }
        if ns.domain == "WebKitErrorDomain" && ns.code == 102 { return }
        failed = true
    }

    // 웹 화면이 메모리 부족으로 꺼지면 다시 띄운다.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}

struct WebView: UIViewRepresentable {
    @ObservedObject var model: WebModel

    func makeUIView(context: Context) -> WKWebView {
        model.startIfNeeded()
        return model.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
