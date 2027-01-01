import SwiftUI

// ---------------------------------------------------------------------------
// 服务商城（原生购买流程，方案 B「商城宫格」）
// 列表 → 商品详情（规格 / 数量 / 服务方式）→ 确认订单（地址 / 积分抵扣）→ 提交订单 → 领克收银台 → 支付结果
//
// 本文件由安卓 1.1.22 `ServiceMallBuy.kt` 一比一移植，网络层复用
// `ServiceNative.swift` 中 `H5ServiceApi` 的商城购买链路接口。
// iOS 端已知差异（均在对应代码处注明）：
// 1. OTA 类商品（controlKey 014/015/018）不跳转官方下单网页，仅提示「请在领克官方 App 下单」；
// 2. 收银台用内置 WebView（OfficialWebPage）打开，关闭即视为「从收银台返回」，自动查询支付状态；
// 3. 其余与安卓一致：收货地址只能切换不能新增、优惠券不支持选择、限购/协议以官方校验为准。
// ---------------------------------------------------------------------------

// MARK: - 工具函数（与安卓 1.1.22 一致）

/// 服务方式角标文案（与安卓 mallWayLabel 一致）
private func mallWayLabel(_ controlKey: String) -> String {
    switch controlKey {
    case "012": return "预约到店"
    case "013": return "快递到家"
    case "016": return "服务权益"
    case "017": return "保养服务"
    case "023": return "到店 / 快递"
    case "014", "015", "018": return "OTA 服务"
    default: return "官方服务"
    }
}

/// 服务方式说明文案（与安卓 mallWayDesc 一致）
private func mallWayDesc(_ controlKey: String) -> String {
    switch controlKey {
    case "012": return "下单后可在领克 App 内预约到店服务"
    case "013": return "下单后由商家发货，48 小时内发出"
    case "016": return "权益将绑定到所选车辆"
    case "017": return "下单后可在领克 App 内预约保养"
    default: return "以领克官方服务说明为准"
    }
}

/// 短价格：整元不带小数（与安卓 mallPriceShort 一致）
private func mallPriceShort(_ cents: Int64) -> String {
    if cents % 100 == 0 { return "¥\(cents / 100)" }
    return String(format: "¥%.2f", Double(cents) / 100.0)
}

/// 金额：始终两位小数（与安卓 mallMoney 一致）
private func mallMoney(_ cents: Int64) -> String {
    String(format: "¥%.2f", Double(cents) / 100.0)
}

/// 手机号脱敏（与安卓 mallMaskMobile 一致）
private func mallMaskMobile(_ mobile: String) -> String {
    let s = mobile.trimmingCharacters(in: .whitespaces)
    if s.count >= 7 {
        return s.prefix(3) + "****" + String(s.suffix(4))
    }
    return s
}

/// 正则替换辅助
private func mallRegexReplace(_ s: String, _ pattern: String, _ template: String) -> String {
    guard let re = try? NSRegularExpression(pattern: pattern) else { return s }
    return re.stringByReplacingMatches(in: s, options: [], range: NSRange(s.startIndex..., in: s), withTemplate: template)
}

/// 图文详情 HTML 转纯文本（与安卓 mallStripHtml 一致）
private func mallStripHtml(_ html: String) -> String {
    let trimmed = html.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty { return "" }
    var s = html
    // 详情有时是字符串 JSON 数组，先拼接（与安卓一致）
    if trimmed.hasPrefix("["), let arr = try? JSONSerialization.jsonObject(with: Data(html.utf8)) as? [Any] {
        s = arr.map { ($0 as? String) ?? "" }.joined()
    }
    s = mallRegexReplace(s, "(?is)<(script|style)[^>]*>.*?</\\1>", " ")
    s = mallRegexReplace(s, "(?i)<br\\s*/?>", "\n")
    s = mallRegexReplace(s, "(?i)</(p|div|li|h[1-6]|tr)>", "\n")
    s = mallRegexReplace(s, "(?s)<[^>]+>", " ")
    s = s.replacingOccurrences(of: "&nbsp;", with: " ")
        .replacingOccurrences(of: "&amp;", with: "&")
        .replacingOccurrences(of: "&lt;", with: "<")
        .replacingOccurrences(of: "&gt;", with: ">")
        .replacingOccurrences(of: "&quot;", with: "\"")
    s = mallRegexReplace(s, "[ \\t\\x0B\\f\\r]+", " ")
    s = mallRegexReplace(s, "\\n\\s*\\n+", "\n")
    return s.trimmingCharacters(in: .whitespacesAndNewlines)
}

/// 分类胶囊过滤（与安卓 mallCategoryMatch 一致：服务权益含 016/017）
private func mallCategoryMatch(_ controlKey: String, _ category: String) -> Bool {
    switch category {
    case "all": return true
    case "013": return controlKey == "013"
    case "012": return controlKey == "012"
    case "016": return controlKey == "016" || controlKey == "017"
    case "023": return controlKey == "023"
    default: return true
    }
}

// MARK: - JSON 取值辅助（[String: Any] 安全读取）

private func mallString(_ o: [String: Any]?, _ key: String) -> String {
    guard let v = o?[key], !(v is NSNull) else { return "" }
    if let s = v as? String { return s }
    return "\(v)"
}

/// 对应安卓 optString(key, fallback)：键存在且非 NSNull 时取值，否则回退
private func mallStringOr(_ o: [String: Any]?, _ key: String, _ fallback: String) -> String {
    guard let v = o?[key], !(v is NSNull) else { return fallback }
    if let s = v as? String { return s }
    return "\(v)"
}

private func mallInt(_ o: [String: Any]?, _ key: String) -> Int? {
    guard let v = o?[key], !(v is NSNull) else { return nil }
    if let n = v as? NSNumber { return n.intValue }
    if let s = v as? String {
        let t = s.trimmingCharacters(in: .whitespaces)
        if let i = Int(t) { return i }
        if let d = Double(t) { return Int(d) }
    }
    return nil
}

private func mallIntOr(_ o: [String: Any]?, _ key: String, _ def: Int) -> Int {
    mallInt(o, key) ?? def
}

private func mallInt64(_ o: [String: Any]?, _ key: String) -> Int64? {
    guard let v = o?[key], !(v is NSNull) else { return nil }
    if let n = v as? NSNumber { return n.int64Value }
    if let s = v as? String {
        let t = s.trimmingCharacters(in: .whitespaces)
        if let i = Int64(t) { return i }
        if let d = Double(t) { return Int64(d) }
    }
    return nil
}

private func mallInt64Or(_ o: [String: Any]?, _ key: String, _ def: Int64) -> Int64 {
    mallInt64(o, key) ?? def
}

private func mallBoolOr(_ o: [String: Any]?, _ key: String, _ def: Bool) -> Bool {
    guard let v = o?[key], !(v is NSNull) else { return def }
    if let b = v as? Bool { return b }
    if let n = v as? NSNumber { return n.boolValue }
    if let s = v as? String { return s == "true" }
    return def
}

/// 数字 ID 按数字发送、否则按字符串（与安卓 toLongOrNull() ?: 字符串 一致）
private func mallNumericID(_ s: String) -> Any {
    if let n = Int64(s.trimmingCharacters(in: .whitespaces)) { return n }
    return s
}

/// 稳定排序：有货排前（Kotlin sortedBy 稳定，Swift sorted 不保证，用原下标兜底；与安卓一致）
private func mallStableSorted(_ list: [MallProduct]) -> [MallProduct] {
    return list.enumerated().sorted { a, b in
        let ka = a.element.saleableNum > 0 ? 0 : 1
        let kb = b.element.saleableNum > 0 ? 0 : 1
        if ka != kb { return ka < kb }
        return a.offset < b.offset
    }.map { $0.element }
}

// MARK: - 数据模型

private struct MallProduct: Identifiable {
    let id: String
    let name: String
    let image: String
    let advertise: String
    let priceCents: Int64
    let originalPriceCents: Int64
    let controlKey: String
    let saleableNum: Int
}

private struct MallSku {
    let id: String
    let name: String
    let price: Int64
    let originalPrice: Int64
    let image: String
    let attrs: [String]
    let controlKey: String
    let productForm: String
    let saleStatus: String
    let extra: [String: Any]
}

/// 详情页「立即购买」时传给确认订单页的参数（与安卓 MallBuyParams 一致）
private struct MallBuyParams {
    let itemId: String
    let skuId: String
    let quantity: Int
    let controlKey: String
    let itemName: String
    let skuLabel: String
    let image: String
    let priceCents: Int64
    let productForm: String
    let priceProtect: String
    let skuControlKey: String
}

private struct MallAddress {
    let id: String
    let name: String
    let mobile: String
    let full: String
    let isDefault: Bool
}

private struct MallOrderLineInfo {
    let skuId: String
    let itemId: String
    let skuName: String
    let skuImage: String
    let quantity: Int
    let salePrice: Int64
    let attrText: String
    let bizCode: String
    let attachSkuCode: String
    let controlKey: String
    let productForm: String
    let tradeStationId: String
    let agreementName: String
    let agreementCode: String
    let isGroup: Bool
    let lineId: String
    let shopId: String
    let userLimitedBuy: Int
    let singleOrderSkuLimit: Int
}

private struct MallRenderInfo {
    let canBuy: Bool
    let canBuyMessage: String
    let addresses: [MallAddress]
    let defaultAddressId: String
    let skuTotalFee: Int64
    let shipFee: Int64
    let shipFeeVisible: Bool
    let manHourFee: Int64
    let manHourVisible: Bool
    let coAvailable: Bool
    let coPoint: Int
    let coChosen: Int
    let coMax: Int
    let coDeductFee: Int64
    let platformDiscountFee: Int64
    let shopDiscountFee: Int64
    let totalFee: Int64
    let line: MallOrderLineInfo?
    let giftCount: Int
    let couponsAvailable: Int
    let isGroup: Bool
}

/// 收银台 / 支付结果状态（与安卓 MallPayUi 一致）
private struct MallPayUi {
    var orderId: String
    var payReturnUrl: String
    var paid: Bool? = nil
    var checking: Bool = false
    var payError: String? = nil
    var amountText: String = ""
    var itemSummary: String = ""
    var receiverText: String = ""
    var deliveryText: String = ""
}

private func mallParseProduct(_ o: [String: Any]) -> MallProduct {
    MallProduct(
        id: mallString(o, "id"),
        name: mallStringOr(o, "name", mallStringOr(o, "itemName", "商品")),
        image: mallStringOr(o, "mainImage", mallStringOr(o, "imageUrl", "")),
        advertise: mallStringOr(o, "advertise", mallStringOr(o, "subTitle", "")),
        priceCents: mallInt64Or(o, "lowPrice", mallInt64Or(o, "price", 0)),
        originalPriceCents: mallInt64Or(o, "minSkuOriginalPrice", mallInt64Or(o, "highPrice", 0)),
        controlKey: mallString(o, "controlKey"),
        saleableNum: mallIntOr(o, "saleableNum", mallIntOr(o, "inStock", 0))
    )
}

// MARK: - 目录缓存（UserDefaults key "mall_cache"，与安卓 1.1.22 一致）
// 官方搜索接口偶发 HTTP 500：网络失败时先展示上次成功加载的商品目录，再提示刷新。

private func mallSaveCache(_ list: [MallProduct], total: Int) {
    var arr: [[String: Any]] = []
    for p in list {
        arr.append([
            "id": p.id, "name": p.name, "image": p.image, "advertise": p.advertise,
            "priceCents": p.priceCents, "originalPriceCents": p.originalPriceCents,
            "controlKey": p.controlKey, "saleableNum": p.saleableNum
        ])
    }
    let o: [String: Any] = ["products": arr, "total": total, "savedAt": Date().timeIntervalSince1970 * 1000]
    UserDefaults.standard.set(o, forKey: "mall_cache")
}

private func mallLoadCache() -> (products: [MallProduct], total: Int)? {
    guard let o = UserDefaults.standard.dictionary(forKey: "mall_cache"),
          let arr = o["products"] as? [[String: Any]], !arr.isEmpty else { return nil }
    var list: [MallProduct] = []
    for p in arr {
        list.append(MallProduct(
            id: mallString(p, "id"),
            name: mallStringOr(p, "name", "商品"),
            image: mallString(p, "image"),
            advertise: mallString(p, "advertise"),
            priceCents: mallInt64Or(p, "priceCents", 0),
            originalPriceCents: mallInt64Or(p, "originalPriceCents", 0),
            controlKey: mallString(p, "controlKey"),
            saleableNum: mallIntOr(p, "saleableNum", 0)
        ))
    }
    if list.isEmpty { return nil }
    return (list, mallIntOr(o, "total", list.count))
}

// MARK: - 入口：列表 / 详情 / 确认订单 / 支付结果 四态切换（与安卓 NativeServiceMallPage 一致）

struct MallBuyFlowView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.presentationMode) var presentationMode
    var onDismiss: (() -> Void)? = nil

    @State private var keyword = ""
    @State private var query = ""
    @State private var category = "all"
    @State private var products: [MallProduct] = []
    @State private var total = 0
    @State private var loading = true
    @State private var errorText: String? = nil
    @State private var detailProduct: MallProduct? = nil
    @State private var buyParams: MallBuyParams? = nil
    @State private var payState: MallPayUi? = nil
    @State private var cashierURL = ""
    @State private var showCashier = false

    private var pageTitle: String {
        if payState != nil { return "支付结果" }
        if buyParams != nil { return "确认订单" }
        if detailProduct != nil { return "商品详情" }
        return "服务商城"
    }

    private var pageSubtitle: String {
        if payState != nil { return "领克收银台 · 支付状态查询" }
        if buyParams != nil { return "提交后跳转领克收银台支付" }
        return "领克服务商城 · 官方直营"
    }

    /// 顶部返回：支付结果 → 回商城；确认订单 → 回详情；详情 → 回列表；列表 → 关闭页面（与安卓一致）
    private func goBack() {
        if payState != nil {
            resetToMall()
        } else if buyParams != nil {
            buyParams = nil
        } else if detailProduct != nil {
            detailProduct = nil
        } else {
            onDismiss?()
            presentationMode.wrappedValue.dismiss()
        }
    }

    private func resetToMall() {
        payState = nil
        buyParams = nil
        detailProduct = nil
    }

    /// 分页加载全部商品（与安卓 loadAll 一致）：
    /// 每页最多重试 3 次（600ms 递增退避）、页间 120ms；部分失败展示已加载部分；
    /// 全部失败且非搜索时自动整体重试一轮（间隔 3.5s）；成功后把目录写入本地缓存。
    private func loadAll(kw: String, retry: Int = 0) async {
        loading = true
        errorText = nil
        let searching = !kw.trimmingCharacters(in: .whitespaces).isEmpty
        if searching {
            products = []
            total = 0
        } else if products.isEmpty {
            // 网络未恢复时先展示上次缓存的商品目录（详情页仍会实时校验库存）
            if let cached = mallLoadCache() {
                products = cached.products
                total = cached.total
            }
        }
        do {
            var fetched: [MallProduct] = []
            var page = 1
            var totalCount = 0
            while page <= 30 {
                var pageItems: [[String: Any]]? = nil
                var pageTotal = 0
                var lastErr: Error? = nil
                // 官方搜索接口偶发 HTTP 500：每页最多重试 3 次
                for attempt in 0..<3 {
                    do {
                        let res = try await H5ServiceApi.mallProducts(keyword: kw, page: page, pageSize: 50)
                        pageItems = res.items
                        pageTotal = res.total
                        lastErr = nil
                        break
                    } catch {
                        lastErr = error
                        if attempt < 2 {
                            try? await Task.sleep(nanoseconds: UInt64(600 * (attempt + 1)) * 1_000_000)
                        }
                    }
                }
                if pageItems == nil {
                    if !fetched.isEmpty {
                        products = mallStableSorted(fetched)
                        if !searching { mallSaveCache(products, total: total) }
                        if !searching && retry < 1 {
                            // 与安卓一致：等 3.5 秒自动整体重试一轮
                            try? await Task.sleep(nanoseconds: 3_500_000_000)
                            await loadAll(kw: kw, retry: retry + 1)
                            return
                        }
                        errorText = "部分商品加载失败，已显示可加载的商品，可点刷新重试"
                    } else if !searching && !products.isEmpty {
                        errorText = "刷新失败，当前显示上次加载的商品，可点刷新重试"
                    } else {
                        throw lastErr ?? NativeServiceError.message("读取服务商城失败")
                    }
                    return
                }
                for o in pageItems! { fetched.append(mallParseProduct(o)) }
                // 接口未返回 total 时 mallProducts 会回退为当页条数；只有大于当页条数才视为真实总数
                if pageTotal > (pageItems?.count ?? 0) { totalCount = pageTotal }
                total = totalCount > 0 ? totalCount : fetched.count
                products = mallStableSorted(fetched)
                if (pageItems?.count ?? 0) < 50 { break }
                if totalCount > 0 && fetched.count >= totalCount { break }
                page += 1
                try? await Task.sleep(nanoseconds: 120_000_000)
            }
            if !searching && !fetched.isEmpty { mallSaveCache(products, total: total) }
            errorText = nil
        } catch {
            let msg = error.localizedDescription
            errorText = (!searching && !products.isEmpty)
                ? "刷新失败，当前显示上次加载的商品，可点刷新重试"
                : (msg.isEmpty ? "读取服务商城失败" : msg)
        }
        loading = false
    }

    /// 从收银台返回后自动查询支付状态（与安卓 ON_RESUME 自动查询一致）
    private func refreshPayStatus() async {
        guard var p = payState else { return }
        p.checking = true
        p.payError = nil
        payState = p
        do {
            let paid = try await H5ServiceApi.mallPayStatus(orderId: p.orderId)
            guard var q = payState else { return }
            q.paid = paid
            q.checking = false
            q.payError = nil
            payState = q
        } catch {
            let msg = error.localizedDescription
            guard var q = payState else { return }
            q.checking = false
            q.payError = msg.isEmpty ? "查询支付状态失败" : msg
            payState = q
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            AppColor.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                MallBuyHeader(title: pageTitle, subtitle: pageSubtitle, onBack: goBack)
                content
            }
            // fullScreenCover 会盖住 RootView 的 toast 层，这里自带一层保证提示可见
            if let toast = model.toastText {
                VStack {
                    Spacer()
                    ToastView(text: toast, error: model.toastError)
                        .padding(.bottom, 30)
                }
                .allowsHitTesting(false)
            }
        }
        // 收银台：内置 WebView 打开领克收银台；关闭即返回，自动查询支付状态
        .fullScreenCover(isPresented: $showCashier, onDismiss: {
            if payState != nil {
                Task { await refreshPayStatus() }
            }
        }) {
            OfficialWebPage(title: "领克收银台", urlString: cashierURL)
        }
        .task { await loadAll(kw: "") }
    }

    @ViewBuilder
    private var content: some View {
        if payState != nil {
            MallPayResultContent(
                // payState 是可选 @State，这里包一层 Binding 供支付结果页读写
                pay: Binding(
                    get: { payState ?? MallPayUi(orderId: "", payReturnUrl: "") },
                    set: { payState = $0 }
                ),
                onRefresh: { Task { await refreshPayStatus() } },
                onReopenCashier: { url in
                    cashierURL = url
                    showCashier = true
                },
                onBackToMall: resetToMall
            )
        } else if let bp = buyParams {
            MallConfirmOrderContent(params: bp) { pay, url in
                // 提交成功：进入支付结果态并打开收银台（与安卓 onOrderReady 一致）
                payState = pay
                cashierURL = url
                showCashier = true
            }
            .id("\(bp.itemId)-\(bp.skuId)-\(bp.controlKey)")
        } else if let p = detailProduct {
            MallDetailContent(product: p) { params in
                buyParams = params
            }
            .id(p.id)
        } else {
            MallListContent(
                keyword: $keyword,
                category: category,
                products: category == "all" ? products : products.filter { mallCategoryMatch($0.controlKey, category) },
                total: total,
                loading: loading,
                errorText: errorText,
                onSearch: {
                    let kw = keyword.trimmingCharacters(in: .whitespaces)
                    query = kw
                    category = "all"
                    Task { await loadAll(kw: kw) }
                },
                onCategory: { category = $0 },
                onRefresh: { Task { await loadAll(kw: query) } },
                onOpen: { detailProduct = $0 }
            )
        }
    }
}

/// 顶部返回栏（仿 ServiceNative.swift 的 NativeServiceHeader，因其为 private 故另写一份，命名避免冲突）
private struct MallBuyHeader: View {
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

// MARK: - ① 服务商城列表：双列宫格 + 分类胶囊 + 库存/售罄标识（与安卓 1.1.22 一致）

private struct MallListContent: View {
    @Binding var keyword: String
    let category: String
    let products: [MallProduct]
    let total: Int
    let loading: Bool
    let errorText: String?
    let onSearch: () -> Void
    let onCategory: (String) -> Void
    let onRefresh: () -> Void
    let onOpen: (MallProduct) -> Void

    var body: some View {
        VStack(spacing: 0) {
            // 搜索栏
            HStack(spacing: 8) {
                TextField("搜索商品，如 保养 / 脚垫", text: $keyword)
                    .font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, 14).frame(height: 40)
                    .background(AppColor.card).clipShape(Capsule())
                    .overlay(Capsule().stroke(AppColor.border, lineWidth: 1))
                MallSmallButton(title: "搜索", enabled: !loading, action: onSearch)
            }
            .padding(.horizontal, 14).padding(.vertical, 4)

            // 分类胶囊：全部 / 快递到家(013) / 到店服务(012) / 服务权益(016、017) / 到店快递(023)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(Array([("all", "全部"), ("013", "快递到家"), ("012", "到店服务"), ("016", "服务权益"), ("023", "到店/快递")].enumerated()), id: \.offset) { _, item in
                        let on = category == item.0
                        Button(action: { onCategory(item.0) }) {
                            Text(item.1)
                                .font(.system(size: 11, weight: .heavy))
                                .foregroundColor(on ? .white : AppColor.text2)
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(on ? AppColor.brand : AppColor.card)
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(on ? AppColor.brand : AppColor.border, lineWidth: 1))
                        }
                    }
                }
                .padding(.horizontal, 14).padding(.vertical, 6)
            }

            if loading && products.isEmpty {
                MallSkeletonGrid()
            } else if errorText != nil && products.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    Text(errorText ?? "")
                        .font(.system(size: 12.5)).foregroundColor(AppColor.orange)
                        .multilineTextAlignment(.center)
                    SoftButton(title: "重新读取", action: onRefresh, height: 38).frame(width: 120)
                }
                .padding(20)
                Spacer()
            } else if products.isEmpty {
                Spacer()
                Text("没有找到相关商品").font(.system(size: 12.5)).foregroundColor(AppColor.sub)
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        HStack {
                            Text("共 \(total) 件商品 · 点击商品卡查看详情并购买")
                                .font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                            Spacer()
                            SoftButton(title: loading ? "刷新中…" : "刷新", action: onRefresh,
                                       bg: AppColor.card, fg: AppColor.text2, height: 28, disabled: loading)
                                .frame(width: 68)
                        }
                        .padding(.horizontal, 2).padding(.top, 2)

                        if let err = errorText {
                            Text(err).font(.system(size: 11)).foregroundColor(AppColor.orange)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(products) { p in
                                MallProductCard(p: p) { onOpen(p) }
                            }
                        }

                        Text("点击商品卡查看详情并购买 · 下单后在领克收银台完成支付")
                            .font(.system(size: 10)).foregroundColor(AppColor.sub)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 2)
                    }
                    .padding(.horizontal, 14).padding(.bottom, 24)
                }
            }
        }
    }
}

/// 商品卡（与安卓 MallProductCard 一致）：角标、价格、库存标签、「购买 ›」入口、售罄遮罩
private struct MallProductCard: View {
    let p: MallProduct
    let onClick: () -> Void

    private var soldOut: Bool { p.saleableNum <= 0 }

    private var stockText: String {
        if soldOut { return "已售罄" }
        if p.saleableNum <= 10 { return "仅剩 \(p.saleableNum) 件" }
        return "有货"
    }

    private var stockColor: Color {
        if soldOut { return AppColor.sub }
        if p.saleableNum <= 10 { return AppColor.orange }
        return AppColor.greenInk
    }

    private var stockBg: Color {
        if soldOut { return AppColor.slateBg }
        if p.saleableNum <= 10 { return AppColor.orangeBg }
        return AppColor.greenBg
    }

    var body: some View {
        Button(action: onClick) {
            AppCard(padding: 0, radius: 18) {
                VStack(alignment: .leading, spacing: 0) {
                    // 商品图 + 服务方式角标 + 售罄遮罩
                    ZStack(alignment: .topLeading) {
                        LinearGradient(colors: [AppColor.brandSoft, AppColor.bg], startPoint: .top, endPoint: .bottom)
                        AsyncImage(url: URL(string: p.image)) { img in
                            img.resizable().aspectRatio(contentMode: .fill)
                        } placeholder: {
                            Color.clear
                        }
                        if !mallWayLabel(p.controlKey).isEmpty {
                            Text(mallWayLabel(p.controlKey))
                                .font(.system(size: 9, weight: .heavy))
                                .foregroundColor(AppColor.text2)
                                .lineLimit(1)
                                .padding(.horizontal, 6).padding(.vertical, 3)
                                .background(Color.white.opacity(0.92))
                                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                .padding(7)
                        }
                        if soldOut {
                            ZStack {
                                Color.black.opacity(0x59 / 255.0).ignoresSafeArea()
                                Text("已售罄").font(.system(size: 12, weight: .heavy)).foregroundColor(.white)
                            }
                        }
                    }
                    .frame(height: 112)
                    .frame(maxWidth: .infinity)
                    .clipped()

                    VStack(alignment: .leading, spacing: 0) {
                        Text(p.name)
                            .font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.ink)
                            .lineLimit(2).multilineTextAlignment(.leading)
                            .frame(height: 32, alignment: .top)
                        Spacer().frame(height: 3)
                        Text(p.advertise.isEmpty ? "领克服务商城官方商品" : p.advertise)
                            .font(.system(size: 10)).foregroundColor(AppColor.sub)
                            .lineLimit(2).multilineTextAlignment(.leading)
                            .frame(height: 26, alignment: .top)
                        Spacer().frame(height: 5)
                        HStack {
                            Text(mallPriceShort(p.priceCents))
                                .font(.system(size: 15, weight: .heavy)).foregroundColor(AppColor.orange)
                                .lineLimit(1)
                            Spacer()
                            Text(stockText)
                                .font(.system(size: 9, weight: .heavy)).foregroundColor(stockColor)
                                .padding(.horizontal, 6).padding(.vertical, 3)
                                .background(stockBg).clipShape(Capsule())
                        }
                        Spacer().frame(height: 6)
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(soldOut ? AppColor.slateBg : AppColor.brandSoft)
                            Text(soldOut ? "已售罄" : "购买 ›")
                                .font(.system(size: 11, weight: .heavy))
                                .foregroundColor(soldOut ? AppColor.sub : AppColor.brand)
                        }
                        .frame(height: 30)
                        .frame(maxWidth: .infinity)
                    }
                    .padding(10)
                }
            }
        }
        .buttonStyle(PlainButtonStyle())
    }
}

/// 加载骨架（与安卓 MallSkeletonGrid 一致）
private struct MallSkeletonGrid: View {
    var body: some View {
        VStack(spacing: 10) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(0..<4, id: \.self) { _ in
                    VStack(alignment: .leading, spacing: 0) {
                        RoundedRectangle(cornerRadius: 0).fill(AppColor.slateBg).frame(height: 112)
                        VStack(alignment: .leading, spacing: 7) {
                            RoundedRectangle(cornerRadius: 5).fill(AppColor.slateBg).frame(height: 12)
                            RoundedRectangle(cornerRadius: 5).fill(AppColor.slateBg).frame(height: 10)
                            RoundedRectangle(cornerRadius: 5).fill(AppColor.slateBg).frame(height: 14)
                            RoundedRectangle(cornerRadius: 10).fill(AppColor.slateBg).frame(height: 30)
                        }
                        .padding(10)
                    }
                    .frame(maxWidth: .infinity)
                    .background(AppColor.card)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AppColor.border, lineWidth: 1))
                }
            }
            HStack(spacing: 7) {
                ProgressView().progressViewStyle(CircularProgressViewStyle(tint: AppColor.brand)).scaleEffect(0.8)
                Text("正在读取服务商城…").font(.system(size: 11.5)).foregroundColor(AppColor.sub)
            }
            .padding(.top, 4)
            Spacer()
        }
        .padding(.horizontal, 14).padding(.top, 6)
    }
}

/// 搜索按钮（与安卓 MallSmallButton 一致）
private struct MallSmallButton: View {
    let title: String
    var enabled: Bool = true
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .heavy))
                .foregroundColor(enabled ? AppColor.brand : AppColor.sub)
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(enabled ? AppColor.brandSoft : AppColor.slateBg)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .disabled(!enabled)
    }
}

// MARK: - ② 商品详情：大图 + 规格 + 服务方式 + 数量 + 立即购买（与安卓 1.1.22 一致）

private struct MallDetailContent: View {
    @EnvironmentObject var model: AppModel
    let product: MallProduct
    let onBuy: (MallBuyParams) -> Void

    @State private var loading = true
    @State private var errorText: String? = nil
    @State private var basic: [String: Any]? = nil
    @State private var item: [String: Any]? = nil
    @State private var skus: [MallSku] = []
    @State private var selectedSkuId = ""
    @State private var dynamic: [String: Any]? = nil
    @State private var selectedControlKey = ""
    @State private var quantity = 1
    @State private var desc = ""

    // MARK: 派生值（与安卓详情页计算一致）

    private var itemExtra: [String: Any] { (item?["extra"] as? [String: Any]) ?? [:] }

    private var sku: MallSku? { skus.first(where: { $0.id == selectedSkuId }) ?? skus.first }

    private var skuCk: String {
        if let s = sku, !s.controlKey.isEmpty { return s.controlKey }
        let ck = mallString(itemExtra, "controlKey")
        return ck.isEmpty ? product.controlKey : ck
    }

    private var isOta: Bool { ["014", "015", "018"].contains(skuCk) }

    private var priceCents: Int64 {
        if let p = mallInt64(dynamic, "price"), p > 0 { return p }
        if let p = sku?.price, p > 0 { return p }
        return product.priceCents
    }

    private var origCents: Int64 {
        if let p = mallInt64(dynamic, "originalPrice"), p > 0 { return p }
        if let p = sku?.originalPrice, p > 0 { return p }
        return product.originalPriceCents
    }

    private var stock: Int {
        if let s = mallInt(dynamic, "selectedSkuStock"), s >= 0 { return s }
        return mallIntOr(item, "totalSaleableNum", product.saleableNum)
    }

    private var saleable: Bool {
        mallStringOr(itemExtra, "isShowOnTheFrontEnd", "1") != "0"
            && mallIntOr(item, "status", 1) == 1
            && (sku?.saleStatus ?? "true") != "false"
    }

    private var maxQty: Int { min(max(stock, 1), 99) }

    private var heroUrl: String {
        if let img = sku?.image, !img.isEmpty { return img }
        return mallStringOr(item, "mainImage", product.image)
    }

    /// 023 需先选择「预约到店 / 快递到家」之一
    private var methodChosen: Bool { skuCk != "023" || !selectedControlKey.isEmpty }

    private var canBuy: Bool { saleable && stock > 0 && methodChosen && !isOta }

    /// 012/016/017/023 仅限车主购买
    private var onlyCarOwner: Bool { ["012", "016", "023", "017"].contains(skuCk) }

    private var buyText: String {
        if isOta { return "前往 OTA 购买" }
        if !saleable { return "已下架" }
        if stock <= 0 { return "已售罄" }
        if !methodChosen { return "请选择服务方式" }
        return "立即购买"
    }

    /// 商品参数（otherAttributes 分组展平，按 key 去重；与安卓一致）
    private var paramRows: [(String, String)] {
        var rows: [(String, String)] = []
        let groups = (item?["otherAttributes"] as? [[String: Any]]) ?? []
        for g in groups {
            for a in (g["otherAttributes"] as? [[String: Any]]) ?? [] {
                let k = mallString(a, "attrKey")
                let v = mallString(a, "attrVal")
                if !k.isEmpty && !v.isEmpty && !rows.contains(where: { $0.0 == k }) {
                    rows.append((k, v))
                }
            }
        }
        return rows
    }

    // MARK: 加载

    private func load() async {
        loading = true
        errorText = nil
        do {
            let d = try await H5ServiceApi.mallBasic(itemId: product.id)
            basic = d
            let it = d["item"] as? [String: Any] ?? [:]
            item = it
            let itExtra = it["extra"] as? [String: Any] ?? [:]
            let itemCk: String = {
                let s = mallString(itExtra, "controlKey")
                return s.isEmpty ? product.controlKey : s
            }()
            var list: [MallSku] = []
            for o in (d["skuList"] as? [[String: Any]]) ?? [] {
                let ex = o["extra"] as? [String: Any] ?? [:]
                var attrs: [String] = []
                for a in (o["attributes"] as? [[String: Any]]) ?? [] {
                    let k = mallString(a, "attrKey")
                    let v = mallString(a, "attrVal")
                    if !v.isEmpty { attrs.append(k.isEmpty ? v : "\(k)：\(v)") }
                }
                var ck = mallString(ex, "controlKey")
                if ck.isEmpty { ck = itemCk }
                var pf = mallString(ex, "productForm")
                if pf.isEmpty { pf = mallString(itExtra, "productForm") }
                list.append(MallSku(
                    id: mallString(o, "id"),
                    name: mallStringOr(o, "name", mallStringOr(it, "name", "商品")),
                    price: mallInt64Or(o, "price", 0),
                    originalPrice: mallInt64Or(o, "originalPrice", 0),
                    image: mallString(o, "image"),
                    attrs: attrs,
                    controlKey: ck,
                    productForm: pf,
                    saleStatus: mallStringOr(ex, "saleStatus", "true"),
                    extra: ex
                ))
            }
            skus = list
            if let first = list.first {
                selectedSkuId = first.id
                selectedControlKey = first.controlKey == "023" ? "" : first.controlKey
            }
            // 图文详情失败不影响主流程（与安卓一致）
            do {
                let det = try await H5ServiceApi.mallDetail(itemId: product.id)
                let wap = mallString(det["itemDetailInfo"] as? [String: Any], "wapDetail")
                desc = String(mallStripHtml(wap).prefix(1500))
            } catch {
                desc = ""
            }
        } catch {
            let msg = error.localizedDescription
            errorText = msg.isEmpty ? "读取商品详情失败" : msg
        }
        loading = false
    }

    /// 选中 SKU 的实时价格/库存（与安卓 LaunchedEffect(selectedSkuId) 一致）
    private func loadDynamic() async {
        guard !selectedSkuId.isEmpty else { return }
        dynamic = nil
        do {
            dynamic = try await H5ServiceApi.mallDynamic(itemId: product.id, skuId: selectedSkuId)
        } catch {
            dynamic = nil
        }
    }

    private func buyNow() {
        if isOta {
            // iOS 差异：安卓跳官方 OTA 下单网页；iOS 仅提示到领克官方 App 下单
            model.toast("请在领克官方 App 下单")
            return
        }
        if !model.loggedIn {
            model.toast("请先登录")
            return
        }
        if onlyCarOwner && model.vehicle.vin.isEmpty {
            model.toast("该商品仅限车主购买，请先绑定车辆")
            return
        }
        if !canBuy {
            model.toast(buyText)
            return
        }
        guard let s = sku else { return }
        onBuy(MallBuyParams(
            itemId: product.id,
            skuId: s.id,
            quantity: quantity,
            controlKey: selectedControlKey,
            itemName: mallStringOr(item, "name", product.name),
            skuLabel: s.attrs.joined(separator: " / "),
            image: heroUrl,
            priceCents: priceCents,
            productForm: s.productForm,
            priceProtect: mallStringOr(itemExtra, "priceProtect", "false"),
            skuControlKey: skuCk
        ))
    }

    var body: some View {
        Group {
            if loading {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("正在读取商品详情…").font(.system(size: 12)).foregroundColor(AppColor.sub)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let err = errorText, !err.isEmpty {
                VStack(spacing: 10) {
                    Text(err).font(.system(size: 12.5)).foregroundColor(AppColor.orange).multilineTextAlignment(.center)
                    SoftButton(title: "重新读取", action: { Task { await load() } }, height: 38).frame(width: 120)
                }
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if skus.isEmpty {
                VStack {
                    Spacer()
                    Text("商品信息不完整，暂无法购买").font(.system(size: 12.5)).foregroundColor(AppColor.sub)
                    Spacer()
                }
            } else {
                detailBody
            }
        }
        .task { await load() }
        .onChange(of: selectedSkuId) { _ in
            Task { await loadDynamic() }
        }
        .onChange(of: maxQty) { mv in
            if quantity > mv { quantity = mv }
        }
    }

    private var detailBody: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(spacing: 10) {
                    // 大图 + 角标
                    AsyncImage(url: URL(string: heroUrl)) { img in
                        img.resizable().aspectRatio(contentMode: .fill)
                    } placeholder: {
                        LinearGradient(colors: [AppColor.brandSoft, AppColor.bg], startPoint: .top, endPoint: .bottom)
                    }
                    .frame(height: 240)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(alignment: .bottomLeading) {
                        HStack(spacing: 6) {
                            MallOverlayChip(text: skuCk == "023" ? "到店 / 快递可选" : mallWayLabel(skuCk))
                            MallOverlayChip(text: "官方品质保障")
                            if skuCk == "013" { MallOverlayChip(text: "顺丰包邮") }
                        }
                        .padding(12)
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 2)

                    // 名称 / 广告语 / 价格 / 库存 / 标签
                    AppCard(padding: 13, radius: 18) {
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(alignment: .top) {
                                Text(mallStringOr(item, "name", product.name))
                                    .font(.system(size: 19, weight: .heavy)).foregroundColor(AppColor.ink)
                                    .lineSpacing(6)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if skuCk != "023" {
                                    PillText(text: mallWayLabel(skuCk), color: AppColor.text2, bg: AppColor.slateBg)
                                }
                            }
                            if !product.advertise.isEmpty {
                                Spacer().frame(height: 4)
                                Text(product.advertise).font(.system(size: 11.5)).foregroundColor(AppColor.sub).lineSpacing(4)
                            }
                            Spacer().frame(height: 9)
                            HStack {
                                Text(mallMoney(priceCents)).font(.system(size: 22, weight: .heavy)).foregroundColor(AppColor.orange)
                                if origCents > priceCents {
                                    Text(mallMoney(origCents))
                                        .font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                                        .strikethrough()
                                        .padding(.leading, 8)
                                }
                                Spacer()
                                let stockLabel = stock <= 0 ? "已售罄" : (stock <= 10 ? "仅剩 \(stock) 件" : "有货")
                                MallTag(
                                    text: stockLabel,
                                    color: stock <= 0 ? AppColor.sub : (stock <= 10 ? AppColor.orange : AppColor.greenInk),
                                    bg: stock <= 0 ? AppColor.slateBg : (stock <= 10 ? AppColor.orangeBg : AppColor.greenBg)
                                )
                            }
                            Spacer().frame(height: 8)
                            HStack(spacing: 6) {
                                PillText(text: "官方品质保障", color: AppColor.blue, bg: AppColor.blueBg)
                                if skuCk == "013" {
                                    PillText(text: "快递到家", color: AppColor.greenInk, bg: AppColor.greenBg)
                                }
                                if mallStringOr(itemExtra, "priceProtect", "false") == "true" {
                                    PillText(text: "价格保护", color: AppColor.orange, bg: AppColor.orangeBg)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 14)

                    // 规格 / 服务方式 / 数量
                    AppCard(padding: 13, radius: 18) {
                        VStack(alignment: .leading, spacing: 0) {
                            HStack {
                                Text("规格").font(.system(size: 11.5, weight: .bold)).foregroundColor(AppColor.sub)
                                Spacer()
                                Text(skus.count > 1 ? "请选择规格" : "已选")
                                    .font(.system(size: 10.5, weight: .bold)).foregroundColor(AppColor.brand)
                            }
                            Spacer().frame(height: 8)
                            if skus.count > 1 {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 6) {
                                        ForEach(skus, id: \.id) { s in
                                            let on = s.id == selectedSkuId
                                            let label = s.attrs.joined(separator: " / ")
                                            Button(action: {
                                                selectedSkuId = s.id
                                                quantity = 1
                                            }) {
                                                Text((on ? "✓ " : "") + (label.isEmpty ? s.name : label))
                                                    .font(.system(size: 11, weight: .bold))
                                                    .foregroundColor(on ? AppColor.brand : AppColor.text2)
                                                    .lineLimit(2).multilineTextAlignment(.leading)
                                                    .padding(.horizontal, 10).padding(.vertical, 7)
                                                    .background(on ? AppColor.blueBg : AppColor.card)
                                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                        .stroke(on ? AppColor.brand : AppColor.border, lineWidth: 1))
                                            }
                                            .buttonStyle(PlainButtonStyle())
                                        }
                                    }
                                }
                            } else if let s = sku {
                                let attrs = s.attrs.joined(separator: " · ")
                                Text("✓ \(attrs.isEmpty ? s.name : attrs)")
                                    .font(.system(size: 11, weight: .bold)).foregroundColor(AppColor.brand)
                                    .padding(.horizontal, 10).padding(.vertical, 7)
                                    .background(AppColor.blueBg)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(AppColor.brand.opacity(0.5), lineWidth: 1))
                            }
                            Spacer().frame(height: 9)
                            Rectangle().fill(AppColor.line).frame(height: 1)
                            Spacer().frame(height: 9)

                            Text("服务方式").font(.system(size: 11.5, weight: .bold)).foregroundColor(AppColor.sub)
                            Spacer().frame(height: 6)
                            if skuCk == "023" {
                                // 023：预约到店 / 快递到家 二选一（与安卓一致）
                                HStack(spacing: 7) {
                                    ForEach(Array([("012", "预约到店"), ("013", "快递到家")].enumerated()), id: \.offset) { _, item in
                                        let on = selectedControlKey == item.0
                                        Button(action: { selectedControlKey = item.0 }) {
                                            Text(item.1)
                                                .font(.system(size: 11.5, weight: .heavy))
                                                .foregroundColor(on ? AppColor.brand : AppColor.text2)
                                                .frame(maxWidth: .infinity)
                                                .frame(height: 36)
                                                .background(on ? AppColor.blueBg : AppColor.card)
                                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                    .stroke(on ? AppColor.brand : AppColor.border, lineWidth: 1))
                                        }
                                        .buttonStyle(PlainButtonStyle())
                                    }
                                }
                                if selectedControlKey.isEmpty {
                                    Spacer().frame(height: 5)
                                    Text("该商品支持预约到店或快递到家，请选择其中一种")
                                        .font(.system(size: 10.5)).foregroundColor(AppColor.orange)
                                } else {
                                    Spacer().frame(height: 5)
                                    Text(mallWayDesc(selectedControlKey))
                                        .font(.system(size: 10.5)).foregroundColor(AppColor.sub).lineSpacing(3)
                                }
                            } else {
                                HStack {
                                    PillText(text: mallWayLabel(skuCk), color: AppColor.brand, bg: AppColor.blueBg)
                                    Text(mallWayDesc(skuCk))
                                        .font(.system(size: 10.5)).foregroundColor(AppColor.sub).lineSpacing(3)
                                        .padding(.leading, 8)
                                    Spacer(minLength: 0)
                                }
                            }
                            Spacer().frame(height: 9)
                            Rectangle().fill(AppColor.line).frame(height: 1)
                            Spacer().frame(height: 9)

                            // 数量步进器
                            HStack {
                                Text("购买数量").font(.system(size: 11.5, weight: .bold)).foregroundColor(AppColor.sub)
                                Spacer()
                                HStack(spacing: 0) {
                                    Button(action: { if quantity > 1 { quantity -= 1 } }) {
                                        Image(systemName: "minus").font(.system(size: 13, weight: .bold))
                                            .foregroundColor(quantity > 1 ? AppColor.text2 : AppColor.sub.opacity(0.45))
                                            .frame(width: 32, height: 30)
                                    }
                                    .disabled(quantity <= 1)
                                    Text("\(quantity)")
                                        .font(.system(size: 13, weight: .heavy)).foregroundColor(AppColor.ink)
                                        .frame(width: 36, height: 30)
                                    Button(action: { if quantity < maxQty { quantity += 1 } }) {
                                        Image(systemName: "plus").font(.system(size: 13, weight: .bold))
                                            .foregroundColor(quantity < maxQty ? AppColor.text2 : AppColor.sub.opacity(0.45))
                                            .frame(width: 32, height: 30)
                                    }
                                    .disabled(quantity >= maxQty)
                                }
                                .background(AppColor.card)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(AppColor.border, lineWidth: 1))
                            }
                        }
                    }
                    .padding(.horizontal, 14)

                    // 适配车辆
                    AppCard(padding: 13, radius: 18) {
                        HStack(spacing: 10) {
                            IconTile(systemName: "car.fill", tint: AppColor.blue, bg: AppColor.blueBg, size: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(model.vehicle.vin.isEmpty ? "尚未绑定车辆" : "适配车辆 · \(model.vehicle.model)")
                                    .font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.ink)
                                Text(vehicleHint)
                                    .font(.system(size: 10.5)).foregroundColor(AppColor.sub).lineSpacing(3)
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    .padding(.horizontal, 14)

                    // 商品参数
                    if !paramRows.isEmpty {
                        AppCard(padding: 13, radius: 18) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("商品参数").font(.system(size: 11.5, weight: .bold)).foregroundColor(AppColor.sub)
                                Spacer().frame(height: 6)
                                ForEach(Array(paramRows.prefix(8).enumerated()), id: \.offset) { _, row in
                                    HStack(alignment: .top) {
                                        Text(row.0)
                                            .font(.system(size: 11.5)).foregroundColor(AppColor.sub)
                                            .frame(width: 74, alignment: .leading)
                                        Text(row.1)
                                            .font(.system(size: 11.5, weight: .semibold)).foregroundColor(AppColor.ink)
                                            .lineSpacing(4)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                    }

                    // 商品详情（图文转纯文本）
                    if !desc.isEmpty {
                        AppCard(padding: 13, radius: 18) {
                            VStack(alignment: .leading, spacing: 0) {
                                Text("商品详情").font(.system(size: 11.5, weight: .bold)).foregroundColor(AppColor.sub)
                                Spacer().frame(height: 6)
                                Text(desc).font(.system(size: 11.5)).foregroundColor(AppColor.text2).lineSpacing(6)
                            }
                        }
                        .padding(.horizontal, 14)
                    }
                }
                .padding(.bottom, 98)
            }

            // 底部合计 + 立即购买
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("合计（含运费）").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                    Text(mallMoney(priceCents * Int64(quantity)))
                        .font(.system(size: 19, weight: .heavy)).foregroundColor(AppColor.orange)
                }
                Spacer()
                MallBuyButton(title: buyText, enabled: canBuy || isOta, action: buyNow)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(AppColor.card)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppColor.border, lineWidth: 1))
            .padding(14)
        }
    }

    private var vehicleHint: String {
        if model.vehicle.vin.isEmpty { return "仅限车主购买的商品需先绑定车辆" }
        if skuCk == "013" { return "\(model.vehicle.plate) · 物流配送以收货地址为准" }
        return "\(model.vehicle.plate) · 该商品将绑定此车辆"
    }
}

/// 大图角标（与安卓 MallOverlayChip 一致）
private struct MallOverlayChip: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 9.5, weight: .heavy)).foregroundColor(AppColor.text2)
            .lineLimit(1)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(Color.white.opacity(0.94))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

/// 无圆点库存/方式标签（对应安卓 AppPill(dot = null)）
private struct MallTag: View {
    let text: String
    let color: Color
    let bg: Color
    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .heavy)).foregroundColor(color)
            .lineLimit(1)
            .padding(.horizontal, 6).padding(.vertical, 3)
            .background(bg).clipShape(Capsule())
    }
}

/// 主按钮（与安卓 MallPrimaryButton 一致）
private struct MallBuyButton: View {
    let title: String
    var enabled: Bool = true
    var height: CGFloat = 44
    var fontSize: CGFloat = 14
    var fill: Bool = false
    var fixedWidth: CGFloat? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: fontSize, weight: .heavy))
                .foregroundColor(enabled ? .white : AppColor.sub)
                .lineLimit(1)
                .padding(.horizontal, 18)
                .frame(maxWidth: fill ? .infinity : nil)
                .frame(width: fixedWidth)
                .frame(height: height)
                .background(enabled ? AppColor.brand : AppColor.slateBg)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .contentShape(Rectangle())
        }
        .disabled(!enabled)
    }
}

// MARK: - ③ 确认订单：步骤条 + 地址/车辆 + 商品 + 金额明细 + 积分抵扣 + 协议 + 提交（与安卓 1.1.22 一致）

private struct MallConfirmOrderContent: View {
    @EnvironmentObject var model: AppModel
    let params: MallBuyParams
    let onOrderReady: (MallPayUi, String) -> Void

    @State private var loading = true
    @State private var errorText: String? = nil
    @State private var render: MallRenderInfo? = nil
    @State private var selectedAddressId = ""
    @State private var coOn = false
    @State private var coIntegral = 0
    @State private var coMax = 0
    @State private var reRendering = false
    @State private var submitting = false
    @State private var submitError: String? = nil
    @State private var showAddressDialog = false
    @State private var agreementChecked = false
    @State private var showAgreementDialog = false
    @State private var agreementLoading = false
    @State private var agreementText = ""

    /// 016 服务协议 code（与安卓 1.1.22 一致，写死 lynkco_warranty_agreement）
    private let agreementCode = "lynkco_warranty_agreement"

    private var payText: String {
        if let name = render?.line?.agreementName, !name.isEmpty { return name }
        return "服务协议"
    }

    // MARK: render-order

    /// 拉取确认订单预览；reset=true 用于首次加载（与安卓 loadRender 一致）
    private func loadRender(coParam: [String: Any]?, reset: Bool) async throws {
        let data = try await H5ServiceApi.mallRenderOrder(body: mallBuildRenderBody(coParam))
        let info = mallParseRender(data)
        render = info
        if reset || selectedAddressId.isEmpty || !info.addresses.contains(where: { $0.id == selectedAddressId }) {
            selectedAddressId = info.defaultAddressId.isEmpty ? (info.addresses.first?.id ?? "") : info.defaultAddressId
        }
        if reset {
            coOn = info.coDeductFee > 0
            coIntegral = info.coChosen > 0 ? info.coChosen : info.coPoint
            coMax = max(info.coMax, info.coPoint, coIntegral)
        } else {
            coOn = info.coDeductFee > 0
            if coOn { coIntegral = info.coChosen > 0 ? info.coChosen : coIntegral }
            coMax = max(info.coMax, coMax, info.coPoint)
        }
        errorText = nil
    }

    /// Co 积分抵扣开关：切换时重新调用 render-order（与安卓一致）
    private func toggleCo(_ on: Bool) {
        if reRendering || loading { return }
        reRendering = true
        Task {
            do {
                var p: [String: Any] = ["use": on]
                if on { p["chosenIntegral"] = max(coMax, 1) }
                try await loadRender(coParam: p, reset: false)
            } catch {
                let msg = error.localizedDescription
                model.toast(msg.isEmpty ? "更新抵扣金额失败" : msg)
            }
            reRendering = false
        }
    }

    /// 打开协议弹窗并读取协议全文（与安卓 openAgreement 一致）
    private func openAgreement() {
        showAgreementDialog = true
        if !agreementText.isEmpty { return }
        agreementLoading = true
        Task {
            do {
                let info = try await H5ServiceApi.mallAgreementInfo(code: agreementCode)
                let t = mallStripHtml(mallString(info, "content"))
                agreementText = t.isEmpty ? "暂无协议内容" : t
            } catch {
                let msg = error.localizedDescription
                agreementText = msg.isEmpty ? "协议读取失败" : msg
            }
            agreementLoading = false
        }
    }

    /// 012/016 限购校验 + 016 协议读取上报（与安卓 submit 前置校验一致）
    private func runPreSubmitChecks(_ info: MallRenderInfo) async throws {
        if ["012", "016"].contains(params.controlKey) {
            do {
                let bought = try await H5ServiceApi.mallPurchasedQuantity(skuId: params.skuId, customerVin: model.vehicle.vin)
                let limit = info.line?.userLimitedBuy ?? -1
                if limit >= 0 {
                    let remain = limit - bought
                    if remain <= 0 { throw NativeServiceError.message("该商品已达购买上限") }
                    let single = info.line?.singleOrderSkuLimit ?? 0
                    let maxAllowed = (single > 0 && remain > single) ? single : remain
                    if params.quantity > maxAllowed {
                        throw NativeServiceError.message("当前购买数量已超过最大购买数量 \(maxAllowed)")
                    }
                }
            } catch {
                // 与安卓一致：仅自造的限购错误阻断下单；已购数量接口本身失败不阻断
                let m = error.localizedDescription
                if m.contains("上限") || m.contains("最大购买数量") { throw error }
            }
        }
        if params.controlKey == "016" {
            // 016 提交前按官方逻辑读取并上报协议（与安卓一致）
            let ag = try await H5ServiceApi.mallAgreementInfo(code: agreementCode)
            if mallIntOr(ag, "status", 0) == 1 {
                _ = try await H5ServiceApi.mallAgreementReport(
                    code: agreementCode,
                    channelCode: mallString(ag, "channelCode"),
                    channelName: mallString(ag, "channelName")
                )
            }
        }
    }

    private func submit() {
        guard let info = render else { return }
        if submitting { return }
        if !info.canBuy {
            model.toast(info.canBuyMessage.isEmpty ? "当前订单暂不可购买" : info.canBuyMessage)
            return
        }
        if params.controlKey == "013" && selectedAddressId.isEmpty {
            model.toast("请先选择收货地址")
            return
        }
        if params.controlKey != "013" && model.vehicle.vin.isEmpty {
            model.toast("请先绑定车辆后再购买")
            return
        }
        if params.controlKey == "016" && !agreementChecked {
            model.toast("请先阅读并勾选服务协议")
            return
        }
        submitting = true
        submitError = nil
        Task {
            do {
                try await runPreSubmitChecks(info)
                let body = mallBuildSubmitBody(info, addressId: selectedAddressId, coOn: coOn, coIntegral: coIntegral)
                let requestId = try await H5ServiceApi.mallSubmitOrder(body: body)
                if requestId.isEmpty { throw NativeServiceError.message("下单请求未返回结果，请稍后重试") }
                // 轮询下单结果：最多 30 次；0000 处理中等 800ms；0001 取订单号；其他 code 报错（与安卓一致）
                var orderId = ""
                for _ in 0..<30 {
                    let res = try await H5ServiceApi.mallOrderResult(requestId: requestId)
                    let code = mallString(res, "code")
                    if code == "0001" {
                        if let arr = res["data"] as? [Any], let first = arr.first { orderId = "\(first)" }
                        if orderId.isEmpty { orderId = mallString(res, "data") }
                        break
                    }
                    if code == "0000" {
                        try? await Task.sleep(nanoseconds: 800_000_000)
                        continue
                    }
                    let e = mallString(res, "error")
                    if !e.isEmpty { throw NativeServiceError.message(e) }
                    let m = mallString(res, "message")
                    throw NativeServiceError.message(m.isEmpty ? "订单创建失败（\(code)）" : m)
                }
                if orderId.isEmpty { throw NativeServiceError.message("订单创建超时，请稍后在领克 App 查看订单") }
                let tradeStation = info.line?.tradeStationId ?? ""
                let payReturnUrl = "https://app.lynkco.com/app-h5/dist/web/pages/attachment-mall/pay/page-payWait.html?orderId=\(orderId)&vin=\(model.vehicle.vin)&type=\(tradeStation)"
                let payUrl = try await H5ServiceApi.mallToPay(orderId: orderId, payReturnUrl: payReturnUrl)
                if payUrl.isEmpty { throw NativeServiceError.message("获取收银台地址失败，请稍后重试") }
                let address = info.addresses.first(where: { $0.id == selectedAddressId })
                let receiver: String
                if params.controlKey == "013", let a = address {
                    receiver = "\(a.name) \(mallMaskMobile(a.mobile))"
                } else {
                    receiver = [model.vehicle.model, model.vehicle.plate].filter { !$0.isEmpty }.joined(separator: " · ")
                }
                let payUi = MallPayUi(
                    orderId: orderId,
                    payReturnUrl: payReturnUrl,
                    paid: nil,
                    checking: true,
                    payError: nil,
                    amountText: mallMoney(info.totalFee),
                    itemSummary: "\(info.line?.skuName ?? params.itemName) × \(params.quantity)",
                    receiverText: receiver,
                    deliveryText: mallWayLabel(params.controlKey)
                )
                onOrderReady(payUi, payUrl)
            } catch {
                let msg = error.localizedDescription
                submitError = msg.isEmpty ? "提交订单失败，请稍后重试" : msg
            }
            submitting = false
        }
    }

    // MARK: 提交体构造（与安卓 mallBuildSubmitBody 逐字段一致）

    private func mallBuildRenderBody(_ coParam: [String: Any]?) -> [String: Any] {
        let line: [String: Any] = [
            "skuId": mallNumericID(params.skuId),
            "itemId": mallNumericID(params.itemId),
            "quantity": params.quantity
        ]
        var body: [String: Any] = [
            "deviceSource": "APP",
            "orderSource": "product.detail.page",
            "orderLineList": [line],
            "extraParam": ["controlKey": params.controlKey, "qrCodeId": ""],
            "divisionIds": "110000,110100,110101",
            "buyConfig": ["lineGrouped": true, "multipleCoupon": true],
            "fullReductionCouponParam": [:]
        ]
        // 积分抵扣参数：未传时与安卓一致发 null
        body["buyMemberPointsDeductionParam"] = coParam ?? NSNull()
        return body
    }

    private func mallBuildSubmitBody(_ info: MallRenderInfo, addressId: String, coOn: Bool, coIntegral: Int) -> [String: Any] {
        let line = info.line
        var orderLine: [String: Any] = [
            "controlKey": params.controlKey,
            "itemId": mallNumericID(params.itemId),
            "skuId": mallNumericID(params.skuId),
            "quantity": params.quantity,
            "lineId": line?.lineId ?? params.skuId,
            "bizCode": line?.bizCode ?? "",
            "isGroup": info.isGroup || (line?.isGroup ?? false)
        ]
        orderLine["extra"] = [
            "attachSkuCode": line?.attachSkuCode ?? "",
            "couponCode": "",
            "reqSource": "03",
            "wxStaffId": "", "wxStaffName": "", "wxDealerId": "", "wxDealerName": ""
        ]

        let chosenAddress = info.addresses.first(where: { $0.id == addressId })
        var extraParam: [String: Any] = [
            "type": line?.tradeStationId ?? "",
            "lat": NSNull(), "lng": NSNull(),
            "cityName": "",
            "isGroup": info.isGroup || (line?.isGroup ?? false),
            "isSupportPriceProtection": params.priceProtect.isEmpty ? "false" : params.priceProtect,
            "giftShippingAddressId": info.giftCount > 0 ? (chosenAddress?.id ?? "") : ""
        ]
        if params.controlKey != "013" {
            extraParam["customerCarType"] = model.vehicle.model
            extraParam["customerVin"] = model.vehicle.vin
            extraParam["carMallOrderId"] = ""
            extraParam["itemType"] = 1
            if params.controlKey == "016" && model.vehicle.mileage >= 0 {
                extraParam["mileage"] = model.vehicle.mileage
            }
        }

        var co: [String: Any] = ["use": coOn]
        if coOn { co["chosenIntegral"] = coIntegral }

        let shopId = line.flatMap { Int64($0.shopId.trimmingCharacters(in: .whitespaces)) } ?? 1100000001
        let orderReq: [String: Any] = [
            "addressId": params.controlKey == "013" ? addressId : "",
            "appId": 8888,
            "deviceSource": "APP",
            "orderSource": "product.detail.page",
            "buyConfig": ["lineGrouped": true, "multipleCoupon": true],
            "orderList": [[
                "activityOrderList": [[
                    "orderLineGroups": [["orderLineList": [orderLine]]]
                ]],
                "shop": ["id": shopId]
            ]],
            "extraParam": extraParam,
            "fullReductionCouponParam": [:],
            "buyMemberPointsDeductionParam": co
        ]
        return ["orderRequestList": [orderReq]]
    }

    // MARK: 页面

    var body: some View {
        Group {
            if loading {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("正在确认订单…").font(.system(size: 12)).foregroundColor(AppColor.sub)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let err = errorText, !err.isEmpty {
                VStack(spacing: 10) {
                    Text(err).font(.system(size: 12.5)).foregroundColor(AppColor.orange).multilineTextAlignment(.center)
                    SoftButton(title: "重新读取", action: retryLoad, height: 38).frame(width: 120)
                }
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if render == nil {
                VStack {
                    Spacer()
                    Text("订单信息为空").font(.system(size: 12.5)).foregroundColor(AppColor.sub)
                    Spacer()
                }
            } else {
                confirmBody(info: render!)
            }
        }
        .task {
            loading = true
            errorText = nil
            do {
                try await loadRender(coParam: nil, reset: true)
            } catch {
                let msg = error.localizedDescription
                errorText = msg.isEmpty ? "读取订单信息失败" : msg
            }
            loading = false
        }
    }

    private func retryLoad() {
        loading = true
        errorText = nil
        Task {
            do {
                try await loadRender(coParam: nil, reset: true)
            } catch {
                let msg = error.localizedDescription
                errorText = msg.isEmpty ? "读取订单信息失败" : msg
            }
            loading = false
        }
    }

    @ViewBuilder
    private func confirmBody(info: MallRenderInfo) -> some View {
        let line = info.line
        let showAddress = params.controlKey == "013" || info.giftCount > 0
        let address = info.addresses.first(where: { $0.id == selectedAddressId })
            ?? info.addresses.first(where: { $0.isDefault })
            ?? info.addresses.first
        let displayTotal = info.totalFee > 0
            ? info.totalFee
            : info.skuTotalFee + (info.shipFeeVisible ? info.shipFee : 0)

        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(spacing: 10) {
                    MallOrderSteps()

                    // 收货地址（仅快递到家 013 或有赠品时显示；来源为账号已保存地址，暂不支持新增）
                    if showAddress {
                        AppCard(padding: 13, radius: 18) {
                            HStack(alignment: .top) {
                                IconTile(systemName: "location.fill", tint: AppColor.blue, bg: AppColor.blueBg, size: 34)
                                VStack(alignment: .leading, spacing: 0) {
                                    if address == nil {
                                        Text("暂无收货地址")
                                            .font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.orange)
                                        Spacer().frame(height: 3)
                                        Text("请先在领克 App 「我的 → 收货地址」中添加地址后再下单")
                                            .font(.system(size: 10.5)).foregroundColor(AppColor.sub).lineSpacing(3)
                                    } else if let a = address {
                                        HStack {
                                            Text(a.name).font(.system(size: 13, weight: .heavy)).foregroundColor(AppColor.ink)
                                            Text(mallMaskMobile(a.mobile))
                                                .font(.system(size: 11, weight: .semibold)).foregroundColor(AppColor.sub)
                                                .padding(.leading, 6)
                                            if a.isDefault {
                                                PillText(text: "默认", color: AppColor.blue, bg: AppColor.blueBg)
                                                    .padding(.leading, 6)
                                            }
                                        }
                                        Spacer().frame(height: 4)
                                        Text(a.full).font(.system(size: 10.5)).foregroundColor(AppColor.sub).lineSpacing(3)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                if !info.addresses.isEmpty {
                                    Button(action: { showAddressDialog = true }) {
                                        Text("更换 ›")
                                            .font(.system(size: 10.5, weight: .bold)).foregroundColor(AppColor.brand)
                                            .padding(.leading, 6).padding(.top, 2).padding(.bottom, 6)
                                    }
                                }
                            }
                        }
                    }

                    // 车辆信息（非快递到家）
                    if params.controlKey != "013" {
                        AppCard(padding: 13, radius: 18) {
                            HStack(spacing: 10) {
                                IconTile(systemName: "car.fill", tint: AppColor.blue, bg: AppColor.blueBg, size: 34)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("我的车辆").font(.system(size: 11, weight: .bold)).foregroundColor(AppColor.sub)
                                    Text("\(model.vehicle.model) · \(model.vehicle.plate)")
                                        .font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.ink)
                                    Text("VIN \(model.vehicle.vin)")
                                        .font(.system(size: 10)).foregroundColor(AppColor.sub).lineLimit(1)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }

                    // 商品摘要
                    AppCard(padding: 13, radius: 18) {
                        HStack(alignment: .top) {
                            AsyncImage(url: URL(string: (line?.skuImage.isEmpty == false ? line?.skuImage : nil) ?? params.image)) { img in
                                img.resizable().aspectRatio(contentMode: .fill)
                            } placeholder: {
                                AppColor.bg
                            }
                            .frame(width: 72, height: 72)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            VStack(alignment: .leading, spacing: 0) {
                                Text(line?.skuName ?? params.itemName)
                                    .font(.system(size: 13, weight: .heavy)).foregroundColor(AppColor.ink)
                                    .lineLimit(2).multilineTextAlignment(.leading).lineSpacing(5)
                                let specText = {
                                    let t = (line?.attrText ?? params.skuLabel).isEmpty ? mallWayLabel(params.controlKey) : (line?.attrText ?? params.skuLabel)
                                    return t
                                }()
                                if !specText.isEmpty {
                                    Spacer().frame(height: 3)
                                    Text(specText)
                                        .font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                                        .lineLimit(2).multilineTextAlignment(.leading).lineSpacing(3)
                                }
                                Spacer().frame(height: 5)
                                HStack {
                                    Text(mallMoney(line?.salePrice ?? params.priceCents))
                                        .font(.system(size: 14, weight: .heavy)).foregroundColor(AppColor.orange)
                                    Spacer()
                                    Text("× \(line?.quantity ?? params.quantity)")
                                        .font(.system(size: 11, weight: .bold)).foregroundColor(AppColor.sub)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                    }

                    // 金额明细
                    AppCard(padding: 13, radius: 18) {
                        VStack(spacing: 0) {
                            MallAmountRow(label: "商品金额", value: mallMoney(info.skuTotalFee))
                            if info.shipFeeVisible {
                                MallAmountRow(label: "运费", value: info.shipFee <= 0 ? "包邮" : mallMoney(info.shipFee),
                                              valueColor: info.shipFee <= 0 ? AppColor.greenInk : AppColor.ink)
                            }
                            if info.manHourVisible && info.manHourFee > 0 {
                                MallAmountRow(label: "服务工时费", value: mallMoney(info.manHourFee))
                            }
                            if info.platformDiscountFee > 0 {
                                MallAmountRow(label: "平台优惠", value: "−" + mallMoney(info.platformDiscountFee), valueColor: AppColor.orange)
                            }
                            if info.shopDiscountFee > 0 {
                                MallAmountRow(label: "店铺优惠", value: "−" + mallMoney(info.shopDiscountFee), valueColor: AppColor.orange)
                            }
                            if info.coPoint > 0 {
                                // Co 积分抵扣开关：切换时重新 render-order，实付随服务端返回更新
                                HStack {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text("Co 积分抵扣").font(.system(size: 11.5, weight: .bold)).foregroundColor(AppColor.sub)
                                        Text("可用 \(info.coPoint) 积分").font(.system(size: 9.5)).foregroundColor(AppColor.sub)
                                    }
                                    Spacer()
                                    if coOn && info.coDeductFee > 0 {
                                        Text("−" + mallMoney(info.coDeductFee))
                                            .font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.orange)
                                            .padding(.trailing, 7)
                                    }
                                    if reRendering {
                                        ProgressView().progressViewStyle(CircularProgressViewStyle(tint: AppColor.brand)).scaleEffect(0.75)
                                    } else {
                                        Toggle("", isOn: Binding(get: { coOn }, set: { toggleCo($0) }))
                                            .labelsHidden()
                                            .toggleStyle(SwitchToggleStyle(tint: AppColor.brand))
                                            .disabled(reRendering)
                                    }
                                }
                                .padding(.vertical, 3)
                            }
                            if info.couponsAvailable > 0 {
                                Spacer().frame(height: 4)
                                Text("有 \(info.couponsAvailable) 张可用优惠券，可在领克 App 中下单使用")
                                    .font(.system(size: 10)).foregroundColor(AppColor.sub).lineSpacing(3)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            Spacer().frame(height: 8)
                            Rectangle().fill(AppColor.line).frame(height: 1)
                            Spacer().frame(height: 8)
                            HStack {
                                Text("实付").font(.system(size: 12, weight: .heavy)).foregroundColor(AppColor.ink)
                                Spacer()
                                Text(mallMoney(displayTotal))
                                    .font(.system(size: 17, weight: .heavy)).foregroundColor(AppColor.orange)
                            }
                        }
                    }

                    // 016 服务权益需勾选服务协议
                    if params.controlKey == "016" {
                        AppCard(padding: 13, radius: 18) {
                            HStack {
                                Button(action: { agreementChecked.toggle() }) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                                            .fill(agreementChecked ? AppColor.brand : AppColor.card)
                                            .frame(width: 18, height: 18)
                                            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous)
                                                .stroke(agreementChecked ? AppColor.brand : AppColor.border, lineWidth: 1.5))
                                        if agreementChecked {
                                            Text("✓").font(.system(size: 12, weight: .heavy)).foregroundColor(.white)
                                        }
                                    }
                                }
                                Text("我已阅读并同意")
                                    .font(.system(size: 11.5)).foregroundColor(AppColor.text2)
                                    .padding(.leading, 8)
                                Button(action: openAgreement) {
                                    Text("《\(payText)》")
                                        .font(.system(size: 11.5, weight: .bold)).foregroundColor(AppColor.brand)
                                }
                                Spacer()
                            }
                        }
                    }

                    // 说明
                    HStack(alignment: .top) {
                        Text("ⓘ").font(.system(size: 12, weight: .bold)).foregroundColor(AppColor.blue)
                        Text(params.controlKey == "013"
                             ? "提交后将跳转领克官方收银台完成支付；支付成功后商家将在 48 小时内发货。"
                             : "提交后将跳转领克官方收银台完成支付；支付完成后可在领克 App 内预约或查看权益。")
                            .font(.system(size: 10.5)).foregroundColor(AppColor.blue).lineSpacing(3)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 9)
                    .background(AppColor.blueBg)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    if let serr = submitError {
                        Text(serr)
                            .font(.system(size: 11.5)).foregroundColor(AppColor.redInk).lineSpacing(4)
                            .padding(.horizontal, 4)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 14).padding(.top, 2).padding(.bottom, 98)
            }

            // 底部实付 + 提交
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("实付金额").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                    Text(mallMoney(displayTotal))
                        .font(.system(size: 19, weight: .heavy)).foregroundColor(AppColor.orange)
                }
                Spacer()
                // 提交期间禁用按钮显示「正在提交…」（与安卓一致）
                MallBuyButton(
                    title: submitting ? "正在提交…" : "提交订单",
                    enabled: !submitting && info.canBuy && !reRendering,
                    fixedWidth: 140,
                    action: submit
                )
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .background(AppColor.card)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(AppColor.border, lineWidth: 1))
            .padding(14)

            // 地址选择弹窗（仅切换，不支持新增——与安卓一致）
            if showAddressDialog {
                mallDialogShell(onClose: { showAddressDialog = false }) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("选择收货地址").font(.system(size: 15, weight: .heavy)).foregroundColor(AppColor.ink)
                        Spacer().frame(height: 8)
                        ScrollView {
                            VStack(spacing: 8) {
                                ForEach(info.addresses, id: \.id) { a in
                                    let active = a.id == selectedAddressId
                                    Button(action: {
                                        selectedAddressId = a.id
                                        showAddressDialog = false
                                    }) {
                                        HStack {
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text("\(a.name) \(mallMaskMobile(a.mobile))")
                                                    .font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.ink)
                                                Text(a.full)
                                                    .font(.system(size: 10.5)).foregroundColor(AppColor.sub).lineSpacing(3)
                                            }
                                            Spacer()
                                            if active {
                                                Text("✓").font(.system(size: 15, weight: .heavy)).foregroundColor(AppColor.brand)
                                            }
                                        }
                                        .padding(11)
                                        .background(active ? AppColor.blueBg : AppColor.bg)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(active ? AppColor.brand : AppColor.border, lineWidth: 1))
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                }
                            }
                        }
                        .frame(maxHeight: 420)
                        Spacer().frame(height: 10)
                        SoftButton(title: "关闭", action: { showAddressDialog = false }, bg: AppColor.bg, fg: AppColor.text2, height: 40)
                    }
                }
            }

            // 协议全文弹窗
            if showAgreementDialog {
                mallDialogShell(onClose: { showAgreementDialog = false }) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(payText).font(.system(size: 15, weight: .heavy)).foregroundColor(AppColor.ink)
                        Spacer().frame(height: 8)
                        if agreementLoading {
                            HStack {
                                ProgressView().progressViewStyle(CircularProgressViewStyle(tint: AppColor.brand)).scaleEffect(0.8)
                                Text("正在读取协议…").font(.system(size: 11.5)).foregroundColor(AppColor.sub)
                                    .padding(.leading, 8)
                            }
                        } else {
                            ScrollView {
                                Text(agreementText.isEmpty ? "暂无协议内容" : agreementText)
                                    .font(.system(size: 11.5)).foregroundColor(AppColor.text2).lineSpacing(6)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .frame(maxHeight: 400)
                        }
                        Spacer().frame(height: 10)
                        SoftButton(title: "关闭", action: { showAgreementDialog = false }, bg: AppColor.bg, fg: AppColor.text2, height: 40)
                    }
                }
            }
        }
    }

    /// 弹窗外壳：半透明遮罩 + 居中卡片（对应安卓 Dialog）
    @ViewBuilder
    private func mallDialogShell<Content: View>(onClose: @escaping () -> Void, @ViewBuilder content: () -> Content) -> some View {
        ZStack {
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)
            AppCard(padding: 16, radius: 18) {
                content()
            }
            .padding(.horizontal, 28)
        }
    }
}

/// 步骤条：选商品 → 确认订单 → 支付（与安卓 MallOrderSteps 一致）
private struct MallOrderSteps: View {
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(["选商品", "确认订单", "支付"].enumerated()), id: \.offset) { idx, label in
                HStack(spacing: 4) {
                    ZStack {
                        Circle().fill(idx < 2 ? AppColor.brand : AppColor.slateBg).frame(width: 18, height: 18)
                        Text("\(idx + 1)")
                            .font(.system(size: 10, weight: .heavy))
                            .foregroundColor(idx < 2 ? .white : AppColor.sub)
                    }
                    Text(label)
                        .font(.system(size: 10.5, weight: .heavy))
                        .foregroundColor(idx < 2 ? AppColor.brand : AppColor.sub)
                }
                if idx < 2 {
                    Rectangle().fill(AppColor.border).frame(height: 1).padding(.horizontal, 6)
                }
            }
        }
        .padding(.horizontal, 4).padding(.vertical, 4)
    }
}

/// 金额行（与安卓 MallAmountRow 一致）
private struct MallAmountRow: View {
    let label: String
    let value: String
    var valueColor: Color = AppColor.ink
    var body: some View {
        HStack {
            Text(label).font(.system(size: 11.5, weight: .bold)).foregroundColor(AppColor.sub)
            Spacer()
            Text(value).font(.system(size: 12.5, weight: .heavy)).foregroundColor(valueColor)
        }
        .padding(.vertical, 3)
    }
}

// MARK: - render-order 响应解析（与安卓 mallParseRender 一致）

private func mallParseRender(_ d: [String: Any]) -> MallRenderInfo {
    var addresses: [MallAddress] = []
    var defaultId = ""
    for o in (d["addressInfoList"] as? [[String: Any]]) ?? [] {
        let full = [mallString(o, "province"), mallString(o, "city"), mallString(o, "region"), mallString(o, "detail")]
            .filter { !$0.isEmpty }.joined()
        let a = MallAddress(
            id: mallString(o, "id"),
            name: mallStringOr(o, "receiveUserName", mallString(o, "name")),
            mobile: mallStringOr(o, "mobile", mallString(o, "phone")),
            full: full,
            isDefault: mallBoolOr(o, "isDefault", false)
        )
        addresses.append(a)
        if a.isDefault { defaultId = a.id }
    }

    var line: MallOrderLineInfo? = nil
    let order0 = (d["orderList"] as? [[String: Any]])?.first
    let shopId = mallStringOr(order0?["shop"] as? [String: Any], "id", "")
    let act = (order0?["activityOrderList"] as? [[String: Any]])?.first
    let groups = (act?["orderLineGroups"] as? [[String: Any]])?.first
    let l = (groups?["orderLineList"] as? [[String: Any]])?.first
    if let l = l {
        let ex = l["extra"] as? [String: Any] ?? [:]
        var attrs: [String] = []
        for a in (l["attrs"] as? [[String: Any]]) ?? [] {
            let v = mallString(a, "attrVal")
            if !v.isEmpty { attrs.append(v) }
        }
        let isGroup = mallString(ex, "isGroup") == "true" || mallBoolOr(ex, "isGroup", false)
        line = MallOrderLineInfo(
            skuId: mallString(l, "skuId"),
            itemId: mallString(l, "itemId"),
            skuName: mallStringOr(l, "skuName", "商品"),
            skuImage: mallString(l, "mainImage"),
            quantity: mallIntOr(l, "quantity", 1),
            salePrice: mallInt64Or(l, "salePrice", mallInt64Or(l, "displayFee", 0)),
            attrText: attrs.joined(separator: " / "),
            bizCode: mallString(l, "bizCode"),
            attachSkuCode: mallString(ex, "attachSkuCode"),
            controlKey: mallString(ex, "controlKey"),
            productForm: mallString(ex, "productForm"),
            tradeStationId: mallString(ex, "tradeStationId"),
            agreementName: mallString(ex, "agreementName"),
            agreementCode: mallString(ex, "agreementCode"),
            isGroup: isGroup,
            lineId: mallStringOr(l, "lineId", mallString(l, "skuId")),
            shopId: shopId,
            userLimitedBuy: mallIntOr(ex, "userLimitedBuy", -1),
            singleOrderSkuLimit: mallIntOr(ex, "singleOrderSkuLimit", 0)
        )
    }

    let ps = d["purchaseStatus"] as? [String: Any] ?? [:]
    let co = d["buyMemberPointsDeductionInfo"] as? [String: Any] ?? [:]
    let ship = d["shipFee"] as? [String: Any] ?? [:]
    let mh = d["manHourFee"] as? [String: Any] ?? [:]
    let coupons = d["fullReductionCoupons"] as? [String: Any] ?? [:]
    let canBuyMsg = [mallString(ps, "title"), mallString(ps, "content")].filter { !$0.isEmpty }.joined(separator: "：")
    let skuTotal = mallInt64Or(d, "skuTotalFee", 0)
    let shipFee = mallInt64Or(ship, "shipFeeTotal", 0)
    let coDeduct = mallInt64Or(d, "memberPointDeductFee", 0)
    var total = mallInt64Or(d, "totalFee", 0)
    if total <= 0 { total = max(skuTotal + shipFee - coDeduct, 0) }
    let topIsGroup: Bool = {
        guard let ex = d["extra"] as? [String: Any] else { return false }
        return mallString(ex, "isGroup") == "true"
    }()

    return MallRenderInfo(
        canBuy: mallBoolOr(ps, "canBuy", true),
        canBuyMessage: canBuyMsg,
        addresses: addresses,
        defaultAddressId: defaultId,
        skuTotalFee: skuTotal,
        shipFee: shipFee,
        shipFeeVisible: mallBoolOr(ship, "visible", true),
        manHourFee: mallInt64Or(mh, "manHourFeeTotal", 0),
        manHourVisible: mallBoolOr(mh, "visible", false),
        coAvailable: mallBoolOr(co, "available", false),
        coPoint: mallIntOr(co, "point", 0),
        coChosen: mallIntOr(co, "chosenIntegral", 0),
        coMax: mallIntOr(co, "maxExchangeValue", 0),
        coDeductFee: coDeduct,
        platformDiscountFee: mallInt64Or(d, "platformDiscountFee", 0),
        shopDiscountFee: mallInt64Or(d, "shopDiscountFee", 0),
        totalFee: total,
        line: line,
        giftCount: (d["gifActivityInfoList"] as? [Any])?.count ?? 0,
        couponsAvailable: (coupons["useAbleCoupon"] as? [Any])?.count ?? 0,
        isGroup: topIsGroup
    )
}

// MARK: - ④ 支付结果：收银台返回后自动查询；成功 / 待支付可继续支付（与安卓 1.1.22 一致）

private struct MallPayResultContent: View {
    @Binding var pay: MallPayUi
    let onRefresh: () -> Void
    let onReopenCashier: (String) -> Void
    let onBackToMall: () -> Void

    /// 继续支付：重新获取收银台地址并打开（与安卓 continuePay 一致）
    private func continuePay() {
        pay.checking = true
        pay.paid = nil
        pay.payError = nil
        let oid = pay.orderId
        let ret = pay.payReturnUrl
        Task {
            do {
                let url = try await H5ServiceApi.mallToPay(orderId: oid, payReturnUrl: ret)
                if url.isEmpty { throw NativeServiceError.message("获取收银台地址失败") }
                onReopenCashier(url)
            } catch {
                let msg = error.localizedDescription
                pay.checking = false
                pay.paid = false
                pay.payError = msg.isEmpty ? "发起支付失败" : msg
            }
        }
    }

    var body: some View {
        Group {
            if pay.paid == nil && pay.checking {
                VStack(spacing: 10) {
                    ProgressView().progressViewStyle(CircularProgressViewStyle(tint: AppColor.brand))
                    Text("正在确认支付结果…").font(.system(size: 12)).foregroundColor(AppColor.sub)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if pay.paid == nil, let err = pay.payError, !err.isEmpty {
                VStack(spacing: 10) {
                    Text(err).font(.system(size: 12.5)).foregroundColor(AppColor.orange).multilineTextAlignment(.center)
                    SoftButton(title: "重新查询", action: onRefresh, height: 38).frame(width: 120)
                }
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                resultBody
            }
        }
    }

    private var resultBody: some View {
        let paid = pay.paid == true
        return ScrollView {
            VStack(spacing: 0) {
                // 蓝色头部（已支付）/ 待支付头部
                ZStack {
                    MallPayHeaderShape(radius: 28).fill(AppColor.brand)
                    VStack(spacing: 0) {
                        ZStack {
                            Circle().fill(Color.white.opacity(0.22)).frame(width: 66, height: 66)
                            Circle().fill(Color.white).frame(width: 48, height: 48)
                            Text(paid ? "✓" : "…")
                                .font(.system(size: paid ? 25 : 22, weight: .heavy))
                                .foregroundColor(AppColor.brand)
                        }
                        Spacer().frame(height: 12)
                        Text(paid ? "支付成功" : "订单待支付")
                            .font(.system(size: 21, weight: .heavy)).foregroundColor(.white)
                        Spacer().frame(height: 3)
                        Text(paid ? "领克收银台已确认收款" : "订单已创建，请在 30 分钟内完成支付")
                            .font(.system(size: 11.5)).foregroundColor(.white.opacity(0.92))
                    }
                }
                .frame(height: 200)
                .frame(maxWidth: .infinity)

                VStack(spacing: 11) {
                    AppCard(padding: 14, radius: 18) {
                        VStack(spacing: 0) {
                            HStack {
                                Text("实付金额").font(.system(size: 11.5, weight: .bold)).foregroundColor(AppColor.sub)
                                Spacer()
                                Text(pay.amountText).font(.system(size: 16, weight: .heavy)).foregroundColor(AppColor.orange)
                            }
                            .padding(.vertical, 4)
                            Rectangle().fill(AppColor.line).frame(height: 1)
                            MallAmountRow(label: "订单编号", value: pay.orderId)
                            MallAmountRow(label: "支付方式", value: paid ? "领克收银台" : "待支付")
                            MallAmountRow(label: "商品", value: pay.itemSummary)
                            if !pay.receiverText.isEmpty {
                                MallAmountRow(label: pay.deliveryText == "快递到家" ? "收货人" : "服务车辆", value: pay.receiverText)
                            }
                            if !pay.deliveryText.isEmpty {
                                MallAmountRow(label: "服务方式", value: pay.deliveryText)
                            }
                        }
                    }

                    HStack(alignment: .top) {
                        Text(paid ? "✓" : "⏱").font(.system(size: 12, weight: .bold)).foregroundColor(AppColor.blue)
                        Text(paid
                             ? "支付成功，商家将按商品说明发货或提供服务；物流与权益可在领克 App 内查看。"
                             : "若已支付但未更新，请点击「重新查询支付状态」；支付中断可点击「继续支付」重新打开收银台。")
                            .font(.system(size: 10.5)).foregroundColor(AppColor.blue).lineSpacing(3)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 9)
                    .background(AppColor.blueBg)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    if let perr = pay.payError {
                        Text(perr)
                            .font(.system(size: 11.5)).foregroundColor(AppColor.redInk).lineSpacing(4)
                            .padding(.horizontal, 4)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if paid {
                        MallBuyButton(title: "返回商城", fill: true, action: onBackToMall)
                    } else {
                        HStack(spacing: 10) {
                            SoftButton(title: "返回商城", action: onBackToMall, bg: AppColor.card, fg: AppColor.text2, height: 44)
                            MallBuyButton(title: "继续支付", enabled: !pay.checking, fill: true, action: continuePay)
                        }
                        SoftButton(title: "重新查询支付状态", action: onRefresh, bg: AppColor.blueBg, fg: AppColor.brand, height: 42, disabled: pay.checking)
                    }
                }
                .padding(14)
            }
        }
    }
}

/// 支付结果头部形状：仅下方两角圆角（iOS 15 无 UnevenRoundedRectangle，自绘）
private struct MallPayHeaderShape: Shape {
    var radius: CGFloat
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let r = min(radius, rect.height / 2)
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addQuadCurve(to: CGPoint(x: rect.maxX - r, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.maxY - r), control: CGPoint(x: rect.minX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}