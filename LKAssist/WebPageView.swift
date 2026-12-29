import SwiftUI
import WebKit

/// 领克官方售后 H5 容器（WKWebView + 最小 Cordova 兼容层）。
struct OfficialWebView: UIViewRepresentable {
    let urlString: String

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        let ucc = WKUserContentController()
        ucc.add(context.coordinator, name: "lynkWeb")
        let shim = """
        (function(){
          if(window.cordova && window.cordova.__lynkShim) return;
          var seq=0, pending={};
          window.__lynkNativeCb=function(id, raw){
            var p=pending[id]; if(!p) return; delete pending[id];
            try{
              var res=raw?JSON.parse(raw):{};
              if(res && res.__error){ if(p.fail) p.fail(res.__error); }
              else if(p.success) p.success(res);
            }catch(e){ if(p.fail) p.fail(String(e && e.message || e)); }
          };
          var exec=function(success,fail,service,action,args){
            var id=++seq; pending[id]={success:success,fail:fail};
            try{ window.webkit.messageHandlers.lynkWeb.postMessage({id:id,service:service,action:action,args:args||[]}); }
            catch(e){ delete pending[id]; if(fail) fail(String(e && e.message || e)); }
          };
          window.cordova=window.cordova||{}; window.cordova.exec=exec; window.cordova.__lynkShim=true;
        })();
        """
        ucc.addUserScript(WKUserScript(source: shim, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let h5Patch = """
        (function(){
          if(window.__lkH5Patch) return; window.__lkH5Patch=true;
          var bind=function(){
            var btns=document.querySelectorAll('.reservation_btn');
            for(var i=0;i<btns.length;i++){
              var b=btns[i]; if(b.__lkBound) continue; b.__lkBound=true;
              b.addEventListener('click',function(ev){
                ev.preventDefault(); ev.stopPropagation();
                var tab=document.querySelector('.reservation_tab_item_active');
                var isDrive=tab && (tab.textContent||'').indexOf('试驾')>=0;
                try{window.location.hash = isDrive ? '#/pages/reserve/index' : '#/pages/services/index';}catch(e){}
              },true);
            }
          };
          setInterval(bind,500); bind();
        })();
        """
        ucc.addUserScript(WKUserScript(source: h5Patch, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        cfg.userContentController = ucc
        cfg.defaultWebpagePreferences.allowsContentJavaScript = true
        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.backgroundColor = UIColor(red: 0.945, green: 0.965, blue: 0.980, alpha: 1.0)
        wv.isOpaque = true
        wv.navigationDelegate = context.coordinator
        wv.allowsBackForwardNavigationGestures = true
        if let u = URL(string: urlString) { wv.load(URLRequest(url: u)) }
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        private weak var webView: WKWebView?

        private func jsonStr(_ obj: Any) -> String {
            guard JSONSerialization.isValidJSONObject(obj), let d = try? JSONSerialization.data(withJSONObject: obj, options: []) else { return "{}" }
            return String(data: d, encoding: .utf8) ?? "{}"
        }

        private func jsLiteral(_ s: String) -> String {
            if let d = try? JSONSerialization.data(withJSONObject: [s], options: []), let arr = String(data: d, encoding: .utf8) {
                return String(arr.dropFirst().dropLast())
            }
            return "\"{}\""
        }

        private func respond(_ id: Int, _ raw: String) {
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                let literal = self.jsLiteral(raw)
                self.webView?.evaluateJavaScript("window.__lynkNativeCb(\(id), \(literal))", completionHandler: nil)
            }
        }

        private func respondObj(_ id: Int, _ obj: [String: Any]) { respond(id, jsonStr(obj)) }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if let wv = message.webView { webView = wv }
            guard let body = message.body as? [String: Any] else { return }
            let id = (body["id"] as? NSNumber)?.intValue ?? 0
            let service = (body["service"] as? String) ?? ""
            let action = (body["action"] as? String) ?? ""
            let args = (body["args"] as? [Any]) ?? []

            if service == "SWXUserSessionPlugin" {
                if action == "readToken" {
                    let inner: [String: Any] = ["accessToken": Store.centerToken, "token": Store.centerToken, "refreshToken": Store.centerRefresh, "svcToken": ""]
                    respondObj(id, ["data": jsonStr(inner)])
                } else {
                    respondObj(id, [:])
                }
                return
            }
            if service == "SWCThemePlugin" {
                if action == "getThemeStyle" {
                    respondObj(id, ["code": 200, "data": ["themeStyle": "light"]])
                } else {
                    respondObj(id, ["code": 200, "data": ["ruleState": 0]])
                }
                return
            }
            if service == "SWNetworkPlugin" && action == "request" {
                handleRequest(id: id, args: args)
                return
            }
            if service == "SWXTelephonePlugin" && action == "call" {
                if let first = args.first as? [String: Any], let phone = first["phone"] as? String, !phone.isEmpty,
                   let u = URL(string: "tel:\(phone)") {
                    DispatchQueue.main.async { UIApplication.shared.open(u, options: [:], completionHandler: nil) }
                }
                respondObj(id, [:])
                return
            }
            if service == "SWXRouterPlugin" && action == "popPage" {
                DispatchQueue.main.async { [weak self] in
                    if let first = args.first as? [String: Any], let url = first["url"] as? String, !url.isEmpty, let u = URL(string: url) {
                        self?.webView?.load(URLRequest(url: u))
                    } else {
                        self?.webView?.evaluateJavaScript("history.back()", completionHandler: nil)
                    }
                }
                respondObj(id, [:])
                return
            }
            if service.contains("Device") && action.lowercased().contains("version") {
                respondObj(id, ["code": 200, "data": ["version": "4.3.1", "versionCode": "403101550"]])
                return
            }
            respondObj(id, ["code": 200, "data": [String: Any]()])
        }

        private func handleRequest(id: Int, args: [Any]) {
            var url = ""
            var req: [String: Any] = [:]
            if let first = args.first as? [String: Any] {
                req = first
                url = (first["url"] as? String) ?? ""
            } else if let first = args.first as? String {
                url = first
                if args.count > 1, let second = args[1] as? [String: Any] { req = second }
                if let u = req["url"] as? String, !u.isEmpty { url = u }
            } else if args.count > 1, let second = args[1] as? [String: Any] {
                req = second
                url = (second["url"] as? String) ?? ""
            }
            if url.isEmpty { url = (req["url"] as? String) ?? "" }
            if url.hasPrefix("//") { url = "https:" + url }
            guard let u = URL(string: url) else {
                respondObj(id, ["__error": "无效地址"])
                return
            }
            let method = ((req["method"] as? String) ?? "GET").uppercased()
            var bodyStr = (req["body"] as? String) ?? ""
            if bodyStr == "null" || bodyStr == "undefined" { bodyStr = "" }
            var request = URLRequest(url: u)
            request.httpMethod = method
            request.timeoutInterval = 25
            if let headers = req["headers"] as? [String: Any] {
                for (k, v) in headers {
                    let lk = k.lowercased()
                    if ["content-length", "host", "connection"].contains(lk) { continue }
                    let sv = (v as? String) ?? ""
                    if sv.isEmpty || sv == "null" || sv == "undefined" { continue }
                    request.setValue(sv, forHTTPHeaderField: k)
                }
            }
            if request.value(forHTTPHeaderField: "Accept") == nil {
                request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
            }
            if method != "GET" && !bodyStr.isEmpty {
                request.httpBody = Data(bodyStr.utf8)
                if request.value(forHTTPHeaderField: "Content-Type") == nil {
                    request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
                }
            }
            Task { [weak self] in
                do {
                    let (data, resp) = try await URLSession.shared.data(for: request)
                    let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
                    let text = String(data: data, encoding: .utf8) ?? ""
                    self?.respondObj(id, ["code": String(status), "data": ["data": text]])
                } catch {
                    self?.respondObj(id, ["__error": error.localizedDescription])
                }
            }
        }
    }
}

struct OfficialWebPage: View {
    let title: String
    let urlString: String
    @Environment(\.presentationMode) var presentationMode

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button(action: { presentationMode.wrappedValue.dismiss() }) {
                    Image(systemName: "chevron.left").font(.system(size: 18, weight: .bold)).foregroundColor(AppColor.brand)
                        .frame(width: 38, height: 38).background(AppColor.card).clipShape(Circle())
                        .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
                }
                Text(title).font(.system(size: 16, weight: .bold)).foregroundColor(AppColor.ink)
                Spacer()
            }
            .padding(.horizontal, 14).padding(.vertical, 8).background(AppColor.card)
            Divider()
            OfficialWebView(urlString: urlString).background(AppColor.bg)
        }
        .background(AppColor.bg.ignoresSafeArea())
    }
}
