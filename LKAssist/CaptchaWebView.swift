import SwiftUI
import WebKit

/// 极验 V4 滑块：透明全屏 WKWebView，页面背景透明，只显示极验自己的白色卡片。
struct CaptchaWebView: UIViewRepresentable {
    let configJson: String
    let onClose: () -> Void
    let onReady: (String) -> Void
    var onError: (String) -> Void = { _ in }

    func makeCoordinator() -> Coordinator { Coordinator(onClose: onClose, onReady: onReady, onError: onError) }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        let ucc = WKUserContentController()
        ucc.add(context.coordinator, name: "lynkCaptcha")
        let jsonData = try? JSONSerialization.data(withJSONObject: [configJson], options: [])
        let arrLiteral = jsonData.flatMap { String(data: $0, encoding: .utf8) } ?? "[\"{}\"]"
        let literal = String(arrLiteral.dropFirst().dropLast()) // "\"{...}\""
        var apiHost = "captcha4.geely.com"
        if let d = configJson.data(using: .utf8),
           let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
           let h = o["apiServerHost"] as? String, !h.isEmpty { apiHost = h }
        let shim = """
        window.LynkCaptchaBridge = {
          getConfig: function(){ return \(literal); },
          onCaptchaShown: function(v){},
          onCaptchaClose: function(v){ try{ window.webkit.messageHandlers.lynkCaptcha.postMessage('close'); }catch(e){} },
          onCaptchaReady: function(j){ try{ window.webkit.messageHandlers.lynkCaptcha.postMessage('ready:' + j); }catch(e){} }
        };
        window.addEventListener('error', function(e){
          try{ window.webkit.messageHandlers.lynkCaptcha.postMessage('err:' + (e && e.message ? e.message : '脚本错误')); }catch(x){}
        }, true);
        window.addEventListener('unhandledrejection', function(e){
          try{ window.webkit.messageHandlers.lynkCaptcha.postMessage('err:' + (e && e.reason ? String(e.reason) : '异步错误')); }catch(x){}
        });
        """
        ucc.addUserScript(WKUserScript(source: shim, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        cfg.userContentController = ucc
        cfg.defaultWebpagePreferences.allowsContentJavaScript = true
        cfg.preferences.javaScriptCanOpenWindowsAutomatically = true
        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.isOpaque = false
        wv.backgroundColor = .clear
        wv.scrollView.backgroundColor = .clear
        wv.scrollView.isScrollEnabled = false
        wv.navigationDelegate = context.coordinator
        wv.uiDelegate = context.coordinator
        let url = Bundle.main.url(forResource: "geetest", withExtension: "html")
            ?? Bundle.main.url(forResource: "geetest", withExtension: "html", subdirectory: "Assets")
        if let url = url, let html = try? String(contentsOf: url, encoding: .utf8) {
            // 关键：用 https://<极验域名>/ 作为 baseURL，避免 file:// 页面加载 gt4.js 后被 WKWebView 的 CORS 拦截
            let base = URL(string: "https://\(apiHost)/")
            wv.loadHTMLString(html, baseURL: base)
        } else {
            wv.loadHTMLString("<html><body style='background:transparent;color:#fff'>未找到 geetest.html</body></html>", baseURL: nil)
        }
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate, WKUIDelegate {
        let onClose: () -> Void
        let onReady: (String) -> Void
        let onError: (String) -> Void
        init(onClose: @escaping () -> Void, onReady: @escaping (String) -> Void, onError: @escaping (String) -> Void) {
            self.onClose = onClose
            self.onReady = onReady
            self.onError = onError
        }
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let s = message.body as? String else { return }
            if s == "close" { onClose() }
            else if s.hasPrefix("ready:") {
                let json = String(s.dropFirst("ready:".count))
                onReady(json)
            } else if s.hasPrefix("err:") {
                onError(String(s.dropFirst("err:".count)))
            }
        }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            onError(error.localizedDescription)
        }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            onError(error.localizedDescription)
        }
    }
}

struct CaptchaOverlay: View {
    let configJson: String
    let busy: Bool
    let onClose: () -> Void
    let onReady: (String) -> Void
    var onError: (String) -> Void = { _ in }

    var body: some View {
        ZStack {
            Color.black.opacity(0.7).ignoresSafeArea()
            if busy {
                VStack(spacing: 10) {
                    ProgressView().tint(AppColor.brand)
                    Text("正在验证并发送验证码…").font(.system(size: 12.5)).foregroundColor(AppColor.sub)
                }
                .padding(.horizontal, 22).padding(.vertical, 18)
                .background(Color.white.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                CaptchaWebView(configJson: configJson, onClose: onClose, onReady: onReady, onError: onError)
                    .ignoresSafeArea()
            }
            VStack {
                HStack {
                    Spacer()
                    if !busy {
                        Button(action: onClose) {
                            Text("✕").font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                                .frame(width: 34, height: 34)
                                .background(Color.white.opacity(0.28)).clipShape(Circle())
                        }
                        .padding(.trailing, 16).padding(.top, 8)
                    }
                }
                Spacer()
            }
        }
    }
}
