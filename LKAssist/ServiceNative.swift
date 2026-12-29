import SwiftUI
import CryptoKit

enum NativeServiceRoute: String, Identifiable {
    case booking, progress, appointments, mall
    var id: String { rawValue }
}

// MARK: - 领克售后 H5 接口的原生访问层

enum NativeServiceError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let m): return m }
    }
}

enum H5ServiceApi {
    private static let apiHost = "https://app-services.lynkco.com.cn"
    private static let dmallHost = "https://api-dmall.lynkco.com"
    private static let appCode = "3fa3314998bd4195a9fe2df3e85e6a12"
    private static let authAppId = "AppId=59701c08ed454a43a9b"
    private static let signSecret = "d91dd024e5be4a0097b4df9ae1acaeaf"

    private static func md5(_ s: String) -> String {
        Insecure.MD5.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private static func percent(_ s: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-_.~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    private static func sortedJSONString(_ obj: Any) -> String {
        if let data = try? JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys, .withoutEscapingSlashes]),
           let s = String(data: data, encoding: .utf8) { return s }
        return "{}"
    }

    private static func nowShanghai() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return f.string(from: Date())
    }

    private static func makeSign(method: String, headers: [String: String], params: [String: String], body: [String: Any]?) -> String {
        var c: [String: String] = [:]
        if method == "POST" || method == "PUT" {
            if let b = body, !b.isEmpty {
                let json = sortedJSONString(b)
                c["x-validate-body"] = Data(json.utf8).base64EncodedString()
            }
        } else {
            for (k, v) in params { c[k] = v }
        }
        let excluded: Set<String> = ["x-validate-sign", "x-validate-passtoken", "x-validate-nonce", "x-validate-signprobe"]
        for (k, v) in headers where k.contains("x-validate") && !excluded.contains(k) {
            c[k] = v
        }
        var joined = c.keys.sorted().map { "\(percent($0))=\(percent(c[$0] ?? ""))" }.joined(separator: "&")
        joined += signSecret
        joined = joined.replacingOccurrences(of: "!", with: "%21")
            .replacingOccurrences(of: "'", with: "%27")
            .replacingOccurrences(of: "(", with: "%28")
            .replacingOccurrences(of: ")", with: "%29")
            .replacingOccurrences(of: "*", with: "%2A")
            .replacingOccurrences(of: "%20", with: "+")
        return md5(joined)
    }

    private static func call(method: String, path: String, params: [String: String] = [:], body: [String: Any]? = nil, host: String = apiHost, signed: Bool = true) async throws -> [String: Any] {
        let token = Store.centerToken
        if token.isEmpty { throw NativeServiceError.message("登录状态已失效，请重新登录") }
        var headers: [String: String] = [
            "content-type": "application/json",
            "Accept": "application/json",
            "User-Agent": "Mozilla/5.0",
            "token": token,
            "Authorization": "APPCODE \(appCode)",
            "Authentication": authAppId,
            "X-Ca-Nonce": UUID().uuidString,
            "acl-app": "BUYER"
        ]
        if signed {
            headers["xSigHh"] = "1"
            headers["xPatternSize"] = "0"
            headers["x-unify-flag"] = "false"
            headers["deviceCode"] = "web"
            headers["version"] = "1.0.0"
            headers["deviceType"] = "WEB"
            headers["Cache-Control"] = "no-cache"
            headers["x-validate-token"] = token
            headers["x-validate-platform"] = "LYNKCO_C_H5"
            headers["x-validate-appid"] = "lynkco_app"
            headers["x-validate-signtype"] = "MD5"
            headers["x-validate-date"] = nowShanghai()
            headers["x-validate-nonce"] = UUID().uuidString.replacingOccurrences(of: "-", with: "")
            let signBody: [String: Any]? = body
            headers["x-validate-sign"] = makeSign(method: method, headers: headers, params: params, body: signBody)
        }
        var comps = URLComponents(string: host + path)
        if !params.isEmpty {
            comps?.queryItems = params.keys.sorted().map { URLQueryItem(name: $0, value: params[$0]) }
        }
        guard let url = comps?.url else { throw NativeServiceError.message("请求地址错误") }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 20
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        if method == "POST" {
            let payload = body ?? [:]
            req.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys, .withoutEscapingSlashes])
        }
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if !(200...299).contains(code) { throw NativeServiceError.message("服务暂时不可用（HTTP \(code)）") }
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NativeServiceError.message("返回数据格式错误")
        }
        let codeStr = "\(obj["code"] ?? "")"
        let ok = (obj["success"] as? Bool ?? false) || codeStr == "success" || codeStr == "200" || codeStr == "0"
        if !ok {
            let msg = (obj["message"] as? String) ?? (obj["msg"] as? String) ?? "请求失败"
            throw NativeServiceError.message(msg.isEmpty ? "请求失败" : msg)
        }
        return obj
    }

    static func appointments(page: Int = 1, pageSize: Int = 30) async throws -> [[String: Any]] {
        let j = try await call(method: "GET", path: "/app/entrance/queryMakeAnAppointment", params: ["pageNum": "\(page)", "pageSize": "\(pageSize)"])
        let data = j["data"] as? [String: Any] ?? [:]
        return data["list"] as? [[String: Any]] ?? []
    }

    static func cancelAppointment(code: String, id: String) async throws -> [String: Any] {
        try await call(method: "POST", path: "/app/svc/appointment/invalidForApp/post/v1", body: ["appointmentCode": code, "appointmentId": id])
    }

    static func defaultDealer(vin: String) async throws -> [String: Any] {
        let j = try await call(method: "GET", path: "/app/appointment/queryDefaultDealer", params: ["vinCode": vin])
        return j["data"] as? [String: Any] ?? [:]
    }

    static func systemOrders() async throws -> [[String: Any]] {
        let j = try await call(method: "GET", path: "/app/schedule/querySystemOrderInfoList")
        return j["data"] as? [[String: Any]] ?? []
    }

    static func maintainProgress(systemOrder: String) async throws -> [[String: Any]] {
        let j = try await call(method: "GET", path: "/app/schedule/queryMaintainProgressList", params: ["systemOrder": systemOrder])
        return j["data"] as? [[String: Any]] ?? []
    }

    static func mallProducts(keyword: String, page: Int, pageSize: Int = 20) async throws -> (items: [[String: Any]], total: Int) {
        let params = ["couponCode": "", "shopId": "1100000001", "keyword": keyword, "pageNo": "\(page)", "pageSize": "\(pageSize)", "sort": "60"]
        let j = try await call(method: "GET", path: "/portal/api/item/mall/search", params: params, host: dmallHost, signed: false)
        let data = j["data"] as? [String: Any] ?? [:]
        let entities = data["entities"] as? [String: Any] ?? data
        let arr = entities["data"] as? [[String: Any]] ?? entities["list"] as? [[String: Any]] ?? []
        let total = (entities["total"] as? Int) ?? Int("\(entities["total"] ?? "")") ?? arr.count
        return (arr, total == 0 ? arr.count : total)
    }

    static func submitAppointment(request: [String: Any]) async throws -> [String: Any] {
        let shopId = "1100000001"
        let render = try await call(method: "POST", path: "/aftersaleMall/api/multipleOrder/render", body: ["shopId": shopId, "appointmentRequest": request])
        let result = render["result"] as? [String: Any] ?? render["data"] as? [String: Any] ?? [:]
        var confirm: [String: Any] = [
            "shopId": shopId,
            "bizType": 1,
            "appointmentRequest": request,
            "couponList": result["couponList"] as? [Any] ?? []
        ]
        if let pre = result["preOrderId"], !(pre is NSNull) { confirm["preOrderId"] = pre }
        return try await call(method: "POST", path: "/aftersaleMall/api/multipleOrder/createOrUpdate", body: confirm)
    }
}

// MARK: - 共用 UI

private struct NativeServiceHeader: View {
    let title: String
    let subtitle: String
    let onBack: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            Button(action: onBack) {
                Image(systemName: "chevron.left").font(.system(size: 17, weight: .bold)).foregroundColor(AppColor.ink)
                    .frame(width: 38, height: 38).background(AppColor.card).clipShape(Circle())
                    .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 21, weight: .heavy)).foregroundColor(AppColor.ink)
                Text(subtitle).font(.system(size: 10.5)).foregroundColor(AppColor.sub)
            }
            Spacer()
        }
        .padding(.horizontal, 16).padding(.top, 10).padding(.bottom, 8)
    }
}

private func nativeTimeText(_ raw: Any?) -> String {
    var ms: Double = 0
    if let n = raw as? NSNumber { ms = n.doubleValue }
    else if let s = raw as? String, let d = Double(s) { ms = d }
    if ms > 0 {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return f.string(from: Date(timeIntervalSince1970: ms / 1000))
    }
    if let s = raw as? String, !s.isEmpty { return s }
    return "时间待确认"
}

// MARK: - 预约记录

private struct NativeAppt: Identifiable {
    let id = UUID()
    let code: String
    let apptId: String
    let status: Int
    let serviceType: String
    let dealer: String
    let address: String
    let timeText: String
    let plate: String
    let vehicleStyle: String
    var statusText: String {
        switch status {
        case 1: return "已预约 · 待领克中心确认"
        case 2: return "已到店"
        case 3: return "已取消"
        case 4: return "取消中"
        case 5: return "已失效"
        case 6: return "已确认"
        default: return "状态 \(status)"
        }
    }
    var canCancel: Bool { status == 1 || status == 6 }
    var statusColor: Color {
        switch status { case 1, 6: return AppColor.greenInk; case 2: return AppColor.blue; case 4: return AppColor.orange; default: return AppColor.sub }
    }
    var statusBg: Color {
        switch status { case 1, 6: return AppColor.greenBg; case 2: return AppColor.blueBg; case 4: return AppColor.orangeBg; default: return AppColor.slateBg }
    }
}

private func parseNativeAppt(_ o: [String: Any]) -> NativeAppt {
    NativeAppt(
        code: (o["appointmentCode"] as? String) ?? "",
        apptId: "\(o["appointmentId"] ?? "")",
        status: Int("\(o["status"] ?? "0")") ?? 0,
        serviceType: ((o["serviceTypeText"] as? String) ?? "").isEmpty ? "售后预约" : ((o["serviceTypeText"] as? String) ?? ""),
        dealer: (o["dealerName"] as? String) ?? "",
        address: (o["address"] as? String) ?? "",
        timeText: nativeTimeText(o["appointmentAt"]),
        plate: (o["plate"] as? String) ?? "",
        vehicleStyle: (o["vehicleStyle"] as? String) ?? ""
    )
}

struct NativeAppointmentListView: View {
    @Environment(\.presentationMode) var presentationMode
    var onDismiss: (() -> Void)? = nil
    @State private var items: [NativeAppt] = []
    @State private var loading = true
    @State private var errorText = ""
    @State private var canceling: String? = nil

    private func load() async {
        loading = true; errorText = ""
        do {
            let arr = try await H5ServiceApi.appointments()
            items = arr.map(parseNativeAppt)
        } catch {
            errorText = error.localizedDescription
        }
        loading = false
    }

    private func cancel(_ a: NativeAppt) async {
        canceling = a.code
        defer { canceling = nil }
        do {
            _ = try await H5ServiceApi.cancelAppointment(code: a.code, id: a.apptId)
            await load()
        } catch {
            errorText = error.localizedDescription
        }
    }

    var body: some View {
        ZStack {
            AppColor.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                NativeServiceHeader(title: "预约记录", subtitle: "原生页面 · 领克售后预约接口") {
                    onDismiss?(); presentationMode.wrappedValue.dismiss()
                }
                if loading && items.isEmpty {
                    Spacer(); ProgressView("正在读取预约记录…"); Spacer()
                } else if !errorText.isEmpty && items.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        Text(errorText).font(.system(size: 12.5)).foregroundColor(AppColor.orange).multilineTextAlignment(.center)
                        SoftButton(title: "重新读取", action: { Task { await load() } }, height: 38).frame(width: 120)
                    }.padding(20)
                    Spacer()
                } else if items.isEmpty {
                    Spacer(); Text("暂无售后预约记录").font(.system(size: 12.5)).foregroundColor(AppColor.sub); Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            HStack {
                                Text("共 \(items.count) 条预约").font(.system(size: 11)).foregroundColor(AppColor.sub)
                                Spacer()
                                SoftButton(title: loading ? "刷新中…" : "刷新", action: { Task { await load() } }, bg: AppColor.bg, fg: AppColor.text2, height: 30, disabled: loading).frame(width: 68)
                            }
                            if !errorText.isEmpty { Text(errorText).font(.system(size: 11)).foregroundColor(AppColor.orange) }
                            ForEach(items) { a in
                                AppCard(padding: 13, radius: 18) {
                                    VStack(alignment: .leading, spacing: 8) {
                                        HStack(spacing: 9) {
                                            IconTile(systemName: "calendar", tint: AppColor.blue, bg: AppColor.blueBg, size: 38)
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(a.serviceType).font(.system(size: 14, weight: .heavy)).foregroundColor(AppColor.ink)
                                                Text(a.timeText).font(.system(size: 12, weight: .semibold)).foregroundColor(AppColor.text2)
                                            }
                                            Spacer()
                                            PillText(text: a.statusText, color: a.statusColor, bg: a.statusBg)
                                        }
                                        Divider()
                                        Text(a.dealer.isEmpty ? "服务门店待确认" : a.dealer).font(.system(size: 12, weight: .semibold)).foregroundColor(AppColor.text2).lineLimit(1)
                                        if !a.address.isEmpty { Text(a.address).font(.system(size: 10.5)).foregroundColor(AppColor.sub).lineLimit(2) }
                                        HStack {
                                            Text([a.plate, a.vehicleStyle].filter { !$0.isEmpty }.joined(separator: " · ")).font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                                            Spacer()
                                            if !a.code.isEmpty { Text("预约号 \(String(a.code.suffix(8)))").font(.system(size: 9.5)).foregroundColor(AppColor.sub) }
                                        }
                                        if a.canCancel {
                                            SoftButton(title: canceling == a.code ? "正在取消…" : "取消预约", action: { if canceling == nil { Task { await cancel(a) } } }, bg: AppColor.redBg, fg: AppColor.redInk, height: 34, disabled: canceling != nil)
                                                .frame(width: 110)
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16).padding(.bottom, 24)
                    }
                }
            }
        }
        .task { await load() }
    }
}

// MARK: - 保养进度

struct NativeServiceProgressView: View {
    @Environment(\.presentationMode) var presentationMode
    var onDismiss: (() -> Void)? = nil
    @State private var orders: [[String: Any]] = []
    @State private var appts: [NativeAppt] = []
    @State private var loading = true
    @State private var errorText = ""
    @State private var expanded: String? = nil
    @State private var details: [String: [String]] = [:]

    private func load() async {
        loading = true; errorText = ""
        do {
            orders = try await H5ServiceApi.systemOrders()
            appts = try await H5ServiceApi.appointments(pageSize: 10).map(parseNativeAppt)
        } catch {
            errorText = error.localizedDescription
        }
        loading = false
    }

    private func loadDetail(_ sys: String) async {
        do {
            let arr = try await H5ServiceApi.maintainProgress(systemOrder: sys)
            var lines: [String] = []
            for o in arr {
                let title = (o["stageName"] as? String) ?? (o["name"] as? String) ?? (o["title"] as? String) ?? (o["nodeName"] as? String) ?? "进度节点"
                let status = (o["statusName"] as? String) ?? (o["statusText"] as? String) ?? ""
                let time = (o["finishTime"] as? String) ?? (o["time"] as? String) ?? (o["createTime"] as? String) ?? ""
                let desc = (o["remark"] as? String) ?? (o["description"] as? String) ?? ""
                lines.append([title, status, time, desc].filter { !$0.isEmpty }.joined(separator: " · "))
            }
            details[sys] = lines.isEmpty ? ["暂无详细进度节点"] : lines
        } catch {
            details[sys] = [error.localizedDescription]
        }
    }

    var body: some View {
        ZStack {
            AppColor.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                NativeServiceHeader(title: "保养进度", subtitle: "原生页面 · 在途工单与预约状态") {
                    onDismiss?(); presentationMode.wrappedValue.dismiss()
                }
                if loading && orders.isEmpty && appts.isEmpty {
                    Spacer(); ProgressView("正在读取保养进度…"); Spacer()
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("服务进度与预约状态").font(.system(size: 11)).foregroundColor(AppColor.sub)
                                Spacer()
                                SoftButton(title: loading ? "刷新中…" : "刷新", action: { Task { await load() } }, bg: AppColor.bg, fg: AppColor.text2, height: 30, disabled: loading).frame(width: 68)
                            }
                            if !errorText.isEmpty { Text(errorText).font(.system(size: 11)).foregroundColor(AppColor.orange) }
                            SectionTitle(title: "在途工单")
                            if orders.isEmpty {
                                AppCard(padding: 14, radius: 18) {
                                    Text("当前没有在途维修/保养工单").font(.system(size: 12)).foregroundColor(AppColor.sub)
                                }
                            } else {
                                ForEach(Array(orders.enumerated()), id: \.offset) { _, o in
                                    let sys = (o["systemOrder"] as? String) ?? (o["serviceProxyCode"] as? String) ?? ""
                                    let title = (o["serviceTypeText"] as? String) ?? (o["orderTypeName"] as? String) ?? "服务工单"
                                    let status = (o["statusName"] as? String) ?? (o["statusText"] as? String) ?? ""
                                    let dealer = (o["dealerName"] as? String) ?? ""
                                    AppCard(padding: 14, radius: 18) {
                                        VStack(alignment: .leading, spacing: 7) {
                                            HStack(spacing: 9) {
                                                IconTile(systemName: "wrench.and.screwdriver.fill", tint: AppColor.orange, bg: AppColor.orangeBg, size: 36)
                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text(title).font(.system(size: 13.5, weight: .heavy)).foregroundColor(AppColor.ink)
                                                    if !sys.isEmpty { Text("工单 \(sys)").font(.system(size: 10)).foregroundColor(AppColor.sub).lineLimit(1) }
                                                }
                                                Spacer()
                                                if !status.isEmpty { PillText(text: status, color: AppColor.blue, bg: AppColor.blueBg) }
                                            }
                                            if !dealer.isEmpty { Text("门店：\(dealer)").font(.system(size: 11)).foregroundColor(AppColor.text2) }
                                            if expanded == sys {
                                                Divider()
                                                if let lines = details[sys] {
                                                    ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                                                        Text("• \(line)").font(.system(size: 11)).foregroundColor(AppColor.text2)
                                                    }
                                                } else {
                                                    ProgressView().scaleEffect(0.7)
                                                }
                                            }
                                        }
                                        .contentShape(Rectangle())
                                        .onTapGesture {
                                            if expanded == sys { expanded = nil } else {
                                                expanded = sys
                                                if details[sys] == nil, !sys.isEmpty { Task { await loadDetail(sys) } }
                                            }
                                        }
                                    }
                                }
                            }
                            SectionTitle(title: "预约进度")
                            if appts.isEmpty {
                                AppCard(padding: 14, radius: 18) {
                                    Text("暂无预约记录，预约到店后可在这里查看进度").font(.system(size: 12)).foregroundColor(AppColor.sub)
                                }
                            } else {
                                ForEach(appts) { a in
                                    AppCard(padding: 14, radius: 18) {
                                        VStack(alignment: .leading, spacing: 6) {
                                            HStack {
                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text("\(a.serviceType) · \(a.timeText)").font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.ink)
                                                    Text(a.dealer.isEmpty ? "门店待确认" : a.dealer).font(.system(size: 11)).foregroundColor(AppColor.text2).lineLimit(1)
                                                }
                                                Spacer()
                                                PillText(text: a.statusText, color: a.statusColor, bg: a.statusBg)
                                            }
                                            Text("预约号 \(a.code.isEmpty ? "—" : a.code)").font(.system(size: 10)).foregroundColor(AppColor.sub)
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 16).padding(.bottom, 24)
                    }
                }
            }
        }
        .task { await load() }
    }
}

// MARK: - 服务商城

private struct NativeProduct: Identifiable {
    let id: String
    let name: String
    let image: String
    let advertise: String
    let price: Double
    let originalPrice: Double
}

struct NativeServiceMallView: View {
    @Environment(\.presentationMode) var presentationMode
    var onDismiss: (() -> Void)? = nil
    @State private var keyword = ""
    @State private var products: [NativeProduct] = []
    @State private var total = 0
    @State private var page = 1
    @State private var loading = true
    @State private var loadingMore = false
    @State private var errorText = ""

    private func load(reset: Bool, kw: String) async {
        if reset { loading = true; errorText = ""; page = 1; products = [] } else { loadingMore = true }
        defer { loading = false; loadingMore = false }
        do {
            let res = try await H5ServiceApi.mallProducts(keyword: kw.trimmingCharacters(in: .whitespaces), page: reset ? 1 : page + 1)
            let mapped: [NativeProduct] = res.items.map { o in
                let low = (o["lowPrice"] as? Double) ?? Double("\(o["lowPrice"] ?? 0)") ?? 0
                let high = (o["minSkuOriginalPrice"] as? Double) ?? (o["highPrice"] as? Double) ?? Double("\(o["minSkuOriginalPrice"] ?? 0)") ?? low
                return NativeProduct(
                    id: "\(o["id"] ?? UUID().uuidString)",
                    name: (o["name"] as? String) ?? (o["itemName"] as? String) ?? "商品",
                    image: (o["mainImage"] as? String) ?? (o["imageUrl"] as? String) ?? "",
                    advertise: (o["advertise"] as? String) ?? "",
                    price: low / 100.0,
                    originalPrice: high / 100.0
                )
            }
            products = reset ? mapped : products + mapped
            total = res.total
            page = reset ? 1 : page + 1
        } catch {
            errorText = error.localizedDescription
        }
    }

    var body: some View {
        ZStack {
            AppColor.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                NativeServiceHeader(title: "服务商城", subtitle: "原生页面 · 领克售后商品接口") {
                    onDismiss?(); presentationMode.wrappedValue.dismiss()
                }
                HStack(spacing: 8) {
                    TextField("搜索商品，如 保养 / 脚垫", text: $keyword)
                        .font(.system(size: 13, weight: .semibold)).padding(.horizontal, 12).frame(height: 42)
                        .background(AppColor.card).clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(AppColor.border, lineWidth: 1))
                    SoftButton(title: "搜索", action: { Task { await load(reset: true, kw: keyword) } }, height: 42, disabled: loading).frame(width: 64)
                }
                .padding(.horizontal, 16).padding(.bottom, 4)
                if loading && products.isEmpty {
                    Spacer(); ProgressView("正在读取服务商城…"); Spacer()
                } else if !errorText.isEmpty && products.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        Text(errorText).font(.system(size: 12.5)).foregroundColor(AppColor.orange).multilineTextAlignment(.center)
                        SoftButton(title: "重新读取", action: { Task { await load(reset: true, kw: keyword) } }, height: 38).frame(width: 120)
                    }.padding(20)
                    Spacer()
                } else if products.isEmpty {
                    Spacer(); Text("没有找到相关商品").font(.system(size: 12.5)).foregroundColor(AppColor.sub); Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            HStack {
                                Text("共 \(total) 件商品 · 价格来自领克售后商城").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                                Spacer()
                                SoftButton(title: loading ? "刷新中…" : "刷新", action: { Task { await load(reset: true, kw: keyword) } }, bg: AppColor.bg, fg: AppColor.text2, height: 30, disabled: loading).frame(width: 68)
                            }
                            if !errorText.isEmpty { Text(errorText).font(.system(size: 11)).foregroundColor(AppColor.orange) }
                            ForEach(products) { p in
                                AppCard(padding: 12, radius: 18) {
                                    HStack(alignment: .top, spacing: 11) {
                                        AsyncImage(url: URL(string: p.image)) { img in
                                            img.resizable().aspectRatio(contentMode: .fill)
                                        } placeholder: {
                                            ZStack { AppColor.bg; Text("商品").font(.system(size: 10)).foregroundColor(AppColor.sub) }
                                        }
                                        .frame(width: 82, height: 82).clipShape(RoundedRectangle(cornerRadius: 12))
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(p.name).font(.system(size: 13.5, weight: .heavy)).foregroundColor(AppColor.ink).lineLimit(2)
                                            if !p.advertise.isEmpty {
                                                Text(p.advertise).font(.system(size: 10.5)).foregroundColor(AppColor.sub).lineLimit(2)
                                            }
                                            Spacer(minLength: 2)
                                            HStack(spacing: 6) {
                                                Text(String(format: "¥%.2f", p.price)).font(.system(size: 16, weight: .heavy)).foregroundColor(AppColor.orange)
                                                if p.originalPrice > p.price + 0.001 {
                                                    Text(String(format: "¥%.2f", p.originalPrice)).font(.system(size: 10.5)).foregroundColor(AppColor.sub).strikethrough()
                                                }
                                            }
                                        }
                                        Spacer(minLength: 0)
                                    }
                                }
                            }
                            if products.count < total {
                                SoftButton(title: loadingMore ? "正在加载更多…" : "加载更多（已显示 \(products.count)/\(total)）", action: { if !loadingMore { Task { await load(reset: false, kw: keyword) } } }, height: 38, disabled: loadingMore)
                            }
                            Text("商品与价格来自领克售后商城接口；如需下单请以领克官方渠道为准。").font(.system(size: 10)).foregroundColor(AppColor.sub)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 16).padding(.bottom, 24)
                    }
                }
            }
        }
        .task { await load(reset: true, kw: "") }
    }
}

// MARK: - 保养预约

struct NativeBookingView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.presentationMode) var presentationMode
    var onDismiss: (() -> Void)? = nil
    var onSubmitted: (() -> Void)? = nil
    @State private var dealer: [String: Any] = [:]
    @State private var dealerLoading = true
    @State private var dealerError = ""
    @State private var serviceType = "维修保养"
    @State private var appointmentAt = ""
    @State private var problem = ""
    @State private var remark = ""
    @State private var sender = ""
    @State private var phone = ""
    @State private var submitting = false
    @State private var submitted = false
    @State private var errorText = ""

    private func loadDealer() async {
        dealerLoading = true; dealerError = ""
        do { dealer = try await H5ServiceApi.defaultDealer(vin: model.vehicle.vin) }
        catch { dealerError = error.localizedDescription }
        dealerLoading = false
    }

    private func submit() {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm"; f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        guard f.date(from: appointmentAt.trimmingCharacters(in: .whitespaces)) != nil else { errorText = "时间格式应为 yyyy-MM-dd HH:mm，例如 2027-01-05 10:00"; return }
        guard !dealer.isEmpty else { errorText = "暂未读取到默认服务门店，请稍后重试"; return }
        let phoneTrim = phone.trimmingCharacters(in: .whitespaces)
        guard phoneTrim.range(of: "^1[1-9]\\d{9}$", options: .regularExpression) != nil else { errorText = "请输入正确的 11 位手机号"; return }
        if sender.trimmingCharacters(in: .whitespaces).isEmpty { errorText = "请填写送修人姓名"; return }
        errorText = ""
        submitting = true
        let at = appointmentAt.trimmingCharacters(in: .whitespaces)
        let request: [String: Any] = [
            "payType": 0,
            "opSource": 2,
            "opSourceName": "1.0.0",
            "problemDescription": problem.trimmingCharacters(in: .whitespaces),
            "appointmentAt": at,
            "maintainStartAt": at,
            "remark": remark.trimmingCharacters(in: .whitespaces),
            "serviceType": serviceType,
            "senderInfo": ["sender": sender.trimmingCharacters(in: .whitespaces), "senderPhone": phoneTrim, "sex": "1"],
            "carInfo": ["vin": model.vehicle.vin, "carType": model.vehicle.model, "carNumber": model.vehicle.plate],
            "dealerInfo": dealer,
            "ownerInfo": NSNull()
        ]
        Task {
            do {
                _ = try await H5ServiceApi.submitAppointment(request: request)
                await MainActor.run { submitted = true }
            } catch {
                await MainActor.run { errorText = error.localizedDescription }
            }
            await MainActor.run { submitting = false }
        }
    }

    var body: some View {
        ZStack {
            AppColor.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                NativeServiceHeader(title: "保养预约", subtitle: "原生页面 · 领克售后预约接口") {
                    onDismiss?(); presentationMode.wrappedValue.dismiss()
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 11) {
                        AppCard(padding: 14, radius: 18) {
                            HStack(spacing: 9) {
                                IconTile(systemName: "car.fill", tint: AppColor.brand, bg: AppColor.brandSoft, size: 36)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(model.vehicle.plate.isEmpty ? "我的车辆" : model.vehicle.plate).font(.system(size: 13.5, weight: .heavy)).foregroundColor(AppColor.ink)
                                    Text(model.vehicle.model).font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                                }
                                Spacer()
                            }
                        }
                        AppCard(padding: 14, radius: 18) {
                            VStack(alignment: .leading, spacing: 7) {
                                Text("服务类型").font(.system(size: 11)).foregroundColor(AppColor.sub)
                                HStack(spacing: 8) {
                                    ForEach(["维修保养", "车身钣喷"], id: \.self) { t in
                                        Button { serviceType = t } label: {
                                            Text(t).font(.system(size: 12.5, weight: .bold))
                                                .foregroundColor(serviceType == t ? AppColor.brand : AppColor.text2)
                                                .frame(maxWidth: .infinity).frame(height: 38)
                                                .background(serviceType == t ? AppColor.brandSoft : AppColor.bg)
                                                .clipShape(RoundedRectangle(cornerRadius: 11))
                                                .overlay(RoundedRectangle(cornerRadius: 11).stroke(serviceType == t ? AppColor.brand : AppColor.border, lineWidth: 1))
                                        }.buttonStyle(PlainButtonStyle())
                                    }
                                }
                            }
                        }
                        AppCard(padding: 14, radius: 18) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("服务门店").font(.system(size: 11)).foregroundColor(AppColor.sub)
                                if dealerLoading {
                                    HStack(spacing: 7) { ProgressView().scaleEffect(0.7); Text("正在读取默认门店…").font(.system(size: 11.5)).foregroundColor(AppColor.sub) }
                                } else if dealer.isEmpty {
                                    Text(dealerError.isEmpty ? "暂无默认门店" : dealerError).font(.system(size: 11.5)).foregroundColor(AppColor.orange)
                                } else {
                                    Text((dealer["fullName"] as? String) ?? (dealer["dealerName"] as? String) ?? "服务门店").font(.system(size: 13.5, weight: .heavy)).foregroundColor(AppColor.ink)
                                    if let addr = dealer["address"] as? String, !addr.isEmpty { Text(addr).font(.system(size: 10.5)).foregroundColor(AppColor.sub) }
                                    let bt = dealer["businessTimeDTO"] as? [String: Any]
                                    let hours = (bt?["workTime"] as? String) ?? ""
                                    let tel = (dealer["servicePhone"] as? String) ?? ""
                                    let parts = [hours.isEmpty ? "" : "营业 \(hours)", tel.isEmpty ? "" : "电话 \(tel)"].filter { !$0.isEmpty }
                                    if !parts.isEmpty { Text(parts.joined(separator: " · ")).font(.system(size: 10.5)).foregroundColor(AppColor.sub) }
                                }
                            }
                        }
                        AppCard(padding: 14, radius: 18) {
                            VStack(alignment: .leading, spacing: 10) {
                                nativeField("预约到店时间（yyyy-MM-dd HH:mm）", text: $appointmentAt, placeholder: "例如 2027-01-05 10:00")
                                nativeField("故障 / 保养需求（选填）", text: $problem, placeholder: "例如 常规保养、检查异响")
                                nativeField("备注（选填）", text: $remark, placeholder: "例如 希望上午到店")
                                HStack(spacing: 8) {
                                    nativeField("送修人", text: $sender, placeholder: "姓名")
                                    nativeField("手机号", text: $phone, placeholder: "11 位手机号").keyboardType(.numberPad)
                                }
                            }
                        }
                        if !errorText.isEmpty { Text(errorText).font(.system(size: 11.5)).foregroundColor(AppColor.redInk) }
                        if submitted {
                            AppCard(padding: 14, radius: 18) {
                                VStack(spacing: 8) {
                                    Text("预约提交成功").font(.system(size: 15, weight: .heavy)).foregroundColor(AppColor.greenInk)
                                    Text("可在「预约记录」中查看预约状态").font(.system(size: 11.5)).foregroundColor(AppColor.sub)
                                    HStack(spacing: 8) {
                                        SoftButton(title: "查看预约记录", action: { onDismiss?(); onSubmitted?() }, bg: AppColor.blueBg, fg: AppColor.blue, height: 40).frame(width: 120)
                                        SoftButton(title: "完成", action: { onDismiss?(); presentationMode.wrappedValue.dismiss() }, bg: AppColor.bg, fg: AppColor.text2, height: 40).frame(width: 70)
                                    }
                                }.frame(maxWidth: .infinity)
                            }
                        } else {
                            PrimaryButton(title: submitting ? "正在提交预约…" : "提交预约", action: submit)
                                .disabled(submitting || dealer.isEmpty)
                            Text("提交后将生成领克售后预约，门店会与送修人手机联系确认。").font(.system(size: 10)).foregroundColor(AppColor.sub)
                        }
                    }
                    .padding(.horizontal, 16).padding(.bottom, 24)
                }
            }
        }
        .task {
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm"; f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "Asia/Shanghai")
            appointmentAt = f.string(from: Date().addingTimeInterval(86400))
            sender = model.displayName.isEmpty ? "车主" : model.displayName
            phone = model.phone
            await loadDealer()
        }
    }

    private func nativeField(_ label: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 11)).foregroundColor(AppColor.sub)
            TextField(placeholder, text: text)
                .font(.system(size: 13.5, weight: .semibold)).padding(.horizontal, 12).frame(height: 42)
                .background(AppColor.bg).clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }
}
