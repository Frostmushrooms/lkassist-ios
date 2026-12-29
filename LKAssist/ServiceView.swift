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
                HStack(alignment: .top, spacing: 12) {
                    PageTitleBlock(kicker: "SERVICE", title: "用车服务", subtitle: "保养与用车服务 · 官方数据与原生模板")
                    Button { refresh() } label: {
                        Image(systemName: "arrow.clockwise").font(.system(size: 17, weight: .bold)).foregroundColor(AppColor.brand)
                            .frame(width: 38, height: 38).background(Color.white).clipShape(Circle())
                            .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
                    }
                    .disabled(model.syncing)
                    .padding(.top, 4)
                }
                .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 10)

                if !model.loggedIn {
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
                    .background(Color(hex: 0xEAF4FC)).clipShape(RoundedRectangle(cornerRadius: 14))
                    .padding(.horizontal, 16).padding(.bottom, 8)
                }

                VStack(alignment: .leading, spacing: 0) {
                    maintenanceCard
                    SectionHeaderBar(title: "售后与记录", hint: "官方入口")
                    AppCard(padding: 0, radius: 20) {
                        VStack(spacing: 0) {
                            row("calendar", AppColor.brand, AppColor.brandSoft, "保养预约", "原生预约 · 在线门店与提交", tag: "新版本", tagColor: AppColor.greenInk, tagBg: AppColor.greenBg) { if !model.loggedIn { model.showLogin = true } else { nativeRoute = .booking } }
                            Divider().padding(.leading, 58)
                            row("clock.arrow.circlepath", AppColor.blue, AppColor.blueBg, "保养履历", "App 内置模板 · 领克维保接口", tag: "新模板", tagColor: AppColor.greenInk, tagBg: AppColor.greenBg) { openLogged("保养履历", "", native: true) }
                            Divider().padding(.leading, 58)
                            row("clock", AppColor.blue, AppColor.blueBg, "保养进度", "原生进度 · 在途工单与预约状态", tag: "新版本", tagColor: AppColor.greenInk, tagBg: AppColor.greenBg) { if !model.loggedIn { model.showLogin = true } else { nativeRoute = .progress } }
                            Divider().padding(.leading, 58)
                            row("calendar.badge.clock", AppColor.greenInk, AppColor.greenBg, "预约记录", "原生列表 · 查看与取消预约", tag: "新版本", tagColor: AppColor.greenInk, tagBg: AppColor.greenBg) { if !model.loggedIn { model.showLogin = true } else { nativeRoute = .appointments } }
                            Divider().padding(.leading, 58)
                            row("bag", AppColor.orange, AppColor.orangeBg, "服务商城", "原生商城 · 领克售后商品", tag: "新版本", tagColor: AppColor.greenInk, tagBg: AppColor.greenBg) { if !model.loggedIn { model.showLogin = true } else { nativeRoute = .mall } }
                        }
                        .padding(.horizontal, 14).padding(.vertical, 2)
                    }
                    SectionHeaderBar(title: "用车工具", hint: "更多")
                    AppCard(padding: 0, radius: 20) {
                        VStack(spacing: 0) {
                            row("book", AppColor.blue, AppColor.blueBg, "保养手册", "领克官方保养标准") { openLogged("保养手册", urlManual + model.vehicle.vin) }
                            Divider().padding(.leading, 58)
                            row("mappin.and.ellipse", AppColor.greenInk, AppColor.greenBg, "服务网点", "官方门店查询") { openLogged("服务网点", urlDealer) }
                            Divider().padding(.leading, 58)
                            row("shield.lefthalf.filled", AppColor.orange, AppColor.orangeBg, "道路救援", "领克官方救援入口") { openLogged("道路救援", urlRescue) }
                            Divider().padding(.leading, 58)
                            row("phone.fill", AppColor.greenInk, AppColor.greenBg, "客服热线", "400-601-0101") {
                                if let u = URL(string: "tel:4006010101") { UIApplication.shared.open(u, options: [:], completionHandler: nil) }
                            }
                        }
                        .padding(.horizontal, 14).padding(.vertical, 2)
                    }
                    HStack(alignment: .top, spacing: 7) {
                        Image(systemName: "info.circle.fill").font(.system(size: 13)).foregroundColor(AppColor.brand)
                        Text("保养履历为 App 内置页面，直接读取领克官方维保接口；其余官方入口在内置网页容器中补齐登录与网络桥接。")
                            .font(.system(size: 9.5)).foregroundColor(AppColor.sub).lineSpacing(4)
                    }
                    .padding(11)
                    .background(Color(hex: 0xF4F9FD)).clipShape(RoundedRectangle(cornerRadius: 14))
                    .padding(.top, 4)
                    Spacer().frame(height: 20)
                }
                .padding(.horizontal, 16)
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
                    NativeServiceMallView(onDismiss: { nativeRoute = nil })
                }
            }
            .environmentObject(model)
        }
        .task { await refreshOfficial() }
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

    private func row(_ icon: String, _ tint: Color, _ bg: Color, _ title: String, _ sub: String, tag: String? = nil, tagColor: Color = AppColor.blue, tagBg: Color = AppColor.blueBg, action: @escaping () -> Void) -> some View {
        MenuListRow(icon: icon, tint: tint, bg: bg, title: title, subtitle: sub, tag: tag, tagColor: tagColor, tagBg: tagBg, action: action)
    }

    private var maintenanceCard: some View {
        let e = model.extras
        let manualActive = Store.maintLastKm >= 0 || !Store.maintLastDate.isEmpty
        var remainKm: Int? = e.serviceKm.flatMap { Int(Double($0) ?? 0) }
        var remainDays: Int? = nil
        var source = "领克云端车况 · 官方保养计划"
        var lastText = "以官方履历为准"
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
                if let nextDate = cal.date(byAdding: .month, value: 12, to: d) {
                    remainDays = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: nextDate)).day
                }
            }
            if remainKm == nil, officialKm >= 0, model.vehicle.mileage >= 0 {
                remainKm = officialKm + 10000 - model.vehicle.mileage
            }
            source = "官方保养履历 · 自动计算"
            lastText = "官方 \(officialDate)"
        } else if officialLoading {
            source = "正在读取官方保养履历…"
        }
        let dueText: String
        if remainKm == nil && remainDays == nil { dueText = "暂无保养数据" }
        else if (remainKm ?? 1) <= 0 || (remainDays ?? 1) <= 0 { dueText = "已超期" }
        else if (remainKm ?? 99999) <= 1000 || (remainDays ?? 99999) <= 30 { dueText = "即将到期" }
        else { dueText = "保养状态良好" }
        let dueColor: Color = dueText == "已超期" ? AppColor.redInk : dueText == "即将到期" ? AppColor.orange : dueText == "保养状态良好" ? AppColor.greenInk : AppColor.sub
        let dueBg: Color = dueText == "已超期" ? AppColor.redBg : dueText == "即将到期" ? AppColor.orangeBg : dueText == "保养状态良好" ? AppColor.greenBg : Color(hex: 0xEDF2F4)

        return VStack(alignment: .leading, spacing: 0) {
            SectionHeaderBar(title: "保养概览", hint: "官方保养计划")
            AppCard(padding: 14, radius: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .center, spacing: 10) {
                        IconTile(systemName: "wrench.and.screwdriver.fill", tint: AppColor.orange, bg: AppColor.orangeBg, size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("距下次保养").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                            Text(maintenanceValue(remainKm, remainDays))
                                .font(.system(size: 20, weight: .heavy))
                                .foregroundColor(dueText == "已超期" ? AppColor.redInk : AppColor.ink)
                        }
                        Spacer()
                        PillText(text: dueText, color: dueColor, bg: dueBg)
                    }
                    if manualActive {
                        PillText(text: "手动填写 · 覆盖官方计算", color: AppColor.orange, bg: AppColor.orangeBg)
                    }
                    HStack {
                        miniCol("总里程", model.vehicle.mileage >= 0 ? "\(formatCount(model.vehicle.mileage)) km" : "—")
                        miniCol("上次保养", lastText)
                        miniCol("保养来源", manualActive ? "手动填写" : (!officialDate.isEmpty ? "官方履历" : "官方云端"))
                    }
                    Divider()
                    HStack(spacing: 8) {
                        Text(source).font(.system(size: 9.5)).foregroundColor(AppColor.sub)
                        Spacer()
                        Button(manualActive ? "修改手动" : "手动填写") { showPlan = true }
                            .font(.system(size: 10.5, weight: .bold)).foregroundColor(AppColor.orange)
                            .padding(.horizontal, 9).frame(height: 28).background(AppColor.orangeBg).clipShape(RoundedRectangle(cornerRadius: 9))
                        Button((model.syncing || officialLoading) ? "同步中…" : "刷新") { refresh() }
                            .font(.system(size: 10.5, weight: .bold)).foregroundColor(AppColor.text2)
                            .padding(.horizontal, 9).frame(height: 28).background(AppColor.bg)
                            .clipShape(RoundedRectangle(cornerRadius: 9)).overlay(RoundedRectangle(cornerRadius: 9).stroke(AppColor.border, lineWidth: 1))
                            .disabled(model.syncing || officialLoading)
                    }
                }
            }
        }
    }

    private func maintenanceValue(_ km: Int?, _ days: Int?) -> String {
        if km == nil && days == nil { return "暂无数据" }
        let dayText: String? = days.map { $0 >= 0 ? "\($0) 天" : "已超期 \(-$0) 天" }
        if let km = km { return dayText == nil ? "\(km) km" : "\(km) km · \(dayText!)" }
        return dayText ?? "暂无数据"
    }

    private func miniCol(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 9.5)).foregroundColor(AppColor.sub)
            Text(value).font(.system(size: 12, weight: .bold)).foregroundColor(AppColor.text2).lineLimit(1).minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct MaintenancePlanSheet: View {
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
