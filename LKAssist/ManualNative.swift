import SwiftUI
import UIKit
import WebKit

// ---------------------------------------------------------------------------
// 保养手册（原生页面）—— 与安卓 1.1.22 ManualScreen.kt / ManualEstimate.kt 一致
//
// 官方保养标准仍由领克官方 H5 按 VIN 实时读取：本文件内置一个隐藏的 WKWebView
// （1x1 尺寸、透明度 0、置于屏幕左下角，用户不可见），加载官方保养标准页面；
// 官方页面 JS 自己完成请求签名，通过 Cordova 桥（window.cordova.exec）把 HTTP
// 请求交给原生代理；原生桥截获 /getMaintenanceCycleList 的响应并解析，再交给
// 原生卡片清单展示。不展示黑底网页，读取失败可重试或打开官方原页面。
//
// 「下次更换预估」逻辑逐条对照安卓 ManualEstimator：拉取官方保养履历明细
// （本地缓存）、合并手动履历、按名称关键词匹配最近一次更换、按官方周期推算
// 下次到期；只有里程周期的项目按历史平均日均里程折算成日期；取里程与时间
// 两者较早者作为预估日期。
// ---------------------------------------------------------------------------

/// 官方保养标准 H5 地址（与安卓 1.1.22 MANUAL_OFFICIAL_URL 一致）
private let manualOfficialBaseURL =
    "https://h5.lynkco.com/lynkco3-aftersale/index.html#/pages/services/MaintenanceCycleSchedule/index?vin="

// MARK: - 数据结构（与安卓 ManualEstimate.kt 一致；全部 private，避免与其他文件冲突）

/// 保养手册里的一个官方保养项目（名称 + 官方周期）。
private struct ManualItem: Identifiable {
    let name: String
    let km: Int?
    let days: Int?
    var id: String { name }
}

/// 某一保养项目的「下次更换」预估结果。
/// nextDate 为预计日期（里程与天数任一先到为准）；basis 为 "time" 或 "mileage"；dueKm 为该项目的里程到期值。
private struct ManualEstimate {
    var nextDate: Date?
    var basis: String?
    var dueKm: Int?
    var kmRemaining: Int?
    var daysLeft: Int?
    var lastDoneDate: Date? = nil
    var lastDoneKm: Int? = nil
}

/// 预估总结果：各项目预估 + 已读履历条数 + 历史平均日均里程。
private struct ManualEstimateResult {
    let byName: [String: ManualEstimate]
    let historyCount: Int
    let avgDailyKm: Double
}

/// 列表行包装（保证 ForEach 的 id 唯一）。
private struct ManualItemRow: Identifiable {
    let id = UUID()
    let item: ManualItem
    let estimate: ManualEstimate?
}

// MARK: - 隐藏 WebView 容器（复制 OfficialWebView 的 Cordova 兼容层，独立 messageHandler 名避免冲突）

/// 后台隐藏加载官方保养标准页面的 WKWebView：只用于读取官方数据，不显示给用户。
/// 与安卓 1.1.22 一致：官方 H5 的签名由页面 JS 自己完成，原生只代理 HTTP 并截获响应。
private struct ManualHiddenWebView: UIViewRepresentable {
    /// 官方页面地址（VIN 未同步时为 nil，不加载）
    let url: String?
    /// 重试计数：变化时强制重新加载
    let attempt: Int
    /// 截获并解析后的官方保养标准数据（规范化 JSON 字符串）
    let onPayload: (String) -> Void
    /// 主文档加载失败
    let onFailed: (String) -> Void

    func makeCoordinator() -> ManualBridgeCoordinator {
        ManualBridgeCoordinator(onPayload: onPayload, onFailed: onFailed)
    }

    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        let ucc = WKUserContentController()
        // 独立的 messageHandler 名，避免与 OfficialWebView 的 lynkWeb 冲突
        ucc.add(context.coordinator, name: "manualBridge")
        ucc.addUserScript(WKUserScript(source: ManualHiddenWebView.shimJS, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        cfg.userContentController = ucc
        cfg.defaultWebpagePreferences.allowsContentJavaScript = true
        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.navigationDelegate = context.coordinator
        wv.isOpaque = false
        wv.backgroundColor = .clear
        wv.alpha = 0                       // 不可见：仅后台读取数据
        wv.isUserInteractionEnabled = false
        wv.scrollView.isScrollEnabled = false // 滚动属性在 scrollView 上，WKWebView 本身没有 isScrollEnabled
        // 不在此处加载：统一在 updateUIView 里按 url/attempt 加载，避免 VIN 未同步时误加载
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        let c = context.coordinator
        let needLoad = attempt != c.lastAttempt || (url != nil && url != c.loadedURL)
        guard needLoad else { return }
        c.lastAttempt = attempt
        guard let urlStr = url, let u = URL(string: urlStr) else {
            c.loadedURL = nil
            uiView.stopLoading()
            return
        }
        c.loadedURL = urlStr
        uiView.stopLoading()
        uiView.load(URLRequest(url: u))
    }

    /// Cordova 兼容层（与 OfficialWebView 同源，回调函数名与 handler 名换成 manual 专属）
    private static let shimJS = """
    (function(){
      if(window.cordova && window.cordova.__lynkShim) return;
      var seq=0, pending={};
      window.__manualNativeCb=function(id, raw){
        var p=pending[id]; if(!p) return; delete pending[id];
        try{
          var res=raw?JSON.parse(raw):{};
          if(res && res.__error){ if(p.fail) p.fail(res.__error); }
          else if(p.success) p.success(res);
        }catch(e){ if(p.fail) p.fail(String(e && e.message || e)); }
      };
      var exec=function(success,fail,service,action,args){
        var id=++seq; pending[id]={success:success,fail:fail};
        try{ window.webkit.messageHandlers.manualBridge.postMessage({id:id,service:service,action:action,args:args||[]}); }
        catch(e){ delete pending[id]; if(fail) fail(String(e && e.message || e)); }
      };
      window.cordova=window.cordova||{}; window.cordova.exec=exec; window.cordova.__lynkShim=true;
    })();
    """
}

/// 隐藏 WebView 的原生桥：只实现官方页面实际用到的读 token / 主题 / 网络请求 / 设备版本，
/// 与安卓 1.1.22 ManualBridge 一致；网络请求直接代理 HTTP，并截获 getMaintenanceCycleList 响应。
private final class ManualBridgeCoordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    var onPayload: (String) -> Void
    var onFailed: (String) -> Void
    weak var webView: WKWebView?
    /// 上次加载的 attempt / URL（用于判断是否需要重新加载）
    var lastAttempt: Int = 0
    var loadedURL: String? = nil

    init(onPayload: @escaping (String) -> Void, onFailed: @escaping (String) -> Void) {
        self.onPayload = onPayload
        self.onFailed = onFailed
    }

    // MARK: JS → 原生

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if let wv = message.webView { webView = wv }
        guard let body = message.body as? [String: Any] else { return }
        let id = (body["id"] as? NSNumber)?.intValue ?? 0
        let service = (body["service"] as? String) ?? ""
        let action = (body["action"] as? String) ?? ""
        let args = (body["args"] as? [Any]) ?? []

        if service == "SWXUserSessionPlugin" {
            if action == "readToken" {
                // 登录态复用 App 的 Store.centerToken（与安卓 ManualBridge 一致）
                let inner: [String: Any] = [
                    "accessToken": Store.centerToken,
                    "token": Store.centerToken,
                    "refreshToken": Store.centerRefresh,
                    "svcToken": ""
                ]
                respondObj(id, ["data": jsonStr(inner)])
            } else {
                respondObj(id, [:])
            }
            return
        }
        if service == "SWCThemePlugin" {
            // 官方页面只要浅色主题即可（隐藏页面不展示给用户）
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
        if service.contains("Device") && action.lowercased().contains("version") {
            respondObj(id, ["code": 200, "data": ["version": "4.3.1", "versionCode": "403101550"]])
            return
        }
        respondObj(id, ["code": 200, "data": [String: Any]()])
    }

    // MARK: 原生 → JS 回调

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
            self.webView?.evaluateJavaScript("window.__manualNativeCb(\(id), \(literal))", completionHandler: nil)
        }
    }

    private func respondObj(_ id: Int, _ obj: [String: Any]) { respond(id, jsonStr(obj)) }

    // MARK: 网络代理（与安卓 ManualBridge.handleRequest / OfficialWebView 一致）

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
                // 官方保养标准接口由 H5 自己签名请求，这里直接截获响应交给原生界面解析（与安卓一致）
                if url.contains("/getMaintenanceCycleList"), let normalized = manualParseCyclePayload(text) {
                    let payload = normalized
                    DispatchQueue.main.async { self?.onPayload(payload) }
                }
                self?.respondObj(id, ["code": String(status), "data": ["data": text]])
            } catch {
                self?.respondObj(id, ["__error": error.localizedDescription])
            }
        }
    }

    // MARK: 主文档加载失败（对应安卓 onReceivedError 的 isForMainFrame 分支）

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        reportFailure(error, provisional: true)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        reportFailure(error, provisional: false)
    }

    private func reportFailure(_ error: Error, provisional: Bool) {
        let ns = error as NSError
        // 重试 / 重新加载触发的取消不算失败
        if ns.domain == NSURLErrorDomain && ns.code == Int(NSURLErrorCancelled) { return }
        if !provisional {
            // didFail 也可能来自子资源；只有失败地址是主文档时才报错误（与安卓 isForMainFrame 对齐）
            let failing = (ns.userInfo[NSURLErrorFailingURLStringErrorKey] as? String) ?? ""
            if !failing.isEmpty {
                guard let mainURL = loadedURL, let l = URL(string: mainURL), let f = URL(string: failing),
                      l.host == f.host, l.path == f.path else { return }
            }
        }
        DispatchQueue.main.async { [weak self] in
            self?.onFailed("网络不稳定，无法打开领克官方页面")
        }
    }
}

// MARK: - 官方响应解析（与安卓 parseManualCyclePayload / parseManualItem 一致）

/// 把官方 getMaintenanceCycleList 接口响应整理成原生界面使用的 {ok, items:[{name, period}]}。
private func manualParseCyclePayload(_ body: String) -> String? {
    guard let data = body.data(using: .utf8),
          let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
    let success = manualCoerceBool(o["success"])
    let code = manualCoerceString(o["code"])
    let ok = success || code == "000000"
    if !ok {
        var msg = manualCoerceString(o["error"])
        if msg.isEmpty { msg = manualCoerceString(o["msg"]) }
        if msg.isEmpty { msg = "领克官方保养标准读取失败" }
        if let d = try? JSONSerialization.data(withJSONObject: ["ok": false, "error": msg]) {
            return String(data: d, encoding: .utf8)
        }
        return nil
    }
    guard let arr = o["data"] as? [[String: Any]] else { return nil }
    var items: [[String: Any]] = []
    for it in arr {
        let name = manualCoerceString(it["name"])
        if name.isEmpty { continue }
        let km = manualCoerceString(it["vehicleMileageCycle"])
        let days = manualCoerceString(it["vehicleTimeCycle"])
        var period = ""
        if !km.isEmpty { period += km + "km" }
        if !km.isEmpty && !days.isEmpty { period += " / " }
        if !days.isEmpty { period += days + "天" }
        items.append(["name": name, "period": period])
    }
    if let d = try? JSONSerialization.data(withJSONObject: ["ok": true, "items": items]) {
        return String(data: d, encoding: .utf8)
    }
    return nil
}

/// JSON 值转字符串（对应 Kotlin optString：数字也会转成字符串）
private func manualCoerceString(_ v: Any?) -> String {
    guard let v = v, !(v is NSNull) else { return "" }
    if let s = v as? String { return s.trimmingCharacters(in: .whitespaces) }
    return "\(v)".trimmingCharacters(in: .whitespaces)
}

/// JSON 值转布尔（对应 Kotlin optBoolean 的宽松转换）
private func manualCoerceBool(_ v: Any?) -> Bool {
    if let b = v as? Bool { return b }
    if let s = v as? String { return s.lowercased() == "true" }
    return false
}

/// 从周期文本（如 "80000km / 1460天"）里解析里程与天数（与安卓 parseManualItem 一致，另容忍千分位逗号）
private func manualParseItem(name: String, period: String) -> ManualItem {
    let km = manualFirstInt(in: period, pattern: #"(\d[\d,]*)\s*km"#, caseInsensitive: true)
    let days = manualFirstInt(in: period, pattern: #"(\d[\d,]*)\s*天"#, caseInsensitive: false)
    return ManualItem(name: name, km: km, days: days)
}

private func manualFirstInt(in s: String, pattern: String, caseInsensitive: Bool) -> Int? {
    var opts: NSRegularExpression.Options = []
    if caseInsensitive { opts.insert(.caseInsensitive) }
    guard let re = try? NSRegularExpression(pattern: pattern, options: opts) else { return nil }
    let range = NSRange(s.startIndex..., in: s)
    guard let m = re.firstMatch(in: s, options: [], range: range), m.numberOfRanges > 1 else { return nil }
    let captured = (s as NSString).substring(with: m.range(at: 1)).replacingOccurrences(of: ",", with: "")
    return Int(captured)
}

/// 项目图标文字（与安卓 manualIcon 一致）
private func manualIconText(_ name: String) -> String {
    if name.contains("机油") { return "机" }
    if name.contains("变速器油") || name.contains("变速箱油") { return "油" }
    if name.contains("皮带") { return "带" }
    if name.contains("燃油滤") { return "滤" }
    if name.contains("冷却液") { return "液" }
    if name.contains("火花塞") { return "花" }
    if name.contains("制动液") { return "制" }
    if name.contains("空调滤") { return "调" }
    if name.contains("空滤") { return "空" }
    return name.isEmpty ? "保" : String(name.prefix(1))
}

// MARK: - 日期工具（东八区，与安卓 LocalDate/Asia/Shanghai 对齐）

private let manualShanghaiCalendar: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
    return c
}()

private func manualToday() -> Date {
    manualShanghaiCalendar.startOfDay(for: Date())
}

private func manualDateString(_ date: Date) -> String {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.timeZone = TimeZone(identifier: "Asia/Shanghai")
    return f.string(from: date)
}

private func manualDaysBetween(_ from: Date, _ to: Date) -> Int {
    let a = manualShanghaiCalendar.startOfDay(for: from)
    let b = manualShanghaiCalendar.startOfDay(for: to)
    return manualShanghaiCalendar.dateComponents([.day], from: a, to: b).day ?? 0
}

/// 相对时间文案（与安卓 manualRelativeDays 一致）
private func manualRelativeDays(_ today: Date, _ due: Date) -> String {
    let cal = manualShanghaiCalendar
    let days = manualDaysBetween(today, due)
    if days < 0 { return "已超期 \(-days) 天" }
    if days == 0 { return "今天到期" }
    if days <= 45 { return "约 \(days) 天后" }
    var years = 0
    var cursor = today
    while let next = cal.date(byAdding: .year, value: 1, to: cursor), next <= due {
        cursor = next
        years += 1
    }
    var months = 0
    while let next = cal.date(byAdding: .month, value: 1, to: cursor), next <= due {
        cursor = next
        months += 1
    }
    let leftover = manualDaysBetween(cursor, due)
    var m = months + (leftover >= 15 ? 1 : 0)
    if m >= 12 {
        years += m / 12
        m %= 12
    }
    if years <= 0 && m <= 0 { return "约 \(days) 天后" }
    if years <= 0 { return "约 \(m) 个月后" }
    if m == 0 { return "约 \(years) 年后" }
    return "约 \(years) 年 \(m) 个月后"
}

// MARK: - 下次更换预估（与安卓 ManualEstimator.estimate 一致）

/// 通过读取领克官方保养履历（每条保养工单的明细项目 + 零件），找到每个保养项目最近一次更换的
/// 日期与里程，再结合官方周期与历史平均日均行驶里程估算下次更换时间；同时参考本机手动添加的保养履历。
private enum ManualEstimator {
    /// 明细文本缓存 key 前缀（UserDefaults；对应安卓 maint_est_cache/detail_，按任务要求加 manual_ 前缀）
    private static let detailKeyPrefix = "manual_detail_"

    static func estimate(items: [ManualItem], vehicleMileage: Int) async throws -> ManualEstimateResult {
        let cal = manualShanghaiCalendar
        let today = cal.startOfDay(for: Date())
        var points: [(date: Date, km: Int, text: String)] = []

        // ① 官方保养履历列表（最多 5 页，每页 50 条）——与安卓一致
        var records: [MaintenanceRecord] = []
        var page = 1
        var hasNext = true
        var guardCount = 0
        while hasNext && guardCount < 5 {
            let res = try await MaintenanceRepo.fetchList(page: page, pageSize: 50)
            records.append(contentsOf: res.items)
            hasNext = res.hasNext && !res.items.isEmpty
            page = max(res.nextPage, page + 1)   // 保证翻页不原地踏步（iOS 数据层既有写法）
            guardCount += 1
        }

        // ② 每条保养工单的明细（保养项目 + 零件名称），明细文本本地缓存避免重复请求
        var historyCount = 0
        for r in records {
            let isMaint = r.orderType.split(separator: ",").contains { $0.trimmingCharacters(in: .whitespaces).uppercased() == "M" }
                || r.orderTypeName.contains("保养")
            if !isMaint { continue }
            let ts = r.finishAt > 0 ? r.finishAt : r.startAt
            if ts <= 0 { continue }
            let date = cal.startOfDay(for: Date(timeIntervalSince1970: ts / 1000))
            if date > today { continue }
            let cacheKey = detailKeyPrefix + r.proxyId
            var text = UserDefaults.standard.string(forKey: cacheKey)
            if text == nil {
                do {
                    let detail = try await MaintenanceRepo.fetchDetail(proxyId: r.proxyId)
                    var names: [String] = []
                    for it in detail.items {
                        let n = it.name.trimmingCharacters(in: .whitespaces)
                        if !n.isEmpty { names.append(n) }
                    }
                    for pt in detail.parts {
                        let n = pt.name.trimmingCharacters(in: .whitespaces)
                        if !n.isEmpty { names.append(n) }
                    }
                    text = names.joined(separator: " ")
                    UserDefaults.standard.set(text, forKey: cacheKey)
                } catch {
                    text = ""   // 失败不缓存，下次重试（与安卓一致）
                }
                try? await Task.sleep(nanoseconds: 120_000_000)   // 明细请求间隔 120ms（与安卓一致）
            }
            guard let t = text else { continue }
            if t.trimmingCharacters(in: .whitespaces).isEmpty { continue }
            historyCount += 1
            points.append((date, r.mileage ?? -1, t))
        }

        // ③ 本机手动添加的保养履历——与安卓一致
        for mr in MaintenanceLocal.manualRecords() {
            let ts = mr.finishAt > 0 ? mr.finishAt : mr.startAt
            if ts <= 0 { continue }
            let date = cal.startOfDay(for: Date(timeIntervalSince1970: ts / 1000))
            if date > today { continue }
            let text = mr.manualItems.map { $0.name }.joined(separator: " ")
            historyCount += 1
            points.append((date, mr.mileage ?? -1, text))
        }

        // ④ 历史平均日均里程 = 最早一条有里程的保养 → 当前总里程 / 天数 —— 与安卓一致
        let kmPoints = points.filter { $0.km > 0 }.sorted { $0.date < $1.date }
        var avgDaily = 0.0
        if let first = kmPoints.first {
            let lastKm = vehicleMileage > 0 ? vehicleMileage : (kmPoints.last?.km ?? 0)
            let days = manualDaysBetween(first.date, today)
            let delta = lastKm - first.km
            if days >= 30 && delta > 0 {
                avgDaily = Double(delta) / Double(days)
            } else if kmPoints.count >= 2, let last = kmPoints.last {
                let span = manualDaysBetween(first.date, last.date)
                let delta2 = last.km - first.km
                if span >= 30 && delta2 > 0 { avgDaily = Double(delta2) / Double(span) }
            }
        }

        // ⑤ 每个保养项目：最近一次更换记录 → 下次到期日期 / 里程 —— 与安卓一致
        var result: [String: ManualEstimate] = [:]
        for item in items {
            let keywords = manualKeywordsFor(item.name)
            var last: (date: Date, km: Int, text: String)? = nil
            for p in points {
                if p.km < 0 { continue }
                if keywords.contains(where: { p.text.localizedCaseInsensitiveContains($0) }) {
                    if let cur = last {
                        if p.date > cur.date || (p.date == cur.date && p.km > cur.km) { last = p }
                    } else {
                        last = p
                    }
                }
            }
            guard let lastPoint = last else {
                result[item.name] = ManualEstimate()
                continue
            }
            var bestDate: Date? = nil
            var bestBasis: String? = nil
            if let days = item.days {
                bestDate = cal.date(byAdding: .day, value: days, to: lastPoint.date)
                bestBasis = "time"
            }
            var dueKm: Int? = nil
            var kmRemaining: Int? = nil
            if let km = item.km {
                dueKm = lastPoint.km + km
                if vehicleMileage >= 0 {
                    kmRemaining = (dueKm ?? 0) - vehicleMileage
                    if avgDaily > 0, let kmRem = kmRemaining {
                        // 把到期里程按历史平均日均里程折算成日期（与安卓 roundToLong 一致）
                        let daysToKm = Int((Double(kmRem) / avgDaily).rounded())
                        if let kd = cal.date(byAdding: .day, value: daysToKm, to: today) {
                            if bestDate == nil || kd < (bestDate ?? Date.distantFuture) {
                                bestDate = kd
                                bestBasis = "mileage"
                            }
                        }
                    }
                }
            }
            let daysLeft = bestDate.map { manualDaysBetween(today, $0) }
            result[item.name] = ManualEstimate(
                nextDate: bestDate,
                basis: bestBasis,
                dueKm: dueKm,
                kmRemaining: kmRemaining,
                daysLeft: daysLeft,
                lastDoneDate: lastPoint.date,
                lastDoneKm: lastPoint.km
            )
        }
        return ManualEstimateResult(byName: result, historyCount: historyCount, avgDailyKm: avgDaily)
    }

    /// 项目名称 → 匹配关键词（与安卓 keywordsFor 一致）
    private static func manualKeywordsFor(_ itemName: String) -> [String] {
        if itemName.contains("机油") { return ["机油", "基础保养", "首次保养"] }
        if itemName.contains("变速器油") || itemName.contains("变速箱油") { return ["变速器油", "变速箱油"] }
        if itemName.contains("正时皮带") { return ["正时皮带"] }
        if itemName.contains("燃油滤") { return ["燃油滤"] }
        if itemName.contains("冷却液") { return ["冷却液", "冷却系统"] }
        if itemName.contains("火花塞") { return ["火花塞"] }
        if itemName.contains("制动液") { return ["制动液", "刹车油"] }
        if itemName.contains("空调滤") { return ["空调滤"] }
        if itemName.contains("空滤") || itemName.contains("空气滤") { return ["空滤", "空气滤芯"] }
        let fallback = itemName.replacingOccurrences(of: "更换", with: "").trimmingCharacters(in: .whitespaces)
        return fallback.isEmpty ? [] : [fallback]
    }
}

// MARK: - 页面入口

/// 保养手册原生页面（全屏）。入口接线由调用方负责：
/// - onDismiss：返回按钮 / 关闭页面
/// - onOpenOfficialPage：打开领克官方原始页面（传官方 H5 URL）
struct ManualNativeView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.presentationMode) var presentationMode
    var onDismiss: (() -> Void)? = nil
    var onOpenOfficialPage: ((String) -> Void)? = nil

    @State private var items: [ManualItem]? = nil
    @State private var loading = true
    @State private var errorText = ""
    @State private var attempt = 0
    @State private var estimates: [String: ManualEstimate] = [:]
    @State private var estimateLoading = false
    @State private var estimateError = ""
    @State private var historyCount = 0
    @State private var avgDailyKm = 0.0
    @State private var sortMode = "due"   // due = 到期优先（默认）/ official = 官方顺序（与安卓一致）
    @State private var timeoutTask: Task<Void, Never>? = nil

    private var vin: String { model.vehicle.vin.trimmingCharacters(in: .whitespaces) }
    private var vehicleModel: String {
        model.vehicle.model.trimmingCharacters(in: .whitespaces).isEmpty ? "领克 01" : model.vehicle.model
    }
    private var officialURL: String { manualOfficialBaseURL + vin }
    private var taskID: String { "\(attempt)-\(vin)" }

    var body: some View {
        ZStack {
            AppColor.bg.ignoresSafeArea()
            // 后台隐藏 WebView：1x1、透明度 0、左下角，仅用于读取官方数据（与安卓 1.1.22 的 1.dp WebView 一致）
            ManualHiddenWebView(url: vin.isEmpty ? nil : officialURL, attempt: attempt,
                                onPayload: { p in applyPayload(p) },
                                onFailed: { m in handleLoadFailure(m) })
                .frame(width: 1, height: 1)
                .opacity(0)
                .allowsHitTesting(false)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            VStack(spacing: 0) {
                manualHeader
                mainContent
            }
        }
        .onAppear { startOfficialLoad() }
        .onChange(of: taskID) { _ in startOfficialLoad() }
    }

    // MARK: 标题栏

    private var manualHeader: some View {
        HStack(spacing: 12) {
            Button(action: closePage) {
                Image(systemName: "chevron.left").font(.system(size: 17, weight: .bold)).foregroundColor(AppColor.ink)
                    .frame(width: 38, height: 38).background(AppColor.card).clipShape(Circle())
                    .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("保养手册").font(.system(size: 21, weight: .heavy)).foregroundColor(AppColor.ink)
                Text("领克官方保养标准 · \(vehicleModel)").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
            }
            Spacer()
        }
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 8)
    }

    private func closePage() {
        onDismiss?()
        presentationMode.wrappedValue.dismiss()
    }

    // MARK: 内容区状态切换（与安卓 when { loading / error / 空 / 列表 } 一致）

    @ViewBuilder private var mainContent: some View {
        if loading {
            ManualLoadingContent()
        } else if !errorText.isEmpty {
            ManualErrorContent(message: errorText, onRetry: { attempt += 1 }, onOpenOfficial: openOfficialPage)
        } else if let list = items, !list.isEmpty {
            manualList(list)
        } else {
            ManualErrorContent(message: "领克官方页面暂无保养标准数据", onRetry: { attempt += 1 }, onOpenOfficial: openOfficialPage)
        }
    }

    // MARK: 官方标准读取（隐藏 WebView 截获 → 解析 → 原生清单）

    /// 开始（重新）加载官方保养标准；VIN 为空时直接提示，25 秒未读到则超时（安卓为 24 秒）
    private func startOfficialLoad() {
        items = nil
        loading = true
        errorText = ""
        // 重新加载时同步重置预估状态（与安卓 LaunchedEffect 一致）
        estimates = [:]
        historyCount = 0
        avgDailyKm = 0
        estimateLoading = false
        estimateError = ""
        if vin.isEmpty {
            loading = false
            errorText = "未同步车辆信息，请先刷新车辆数据"
            return
        }
        timeoutTask?.cancel()
        timeoutTask = Task {
            do {
                try await Task.sleep(nanoseconds: 25_000_000_000)
            } catch {
                return   // 任务被取消（用户重试 / VIN 变化），不弹超时
            }
            await MainActor.run {
                if loading {
                    errorText = "读取超时，请检查网络后重试"
                    loading = false
                }
            }
        }
    }

    /// 截获并规范化后的官方数据回调（与安卓 applyPayload 一致）
    private func applyPayload(_ payload: String) {
        guard let data = payload.data(using: .utf8),
              let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            if items == nil {
                errorText = "保养标准解析失败"
                loading = false
            }
            return
        }
        guard manualCoerceBool(o["ok"]) else {
            if items == nil || items?.isEmpty == true {
                let msg = (o["error"] as? String) ?? ""
                errorText = msg.isEmpty ? "读取失败" : msg
                loading = false
            }
            return
        }
        let arr = (o["items"] as? [[String: Any]]) ?? []
        var list: [ManualItem] = []
        for it in arr {
            let name = ((it["name"] as? String) ?? "").trimmingCharacters(in: .whitespaces)
            if name.isEmpty { continue }
            let period = (it["period"] as? String) ?? ""
            list.append(manualParseItem(name: name, period: period))
        }
        items = list
        if list.isEmpty {
            errorText = "领克官方页面暂无保养标准数据"
            loading = false
        } else {
            errorText = ""
            loading = false
            runEstimate()   // 读到保养标准后立即开始「下次更换预估」
        }
    }

    private func handleLoadFailure(_ message: String) {
        if loading {
            errorText = message
            loading = false
        }
    }

    private func openOfficialPage() {
        guard !vin.isEmpty else { return }
        let url = officialURL
        if let cb = onOpenOfficialPage {
            cb(url)
            return
        }
        // 调用方未提供回调时兜底：直接用系统浏览器打开官方页面
        if let u = URL(string: url) { UIApplication.shared.open(u) }
    }

    // MARK: 下次更换预估（数据源：官方保养履历 + 本地手动履历 + 当前总里程）

    private func runEstimate() {
        let list = items ?? []
        guard !list.isEmpty else {
            estimates = [:]
            historyCount = 0
            avgDailyKm = 0
            estimateLoading = false
            estimateError = ""
            return
        }
        estimateLoading = true
        estimateError = ""
        let vehicleMileage = model.vehicle.mileage
        Task {
            do {
                let res = try await ManualEstimator.estimate(items: list, vehicleMileage: vehicleMileage)
                await MainActor.run {
                    self.estimates = res.byName
                    self.historyCount = res.historyCount
                    self.avgDailyKm = res.avgDailyKm
                    self.estimateLoading = false
                }
            } catch {
                let msg = error.localizedDescription
                await MainActor.run {
                    self.estimates = [:]
                    self.estimateError = msg.isEmpty ? "保养履历读取失败" : msg
                    self.estimateLoading = false
                }
            }
        }
    }

    // MARK: 清单主体

    private var manualHistoryText: String {
        if estimateLoading { return "正在读取保养履历…" }
        if !estimateError.isEmpty { return "保养履历读取失败" }
        if historyCount > 0 {
            var t = "已读 \(historyCount) 条保养履历"
            if avgDailyKm >= 1.0 { t += " · 日均约 \(Int(avgDailyKm.rounded())) km" }
            return t
        }
        return "按车架号实时读取"
    }

    private func manualList(_ list: [ManualItem]) -> some View {
        // 到期优先排序：按预估日期从近到远，无预估的排最后；同值保持官方顺序（稳定排序，与安卓一致）
        let orderedItems: [ManualItem]
        if sortMode == "due" && !estimates.isEmpty {
            orderedItems = list.enumerated().sorted { a, b in
                let da = estimates[a.element.name]?.nextDate ?? Date.distantFuture
                let db = estimates[b.element.name]?.nextDate ?? Date.distantFuture
                if da != db { return da < db }
                return a.offset < b.offset
            }.map { $0.element }
        } else {
            orderedItems = list
        }
        // 提醒卡：最临近到期的 3 项
        let withDates = list.enumerated().compactMap { (idx, item) -> (Int, ManualItem, ManualEstimate)? in
            guard let est = estimates[item.name], est.nextDate != nil else { return nil }
            return (idx, item, est)
        }
        let reminders: [(ManualItem, ManualEstimate)] = Array(
            withDates.sorted { a, b in
                let da = a.2.nextDate ?? Date.distantFuture
                let db = b.2.nextDate ?? Date.distantFuture
                if da != db { return da < db }
                return a.0 < b.0
            }.prefix(3).map { ($0.1, $0.2) }
        )
        let rows = orderedItems.map { ManualItemRow(item: $0, estimate: estimates[$0.name]) }
        let titleLine = [vehicleModel, model.vehicle.plate]
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            .joined(separator: " · ")
        let mileageText = model.vehicle.mileage >= 0 ? "\(formatCount(model.vehicle.mileage)) km" : "未同步"

        return ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                // 车辆卡片
                AppCard(padding: 14, radius: 22) {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 11) {
                            IconTile(systemName: "car.fill", tint: AppColor.brand, bg: AppColor.brandSoft, size: 42)
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 7) {
                                    Text(titleLine).font(.system(size: 16, weight: .heavy)).foregroundColor(AppColor.ink)
                                        .lineLimit(1).layoutPriority(1)
                                    PillText(text: "官方标准", color: AppColor.greenInk, bg: AppColor.greenBg)
                                }
                                Text("VIN \(maskVin(model.vehicle.vin)) · 总里程 \(mileageText)")
                                    .font(.system(size: 10)).foregroundColor(AppColor.sub).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.bottom, 12)
                        Rectangle().fill(AppColor.line).frame(height: 1)
                        HStack(alignment: .bottom, spacing: 5) {
                            Text("\(list.count)").font(.system(size: 17, weight: .heavy)).foregroundColor(AppColor.ink)
                            Text("项保养标准").font(.system(size: 10)).foregroundColor(AppColor.sub).padding(.bottom, 2)
                            Spacer(minLength: 6)
                            Text(manualHistoryText).font(.system(size: 10)).foregroundColor(AppColor.sub)
                                .lineLimit(1).padding(.bottom, 2)
                        }
                        .padding(.top, 10)
                    }
                }
                // 下次更换提醒卡
                ManualReminderCard(reminders: reminders, loading: estimateLoading, error: estimateError, onRetry: { runEstimate() })
                // 排序切换：到期优先 / 官方顺序
                HStack(spacing: 7) {
                    ManualSortTab(text: "到期优先", selected: sortMode == "due") { sortMode = "due" }
                    ManualSortTab(text: "官方顺序", selected: sortMode == "official") { sortMode = "official" }
                }
                .padding(.top, 11)
                // 保养项目清单
                ForEach(rows) { row in
                    ManualItemCard(item: row.item, estimate: row.estimate, loading: estimateLoading, error: estimateError)
                }
                // 估算依据说明
                HStack(alignment: .top, spacing: 7) {
                    Text("ⓘ").font(.system(size: 12)).foregroundColor(AppColor.brand)
                    (Text("估算依据：").fontWeight(.heavy).foregroundColor(AppColor.brand)
                     + Text("读取领克官方保养履历中该项目的最近一次更换日期与里程，按官方周期（里程或天数任一先到为准）并结合历史平均行驶里程估算；未找到履历记录的项目不显示预估。实际请以车辆状况及授权服务门店检测为准。"))
                        .font(.system(size: 10.5)).foregroundColor(AppColor.text2).lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppColor.brandSoft)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(AppColor.border, lineWidth: 1))
                .padding(.top, 12)
                // 官方原始页面入口
                Button(action: openOfficialPage) {
                    HStack(spacing: 0) {
                        Text("查看领克官方原始页面").font(.system(size: 12, weight: .heavy)).foregroundColor(AppColor.brand)
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundColor(AppColor.hint)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
                    .background(AppColor.card)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(AppColor.border.opacity(0.8), lineWidth: 1))
                }
                .buttonStyle(PlainButtonStyle())
                .padding(.top, 9)
                Text("冰霜随行 · 保养手册").font(.system(size: 9)).foregroundColor(AppColor.sub)
                    .frame(maxWidth: .infinity).padding(.top, 16)
            }
            .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 28)
        }
    }
}

// MARK: - 下次更换提醒卡

private struct ManualReminderCard: View {
    let reminders: [(ManualItem, ManualEstimate)]
    let loading: Bool
    let error: String
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous).fill(AppColor.brand)
                    Image(systemName: "calendar").font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                }
                .frame(width: 20, height: 20)
                Text("下次更换提醒").font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.ink)
                Spacer(minLength: 4)
                Text("按保养履历估算 · 最近 3 项").font(.system(size: 9)).foregroundColor(AppColor.sub)
            }
            .padding(.bottom, 4)
            if loading {
                HStack(spacing: 7) {
                    ProgressView().progressViewStyle(CircularProgressViewStyle(tint: AppColor.brand)).scaleEffect(0.75)
                    Text("正在读取保养履历并估算下次更换时间…").font(.system(size: 10)).foregroundColor(AppColor.text2)
                }
                .padding(.vertical, 4)
                ManualReminderSkeletonRow()
                ManualReminderSkeletonRow()
            } else if !error.isEmpty {
                HStack(spacing: 8) {
                    Text("保养履历读取失败，暂无法估算下次更换时间").font(.system(size: 10)).foregroundColor(AppColor.orange)
                    Spacer(minLength: 4)
                    SoftButton(title: "重试", action: onRetry, bg: AppColor.brandSoft, fg: AppColor.brand, height: 28)
                        .frame(width: 64)
                }
                .padding(.top, 2)
            } else if reminders.isEmpty {
                Text("保养履历中的项目暂不足以估算下次更换时间").font(.system(size: 10)).foregroundColor(AppColor.sub)
                    .padding(.vertical, 4)
            } else {
                ForEach(0..<reminders.count, id: \.self) { idx in
                    if idx > 0 {
                        Rectangle().fill(AppColor.line).frame(height: 1).padding(.vertical, 6)
                    }
                    ManualReminderRow(item: reminders[idx].0, est: reminders[idx].1)
                }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(LinearGradient(colors: [AppColor.card, AppColor.brandSoft.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppColor.brand.opacity(0.22), lineWidth: 1))
        )
        .padding(.top, 10)
    }
}

private struct ManualReminderSkeletonRow: View {
    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 6) {
                ManualSkeletonBar(widthRatio: 0.52, height: 10)
                ManualSkeletonBar(widthRatio: 0.78, height: 8)
            }
            Spacer(minLength: 0)
            ManualSkeletonBar(width: 44, height: 18, radius: 9)
        }
        .padding(.vertical, 5)
    }
}

/// 提醒行：项目名 + 预计日期 / 相对时间 / 里程说明 + 状态标签（阈值与安卓一致：≤30 天即将到期，<0 已超期）
private struct ManualReminderRow: View {
    let item: ManualItem
    let est: ManualEstimate

    var body: some View {
        let days = est.daysLeft ?? 0
        let overdue = est.nextDate != nil && days < 0
        let soon = !overdue && est.nextDate != nil && days <= 30
        let pillText = overdue ? "已超期" : (soon ? "即将到期" : "近期")
        let pillBg: Color = overdue ? AppColor.redBg : (soon ? AppColor.orangeBg : AppColor.brandSoft)
        let pillFg: Color = overdue ? AppColor.redInk : (soon ? AppColor.orange : AppColor.brand)
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name).font(.system(size: 11.5, weight: .bold)).foregroundColor(AppColor.ink).lineLimit(1)
                if let due = est.nextDate {
                    (Text("预计 \(manualDateString(due))").fontWeight(.heavy).foregroundColor(AppColor.ink)
                     + Text(" · \(manualRelativeDays(manualToday(), due))").foregroundColor(AppColor.sub)
                     + manualKmNoteText(est))
                        .font(.system(size: 9.5)).foregroundColor(AppColor.sub)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 4)
            Text(pillText).font(.system(size: 8.5, weight: .heavy)).foregroundColor(pillFg)
                .padding(.horizontal, 7).padding(.vertical, 3)
                .background(pillBg).clipShape(Capsule())
        }
    }

    /// 里程说明：里程先到时显示距到期里程；时间先到时显示「时间先到」（与安卓一致）
    private func manualKmNoteText(_ est: ManualEstimate) -> Text {
        var t = Text("")
        if est.basis == "mileage", let dueKm = est.dueKm, let kmRem = est.kmRemaining {
            let note = kmRem < 0 ? "已超过 \(formatCount(-kmRem)) km" : "距 \(formatCount(dueKm)) km 还差约 \(formatCount(kmRem)) km"
            t = t + Text(" · \(note)")
        } else if est.basis == "time" {
            t = t + Text(" · 时间先到")
        }
        return t
    }
}

// MARK: - 排序切换 / 周期标签

private struct ManualSortTab: View {
    let text: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text).font(.system(size: 10.5, weight: .heavy))
                .foregroundColor(selected ? .white : AppColor.text2)
                .frame(maxWidth: .infinity).frame(height: 34)
                .background(selected ? AppColor.brand : AppColor.card)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(selected ? AppColor.brand : AppColor.border, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
    }
}

private struct ManualChipView: View {
    let text: String
    let color: Color
    let bg: Color

    var body: some View {
        Text(text).font(.system(size: 9, weight: .heavy)).foregroundColor(color)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(bg).clipShape(Capsule())
    }
}

// MARK: - 保养项目卡片

private struct ManualItemCard: View {
    let item: ManualItem
    let estimate: ManualEstimate?
    let loading: Bool
    let error: String

    var body: some View {
        let due = estimate?.nextDate
        let daysLeft = estimate?.daysLeft
        let dueKm = estimate?.dueKm
        let kmRemaining = estimate?.kmRemaining
        let overdue = due != nil && daysLeft != nil && daysLeft! < 0
        let soon = !overdue && due != nil && daysLeft != nil && daysLeft! <= 30
        let kmSoon = kmRemaining != nil && kmRemaining! <= 1000 && kmRemaining! >= 0
        let highlight = !loading && error.isEmpty && (soon || overdue || kmSoon)
        // 天数标签颜色：跟随主题令牌（安卓深色用 Orange / 浅色用 0xFF855008，iOS 用 AppColor 自适应）
        let dayColor = AppColor.orange
        let dayBg = AppColor.orangeBg
        // 已超期 → 红底红边；临近到期（≤30 天 / 剩余里程 ≤1000km）→ 橙色高亮；其余常规卡片
        let bgColor: Color = overdue ? AppColor.redBg
            : (highlight ? (AppTheme.isDark ? Color(hex: 0x2B2115) : Color(hex: 0xFFFBF3)) : AppColor.card)
        let borderColor: Color = overdue ? AppColor.red.opacity(0.45)
            : (highlight ? AppColor.orange.opacity(0.50) : AppColor.border)

        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(AppColor.brandSoft)
                Text(manualIconText(item.name)).font(.system(size: 13, weight: .heavy)).foregroundColor(AppColor.brand)
            }
            .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name).font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if item.km != nil || item.days != nil {
                    HStack(spacing: 5) {
                        if let km = item.km { ManualChipView(text: "\(formatCount(km)) km", color: AppColor.brand, bg: AppColor.brandSoft) }
                        if let days = item.days { ManualChipView(text: "\(formatCount(days)) 天", color: dayColor, bg: dayBg) }
                    }
                }
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 2) {
                Text("下次更换").font(.system(size: 8.5)).foregroundColor(AppColor.sub)
                if loading {
                    ManualSkeletonBar(width: 72, height: 12)
                    ManualSkeletonBar(width: 48, height: 8)
                } else if !error.isEmpty {
                    Text("暂无法估算").font(.system(size: 10.5, weight: .heavy)).foregroundColor(AppColor.sub)
                    Text("履历读取失败").font(.system(size: 8.5)).foregroundColor(AppColor.sub)
                        .multilineTextAlignment(.trailing).lineLimit(2)
                } else if let due = due {
                    let dtColor = overdue ? AppColor.redInk : ((soon || kmSoon) ? dayColor : AppColor.ink)
                    Text(manualDateString(due)).font(.system(size: 12.5, weight: .heavy)).foregroundColor(dtColor).lineLimit(1)
                    let rel = manualRelativeDays(manualToday(), due)
                    let suffix = overdue ? " · 已超期" : ((soon || kmSoon) ? " · 即将到期" : "")
                    Text(rel + suffix).font(.system(size: 8.5)).foregroundColor(overdue ? AppColor.redInk : AppColor.sub)
                        .multilineTextAlignment(.trailing).lineLimit(2)
                } else if let dueKm = dueKm {
                    Text("约 \(formatCount(dueKm)) km").font(.system(size: 10.5, weight: .heavy)).foregroundColor(AppColor.sub).lineLimit(1)
                    Text("缺少日均里程，暂无法估算日期").font(.system(size: 8.5)).foregroundColor(AppColor.sub)
                        .multilineTextAlignment(.trailing).lineLimit(2)
                } else {
                    Text("暂无记录").font(.system(size: 10.5, weight: .heavy)).foregroundColor(AppColor.sub)
                    Text("履历未找到该项目").font(.system(size: 8.5)).foregroundColor(AppColor.sub).lineLimit(2)
                }
            }
            .frame(width: 110)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(bgColor)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(borderColor, lineWidth: 1))
        .padding(.top, 8)
    }
}

// MARK: - 骨架 / 加载 / 失败状态

private struct ManualSkeletonBar: View {
    var widthRatio: CGFloat? = nil
    var width: CGFloat? = nil
    var height: CGFloat = 10
    var radius: CGFloat = 6

    var body: some View {
        if let w = width {
            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(AppColor.slateBg)
                .frame(width: w, height: height)
        } else {
            GeometryReader { geo in
                RoundedRectangle(cornerRadius: radius, style: .continuous).fill(AppColor.slateBg)
                    .frame(width: geo.size.width * (widthRatio ?? 1), height: height)
            }
            .frame(height: height)
        }
    }
}

/// 加载中：原生骨架 + 「正在读取领克官方保养标准…」（与安卓 ManualLoadingContent 一致）
private struct ManualLoadingContent: View {
    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                AppCard(padding: 14, radius: 22) {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 11) {
                            ManualSkeletonBar(width: 42, height: 42, radius: 14)
                            VStack(alignment: .leading, spacing: 8) {
                                ManualSkeletonBar(widthRatio: 0.58, height: 14)
                                ManualSkeletonBar(widthRatio: 0.78, height: 10)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.bottom, 12)
                        Rectangle().fill(AppColor.line).frame(height: 1)
                        HStack(spacing: 8) {
                            ManualSkeletonBar(width: 92, height: 12)
                            Spacer(minLength: 0)
                            ManualSkeletonBar(width: 74, height: 12)
                        }
                        .padding(.top, 10)
                    }
                }
                HStack(spacing: 8) {
                    ProgressView().progressViewStyle(CircularProgressViewStyle(tint: AppColor.brand)).scaleEffect(0.8)
                    Text("正在读取领克官方保养标准…").font(.system(size: 11)).foregroundColor(AppColor.sub)
                }
                .padding(.horizontal, 13).padding(.vertical, 11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppColor.card)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(AppColor.border, lineWidth: 1))
                .padding(.top, 11)
                ForEach(0..<5) { i in
                    AppCard(padding: 12, radius: 18) {
                        HStack(spacing: 12) {
                            ManualSkeletonBar(width: 36, height: 36, radius: 12)
                            VStack(alignment: .leading, spacing: 9) {
                                ManualSkeletonBar(widthRatio: i % 2 == 0 ? 0.5 : 0.64, height: 13)
                                ManualSkeletonBar(widthRatio: 0.42, height: 10)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    .padding(.top, 9)
                }
            }
            .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 28)
        }
    }
}

/// 读取失败：「暂时读取不到保养标准」+「重新读取」与「打开领克官方原始页面」两个按钮（与安卓同款）
private struct ManualErrorContent: View {
    let message: String
    let onRetry: () -> Void
    let onOpenOfficial: () -> Void

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                AppCard(padding: 20, radius: 22) {
                    VStack(spacing: 0) {
                        ZStack {
                            Circle().fill(AppColor.orangeBg)
                            Text("!").font(.system(size: 24, weight: .heavy)).foregroundColor(AppColor.orange)
                        }
                        .frame(width: 58, height: 58)
                        Text("暂时读取不到保养标准").font(.system(size: 17, weight: .heavy)).foregroundColor(AppColor.ink)
                            .padding(.top, 12)
                        if !message.trimmingCharacters(in: .whitespaces).isEmpty {
                            Text(message).font(.system(size: 11, weight: .bold)).foregroundColor(AppColor.orange)
                                .multilineTextAlignment(.center).padding(.top, 6)
                        }
                        Text("可能是网络不稳定或领克官方页面暂时不可用。可以点击下方按钮重试，或直接打开领克官方原始页面查看。")
                            .font(.system(size: 11)).foregroundColor(AppColor.sub).lineSpacing(5)
                            .multilineTextAlignment(.center).padding(.top, 5)
                        PrimaryButton(title: "重新读取", action: onRetry).padding(.top, 16)
                        SoftButton(title: "打开领克官方原始页面", action: onOpenOfficial, bg: AppColor.brandSoft, fg: AppColor.brand, height: 46)
                            .padding(.top, 9)
                    }
                    .frame(maxWidth: .infinity)
                }
                HStack(alignment: .top, spacing: 7) {
                    Text("ⓘ").font(.system(size: 12)).foregroundColor(AppColor.brand)
                    Text("保养标准按本车 VIN 从领克官方保养标准页面读取，读取失败不会影响车辆其他功能。")
                        .font(.system(size: 10)).foregroundColor(AppColor.text2).lineSpacing(4)
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppColor.brandSoft)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(AppColor.border, lineWidth: 1))
                .padding(.top, 16)
            }
            .padding(.horizontal, 16).padding(.top, 6).padding(.bottom, 28)
        }
    }
}