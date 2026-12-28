import SwiftUI
import UIKit

struct WebTarget: Identifiable {
    let id = UUID()
    let title: String
    let url: String
}

struct ServiceView: View {
    @EnvironmentObject var model: AppModel
    @State private var webTarget: WebTarget?
    @State private var showPlan = false

    private let urlReserve = "https://h5.lynkco.com/lynkco3-aftersale/index.html#/pages/services/index"
    private let urlProgress = "https://h5.lynkco.com/lynkco3-aftersale/index.html#/pages/progress/index"
    private let urlHistory = "https://h5.lynkco.com/lynkco3-aftersale/index.html#/pages/maintenance-history/index"
    private let urlDealer = "https://h5.lynkco.com/lynkco3-aftersale/index.html#/pages/services/select-dealer"
    private let urlRescue = "https://road-sideservice-app.lynkco.com/"
    private let urlOfficial = "https://www.lynkco.com.cn/zh-cn/service"

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("用车服务").font(.system(size: 25, weight: .heavy)).foregroundColor(AppColor.ink)
                        Text("保养与用车服务 · 独立小项").font(.system(size: 12)).foregroundColor(AppColor.sub)
                    }
                    Spacer()
                    Button { Task { await model.refreshCloud(loud: true, full: true) } } label: {
                        Image(systemName: "arrow.clockwise").font(.system(size: 17, weight: .bold)).foregroundColor(AppColor.brand)
                            .frame(width: 38, height: 38).background(Color.white).clipShape(Circle())
                            .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
                    }
                    .disabled(model.syncing)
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
                    SectionTitle(title: "保养概览")
                    maintenanceCard
                }
                .padding(.horizontal, 16).padding(.top, 2)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        tile("wrench.and.screwdriver.fill", AppColor.orange, AppColor.orangeBg, "保养计划", "自定义上次保养与周期") { showPlan = true }
                        tile("calendar", AppColor.brand, AppColor.brandSoft, "保养预约", "官方售后 · 线上预约") { openLogged("保养预约", urlReserve) }
                    }
                    HStack(spacing: 10) {
                        tile("clock", AppColor.blue, AppColor.blueBg, "保养进度", "查看维修/服务进度") { openLogged("保养进度", urlProgress) }
                        tile("clock.arrow.circlepath", AppColor.brand, AppColor.brandSoft, "保养履历", "官方历史保养记录") { openLogged("保养履历", urlHistory) }
                    }
                    HStack(spacing: 10) {
                        tile("book", AppColor.blue, AppColor.blueBg, "保养手册", "领克官网 · 服务页") { webTarget = WebTarget(title: "领克官方服务", url: urlOfficial) }
                        tile("mappin.and.ellipse", AppColor.greenInk, AppColor.greenBg, "服务网点", "官方门店查询") { openLogged("服务网点", urlDealer) }
                    }
                    HStack(spacing: 10) {
                        tile("shield.lefthalf.filled", AppColor.orange, AppColor.orangeBg, "道路救援", "领克官方救援入口") { openLogged("道路救援", urlRescue) }
                        tile("phone.fill", AppColor.greenInk, AppColor.greenBg, "客服热线", "400-601-0101") {
                            if let u = URL(string: "tel:4006010101") { UIApplication.shared.open(u, options: [:], completionHandler: nil) }
                        }
                    }
                    wideTile("arrow.clockwise", AppColor.brand, AppColor.brandSoft, "刷新车况", model.syncing ? "正在同步…" : "重新读取云端数据") {
                        if !model.loggedIn { model.showLogin = true } else { Task { await model.refreshCloud(loud: true, full: true) } }
                    }
                    HStack(alignment: .top, spacing: 7) {
                        Image(systemName: "info.circle.fill").font(.system(size: 13)).foregroundColor(AppColor.brand)
                        Text("保养预约 / 进度 / 履历 / 服务网点 / 道路救援均打开领克官方售后页面，内置容器已补全官方页面需要的登录与网络桥接；保养概览数据来自领克云端车况，实际以车机 / 官方 App 为准。")
                            .font(.system(size: 11)).foregroundColor(AppColor.sub).lineSpacing(4)
                    }
                    .padding(.horizontal, 4).padding(.top, 2)
                }
                .padding(.horizontal, 16).padding(.top, 4)
                Spacer().frame(height: 18)
            }
        }
        .background(AppColor.bg.ignoresSafeArea())
        .sheet(item: $webTarget) { t in
            OfficialWebPage(title: t.title, urlString: t.url)
        }
        .sheet(isPresented: $showPlan) {
            MaintenancePlanSheet().environmentObject(model)
        }
    }

    private func openLogged(_ title: String, _ url: String) {
        if !model.loggedIn { model.showLogin = true; return }
        webTarget = WebTarget(title: title, url: url)
    }

    private var maintenanceCard: some View {
        let e = model.extras
        let hasPlan = Store.maintLastKm >= 0 && !Store.maintLastDate.isEmpty
        var remainKm: Int? = e.serviceKm.flatMap { Int(Double($0) ?? 0) }
        var remainDays: Int? = e.serviceDays.flatMap { Int(Double($0) ?? 0) }
        var source = "领克云端车况"
        if hasPlan {
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
            if let d = f.date(from: Store.maintLastDate) {
                let nextKm = Store.maintLastKm + Store.maintCycleKm
                if model.vehicle.mileage >= 0 { remainKm = nextKm - model.vehicle.mileage }
                let cal = Calendar(identifier: .gregorian)
                if let nextDate = cal.date(byAdding: .month, value: Store.maintCycleMonths, to: d) {
                    remainDays = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: nextDate)).day
                }
                source = "本机保养计划推算"
            }
        }
        let dueText: String
        if remainKm == nil && remainDays == nil { dueText = "暂无保养数据" }
        else if (remainKm ?? 1) <= 0 || (remainDays ?? 1) <= 0 { dueText = "已超期" }
        else if (remainKm ?? 99999) <= 1000 || (remainDays ?? 99999) <= 30 { dueText = "即将到期" }
        else { dueText = "保养状态良好" }
        let dueColor: Color = dueText == "已超期" ? AppColor.redInk : dueText == "即将到期" ? AppColor.orange : dueText == "保养状态良好" ? AppColor.greenInk : AppColor.sub
        let dueBg: Color = dueText == "已超期" ? AppColor.redBg : dueText == "即将到期" ? AppColor.orangeBg : dueText == "保养状态良好" ? AppColor.greenBg : Color(hex: 0xEDF2F4)

        return AppCard(padding: 15, radius: 20) {
            HStack(alignment: .center, spacing: 10) {
                IconTile(systemName: "wrench.and.screwdriver.fill", tint: AppColor.orange, bg: AppColor.orangeBg, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("距下次保养").font(.system(size: 11)).foregroundColor(AppColor.sub)
                    Text(maintenanceValue(remainKm, remainDays))
                        .font(.system(size: 20, weight: .heavy))
                        .foregroundColor(dueText == "已超期" ? AppColor.redInk : AppColor.ink)
                }
                Spacer()
                PillText(text: dueText, color: dueColor, bg: dueBg)
            }
            Spacer().frame(height: 11)
            Divider()
            Spacer().frame(height: 10)
            HStack {
                miniCol("总里程", model.vehicle.mileage >= 0 ? "\(model.vehicle.mileage) km" : "—")
                miniCol("12V 电瓶", e.battery ?? "暂无数据")
                miniCol("上次保养", hasPlan ? "\(Store.maintLastKm) km" : "云端提醒")
            }
            Spacer().frame(height: 10)
            HStack {
                Text(source).font(.system(size: 9.5)).foregroundColor(AppColor.sub)
                Spacer()
                Button("调整计划") { showPlan = true }
                    .font(.system(size: 11, weight: .bold)).foregroundColor(AppColor.brand)
                    .padding(.horizontal, 10).frame(height: 32).background(AppColor.brandSoft).clipShape(RoundedRectangle(cornerRadius: 10))
                Button(model.syncing ? "同步中…" : "刷新") {
                    if !model.loggedIn { model.showLogin = true } else { Task { await model.refreshCloud(loud: true, full: true) } }
                }
                .font(.system(size: 11, weight: .bold)).foregroundColor(AppColor.text2)
                .padding(.horizontal, 10).frame(height: 32).background(AppColor.bg)
                .clipShape(RoundedRectangle(cornerRadius: 10)).overlay(RoundedRectangle(cornerRadius: 10).stroke(AppColor.border, lineWidth: 1))
                .disabled(model.syncing)
            }
        }
    }

    private func maintenanceValue(_ km: Int?, _ days: Int?) -> String {
        if km == nil && days == nil { return "暂无数据" }
        if let km = km { return days == nil ? "\(km) km" : "\(km) km · \(days!) 天" }
        return "\(days!) 天"
    }

    private func miniCol(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 10)).foregroundColor(AppColor.sub)
            Text(value).font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.text2).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tile(_ icon: String, _ tint: Color, _ bg: Color, _ title: String, _ sub: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                IconTile(systemName: icon, tint: tint, bg: bg, size: 38)
                Spacer().frame(height: 9)
                Text(title).font(.system(size: 13.5, weight: .heavy)).foregroundColor(AppColor.ink)
                Spacer().frame(height: 2)
                Text(sub).font(.system(size: 10.5)).foregroundColor(AppColor.sub).lineLimit(2).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
            .padding(14)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(AppColor.line, lineWidth: 1))
        }
    }

    private func wideTile(_ icon: String, _ tint: Color, _ bg: Color, _ title: String, _ sub: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 11) {
                IconTile(systemName: icon, tint: tint, bg: bg, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 13.5, weight: .heavy)).foregroundColor(AppColor.ink)
                    Text(sub).font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                }
                Spacer()
            }
            .padding(14)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppColor.line, lineWidth: 1))
        }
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
                        Text("保养计划").font(.system(size: 18, weight: .heavy)).foregroundColor(AppColor.ink)
                        Text("按上次保养里程/日期与周期本地推算，可恢复云端提醒").font(.system(size: 11.5)).foregroundColor(AppColor.sub)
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
                Text("保存后服务页按此计划显示距下次保养的剩余里程和天数；修改计划不会影响车辆，只用于本地提醒。")
                    .font(.system(size: 11)).foregroundColor(AppColor.sub).lineSpacing(3)
                HStack(spacing: 10) {
                    if Store.maintLastKm >= 0 && !Store.maintLastDate.isEmpty {
                        SoftButton(title: "恢复云端提醒", action: {
                            Store.maintLastKm = -1; Store.maintLastDate = ""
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
        presentationMode.wrappedValue.dismiss()
    }
}
