import SwiftUI
import UIKit

struct WebTarget: Identifiable {
    let id = UUID()
    let title: String
    let url: String
}

struct ServiceView: View {
    @EnvironmentObject var model: AppModel
    @State private var webTarget: WebTarget? = nil
    @State private var showPlan = false
    @State private var showHistory = false
    @State private var nativeRoute: NativeServiceRoute? = nil
    @State private var officialDate: String = Store.maintOfficialDate
    @State private var officialKm: Int = Store.maintOfficialKm
    @State private var officialLoading = false
    @State private var serviceTab = 0

    private let urlReserve = "https://h5.lynkco.com/lynkco3-aftersale/index.html#/pages/services/index"
    private let urlProgress = "https://h5.lynkco.com/lynkco3-aftersale/index.html#/pages/progress/index"
    private let urlGoods = "https://h5.lynkco.com/lynkco3-aftersale/index.html#/pages/goods/goods-list"
    private let urlReserveList = "https://h5.lynkco.com/lynkco3-aftersale/index.html#/pages/reserve/list?vinCode="
    private let urlManual = "https://h5.lynkco.com/lynkco3-aftersale/index.html#/pages/services/MaintenanceCycleSchedule/index?vin="
    private let urlDealer = "https://h5.lynkco.com/lynkco3-aftersale/index.html#/pages/services/select-dealer"
    private let urlRescue = "https://road-sideservice-app.lynkco.com/"

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                if !model.loggedIn { guestStrip }
                segmented
                if serviceTab == 0 {
                    maintainTab
                } else if serviceTab == 1 {
                    bookingTab
                } else {
                    mallTab
                }
                toolsSection
                HStack(alignment: .top, spacing: 7) {
                    Image(systemName: "info.circle.fill").font(.system(size: 13)).foregroundColor(AppColor.brand)
                    Text("保养履历为 App 内置页面，直接读取领克官方维保接口；其余官方入口在内置网页容器中补齐登录与网络桥接。")
                        .font(.system(size: 9.5)).foregroundColor(AppColor.sub).lineSpacing(4)
                }
                .padding(.horizontal, 22).padding(.top, 12)
                Spacer().frame(height: 20)
            }
        }
        .background(AppColor.bg.ignoresSafeArea())
        .sheet(item: $webTarget) { t in
            OfficialWebPage(title: t.title, urlString: t.url)
        }
        .sheet(isPresented: $showPlan) {
            MaintenancePlanSheet().environmentObject(model)
        }
        .fullScreenCover(isPresented: $showHistory) {
            MaintenanceListView()
        }
        .fullScreenCover(item: $nativeRoute) { route in
            Group {
                switch route {
                case .booking:
                    NativeBookingView(onDismiss: { nativeRoute = nil }, onSubmitted: { nativeRoute = .appointments })
                case .progress:
                    NativeServiceProgressView(onDismiss: { nativeRoute = nil })
                case .appointments:
                    NativeAppointmentListView(onDismiss: { nativeRoute = nil })
                case .mall:
                    MallBuyFlowView(onDismiss: { nativeRoute = nil })
                case .manual:
                    ManualNativeView(onDismiss: { nativeRoute = nil }, onOpenOfficialPage: { url in
                        nativeRoute = nil
                        webTarget = WebTarget(title: "保养手册（领克官方）", url: url)
                    })
                }
            }
            .environmentObject(model)
        }
        .task { await refreshOfficial() }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            PageTitleBlock(kicker: "CARE & SERVICE", title: "服务", subtitle: "保养 · 预约 · 官方服务")
            Button { refresh() } label: {
                Image(systemName: "arrow.clockwise").font(.system(size: 17, weight: .bold)).foregroundColor(AppColor.brand)
                    .frame(width: 42, height: 42).background(AppColor.card).clipShape(Circle())
                    .overlay(Circle().stroke(AppColor.border.opacity(0.6), lineWidth: 1))
                    .shadow(color: Color(hex: 0x285288, alpha: 0.10), radius: 8, x: 0, y: 3)
            }
            .disabled(model.syncing || officialLoading)
            .padding(.top, 2)
        }
        .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 10)
    }

    private var guestStrip: some View {
        HStack(spacing: 9) {
            Image(systemName: "info.circle").foregroundColor(AppColor.brand)
            Text("游客体验中 · 当前为示例服务数据").font(.system(size: 12)).foregroundColor(AppColor.text2)
            Spacer()
            Button("去登录") { model.showLogin = true }
                .font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(AppColor.brand).clipShape(Capsule())
        }
        .padding(.horizontal, 11).padding(.vertical, 9)
        .background(AppColor.brandSoft).clipShape(RoundedRectangle(cornerRadius: 14))
        .padding(.horizontal, 16).padding(.bottom, 8)
    }

    private var segmented: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { idx in
                let label = ["保养", "预约", "商城"][idx]
                let active = serviceTab == idx
                Button {
                    if idx > 0 && !model.loggedIn { model.showLogin = true; return }
                    serviceTab = idx
                } label: {
                    Text(label).font(.system(size: 12.5, weight: .bold))
                        .foregroundColor(active ? AppColor.ink : AppColor.sub)
                        .frame(maxWidth: .infinity).frame(height: 36)
                        .background(active ? (AppTheme.isInk ? AppColor.bg : Color.white) : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: (active && !AppTheme.isInk) ? Color(hex: 0x285288, alpha: 0.10) : Color.clear, radius: 4, x: 0, y: 2)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(4)
        .background(AppTheme.isInk ? AppColor.card : Color(hex: 0xE9F0F7))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .padding(.horizontal, 16).padding(.bottom, 12)
    }

    private var maintainTab: some View {
        VStack(spacing: 0) {
            maintenanceCard.padding(.horizontal, 16)
            Spacer().frame(height: 10)
            PrimaryButton(title: "设置保养计划", action: { showPlan = true })
                .padding(.horizontal, 16)
            Spacer().frame(height: 12)
            serviceGrid.padding(.horizontal, 16)
            Spacer().frame(height: 12)
            AppCard(padding: 14, radius: 22) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("保养建议").font(.system(size: 15, weight: .heavy)).foregroundColor(AppColor.ink).padding(.bottom, 3)
                    kvRow("机油 · 机滤", "每 \(formatCount(Store.maintCycleKm)) km / \(Store.maintCycleMonths) 个月")
                    kvRow("空气滤芯", "每 20,000 km")
                    kvRow("空调滤芯", "每 10,000 km")
                    kvRow("制动液", "每 2 年")
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private var bookingTab: some View {
        VStack(spacing: 0) {
            serviceGrid.padding(.horizontal, 16)
            Spacer().frame(height: 12)
            AppCard(padding: 0, radius: 22) {
                VStack(spacing: 0) {
                    MenuListRow(icon: "clock.arrow.circlepath", tint: AppColor.blue, bg: AppColor.blueBg,
                                title: "保养履历", subtitle: "App 内置模板 · 领克维保接口", tag: "新模板", tagColor: AppColor.greenInk, tagBg: AppColor.greenBg) {
                        if !model.loggedIn { model.showLogin = true } else { showHistory = true }
                    }
                }
                .padding(.horizontal, 14)
            }
            .padding(.horizontal, 16)
        }
    }

    private var mallTab: some View {
        AppCard(padding: 16, radius: 24) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    IconTile(systemName: "bag.fill", tint: AppColor.orange, bg: AppColor.orangeBg, size: 46)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("领克服务商城").font(.system(size: 16, weight: .heavy)).foregroundColor(AppColor.ink)
                        Text("官方售后商品 · 保养套餐 · 精品周边").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                    }
                    Spacer()
                }
                Spacer().frame(height: 12)
                PrimaryButton(title: "进入服务商城", action: { if !model.loggedIn { model.showLogin = true } else { nativeRoute = .mall } })
            }
        }
        .padding(.horizontal, 16)
    }

    private var serviceGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 9), GridItem(.flexible(), spacing: 9)], spacing: 9) {
            serviceTile("calendar", AppColor.brand, AppColor.brandSoft, "保养预约", "官方门店预约") { go(.booking) }
            serviceTile("clock.arrow.circlepath", AppColor.greenInk, AppColor.greenBg, "保养进度", "在途工单查询") { go(.progress) }
            serviceTile("list.bullet.clipboard", AppColor.orange, AppColor.orangeBg, "预约记录", "历史预约") { go(.appointments) }
            serviceTile("bag.fill", Color(hex: 0x6B5BD8), Color(hex: 0xF0EEFF), "服务商城", "官方精品") { go(.mall) }
        }
    }

    private func go(_ route: NativeServiceRoute) {
        if !model.loggedIn { model.showLogin = true } else { nativeRoute = route }
    }

    private func serviceTile(_ icon: String, _ tint: Color, _ bg: Color, _ title: String, _ sub: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                IconTile(systemName: icon, tint: tint, bg: bg, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.ink).lineLimit(1)
                    Text(sub).font(.system(size: 9.2)).foregroundColor(AppColor.sub).lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColor.card)
            .clipShape(RoundedRectangle(cornerRadius: 21, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 21, style: .continuous).stroke(AppColor.border.opacity(0.55), lineWidth: 1))
            .shadow(color: Color(hex: 0x285288, alpha: 0.08), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(PlainButtonStyle())
    }

    private var toolsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHeaderBar(title: "用车工具", hint: "更多")
            AppCard(padding: 0, radius: 22) {
                VStack(spacing: 0) {
                    MenuListRow(icon: "clock.arrow.circlepath", tint: AppColor.blue, bg: AppColor.blueBg, title: "保养履历", subtitle: "App 内置模板 · 领克维保接口") { openLogged("保养履历", "", native: true) }
                    Divider().padding(.leading, 58)
                    MenuListRow(icon: "book", tint: AppColor.blue, bg: AppColor.blueBg, title: "保养手册", subtitle: "领克官方保养标准") { go(.manual) }
                    Divider().padding(.leading, 58)
                    MenuListRow(icon: "mappin.and.ellipse", tint: AppColor.greenInk, bg: AppColor.greenBg, title: "服务网点", subtitle: "官方门店查询") { openLogged("服务网点", urlDealer) }
                    Divider().padding(.leading, 58)
                    MenuListRow(icon: "shield.lefthalf.filled", tint: AppColor.orange, bg: AppColor.orangeBg, title: "道路救援", subtitle: "领克官方救援入口") { openLogged("道路救援", urlRescue) }
                    Divider().padding(.leading, 58)
                    MenuListRow(icon: "phone.fill", tint: AppColor.greenInk, bg: AppColor.greenBg, title: "客服热线", subtitle: "400-601-0101") {
                        if let u = URL(string: "tel:4006010101") { UIApplication.shared.open(u, options: [:], completionHandler: nil) }
                    }
                }
                .padding(.horizontal, 14).padding(.vertical, 2)
            }
        }
        .padding(.horizontal, 16).padding(.top, 4)
    }

    private func kvRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label).font(.system(size: 11.5)).foregroundColor(AppColor.sub)
            Spacer(minLength: 8)
            Text(value).font(.system(size: 12, weight: .bold)).foregroundColor(AppColor.text2)
                .multilineTextAlignment(.trailing).lineLimit(2)
        }
        .padding(.vertical, 6)
    }

    private func refreshOfficial() async {
        guard model.loggedIn, !model.vehicle.vin.isEmpty else { return }
        officialLoading = true
        defer { officialLoading = false }
        if let res = try? await MaintenanceRepo.latestCompleted() {
            Store.maintOfficialDate = res.0
            Store.maintOfficialKm = res.1
            officialDate = res.0
            officialKm = res.1
        }
    }

    private func refresh() {
        if !model.loggedIn { model.showLogin = true }
        else {
            Task {
                await model.refreshCloud(loud: true, full: true)
                await refreshOfficial()
            }
        }
    }

    private func openLogged(_ title: String, _ url: String, native: Bool = false) {
        if !model.loggedIn { model.showLogin = true; return }
        if native { showHistory = true; return }
        webTarget = WebTarget(title: title, url: url)
    }

    private var maintenanceCard: some View {
        let e = model.extras
        let manualActive = Store.maintLastKm >= 0 || !Store.maintLastDate.isEmpty
        var remainKm: Int? = e.serviceKm.flatMap { Int(Double($0) ?? 0) }
        var remainDays: Int? = nil
        var source = "领克云端车况 · 官方保养计划"
        var lastText = "以官方履历为准"
        var officialStale = false
        var officialAgeDays: Int? = nil
        let cal = Calendar(identifier: .gregorian)
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        if manualActive {
            if let d = f.date(from: Store.maintLastDate) {
                let nextKm = Store.maintLastKm + Store.maintCycleKm
                if Store.maintLastKm >= 0 && model.vehicle.mileage >= 0 { remainKm = nextKm - model.vehicle.mileage }
                if let nextDate = cal.date(byAdding: .month, value: Store.maintCycleMonths, to: d) {
                    remainDays = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: nextDate)).day
                }
            } else if Store.maintLastDate.isEmpty && Store.maintLastKm < 0 {
                remainDays = nil
            }
            source = "手动填写 · 本地保养计划"
            lastText = [Store.maintLastDate, Store.maintLastKm >= 0 ? "\(formatCount(Store.maintLastKm)) km" : ""].filter { !$0.isEmpty }.joined(separator: " · ")
            if lastText.isEmpty { lastText = "手动填写" }
        } else if !officialDate.isEmpty {
            if let d = f.date(from: officialDate) {
                let age = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: cal.startOfDay(for: Date())).day ?? 0
                if age > 365 {
                    officialStale = true
                    officialAgeDays = age
                    remainKm = nil
                    remainDays = nil
                    source = "最近官方保养记录已超过 \(age) 天 · 请手动校准保养或填写在外保养记录"
                } else {
                    if let nextDate = cal.date(byAdding: .month, value: 12, to: d) {
                        remainDays = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: nextDate)).day
                    }
                    if remainKm == nil, officialKm >= 0, model.vehicle.mileage >= 0 {
                        remainKm = officialKm + 10000 - model.vehicle.mileage
                    }
                    source = "官方保养履历 · 自动计算"
                }
            } else {
                if remainKm == nil, officialKm >= 0, model.vehicle.mileage >= 0 {
                    remainKm = officialKm + 10000 - model.vehicle.mileage
                }
                source = "官方保养履历 · 自动计算"
            }
            lastText = officialStale ? "官方 \(officialDate)（超过 365 天）" : "官方 \(officialDate)"
        } else if officialLoading {
            source = "正在读取官方保养履历…"
        }
        let dueText: String
        if officialStale { dueText = "需手动校准" }
        else if remainKm == nil && remainDays == nil { dueText = "暂无保养数据" }
        else if (remainKm ?? 1) <= 0 || (remainDays ?? 1) <= 0 { dueText = "已超期" }
        else if (remainKm ?? 99999) <= 1000 || (remainDays ?? 99999) <= 30 { dueText = "即将到期" }
        else { dueText = "保养状态良好" }
        let dueColor: Color = dueText == "已超期" ? AppColor.redInk : (dueText == "即将到期" || dueText == "需手动校准") ? AppColor.orange : dueText == "保养状态良好" ? AppColor.greenInk : AppColor.sub
        let dueBg: Color = dueText == "已超期" ? AppColor.redBg : (dueText == "即将到期" || dueText == "需手动校准") ? AppColor.orangeBg : dueText == "保养状态良好" ? AppColor.greenBg : AppColor.slateBg
        let cycleKm = max(1, Store.maintCycleKm)
        let progress: CGFloat = remainKm != nil ? CGFloat(min(1, max(0.05, 1 - Double(remainKm!) / Double(cycleKm)))) : 0.67
        let daysText: String = officialStale ? "最近一次官方保养记录已超过 \(officialAgeDays ?? 365) 天" : (remainDays != nil ? "距保养到期还有 \(max(0, remainDays!)) 天" : "距保养到期天数暂无")

        return AppCard(padding: 16, radius: 24) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "wrench.and.screwdriver.fill").font(.system(size: 15, weight: .bold)).foregroundColor(AppColor.brand)
                    Text("下次保养").font(.system(size: 15, weight: .heavy)).foregroundColor(AppColor.ink)
                    Spacer()
                    PillText(text: dueText == "保养状态良好" ? "状态良好" : dueText, color: dueColor, bg: dueBg)
                }
                Spacer().frame(height: 10)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(officialStale ? "—" : (remainKm != nil ? formatCount(remainKm!) : "—"))
                        .font(.system(size: 38, weight: .heavy)).foregroundColor(AppColor.ink).kerned(-1.5)
                    Text(officialStale ? "待校准" : (remainKm != nil ? "km" : "暂无"))
                        .font(.system(size: 12, weight: .semibold)).foregroundColor(AppColor.sub)
                }
                Spacer().frame(height: 3)
                Text(daysText).font(.system(size: 11.5)).foregroundColor(officialStale ? AppColor.orange : AppColor.sub)
                Spacer().frame(height: 11)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(AppColor.track).frame(height: 7)
                        Capsule().fill(LinearGradient(colors: [AppColor.brand, Color(hex: 0x7FD0FF)], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(10, geo.size.width * progress), height: 7)
                    }
                }.frame(height: 7)
                Spacer().frame(height: 7)
                HStack {
                    Text(source).font(.system(size: 9.5)).foregroundColor(AppColor.sub).lineLimit(1)
                    Spacer(minLength: 6)
                    Text("\(Int(progress * 100))%").font(.system(size: 9.5)).foregroundColor(AppColor.sub)
                }
                Spacer().frame(height: 11)
                Divider().background(AppColor.line)
                Spacer().frame(height: 3)
                kvRow("上次保养", lastText)
                kvRow("保养周期", "默认 \(formatCount(Store.maintCycleKm)) km / \(Store.maintCycleMonths) 个月")
                kvRow("云端提示", (remainKm != nil || remainDays != nil) ? "距下次保养约 \(remainKm.map { "\(formatCount($0)) km" } ?? "—") / \(remainDays.map { "\($0) 天" } ?? "—")" : "暂无")
                kvRow("主要项目", "更换发动机机油和机滤")
                if manualActive {
                    Spacer().frame(height: 4)
                    PillText(text: "手动填写 · 覆盖官方计算", color: AppColor.orange, bg: AppColor.orangeBg)
                }
                if officialStale {
                    Spacer().frame(height: 8)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("最近一次官方保养记录已超过 365 天，可能已在外部门店保养。请手动校准最近保养日期/里程，或填写一条在外保养记录。")
                            .font(.system(size: 10.5)).foregroundColor(AppColor.orange).lineSpacing(2)
                        HStack(spacing: 8) {
                            SoftButton(title: "手动校准保养", action: { showPlan = true }, bg: AppColor.card, fg: AppColor.orange, height: 36)
                            SoftButton(title: "填写在外保养记录", action: { showHistory = true }, bg: AppColor.blueBg, fg: AppColor.blue, height: 36)
                        }
                    }
                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(AppColor.orangeBg).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
    }
}

struct MaintenancePlanSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.presentationMode) var presentationMode
    @State private var lastKm: String = ""
    @State private var lastDate: String = ""
    @State private var cycleKm: String = ""
    @State private var cycleMonths: String = ""
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    IconTile(systemName: "wrench.and.screwdriver.fill", tint: AppColor.orange, bg: AppColor.orangeBg, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("手动填写保养计划").font(.system(size: 18, weight: .heavy)).foregroundColor(AppColor.ink)
                        Text("手动填写后覆盖官方保养履历自动计算").font(.system(size: 11.5)).foregroundColor(AppColor.sub)
                    }
                    Spacer()
                }
                AppCard(padding: 14, radius: 16) {
                    planField("上次保养里程（km）", $lastKm, "例如 120000", number: true)
                    Spacer().frame(height: 10)
                    planField("上次保养日期（yyyy-MM-dd）", $lastDate, "例如 2026-01-15", number: false)
                    Spacer().frame(height: 10)
                    planField("保养周期里程（km）", $cycleKm, "默认 10000", number: true)
                    Spacer().frame(height: 10)
                    planField("保养周期时间（月）", $cycleMonths, "默认 12", number: true)
                }
                if let e = error { Text(e).font(.system(size: 11.5)).foregroundColor(AppColor.redInk) }
                Text("日期用于计算剩余天数，里程用于计算剩余公里数；手动填写不会影响车辆，只用于本机保养提醒。")
                    .font(.system(size: 11)).foregroundColor(AppColor.sub).lineSpacing(3)
                HStack(spacing: 10) {
                    if Store.maintLastKm >= 0 && !Store.maintLastDate.isEmpty {
                        SoftButton(title: "恢复官方计算", action: {
                            Store.maintLastKm = -1; Store.maintLastDate = ""
                            model.refreshWidgetSnapshot()
                            presentationMode.wrappedValue.dismiss()
                        }, bg: AppColor.bg, fg: AppColor.text2, height: 46)
                    } else {
                        SoftButton(title: "取消", action: { presentationMode.wrappedValue.dismiss() }, bg: AppColor.bg, fg: AppColor.text2, height: 46)
                    }
                    PrimaryButton(title: "保存计划", action: save)
                }
                Spacer()
            }
            .padding(18)
        }
        .background(AppColor.bg.ignoresSafeArea())
        .onAppear {
            lastKm = Store.maintLastKm >= 0 ? String(Store.maintLastKm) : (model.vehicle.mileage >= 0 ? String(model.vehicle.mileage) : "")
            if lastDate.isEmpty {
                let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
                lastDate = Store.maintLastDate.isEmpty ? f.string(from: Date()) : Store.maintLastDate
            }
            cycleKm = String(Store.maintCycleKm)
            cycleMonths = String(Store.maintCycleMonths)
        }
    }

    private func planField(_ label: String, _ text: Binding<String>, _ placeholder: String, number: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 11)).foregroundColor(AppColor.sub)
            TextField(placeholder, text: Binding(get: { text.wrappedValue }, set: { v in
                text.wrappedValue = number ? String(v.filter { $0.isNumber }) : v
            }))
            .font(.system(size: 14, weight: .medium))
            .padding(.horizontal, 12).frame(height: 42)
            .background(AppColor.bg).clipShape(RoundedRectangle(cornerRadius: 10))
        }
    }

    private func save() {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        guard let lk = Int(lastKm), lk >= 0 else { error = "请输入上次保养里程（数字）"; return }
        guard f.date(from: lastDate) != nil else { error = "日期格式应为 yyyy-MM-dd，例如 2026-01-15"; return }
        guard let ck = Int(cycleKm), ck > 0 else { error = "保养周期里程需为正整数"; return }
        guard let cm = Int(cycleMonths), cm > 0 else { error = "保养周期时间需为正整数"; return }
        Store.maintLastKm = lk; Store.maintLastDate = lastDate; Store.maintCycleKm = ck; Store.maintCycleMonths = cm
        model.refreshWidgetSnapshot()
        presentationMode.wrappedValue.dismiss()
    }
}
