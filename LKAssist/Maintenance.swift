import SwiftUI

// MARK: - 维保履历数据

struct MaintenanceRecord: Identifiable {
    let proxyId: String
    let serviceProxyCode: String
    let orderType: String
    let orderTypeName: String
    let plate: String
    let vehicleStyle: String
    let mileage: Int?
    let dealerName: String
    let startAt: Double
    let finishAt: Double
    let appointment: Bool
    var manual: Bool = false
    var manualItems: [ManualMaintItem] = []
    var id: String { "\(proxyId)-\(serviceProxyCode)-\(Int(startAt))" }
}

struct ManualMaintItem: Codable, Hashable {
    var name: String
    var amount: Double
}

enum MaintenanceLocal {
    private static let key = "maint_manual_records"

    static func manualRecords() -> [MaintenanceRecord] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        var out: [MaintenanceRecord] = []
        for o in arr {
            let id = (o["id"] as? String) ?? ""
            let date = (o["date"] as? String) ?? ""
            if id.isEmpty || date.isEmpty { continue }
            let km = (o["mileage"] as? Int) ?? -1
            let note = (o["note"] as? String) ?? ""
            var items: [ManualMaintItem] = []
            if let arr = o["items"] as? [[String: Any]] {
                for it in arr {
                    let n = (it["name"] as? String) ?? ""
                    let a = (it["amount"] as? Double) ?? Double((it["amount"] as? Int) ?? 0)
                    if !n.isEmpty || a > 0 { items.append(ManualMaintItem(name: n.isEmpty ? "保养项目" : n, amount: a)) }
                }
            }
            let ms = dateMillis(date)
            out.append(MaintenanceRecord(proxyId: "manual:\(id)", serviceProxyCode: "", orderType: "M", orderTypeName: "保养", plate: "", vehicleStyle: "", mileage: km >= 0 ? km : nil, dealerName: note.isEmpty ? "手动填写" : note, startAt: ms, finishAt: ms, appointment: false, manual: true, manualItems: items))
        }
        return out
    }

    private static func readArray() -> [[String: Any]] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return [] }
        return arr
    }
    private static func writeArray(_ arr: [[String: Any]]) {
        if let data = try? JSONSerialization.data(withJSONObject: arr) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static func add(date: String, mileage: Int, note: String, items: [ManualMaintItem] = []) {
        var arr = readArray()
        let id = String(UUID().uuidString.prefix(8))
        let itemArr: [[String: Any]] = items.map { ["name": $0.name, "amount": $0.amount] }
        arr.append(["id": id, "date": date, "mileage": mileage, "note": note, "items": itemArr])
        writeArray(arr)
    }

    static func exportArray() -> [[String: Any]] { readArray() }

    static func remove(proxyId: String) {
        let id = proxyId.replacingOccurrences(of: "manual:", with: "")
        var arr = readArray()
        arr.removeAll { (($0["id"] as? String) ?? "") == id }
        writeArray(arr)
    }

    private static func dateMillis(_ date: String) -> Double {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return (f.date(from: date)?.timeIntervalSince1970 ?? 0) * 1000
    }
}

struct MaintenanceListPage {
    let items: [MaintenanceRecord]
    let total: Int
    let hasNext: Bool
    let nextPage: Int
}

struct MaintenanceItem: Identifiable {
    let name: String
    let code: String
    let price: Double
    let salePrice: Double?
    let discount: Int?
    var id: String { "\(code)-\(name)" }
}

struct MaintenancePart: Identifiable {
    let name: String
    let code: String
    let count: Double
    let price: Double
    let discountPrice: Double?
    let discount: Int?
    var id: String { "\(code)-\(name)" }
}

struct MaintenanceDetail {
    let proxyId: String
    let orderType: String
    let orderTypeName: String
    let plate: String
    let vehicleStyle: String
    let mileage: Int?
    let ownerName: String
    let dealerName: String
    let shopAddress: String
    let dealerPhone: String
    let advisorName: String
    let advisorPhone: String
    let proxyCode: String
    let systemOrder: String
    let startAt: Double
    let finishAt: Double
    let maintainTime: Double
    let statementTime: Double
    let itemCost: Double
    let partCost: Double
    let totalCost: Double
    let payable: Double
    let items: [MaintenanceItem]
    let parts: [MaintenancePart]
}

enum MaintenanceRepo {
    private static let base = "https://app-services.lynkco.com.cn"
    private static let pathList = "/app/svc/maintain/maintainHistory/post/v1"
    private static let pathDetail = "/app/svc/maintain/detail/post/v1"
    private static let appCode = "3fa3314998bd4195a9fe2df3e85e6a12"
    private static let authAppId = "AppId=59701c08ed454a43a9b"

    private static func optLong(_ o: [String: Any], _ keys: String...) -> Double {
        for k in keys {
            guard let v = o[k], !(v is NSNull) else { continue }
            let raw = "\(v)".trimmingCharacters(in: .whitespacesAndNewlines)
            if let d = Double(raw) {
                var ms = d
                if ms >= 1 && ms <= 99_999_999_999 { ms *= 1000 }
                return ms
            }
        }
        return 0
    }

    private static func optInt(_ o: [String: Any], _ keys: String...) -> Int? {
        for k in keys {
            guard let v = o[k], !(v is NSNull) else { continue }
            let raw = "\(v)".trimmingCharacters(in: .whitespacesAndNewlines)
            if let d = Double(raw) { return Int(d) }
        }
        return nil
    }

    private static func optDouble(_ o: [String: Any], _ keys: String...) -> Double {
        for k in keys {
            guard let v = o[k], !(v is NSNull) else { continue }
            let raw = "\(v)".trimmingCharacters(in: .whitespacesAndNewlines)
            if let d = Double(raw) { return d }
        }
        return 0
    }

    private static func str(_ o: [String: Any], _ keys: String...) -> String {
        for k in keys {
            if let v = o[k], !(v is NSNull) {
                let s = "\(v)".trimmingCharacters(in: .whitespacesAndNewlines)
                if !s.isEmpty && s != "<null>" { return s }
            }
        }
        return ""
    }

    private static func typeName(_ orderType: String, provided: String) -> String {
        if !provided.isEmpty {
            let parts = provided.replacingOccurrences(of: "，", with: "/").replacingOccurrences(of: ",", with: "/")
                .split(separator: "/").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            let uniq = (NSOrderedSet(array: parts).array as? [String]) ?? parts
            if !uniq.isEmpty { return uniq.joined(separator: "/") }
        }
        let parts = orderType.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).uppercased() }.filter { !$0.isEmpty }
        var names: [String] = []
        for p in parts {
            switch p {
            case "M": names.append("保养")
            case "R": names.append("维修")
            case "BP": names.append("钣喷")
            case "W": names.append("保修")
            case "AB": names.append("精品加装")
            default: names.append(p)
            }
        }
        let uniq = (NSOrderedSet(array: names).array as? [String]) ?? names
        return uniq.isEmpty ? "维保" : uniq.joined(separator: "/")
    }

    private static func post(_ path: String, body: [String: Any]) async throws -> [String: Any] {
        let token = Store.centerToken
        if token.isEmpty { throw LynkError.message("登录状态已失效，请重新登录") }
        guard let url = URL(string: base + path) else { throw LynkError.message("接口地址错误") }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 20
        req.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue(token, forHTTPHeaderField: "token")
        req.setValue("APPCODE \(appCode)", forHTTPHeaderField: "Authorization")
        req.setValue(authAppId, forHTTPHeaderField: "Authentication")
        req.setValue(UUID().uuidString, forHTTPHeaderField: "X-Ca-Nonce")
        req.setValue("BUYER", forHTTPHeaderField: "acl-app")
        req.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        req.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if !(200...299).contains(code) { throw LynkError.message("HTTP \(code)") }
        guard let j = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw LynkError.message("数据解析失败")
        }
        let status = "\(j["code"] ?? "")"
        if status != "success" && status != "0" && status != "200" {
            let msg = str(j, "message", "msg")
            throw LynkError.message(msg.isEmpty ? "请求失败" : msg)
        }
        return j
    }

    /** 读取官方保养履历中最近一次已完成的保养（日期 yyyy-MM-dd, 里程 km 无则 -1）。 */
    static func latestCompleted() async throws -> (String, Int)? {
        var all: [MaintenanceRecord] = []
        var page = 1
        var hasNext = true
        var guardCount = 0
        while hasNext && guardCount < 5 {
            let res = try await fetchList(page: page, pageSize: 50)
            all.append(contentsOf: res.items)
            hasNext = res.hasNext
            page = max(res.nextPage, page + 1)
            guardCount += 1
        }
        let now = Date().timeIntervalSince1970 * 1000
        let candidates = all.compactMap { r -> (MaintenanceRecord, Double)? in
            if r.appointment { return nil }
            let isMaint = r.orderTypeName.contains("保养") || r.orderType.split(separator: ",").contains { $0.trimmingCharacters(in: .whitespaces).uppercased() == "M" }
            if !isMaint { return nil }
            let t = r.finishAt > 0 ? r.finishAt : r.startAt
            if t <= 0 || t > now + 86_400_000 { return nil }
            return (r, t)
        }
        guard let latest = candidates.max(by: { $0.1 < $1.1 })?.0 else { return nil }
        let ts = latest.finishAt > 0 ? latest.finishAt : latest.startAt
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return (f.string(from: Date(timeIntervalSince1970: ts / 1000)), latest.mileage ?? -1)
    }

    static func fetchList(page: Int, pageSize: Int = 10) async throws -> MaintenanceListPage {
        let j = try await post(pathList, body: ["orderBy": "rand()", "page": page, "pageSize": pageSize])
        guard let data = j["data"] as? [String: Any] else { return MaintenanceListPage(items: [], total: 0, hasNext: false, nextPage: page) }
        let pageInfo = (data["pageInfo"] as? [String: Any]) ?? data
        let arr = (pageInfo["list"] as? [[String: Any]]) ?? []
        var out: [MaintenanceRecord] = []
        for o in arr {
            let type = str(o, "orderType")
            out.append(MaintenanceRecord(
                proxyId: str(o, "serviceProxyId"),
                serviceProxyCode: str(o, "serviceProxyCode"),
                orderType: type,
                orderTypeName: typeName(type, provided: str(o, "orderTypeName")),
                plate: str(o, "plate"),
                vehicleStyle: str(o, "vehicleStyle"),
                mileage: optInt(o, "Mileage", "mileage"),
                dealerName: str(o, "dealerName"),
                startAt: optLong(o, "arrivalOn", "startAt", "appointmentAt"),
                finishAt: optLong(o, "actualDeliveryTime", "finishAt"),
                appointment: (optInt(o, "customerOrderType") ?? 2) == 1
            ))
        }
        let hasNext = (pageInfo["hasNextPage"] as? Bool) ?? false
        var nextPage = (pageInfo["nextPage"] as? Int) ?? (page + 1)
        if nextPage <= 0 { nextPage = page + 1 }
        let total = (pageInfo["total"] as? Int) ?? out.count
        return MaintenanceListPage(items: out, total: total, hasNext: hasNext, nextPage: nextPage)
    }

    static func fetchDetail(proxyId: String) async throws -> MaintenanceDetail {
        let j = try await post(pathDetail, body: ["proxyId": proxyId])
        guard let d = j["data"] as? [String: Any] else { throw LynkError.message("未获取到维保详情") }
        let type = str(d, "orderType")
        var items: [MaintenanceItem] = []
        if let arr = d["item"] as? [[String: Any]] {
            for o in arr {
                let sale = optDouble(o, "maintainSalePrice")
                items.append(MaintenanceItem(
                    name: str(o, "maintainItemName", "itemName"),
                    code: str(o, "maintainItemCode"),
                    price: optDouble(o, "price"),
                    salePrice: sale > 0 ? sale : nil,
                    discount: optInt(o, "discount")
                ))
            }
        }
        var parts: [MaintenancePart] = []
        if let arr = d["part"] as? [[String: Any]] {
            for o in arr {
                let count = optDouble(o, "needCount")
                let dp = optDouble(o, "maintainDiscountPrice")
                parts.append(MaintenancePart(
                    name: str(o, "spName", "partName"),
                    code: str(o, "spCode"),
                    count: count > 0 ? count : 1,
                    price: optDouble(o, "price"),
                    discountPrice: dp > 0 ? dp : nil,
                    discount: optInt(o, "discount")
                ))
            }
        }
        return MaintenanceDetail(
            proxyId: str(d, "proxyId").isEmpty ? proxyId : str(d, "proxyId"),
            orderType: type,
            orderTypeName: typeName(type, provided: ""),
            plate: str(d, "plate"),
            vehicleStyle: str(d, "vehicleStyle"),
            mileage: optInt(d, "Mileage", "mileage"),
            ownerName: str(d, "Sender", "ownerName"),
            dealerName: str(d, "maintainDealerName", "dealerName"),
            shopAddress: str(d, "shopAddress"),
            dealerPhone: str(d, "dealerServicePhone"),
            advisorName: str(d, "serviceAdvisorName"),
            advisorPhone: str(d, "serviceAdvisorPhone", "serviceAdvisorTel"),
            proxyCode: str(d, "serviceProxyCode"),
            systemOrder: str(d, "systemOrder"),
            startAt: optLong(d, "ArrivalOn", "startAt"),
            finishAt: optLong(d, "maintainFinishTime", "StatementTime"),
            maintainTime: optLong(d, "maintainTime"),
            statementTime: optLong(d, "StatementTime"),
            itemCost: optDouble(d, "itemTotalCost"),
            partCost: optDouble(d, "partTotalCost"),
            totalCost: optDouble(d, "allTotalCost"),
            payable: optDouble(d, "payableAmount"),
            items: items,
            parts: parts
        )
    }
}

private func maintTime(_ ms: Double, pattern: String = "yyyy-MM-dd HH:mm") -> String {
    if ms <= 0 { return "—" }
    let f = DateFormatter()
    f.locale = Locale(identifier: "zh_CN")
    f.timeZone = TimeZone(identifier: "Asia/Shanghai")
    f.dateFormat = pattern
    return f.string(from: Date(timeIntervalSince1970: ms / 1000))
}

private func maintMoney(_ v: Double) -> String {
    if v == v.rounded() { return String(format: "%.0f", v) }
    return String(format: "%.2f", v)
}

private func maintTypeStyle(_ name: String) -> (Color, Color) {
    if name.contains("保养") { return (AppColor.greenInk, AppColor.greenBg) }
    if name.contains("维修") || name.contains("保修") { return (AppColor.blue, AppColor.blueBg) }
    if name.contains("钣喷") { return (AppColor.orange, AppColor.orangeBg) }
    return (AppColor.text2, AppColor.bg)
}

// MARK: - 保养履历列表

struct MaintenanceListView: View {
    @Environment(\.presentationMode) var presentationMode
    @State private var records: [MaintenanceRecord] = []
    @State private var loading = false
    @State private var errorText: String = ""
    @State private var filter = 0
    @State private var page = 1
    @State private var hasNext = false
    @State private var loadingMore = false
    @State private var selected: MaintenanceRecord? = nil
    @State private var loadedOnce = false
    @State private var manualRecords: [MaintenanceRecord] = MaintenanceLocal.manualRecords()
    @State private var showManualAdd = false

    private let filters = ["全部", "保养", "维修", "钣喷"]

    private var allRecords: [MaintenanceRecord] {
        (records + manualRecords).sorted { a, b in
            let ta = a.finishAt > 0 ? a.finishAt : a.startAt
            let tb = b.finishAt > 0 ? b.finishAt : b.startAt
            return ta > tb
        }
    }

    private var filtered: [MaintenanceRecord] {
        let source = allRecords
        if filter == 0 { return source }
        let key = filters[filter]
        if key == "维修" { return source.filter { $0.orderTypeName.contains("维修") || $0.orderTypeName.contains("保修") } }
        return source.filter { $0.orderTypeName.contains(key) }
    }

    var body: some View {
        ZStack {
            AppColor.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Button { presentationMode.wrappedValue.dismiss() } label: {
                        Image(systemName: "chevron.left").font(.system(size: 17, weight: .bold)).foregroundColor(AppColor.ink)
                            .frame(width: 38, height: 38).background(AppColor.card).clipShape(Circle())
                            .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("领克维保接口").font(.system(size: 9.5, weight: .heavy)).foregroundColor(AppColor.brand).tracking(1.3)
                        Text("保养履历").font(.system(size: 21, weight: .heavy)).foregroundColor(AppColor.ink)
                    }
                    Spacer()
                    Button { showManualAdd = true } label: {
                        Image(systemName: "plus").font(.system(size: 16, weight: .bold)).foregroundColor(AppColor.brand)
                            .frame(width: 38, height: 38).background(AppColor.card).clipShape(Circle())
                            .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
                    }
                    Button { Task { await load(reset: true) } } label: {
                        Image(systemName: "arrow.clockwise").font(.system(size: 16, weight: .bold)).foregroundColor(AppColor.brand)
                            .frame(width: 38, height: 38).background(AppColor.card).clipShape(Circle())
                            .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
                    }
                    .disabled(loading)
                }
                .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 8)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(filters.enumerated()), id: \.offset) { idx, title in
                            Button { filter = idx } label: {
                                Text(title).font(.system(size: 11.5, weight: .heavy))
                                    .foregroundColor(filter == idx ? .white : AppColor.text2)
                                    .padding(.horizontal, 14).padding(.vertical, 7)
                                    .background(filter == idx ? AppColor.brand : AppColor.card)
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(filter == idx ? Color.clear : AppColor.border, lineWidth: 1))
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 8)

                ScrollView {
                    LazyVStack(spacing: 9) {
                        if loading && allRecords.isEmpty {
                            ProgressView("正在读取保养履历…").padding(.top, 40)
                        } else if !errorText.isEmpty && allRecords.isEmpty {
                            VStack(spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 28)).foregroundColor(AppColor.orange)
                                Text(errorText).font(.system(size: 12.5)).foregroundColor(AppColor.text2).multilineTextAlignment(.center)
                                Button("重试") { Task { await load(reset: true) } }
                                    .font(.system(size: 12.5, weight: .heavy)).foregroundColor(.white)
                                    .padding(.horizontal, 18).padding(.vertical, 9).background(AppColor.brand).clipShape(Capsule())
                            }
                            .padding(24).frame(maxWidth: .infinity)
                            .background(AppColor.card).clipShape(RoundedRectangle(cornerRadius: 20))
                            .padding(.horizontal, 16).padding(.top, 24)
                        } else if allRecords.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: "wrench.and.screwdriver").font(.system(size: 28)).foregroundColor(AppColor.sub)
                                Text("暂无维保履历").font(.system(size: 14, weight: .heavy)).foregroundColor(AppColor.ink)
                                Text("同步到维保记录后会显示在这里").font(.system(size: 11.5)).foregroundColor(AppColor.sub)
                            }
                            .padding(24).frame(maxWidth: .infinity)
                            .background(AppColor.card).clipShape(RoundedRectangle(cornerRadius: 20))
                            .padding(.horizontal, 16).padding(.top, 24)
                        } else if filtered.isEmpty {
                            Text("这个筛选下没有记录").font(.system(size: 12)).foregroundColor(AppColor.sub).padding(.top, 30)
                        } else {
                            ForEach(filtered) { rec in
                                if rec.manual {
                                    recordCard(rec, onDelete: {
                                        MaintenanceLocal.remove(proxyId: rec.proxyId)
                                        manualRecords = MaintenanceLocal.manualRecords()
                                    })
                                } else {
                                    Button { selected = rec } label: { recordCard(rec) }
                                        .buttonStyle(PlainButtonStyle())
                                }
                            }
                            if hasNext {
                                Button {
                                    Task { await load(reset: false) }
                                } label: {
                                    HStack(spacing: 6) {
                                        if loadingMore { ProgressView().scaleEffect(0.7) }
                                        Text(loadingMore ? "加载中…" : "加载更多").font(.system(size: 12, weight: .heavy))
                                    }
                                    .foregroundColor(AppColor.brand).frame(maxWidth: .infinity).frame(height: 42)
                                    .background(AppColor.card).clipShape(RoundedRectangle(cornerRadius: 14))
                                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(AppColor.border, lineWidth: 1))
                                }
                                .disabled(loadingMore)
                                .padding(.top, 2)
                            }
                        }
                    }
                    .padding(.horizontal, 16).padding(.bottom, 24)
                }
            }
        }
        .sheet(item: $selected) { rec in
            MaintenanceDetailView(record: rec)
        }
        .sheet(isPresented: $showManualAdd) {
            ManualMaintenanceForm { date, km, note, items in
                MaintenanceLocal.add(date: date, mileage: km, note: note, items: items)
                manualRecords = MaintenanceLocal.manualRecords()
                showManualAdd = false
            }
        }
        .onAppear { if !loadedOnce { loadedOnce = true; Task { await load(reset: true) } } }
    }

    private func recordCard(_ rec: MaintenanceRecord, onDelete: (() -> Void)? = nil) -> some View {
        let (tint, bg) = maintTypeStyle(rec.orderTypeName)
        return AppCard(padding: 13, radius: 18) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(rec.orderTypeName).font(.system(size: 10.5, weight: .heavy)).foregroundColor(tint)
                        .padding(.horizontal, 7).padding(.vertical, 3).background(bg)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    if rec.appointment {
                        Text("预约").font(.system(size: 9.5, weight: .heavy)).foregroundColor(AppColor.blue)
                            .padding(.horizontal, 6).padding(.vertical, 3).background(AppColor.blueBg)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    Text(rec.manual ? "手动填写" : "官方")
                        .font(.system(size: 9.5, weight: .heavy))
                        .foregroundColor(rec.manual ? AppColor.orange : AppColor.greenInk)
                        .padding(.horizontal, 6).padding(.vertical, 3)
                        .background(rec.manual ? AppColor.orangeBg : AppColor.greenBg)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                    Spacer()
                    if let del = onDelete {
                        Button("删除") { del() }
                            .font(.system(size: 10.5, weight: .bold)).foregroundColor(AppColor.redInk)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(AppColor.redBg).clipShape(RoundedRectangle(cornerRadius: 6))
                    } else {
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundColor(Color(hex: 0x93A5B5))
                    }
                }
                if rec.manual && !rec.manualItems.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(rec.manualItems.enumerated()), id: \.offset) { _, it in
                            HStack {
                                Text(it.name).font(.system(size: 11)).foregroundColor(AppColor.text2)
                                Spacer()
                                Text(String(format: "¥%.2f", it.amount)).font(.system(size: 11, weight: .bold)).foregroundColor(AppColor.ink)
                            }
                        }
                        Divider()
                        HStack {
                            Text("合计").font(.system(size: 11, weight: .bold)).foregroundColor(AppColor.sub)
                            Spacer()
                            Text(String(format: "¥%.2f", rec.manualItems.reduce(0) { $0 + $1.amount })).font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.orange)
                        }
                    }
                    .padding(9).background(AppColor.bg).clipShape(RoundedRectangle(cornerRadius: 10))
                }
                Text(rec.dealerName.isEmpty ? "维保服务中心" : rec.dealerName)
                    .font(.system(size: 14, weight: .heavy)).foregroundColor(AppColor.ink).lineLimit(2)
                HStack(spacing: 12) {
                    Label(maintTime(rec.startAt, pattern: "yyyy-MM-dd"), systemImage: "calendar")
                    if let km = rec.mileage, km > 0 { Label("\(formatCount(km)) km", systemImage: "speedometer") }
                }
                .font(.system(size: 10.5)).foregroundColor(AppColor.sub)
            }
        }
    }

    private func load(reset: Bool) async {
        if reset {
            loading = true
            errorText = ""
            page = 1
            records = []
            hasNext = false
        } else {
            loadingMore = true
        }
        do {
            let res = try await MaintenanceRepo.fetchList(page: reset ? 1 : page)
            if reset {
                records = res.items
            } else {
                let existing = Set(records.map { $0.id })
                records.append(contentsOf: res.items.filter { !existing.contains($0.id) })
            }
            page = max(res.nextPage, page + 1)
            hasNext = res.hasNext
        } catch {
            errorText = error.localizedDescription
        }
        loading = false
        loadingMore = false
    }
}

// MARK: - 手动添加保养履历

struct ManualMaintenanceForm: View {
    @Environment(\.presentationMode) var presentationMode
    let onSave: (String, Int, String, [ManualMaintItem]) -> Void
    @State private var date: String = ""
    @State private var mileage: String = ""
    @State private var note: String = ""
    @State private var itemNames: [String] = [""]
    @State private var itemAmounts: [String] = [""]
    @State private var error: String? = nil

    private var total: Double { itemAmounts.reduce(0) { $0 + (Double($1) ?? 0) } }

    var body: some View {
        ZStack {
            AppColor.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        IconTile(systemName: "clock.arrow.circlepath", tint: AppColor.orange, bg: AppColor.orangeBg, size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("手动添加保养履历").font(.system(size: 18, weight: .heavy)).foregroundColor(AppColor.ink)
                            Text("记录会标记为「手动填写」，与官方记录区分显示").font(.system(size: 11)).foregroundColor(AppColor.sub)
                        }
                        Spacer()
                    }
                    AppCard(padding: 14, radius: 16) {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("保养日期（yyyy-MM-dd）").font(.system(size: 11)).foregroundColor(AppColor.sub)
                            TextField("例如 2026-05-10", text: $date)
                                .font(.system(size: 14, weight: .semibold)).padding(.horizontal, 12).frame(height: 42)
                                .background(AppColor.bg).clipShape(RoundedRectangle(cornerRadius: 10))
                            Text("保养里程（km，可不填）").font(.system(size: 11)).foregroundColor(AppColor.sub)
                            TextField("例如 125000", text: Binding(get: { mileage }, set: { mileage = String($0.filter { $0.isNumber }) }))
                                .font(.system(size: 14, weight: .semibold)).padding(.horizontal, 12).frame(height: 42)
                                .background(AppColor.bg).clipShape(RoundedRectangle(cornerRadius: 10))
                            HStack {
                                Text("保养项目与金额").font(.system(size: 11, weight: .bold)).foregroundColor(AppColor.text2)
                                Spacer()
                                Text(String(format: "合计 ¥%.2f", total)).font(.system(size: 11.5, weight: .heavy)).foregroundColor(AppColor.orange)
                            }
                            ForEach(itemNames.indices, id: \.self) { idx in
                                HStack(spacing: 6) {
                                    TextField("项目 \(idx + 1)", text: Binding(get: { itemNames[idx] }, set: { itemNames[idx] = $0 }))
                                        .font(.system(size: 13, weight: .semibold)).padding(.horizontal, 10).frame(height: 38)
                                        .background(AppColor.bg).clipShape(RoundedRectangle(cornerRadius: 9))
                                    TextField("金额", text: Binding(get: { itemAmounts[idx] }, set: { itemAmounts[idx] = String($0.filter { $0.isNumber || $0 == "." }.prefix(8)) }))
                                        .keyboardType(.decimalPad)
                                        .font(.system(size: 13, weight: .semibold)).padding(.horizontal, 10).frame(width: 82, height: 38)
                                        .background(AppColor.bg).clipShape(RoundedRectangle(cornerRadius: 9))
                                    if itemNames.count > 1 {
                                        Button("✕") {
                                            itemNames.remove(at: idx); itemAmounts.remove(at: idx)
                                        }.font(.system(size: 12, weight: .bold)).foregroundColor(AppColor.sub)
                                    }
                                }
                            }
                            Button("＋ 添加项目") {
                                itemNames.append(""); itemAmounts.append("")
                            }
                            .font(.system(size: 11.5, weight: .bold)).foregroundColor(AppColor.orange)
                            .frame(maxWidth: .infinity).frame(height: 34).background(AppColor.orangeBg).clipShape(RoundedRectangle(cornerRadius: 9))
                            Text("门店 / 备注（可不填）").font(.system(size: 11)).foregroundColor(AppColor.sub)
                            TextField("例如 自带机油到店保养", text: $note)
                                .font(.system(size: 14, weight: .semibold)).padding(.horizontal, 12).frame(height: 42)
                                .background(AppColor.bg).clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                    if let e = error { Text(e).font(.system(size: 11.5)).foregroundColor(AppColor.redInk) }
                    HStack(spacing: 10) {
                        SoftButton(title: "取消", action: { presentationMode.wrappedValue.dismiss() }, bg: AppColor.bg, fg: AppColor.text2, height: 46)
                        PrimaryButton(title: "保存履历", action: save)
                    }
                }
                .padding(18)
            }
        }
        .onAppear {
            if date.isEmpty {
                let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
                date = f.string(from: Date())
                if mileage.isEmpty && Store.mileage >= 0 { mileage = String(Store.mileage) }
            }
        }
    }

    private func save() {
        let d = date.trimmingCharacters(in: .whitespaces)
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        guard f.date(from: d) != nil else { error = "日期格式应为 yyyy-MM-dd，例如 2026-05-10"; return }
        let km = Int(mileage) ?? -1
        var items: [ManualMaintItem] = []
        for i in itemNames.indices {
            let n = itemNames[i].trimmingCharacters(in: .whitespaces)
            let a = Double(itemAmounts[i]) ?? 0
            if n.isEmpty && a <= 0 { continue }
            items.append(ManualMaintItem(name: n.isEmpty ? "保养项目" : n, amount: a))
        }
        onSave(d, km, note.trimmingCharacters(in: .whitespaces), items)
    }
}

// MARK: - 维保详情

struct MaintenanceDetailView: View {
    let record: MaintenanceRecord
    @Environment(\.presentationMode) var presentationMode
    @State private var detail: MaintenanceDetail? = nil
    @State private var loading = true
    @State private var errorText = ""

    var body: some View {
        ZStack {
            AppColor.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Text("维保详情").font(.system(size: 18, weight: .heavy)).foregroundColor(AppColor.ink)
                    Spacer()
                    Button { presentationMode.wrappedValue.dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 14, weight: .bold)).foregroundColor(AppColor.ink)
                            .frame(width: 34, height: 34).background(AppColor.card).clipShape(Circle())
                            .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
                    }
                }
                .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 8)

                ScrollView {
                    VStack(spacing: 10) {
                        if loading {
                            ProgressView("正在读取详情…").padding(.top, 40)
                        } else if !errorText.isEmpty {
                            VStack(spacing: 10) {
                                Text(errorText).font(.system(size: 12.5)).foregroundColor(AppColor.text2).multilineTextAlignment(.center)
                                Button("重试") { Task { await load() } }
                                    .font(.system(size: 12.5, weight: .heavy)).foregroundColor(.white)
                                    .padding(.horizontal, 18).padding(.vertical, 9).background(AppColor.brand).clipShape(Capsule())
                            }
                            .padding(24).frame(maxWidth: .infinity)
                            .background(AppColor.card).clipShape(RoundedRectangle(cornerRadius: 20))
                        } else if let d = detail {
                            detailBody(d)
                        }
                    }
                    .padding(.horizontal, 16).padding(.bottom, 24)
                }
            }
        }
        .onAppear { if detail == nil { Task { await load() } } }
    }

    private func detailBody(_ d: MaintenanceDetail) -> some View {
        let (tint, bg) = maintTypeStyle(d.orderTypeName)
        return VStack(spacing: 10) {
            AppCard(padding: 15, radius: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(d.orderTypeName).font(.system(size: 11, weight: .heavy)).foregroundColor(tint)
                            .padding(.horizontal, 8).padding(.vertical, 4).background(bg)
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                        Spacer()
                        if d.payable > 0 || d.totalCost > 0 {
                            Text("¥\(maintMoney(d.payable > 0 ? d.payable : d.totalCost))")
                                .font(.system(size: 19, weight: .heavy)).foregroundColor(AppColor.ink)
                        }
                    }
                    Text(d.dealerName.isEmpty ? "维保服务中心" : d.dealerName)
                        .font(.system(size: 16, weight: .heavy)).foregroundColor(AppColor.ink)
                    infoRow("车牌", d.plate.isEmpty ? "—" : d.plate)
                    infoRow("车型", d.vehicleStyle.isEmpty ? "—" : d.vehicleStyle)
                    infoRow("进店里程", d.mileage.map { "\($0) km" } ?? "—")
                    infoRow("进店时间", maintTime(d.startAt))
                    infoRow("交车时间", maintTime(d.finishAt))
                    if !d.shopAddress.isEmpty { infoRow("门店地址", d.shopAddress) }
                    if !d.advisorName.isEmpty { infoRow("服务顾问", d.advisorName + (d.advisorPhone.isEmpty ? "" : " · \(d.advisorPhone)")) }
                    if !d.systemOrder.isEmpty { infoRow("系统单号", d.systemOrder) }
                }
            }
            if !d.items.isEmpty {
                AppCard(padding: 14, radius: 20) {
                    VStack(alignment: .leading, spacing: 9) {
                        Text("维修项目 (\(d.items.count))").font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.ink)
                        ForEach(d.items) { item in
                            HStack(alignment: .top, spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name).font(.system(size: 12, weight: .bold)).foregroundColor(AppColor.ink)
                                    if !item.code.isEmpty { Text(item.code).font(.system(size: 9.5)).foregroundColor(AppColor.sub) }
                                }
                                Spacer()
                                Text("¥\(maintMoney(item.salePrice ?? item.price))")
                                    .font(.system(size: 12, weight: .heavy)).foregroundColor(AppColor.text2)
                            }
                            if item.id != d.items.last?.id { Divider() }
                        }
                    }
                }
            }
            if !d.parts.isEmpty {
                AppCard(padding: 14, radius: 20) {
                    VStack(alignment: .leading, spacing: 9) {
                        Text("配件材料 (\(d.parts.count))").font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.ink)
                        ForEach(d.parts) { part in
                            HStack(alignment: .top, spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(part.name).font(.system(size: 12, weight: .bold)).foregroundColor(AppColor.ink)
                                    Text("×\(FuelLogEngine.num(part.count, 2))" + (part.code.isEmpty ? "" : " · \(part.code)"))
                                        .font(.system(size: 9.5)).foregroundColor(AppColor.sub)
                                }
                                Spacer()
                                Text("¥\(maintMoney(part.discountPrice ?? part.price))")
                                    .font(.system(size: 12, weight: .heavy)).foregroundColor(AppColor.text2)
                            }
                            if part.id != d.parts.last?.id { Divider() }
                        }
                    }
                }
            }
            AppCard(padding: 14, radius: 18) {
                HStack {
                    costCol("工时费", "¥\(maintMoney(d.itemCost))")
                    costCol("材料费", "¥\(maintMoney(d.partCost))")
                    costCol("总计", "¥\(maintMoney(d.totalCost > 0 ? d.totalCost : d.payable))")
                }
            }
        }
    }

    private func infoRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(label).font(.system(size: 11)).foregroundColor(AppColor.sub).frame(width: 64, alignment: .leading)
            Text(value).font(.system(size: 12, weight: .semibold)).foregroundColor(AppColor.text2)
            Spacer(minLength: 0)
        }
    }

    private func costCol(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 10)).foregroundColor(AppColor.sub)
            Text(value).font(.system(size: 14, weight: .heavy)).foregroundColor(AppColor.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func load() async {
        loading = true
        errorText = ""
        do {
            detail = try await MaintenanceRepo.fetchDetail(proxyId: record.proxyId)
        } catch {
            errorText = error.localizedDescription
        }
        loading = false
    }
}
