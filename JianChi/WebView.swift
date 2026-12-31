import SwiftUI
import WebKit
import UIKit

/// 套壳加载 Muse 网页版空间列表。加载的是同一个空间：
/// 宝宝那边更新后这里自动是新版，数据同一份（需首次在 App 内登录）。
struct WebView: UIViewRepresentable {
    @Binding var progress: Double
    @Binding var loadError: String?
    var reloadToken: Int

    static let startURL = URL(string: "https://muse.ai/artifacts")!

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        // cookie / localStorage 持久化，登录一次长期有效
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.preferences.javaScriptCanOpenWindowsAutomatically = true
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.backgroundColor = .black
        // 带 Safari 标识的 UA，降低第三方登录被 WKWebView 拦截的概率
        webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

        let refresh = UIRefreshControl()
        refresh.tintColor = UIColor(red: 1.0, green: 0.72, blue: 0.1, alpha: 1)
        refresh.addTarget(context.coordinator, action: #selector(Coordinator.pullRefresh(_:)), for: .valueChanged)
        webView.scrollView.refreshControl = refresh
        context.coordinator.webView = webView

        webView.addObserver(context.coordinator, forKeyPath: "estimatedProgress", options: .new, context: nil)
        webView.load(URLRequest(url: Self.startURL))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if context.coordinator.lastReloadToken != reloadToken {
            context.coordinator.lastReloadToken = reloadToken
            if reloadToken > 0 {
                webView.load(URLRequest(url: Self.startURL))
            }
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var parent: WebView
        weak var webView: WKWebView?
        var lastReloadToken = 0
        init(_ parent: WebView) { self.parent = parent }

        @objc func pullRefresh(_ sender: UIRefreshControl) {
            webView?.reload()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { sender.endRefreshing() }
        }

        override func observeValue(forKeyPath keyPath: String?, of object: Any?,
                                   change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
            if keyPath == "estimatedProgress", let wv = object as? WKWebView {
                DispatchQueue.main.async { self.parent.progress = wv.estimatedProgress }
            }
        }

        // 允许在壳内打开的域名：Muse 本体 + Meta 登录链
        private func allowedInShell(_ host: String) -> Bool {
            let suffixes = ["muse.ai", "meta.com", "facebook.com", "instagram.com",
                            "fbcdn.net", "messenger.com", "whatsapp.com"]
            return suffixes.contains { host == $0 || host.hasSuffix("." + $0) }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else { decisionHandler(.allow); return }
            let scheme = url.scheme?.lowercased() ?? ""
            if ["tel", "mailto", "sms", "facetime"].contains(scheme) {
                UIApplication.shared.open(url)
                decisionHandler(.cancel); return
            }
            if scheme == "http" || scheme == "https" {
                let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
                if isMainFrame, let host = url.host?.lowercased(), !allowedInShell(host),
                   navigationAction.navigationType == .linkActivated {
                    // 外链（抖音等）跳系统浏览器，不把壳带走
                    UIApplication.shared.open(url)
                    decisionHandler(.cancel); return
                }
            }
            decisionHandler(.allow)
        }

        // target=_blank 在当前壳内打开
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }

        // 登录后网页版会跳回聊天首页；这里自动跳回空间列表并点开「个人面板」，
        // 让 App 打开直达面板。只在每次启动的前几次加载里做，不打扰用户后续操作。
        private var autoOpenAttempts = 0
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            guard autoOpenAttempts < 3,
                  let url = webView.url, let host = url.host?.lowercased(),
                  host.hasSuffix("muse.ai") else { return }
            autoOpenAttempts += 1
            let js = """
            (function(){
              if (window.__jianchiAuto) return; window.__jianchiAuto = true;
              var path = location.pathname;
              var isLogin = /login|signin|auth/i.test(path);
              if (isLogin) return;
              function openPanel(){
                var els = document.querySelectorAll('a,button,[role="button"],div,span');
                for (var i=0;i<els.length;i++){
                  var t = (els[i].innerText||'').trim();
                  if (t === '个人面板' || t.indexOf('个人面板') === 0){
                    var target = els[i].closest('a,button,[role="button"]') || els[i];
                    target.click(); return true;
                  }
                }
                return false;
              }
              if (!/artifact|space|library/i.test(path)) {
                location.href = 'https://muse.ai/artifacts';
                return;
              }
              var n = 0;
              var timer = setInterval(function(){
                n++;
                if (openPanel() || n > 40) clearInterval(timer);
              }, 300);
            })();
            """
            webView.evaluateJavaScript(js, completionHandler: nil)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            report(error)
        }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            report(error)
        }
        private func report(_ error: Error) {
            let ns = error as NSError
            // -999 是主动取消（如外链拦截），不算失败
            if ns.code == NSURLErrorCancelled { return }
            DispatchQueue.main.async {
                self.parent.loadError = "检查一下网络再点重新加载。\n\(error.localizedDescription)"
            }
        }

        // JS alert / confirm
        func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            presentAlert(title: nil, message: message, confirmTitle: "好") { _ in completionHandler() }
        }
        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            presentAlert(title: nil, message: message, confirmTitle: "确定", cancelTitle: "取消") { completionHandler($0) }
        }
        private func presentAlert(title: String?, message: String, confirmTitle: String,
                                  cancelTitle: String? = nil, done: @escaping (Bool) -> Void) {
            guard let root = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene }).first?.windows.first?.rootViewController else {
                done(false); return
            }
            let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
            if let cancelTitle {
                alert.addAction(UIAlertAction(title: cancelTitle, style: .cancel) { _ in done(false) })
            }
            alert.addAction(UIAlertAction(title: confirmTitle, style: .default) { _ in done(true) })
            root.present(alert, animated: true)
        }
    }
}
