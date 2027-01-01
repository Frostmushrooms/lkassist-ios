import SwiftUI
import UIKit

// MARK: - 签到（墨夜 v2）
struct InkSignView: View {
    @EnvironmentObject var model: AppModel
    @State private var showSignTime = false

    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return c
    }
    private var todayStr: String { LynkClient.todayYmd() }

    private var week: [(label: String, signed: Bool, today: Bool, date: Date)] {
        let today = Date()
        let labels = ["日", "一", "二", "三", "四", "五", "六"]
        var out: [(String, Bool, Bool, Date)] = []
        for off in stride(from: 6, through: 0, by: -1) {
            guard let d = cal.date(byAdding: .day, value: -off, to: today) else { continue }
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
            let ymd = f.string(from: d)
            let inSet = model.signMonthSigned.contains(ymd)
            let signed = inSet || (model.signedToday && off < max(model.streak, 1))
            let wd = cal.component(.weekday, from: d)
            out.append((labels[(wd - 1 + 7) % 7], signed, off == 0, d))
        }
        return out
    }

    var body: some View {
        let days = week
        let signedCount = days.filter { $0.signed }.count
        let heights: [CGFloat] = [0.6, 1.0, 0.85, 1.0, 0.72, 0.9, 0.66]
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                InkHeader(kicker: "DAILY CHECK-IN", title: "签到", subtitle: "领克 App 每日签到 · 自动签到与分析", trailing: AnyView(
                    InkSquareButton(action: {
                        if !model.loggedIn { model.showLogin = true } else { Task { await model.loadSignInfo(silent: false) } }
                    }) {
                        Image(systemName: "clock.arrow.circlepath").font(.system(size: 15, weight: .semibold))
                    }
                ))
                InkPanel(tick: true) {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 0) {
                                InkMicro(text: "连续签到 · STREAK")
                                Spacer().frame(height: 6)
                                HStack(alignment: .lastTextBaseline, spacing: 5) {
                                    Text(String(format: "%02d", model.loggedIn ? model.streak : 0)).font(.system(size: 44, weight: .bold, design: .monospaced)).foregroundColor(InkC.ink).kerned(-2)
                                    Text("天").font(.system(size: 13, weight: .bold)).foregroundColor(InkC.sub)
                                }
                                Spacer().frame(height: 9)
                                if model.signedToday { InkChip(text: "今日已签到", color: InkC.greenInk, bg: InkC.greenBg, border: InkC.greenBorder, dot: InkC.green) }
                                else { InkChip(text: "今日未签到", color: InkC.amber, bg: InkC.amberBg, border: InkC.amberBorder, dot: InkC.amber) }
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 7) {
                                HStack(spacing: 0) {
                                    InkMicro(text: "本周 · ")
                                    Text("\(signedCount)").font(.system(size: 11, weight: .bold, design: .monospaced)).foregroundColor(InkC.blue)
                                    Text("/7").font(.system(size: 11, weight: .bold, design: .monospaced)).foregroundColor(InkC.faint)
                                }
                                HStack(alignment: .bottom, spacing: 4) {
                                    ForEach(Array(days.enumerated()), id: \.offset) { idx, d in
                                        let fill = d.signed ? (d.today ? 1.0 : Double(heights[idx % heights.count])) : 0.0
                                        VStack(spacing: 4) {
                                            ZStack(alignment: .bottom) {
                                                RoundedRectangle(cornerRadius: 3).fill(Color(hex: 0xFFFFFF, alpha: 0.08)).frame(width: 8, height: 34)
                                                if fill > 0 {
                                                    RoundedRectangle(cornerRadius: 3)
                                                        .fill(d.today ? AnyShapeStyle(LinearGradient(colors: [InkC.blue2, InkC.blue], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(InkC.blue.opacity(0.85)))
                                                        .frame(width: 8, height: 34 * CGFloat(fill))
                                                }
                                            }
                                            Text(d.label).font(.system(size: 8, weight: .bold)).foregroundColor(d.today ? InkC.blue : InkC.faint)
                                        }
                                    }
                                }
                            }
                        }
                        Spacer().frame(height: 12)
                        Rectangle().fill(InkC.line).frame(height: 1)
                        HStack(spacing: 0) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("累计签到").font(.system(size: 9.5)).foregroundColor(InkC.sub)
                                InkNum(value: "\(model.loggedIn ? model.signTotal : 0)", size: 18, unit: "天", unitSize: 9)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                            Rectangle().fill(InkC.line).frame(width: 1, height: 32)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Co 积分").font(.system(size: 9.5)).foregroundColor(InkC.sub)
                                InkNum(value: "\(model.signCoPoints > 0 ? model.signCoPoints : model.points)", size: 18)
                            }.padding(.leading, 10).frame(maxWidth: .infinity, alignment: .leading)
                            Rectangle().fill(InkC.line).frame(width: 1, height: 32)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("积分").font(.system(size: 9.5)).foregroundColor(InkC.sub)
                                InkNum(value: "\(model.points)", size: 18)
                            }.padding(.leading, 10).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.vertical, 10)
                        InkButton(title: model.signing ? "签到中…" : (model.signedToday ? "再次签到并查询" : "立即签到"), icon: "calendar", height: 42, loading: model.signing) {
                            if !model.loggedIn { model.showLogin = true } else { Task { await model.signNow() } }
                        }
                    }
                }
                InkSection(title: "自动签到", more: model.autoSign ? "AUTO · ON" : "AUTO · OFF")
                InkPanel(padding: 0) {
                    VStack(spacing: 0) {
                        HStack(spacing: 10) {
                            InkIconBox(icon: "calendar", tint: InkC.blue, bg: InkC.blueBg, border: InkC.blueBorder)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("每天自动签到").font(.system(size: 12.5, weight: .heavy)).foregroundColor(InkC.ink)
                                Text("每天 \(model.autoSignTime) 之后随机执行 · 后台运行").font(.system(size: 9.5)).foregroundColor(InkC.sub)
                            }
                            Spacer(minLength: 4)
                            InkSwitch(isOn: Binding(get: { model.autoSign }, set: { model.setAutoSign($0) }))
                        }
                        .padding(.horizontal, 12).padding(.vertical, 9)
                        Rectangle().fill(InkC.line).frame(height: 1)
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                InkMicro(text: "下次执行 · NEXT")
                                Text("每天 \(model.autoSignTime)").font(.system(size: 11.5, weight: .bold, design: .monospaced)).foregroundColor(InkC.txt2)
                            }
                            Spacer()
                            Button { showSignTime = true } label: {
                                Text("修改时间").font(.system(size: 9, weight: .bold)).foregroundColor(InkC.blue)
                                    .padding(.horizontal, 7).padding(.vertical, 4)
                                    .background(InkC.blueBg).clipShape(RoundedRectangle(cornerRadius: 5)).overlay(RoundedRectangle(cornerRadius: 5).stroke(InkC.blueBorder, lineWidth: 1))
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        .padding(.horizontal, 12).padding(.vertical, 9)
                        Rectangle().fill(InkC.line).frame(height: 1)
                        HStack(spacing: 10) {
                            InkIconBox(icon: "gift.fill", tint: InkC.amber, bg: InkC.amberBg, border: InkC.amberBorder)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("签到后自动分享").font(.system(size: 12.5, weight: .heavy)).foregroundColor(InkC.ink)
                                Text("签到成功后自动完成领克社区分享任务").font(.system(size: 9.5)).foregroundColor(InkC.sub)
                            }
                            Spacer(minLength: 4)
                            InkSwitch(isOn: Binding(get: { model.autoShare }, set: { model.setAutoShare($0) }))
                        }
                        .padding(.horizontal, 12).padding(.vertical, 9)
                    }
                }
                InkSection(title: "签到日志", more: "\(model.signLog.count) 条")
                InkPanel(padding: 0) {
                    VStack(spacing: 0) {
                        if model.signLog.isEmpty {
                            Text(model.loggedIn ? "暂无签到日志，完成首次签到后会在这里显示。" : "登录后记录每日签到日志。")
                                .font(.system(size: 10.5)).foregroundColor(InkC.sub).padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            ForEach(Array(model.signLog.prefix(12).enumerated()), id: \.element.id) { idx, item in
                                if idx > 0 { Rectangle().fill(InkC.line).frame(height: 1) }
                                HStack(spacing: 8) {
                                    Text(SkyFmt.time(item.timeMs, "MM-dd HH:mm")).font(.system(size: 9, design: .monospaced)).foregroundColor(InkC.faint).frame(width: 76, alignment: .leading)
                                    if item.ok { InkChip(text: "成功", color: InkC.greenInk, bg: InkC.greenBg, border: InkC.greenBorder, small: true) }
                                    else { InkChip(text: "失败", color: InkC.red, bg: InkC.redBg, border: InkC.redBorder, small: true) }
                                    Text(item.summary.isEmpty ? (item.title.isEmpty ? "签到记录" : item.title) : item.summary)
                                        .font(.system(size: 10)).foregroundColor(InkC.txt2).lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 12).padding(.vertical, 7)
                            }
                        }
                    }
                }
                Spacer().frame(height: 20)
            }
            .padding(.horizontal, 14)
            .padding(.top, 6)
            .padding(.bottom, 96)
        }
        .sheet(isPresented: $showSignTime) {
            SkyTimePickerSheet(title: "自动签到时间", desc: "每天在该时刻之后自动完成签到，每天只执行一次。", time: model.autoSignTime) { t in
                model.setAutoSignTime(t)
            }
        }
    }
}

struct InkIconBox: View {
    let icon: String
    var tint: Color = InkC.txt2
    var bg: Color = InkC.ghost
    var border: Color = InkC.line2
    var size: CGFloat = 30
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous).fill(bg).frame(width: size, height: size)
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(border, lineWidth: 1))
            Image(systemName: icon).font(.system(size: size * 0.46, weight: .semibold)).foregroundColor(tint)
        }
    }
}

// MARK: - 服务（墨夜 v2）
struct InkServiceView: View {
    @EnvironmentObject var model: AppModel
    @State private var serviceTab = 0
    @State private var showPlan = false
    @State private var showHistory = false
    @State private var nativeRoute: NativeServiceRoute? = nil
    @State private var officialDate: String = Store.maintOfficialDate
    @State private var officialKm: Int = Store.maintOfficialKm
    @State private var officialLoading = false

    private let urlManual = "https://h5.lynkco.com/lynkco3-aftersale/index.html#/pages/services/MaintenanceCycleSchedule/index?vin="
    private let urlDealer = "https://h5.lynkco.com/lynkco3-aftersale/index.html#/pages/services/select-dealer"
    private let urlRescue = "https://road-sideservice-app.lynkco.com/"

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

    private var calc: (km: Int?, days: Int?, manual: Bool, lastText: String, source: String) {
        let ex = model.extras
        let manual = Store.maintLastKm >= 0 || !Store.maintLastDate.isEmpty
        if manual {
            var km: Int? = nil
            var days: Int? = nil
            if Store.maintLastKm >= 0 && model.vehicle.mileage >= 0 {
                km = max(Store.maintLastKm + Store.maintCycleKm - model.vehicle.mileage, 0)
            }
            if !Store.maintLastDate.isEmpty {
                let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
                if let d = f.date(from: Store.maintLastDate) {
                    var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
                    if let due = c.date(byAdding: .month, value: Store.maintCycleMonths, to: d) {
                        days = Int(ceil(due.timeIntervalSinceNow / 86400.0))
                    }
                }
            }
            let last = [Store.maintLastDate, Store.maintLastKm >= 0 ? "\(SkyFmt.count(Store.maintLastKm)) km" : ""].filter { !$0.isEmpty }.joined(separator: " · ")
            return (km, days, true, last.isEmpty ? "手动填写" : last, "手动填写 · 覆盖官方计算")
        }
        let cloudKm = Int((ex.serviceKm ?? "").trimmingCharacters(in: .whitespaces))
        let cloudDays = Int((ex.serviceDays ?? "").trimmingCharacters(in: .whitespaces))
        let last = officialDate.isEmpty ? "未设置" : "官方 \(officialDate)"
        return (cloudKm, cloudDays, false, last, officialDate.isEmpty ? "来自车辆云端保养提示" : "官方保养履历 · 自动计算")
    }

    var body: some View {
        let c = calc
        let dueText: String = {
            if c.km == nil && c.days == nil { return "暂无保养数据" }
            if (c.km ?? 1) <= 0 || (c.days ?? 1) <= 0 { return "已超期" }
            if (c.km ?? 99999) <= 1000 || (c.days ?? 99999) <= 30 { return "即将到期" }
            return "状态良好"
        }()
        let progress: Double = c.km != nil ? min(max(Double(c.km!) / Double(max(Store.maintCycleKm, 1)), 0.05), 1.0) : 0.67
        return ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                InkHeader(kicker: "CARE & SERVICE", title: "服务", subtitle: "保养 · 预约 · 官方服务", trailing: AnyView(
                    InkSquareButton(action: {
                        if !model.loggedIn { model.showLogin = true } else { Task { await model.refreshCloud(loud: true, full: true); await refreshOfficial() } }
                    }) {
                        if (model.syncing || officialLoading) && model.loggedIn { ProgressView().scaleEffect(0.6) } else { Image(systemName: "arrow.clockwise").font(.system(size: 16, weight: .semibold)) }
                    }
                ))
                tabBar
                if serviceTab == 0 {
                    maintTab(c: c, dueText: dueText, progress: progress)
                } else if serviceTab == 1 {
                    InkServiceTiles(
                        onBooking: { open { nativeRoute = .booking } },
                        onProgress: { open { nativeRoute = .progress } },
                        onReserve: { open { nativeRoute = .appointments } },
                        onMall: { open { nativeRoute = .mall } }
                    )
                    InkSection(title: "用车工具", more: "TOOLS")
                    InkPanel(padding: 0) {
                        VStack(spacing: 0) {
                            InkServiceRow(icon: "clock.arrow.circlepath", title: "保养履历", sub: "App 内置模板 · 领克维保接口", tint: InkC.blue, bg: InkC.blueBg, border: InkC.blueBorder) { open { showHistory = true } }
                            Rectangle().fill(InkC.line).frame(height: 1)
                            InkServiceRow(icon: "book.fill", title: "保养手册", sub: "领克官方保养标准", tint: InkC.blue, bg: InkC.blueBg, border: InkC.blueBorder) { open { nativeRoute = .manual } }
                            Rectangle().fill(InkC.line).frame(height: 1)
                            InkServiceRow(icon: "mappin.and.ellipse", title: "服务网点", sub: "官方门店查询", tint: InkC.greenInk, bg: InkC.greenBg, border: InkC.greenBorder) { open { openURL(urlDealer) } }
                            Rectangle().fill(InkC.line).frame(height: 1)
                            InkServiceRow(icon: "checkmark.shield.fill", title: "道路救援", sub: "领克官方救援入口", tint: InkC.amber, bg: InkC.amberBg, border: InkC.amberBorder) { open { openURL(urlRescue) } }
                            Rectangle().fill(InkC.line).frame(height: 1)
                            InkServiceRow(icon: "phone.fill", title: "客服热线", sub: "400-601-0101", tint: InkC.greenInk, bg: InkC.greenBg, border: InkC.greenBorder) {
                                if let u = URL(string: "tel://4006010101") { UIApplication.shared.open(u) }
                            }
                        }
                    }
                } else {
                    InkPanel(tick: true) {
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 11) {
                                InkIconBox(icon: "bag.fill", tint: InkC.amber, bg: InkC.amberBg, border: InkC.amberBorder, size: 44)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("领克服务商城").font(.system(size: 15, weight: .heavy)).foregroundColor(InkC.ink)
                                    Text("官方售后商品 · 保养套餐 · 精品周边").font(.system(size: 10)).foregroundColor(InkC.sub)
                                }
                                Spacer()
                            }
                            Spacer().frame(height: 12)
                            InkButton(title: "进入服务商城", height: 42) { open { nativeRoute = .mall } }
                        }
                    }
                    InkSection(title: "官方入口", more: "OFFICIAL")
                    InkPanel(padding: 0) {
                        VStack(spacing: 0) {
                            InkServiceRow(icon: "calendar", title: "保养预约", sub: "官方门店预约", tint: InkC.blue, bg: InkC.blueBg, border: InkC.blueBorder) { open { nativeRoute = .booking } }
                            Rectangle().fill(InkC.line).frame(height: 1)
                            InkServiceRow(icon: "clock.fill", title: "保养进度", sub: "在途工单查询", tint: InkC.greenInk, bg: InkC.greenBg, border: InkC.greenBorder) { open { nativeRoute = .progress } }
                            Rectangle().fill(InkC.line).frame(height: 1)
                            InkServiceRow(icon: "clock.arrow.circlepath", title: "预约记录", sub: "历史预约", tint: InkC.amber, bg: InkC.amberBg, border: InkC.amberBorder) { open { nativeRoute = .appointments } }
                        }
                    }
                }
                Spacer().frame(height: 20)
            }
            .padding(.horizontal, 14)
            .padding(.top, 6)
            .padding(.bottom, 96)
        }
        .sheet(isPresented: $showPlan) { MaintenancePlanSheet().environmentObject(model) }
        .fullScreenCover(isPresented: $showHistory) { MaintenanceListView().environmentObject(model) }
        .fullScreenCover(item: $nativeRoute) { route in
            Group {
                switch route {
                case .booking: NativeBookingView(onDismiss: { nativeRoute = nil }, onSubmitted: { nativeRoute = .appointments })
                case .progress: NativeServiceProgressView(onDismiss: { nativeRoute = nil })
                case .appointments: NativeAppointmentListView(onDismiss: { nativeRoute = nil })
                case .mall: MallBuyFlowView(onDismiss: { nativeRoute = nil })
                case .manual: ManualNativeView(onDismiss: { nativeRoute = nil }, onOpenOfficialPage: { url in
                    nativeRoute = nil
                    openURL(url)
                })
                }
            }
            .environmentObject(model)
        }
        .task { await refreshOfficial() }
    }

    private var tabBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 22) {
                ForEach(Array(["保养", "预约", "商城"].enumerated()), id: \.offset) { idx, label in
                    Button { serviceTab = idx } label: {
                        VStack(spacing: 6) {
                            Text(label).font(.system(size: 12.5, weight: .bold)).foregroundColor(serviceTab == idx ? InkC.ink : InkC.sub)
                            Rectangle().fill(serviceTab == idx ? InkC.blue : Color.clear).frame(width: 22, height: 2)
                        }
                        .padding(.top, 4).padding(.bottom, 4)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                Spacer()
            }
            .padding(.horizontal, 2)
            Rectangle().fill(InkC.line).frame(height: 1)
            Spacer().frame(height: 11)
        }
    }

    private func open(_ block: () -> Void) {
        if !model.loggedIn { model.showLogin = true } else { block() }
    }

    private func openURL(_ s: String) {
        if let u = URL(string: s) { UIApplication.shared.open(u) }
    }

    private func maintTab(c: (km: Int?, days: Int?, manual: Bool, lastText: String, source: String), dueText: String, progress: Double) -> some View {
        let dueColor: Color = dueText == "已超期" ? InkC.red : ((dueText == "即将到期" || dueText == "需手动校准") ? InkC.amber : (dueText == "状态良好" ? InkC.greenInk : InkC.sub))
        let dueBg: Color = dueText == "已超期" ? InkC.redBg : ((dueText == "即将到期" || dueText == "需手动校准") ? InkC.amberBg : (dueText == "状态良好" ? InkC.greenBg : InkC.ghost))
        let dueBorder: Color = dueText == "已超期" ? InkC.redBorder : ((dueText == "即将到期" || dueText == "需手动校准") ? InkC.amberBorder : (dueText == "状态良好" ? InkC.greenBorder : InkC.line2))
        return VStack(spacing: 0) {
            InkPanel(tick: true) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Image(systemName: "wrench.and.screwdriver.fill").font(.system(size: 13, weight: .semibold)).foregroundColor(InkC.blue)
                        Text("下次保养").font(.system(size: 13, weight: .heavy)).foregroundColor(InkC.ink)
                        Spacer()
                        InkChip(text: dueText, color: dueColor, bg: dueBg, border: dueBorder, dot: dueColor)
                    }
                    Spacer().frame(height: 9)
                    InkNum(value: c.km != nil ? SkyFmt.count(c.km!) : "—", size: 38, unit: "km", unitSize: 12)
                    Spacer().frame(height: 3)
                    if let d = c.days {
                        (Text("距保养到期还有 ").foregroundColor(InkC.sub) + Text("\(d)").foregroundColor(InkC.txt2).fontWeight(.bold) + Text(" 天").foregroundColor(InkC.sub))
                            .font(.system(size: 11))
                    } else {
                        Text("距保养到期天数暂无").font(.system(size: 11)).foregroundColor(InkC.sub)
                    }
                    Spacer().frame(height: 10)
                    InkProgressBar(fraction: progress, height: 5)
                    Spacer().frame(height: 5)
                    HStack {
                        InkMicro(text: c.manual ? "手动保养计划 · 本地计算" : c.source)
                        Spacer()
                        Text("\(Int(progress * 100))%").font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundColor(InkC.sub)
                    }
                    Spacer().frame(height: 10)
                    Rectangle().fill(InkC.line).frame(height: 1)
                    Spacer().frame(height: 4)
                    InkKVRow(label: "上次保养", value: c.lastText, mono: !c.manual && !officialDate.isEmpty)
                    InkKVRow(label: "保养周期", value: "\(SkyFmt.count(Store.maintCycleKm)) km / \(Store.maintCycleMonths) 个月", mono: true)
                    InkKVRow(label: "云端提示", value: (c.km != nil || c.days != nil) ? "\(c.km.map { "\(SkyFmt.count($0)) km" } ?? "—") / \(c.days.map { "\($0) 天" } ?? "—")" : "暂无")
                    InkKVRow(label: "主要项目", value: "更换发动机机油和机滤")
                    if c.manual {
                        InkChip(text: "手动填写 · 覆盖官方计算", color: InkC.amber, bg: InkC.amberBg, border: InkC.amberBorder, small: true).padding(.top, 4)
                    }
                }
            }
            Spacer().frame(height: 8)
            InkButton(title: "设置保养计划", icon: "wrench.fill", height: 44) { showPlan = true }
            Spacer().frame(height: 10)
            InkServiceTiles(
                onBooking: { open { nativeRoute = .booking } },
                onProgress: { open { nativeRoute = .progress } },
                onReserve: { open { nativeRoute = .appointments } },
                onMall: { open { nativeRoute = .mall } }
            )
            InkSection(title: "保养建议", more: "SCHEDULE")
            InkPanel(padding: 0) {
                VStack(spacing: 0) {
                    InkKVRow(label: "机油 · 机滤", value: "每 \(SkyFmt.count(Store.maintCycleKm)) km / \(Store.maintCycleMonths) 个月", mono: true)
                    InkKVRow(label: "空气滤芯", value: "每 20,000 km", mono: true)
                    InkKVRow(label: "空调滤芯", value: "每 10,000 km", mono: true)
                    InkKVRow(label: "制动液", value: "每 2 年", mono: true)
                }.padding(.horizontal, 12).padding(.vertical, 6)
            }
        }
    }
}

struct InkServiceTiles: View {
    let onBooking: () -> Void
    let onProgress: () -> Void
    let onReserve: () -> Void
    let onMall: () -> Void
    var body: some View {
        VStack(spacing: 7) {
            HStack(spacing: 7) {
                InkServiceTile(icon: "calendar", title: "保养预约", sub: "官方门店预约", tint: InkC.blue, bg: InkC.blueBg, border: InkC.blueBorder, action: onBooking)
                InkServiceTile(icon: "clock.fill", title: "保养进度", sub: "在途工单查询", tint: InkC.greenInk, bg: InkC.greenBg, border: InkC.greenBorder, action: onProgress)
            }
            HStack(spacing: 7) {
                InkServiceTile(icon: "clock.arrow.circlepath", title: "预约记录", sub: "历史预约", tint: InkC.amber, bg: InkC.amberBg, border: InkC.amberBorder, action: onReserve)
                InkServiceTile(icon: "bag.fill", title: "服务商城", sub: "官方精品", tint: InkC.txt2, bg: InkC.ghost, border: InkC.line2, action: onMall)
            }
        }
    }
}

struct InkServiceTile: View {
    let icon: String
    let title: String
    let sub: String
    let tint: Color
    let bg: Color
    let border: Color
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                InkIconBox(icon: icon, tint: tint, bg: bg, border: border)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 11.5, weight: .heavy)).foregroundColor(InkC.ink).lineLimit(1)
                    Text(sub).font(.system(size: 9)).foregroundColor(InkC.sub).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundColor(InkC.faint)
            }
            .padding(.horizontal, 11).padding(.vertical, 10)
            .background(InkC.panel)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(InkC.line, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct InkServiceRow: View {
    let icon: String
    let title: String
    let sub: String
    let tint: Color
    let bg: Color
    let border: Color
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                InkIconBox(icon: icon, tint: tint, bg: bg, border: border)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 12.5, weight: .heavy)).foregroundColor(InkC.ink)
                    Text(sub).font(.system(size: 9.5)).foregroundColor(InkC.sub).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundColor(InkC.faint)
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - 我的（墨夜 v2）
struct InkProfileView: View {
    @EnvironmentObject var model: AppModel
    @State private var showAbout = false
    @State private var showAppearance = false
    @State private var showLogout = false
    @State private var showAccount = false
    @State private var showShare = false
    @State private var showVin = false

    private var displayName: String {
        if !model.loggedIn { return "游客体验" }
        let n = model.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? "领克车主" : n
    }
    private var themeName: String {
        switch AppTheme.style {
        case "ink": return "墨夜"
        case "glacier": return "冰川仪表"
        case "sky": return "晴空"
        default: return "雪境"
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                InkHeader(kicker: "ACCOUNT / PILOT", title: "我的", subtitle: "账号、车辆与偏好设置", trailing: AnyView(
                    InkSquareButton(action: {
                        if model.loggedIn { showAccount = true } else { model.showLogin = true }
                    }) {
                        Image(systemName: "person.fill").font(.system(size: 15, weight: .semibold))
                    }
                ))
                profilePanel
                Spacer().frame(height: 8)
                statsPanel
                InkSection(title: "车辆与用车", more: "VEHICLE")
                InkPanel(padding: 0) {
                    VStack(spacing: 0) {
                        InkServiceRow(icon: "car.fill", title: "我的车辆", sub: [model.vehicle.model.isEmpty ? "领克 01" : model.vehicle.model, model.vehicle.plate].filter { !$0.isEmpty }.joined(separator: " · "), tint: InkC.blue, bg: InkC.blueBg, border: InkC.blueBorder) {
                            if !model.loggedIn { model.showLogin = true } else { showVin = true }
                        }
                        Rectangle().fill(InkC.line).frame(height: 1)
                        InkServiceRow(icon: "fuelpump.fill", title: "油耗记录", sub: "手动记账 · 自动计算百公里油耗", tint: InkC.amber, bg: InkC.amberBg, border: InkC.amberBorder) { model.openFuelLog(startForm: false) }
                        Rectangle().fill(InkC.line).frame(height: 1)
                        InkServiceRow(icon: "circle.lefthalf.filled", title: "外观与主题", sub: "\(themeName) · \(AppTheme.style == "ink" ? "固定深色" : "固定浅色")", tint: InkC.blue, bg: InkC.blueBg, border: InkC.blueBorder) { showAppearance = true }
                        Rectangle().fill(InkC.line).frame(height: 1)
                        InkServiceRow(icon: "square.grid.2x2.fill", title: "桌面小组件", sub: "长按桌面添加 · 查看车况与停放时长", tint: InkC.txt2, bg: InkC.ghost, border: InkC.line2) {
                            model.toast("长按桌面空白处 → 编辑 → 添加小组件 → 冰霜随行")
                        }
                    }
                }
                InkSection(title: "应用与支持", more: "APP")
                InkPanel(padding: 0) {
                    VStack(spacing: 0) {
                        InkServiceRow(icon: "bubble.left.fill", title: "QQ 交流群", sub: "1121650239 · 点击复制群号", tint: InkC.greenInk, bg: InkC.greenBg, border: InkC.greenBorder) {
                            UIPasteboard.general.string = "1121650239"
                            model.toast("QQ 群号 1121650239 已复制")
                        }
                        Rectangle().fill(InkC.line).frame(height: 1)
                        InkServiceRow(icon: "arrow.clockwise", title: "检查更新", sub: "发现新版本会提示安装", tint: InkC.blue, bg: InkC.blueBg, border: InkC.blueBorder) {
                            model.toast("当前 iOS \(AppVersionInfo.display) · 更新请下载新版 IPA 覆盖安装")
                        }
                        Rectangle().fill(InkC.line).frame(height: 1)
                        InkServiceRow(icon: "square.and.arrow.up.fill", title: "导出我的数据", sub: "导出手动保养计划/履历与油耗记录", tint: InkC.txt2, bg: InkC.ghost, border: InkC.line2) { showShare = true }
                        Rectangle().fill(InkC.line).frame(height: 1)
                        InkServiceRow(icon: "info.circle.fill", title: "关于冰霜随行", sub: "免责声明 · 用户协议 · 隐私政策", tint: InkC.txt2, bg: InkC.ghost, border: InkC.line2) { showAbout = true }
                        Rectangle().fill(InkC.line).frame(height: 1)
                        InkServiceRow(icon: "checkmark.shield.fill", title: "账号与安全", sub: model.loggedIn ? "凭据仅保存在本机" : "登录后查看账号信息", tint: InkC.txt2, bg: InkC.ghost, border: InkC.line2) {
                            if model.loggedIn { showAccount = true } else { model.showLogin = true }
                        }
                    }
                }
                Spacer().frame(height: 12)
                // 退出登录已移入账号弹窗（与安卓 1.1.22 一致，防误触）
                if !model.loggedIn {
                    InkButton(title: "登录 / 注册领克账号", height: 44) { model.showLogin = true }
                }
                Spacer().frame(height: 10)
                Text("冰霜随行 \(AppVersionInfo.display) · 墨夜仪表舱主题\n本应用为车友技术交流作品，非领克官方项目，与领克汽车无关联。")
                    .font(.system(size: 9)).foregroundColor(InkC.faint).multilineTextAlignment(.center).lineSpacing(3)
                Spacer().frame(height: 20)
            }
            .padding(.horizontal, 14)
            .padding(.top, 6)
            .padding(.bottom, 96)
        }
        .alert("退出登录？", isPresented: $showLogout) {
            Button("取消", role: .cancel) { }
            Button("退出登录", role: .destructive) { model.logout() }
        } message: {
            Text("退出后回到游客模式，本机登录凭据会被清除；下次使用需要重新登录。")
        }
        .sheet(isPresented: $showAppearance) { AppearanceModeSheet().environmentObject(model) }
        .sheet(isPresented: $showAbout) { InkAboutSheet().environmentObject(model) }
        .sheet(isPresented: $showShare) { ActivitySheet(items: [DataExport.buildText()]) }
        .sheet(isPresented: $showVin) { VinDetailSheet(vin: model.vehicle.vin) }
        .sheet(isPresented: $showAccount) { InkAccountSheet(onLogout: { showAccount = false; showLogout = true }).environmentObject(model) }
    }

    private var profilePanel: some View {
        InkPanel(padding: 12, tick: true) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 11) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(LinearGradient(colors: [InkC.blue2, InkC.blueDeep], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 52, height: 52)
                        Text(String(displayName.prefix(1))).font(.system(size: 21, weight: .heavy)).foregroundColor(InkC.onPrimary)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 7) {
                            Text(displayName).font(.system(size: 19, weight: .heavy)).foregroundColor(InkC.ink).lineLimit(1)
                            if model.loggedIn { InkChip(text: "已登录", color: InkC.greenInk, bg: InkC.greenBg, border: InkC.greenBorder, dot: InkC.green, small: true) }
                            else { InkChip(text: "未登录", color: InkC.amber, bg: InkC.amberBg, border: InkC.amberBorder, dot: InkC.amber, small: true) }
                        }
                        Text(model.loggedIn ? [SkyFmt.maskPhone(model.phone), model.vehicle.model.isEmpty ? "领克 01" : model.vehicle.model, model.vehicle.plate].filter { !$0.isEmpty }.joined(separator: " · ") : "先逛逛，觉得好用再登录")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced)).foregroundColor(InkC.sub).lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundColor(InkC.faint)
                }
                Spacer().frame(height: 11)
                Rectangle().fill(InkC.line).frame(height: 1)
                Spacer().frame(height: 8)
                HStack {
                    InkMicro(text: model.loggedIn && !model.vehicle.vin.isEmpty ? "VIN · \(SkyFmt.maskVin(model.vehicle.vin))" : "VIN · 未同步")
                    Spacer()
                    Button {
                        if model.loggedIn && !model.vehicle.vin.isEmpty { showVin = true } else { model.showLogin = true }
                    } label: {
                        Text(model.loggedIn && !model.vehicle.vin.isEmpty ? "查看完整 VIN ›" : "去登录 ›").font(.system(size: 8.5, weight: .heavy)).foregroundColor(InkC.blue).kerned(1.0)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
        }
    }

    private var statsPanel: some View {
        InkPanel(padding: 0) {
            HStack(spacing: 0) {
                VStack(spacing: 4) {
                    InkNum(value: "\(model.loggedIn ? model.streak : 0)", size: 19)
                    Text("连续签到（天）").font(.system(size: 9)).foregroundColor(InkC.sub)
                }.frame(maxWidth: .infinity)
                Rectangle().fill(InkC.line).frame(width: 1, height: 36)
                VStack(spacing: 4) {
                    InkNum(value: "\(model.loggedIn ? model.signTotal : 0)", size: 19)
                    Text("累计签到（天）").font(.system(size: 9)).foregroundColor(InkC.sub)
                }.frame(maxWidth: .infinity)
                Rectangle().fill(InkC.line).frame(width: 1, height: 36)
                VStack(spacing: 4) {
                    InkNum(value: SkyFmt.count(model.loggedIn ? model.points : 0), size: 19)
                    Text("积分").font(.system(size: 9)).foregroundColor(InkC.sub)
                }.frame(maxWidth: .infinity)
            }
            .padding(.vertical, 11)
        }
    }
}

struct InkAboutSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.presentationMode) var presentationMode
    var body: some View {
        ZStack {
            InkGridBackdrop {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("关于冰霜随行").font(.system(size: 20, weight: .heavy)).foregroundColor(InkC.ink)
                        Text("版本 \(AppVersionInfo.display) · 墨夜仪表舱主题").font(.system(size: 11.5)).foregroundColor(InkC.sub)
                        Text("本应用为车友技术交流作品，非领克官方项目，与领克汽车无关联。\n\n车辆远程控制受网络、车辆状态与官方接口影响，请确认车辆停在安全位置后再操作，并自行评估使用风险。\n\n账号凭据与车辆数据只保存在本机，不会上传到第三方服务器；签到、社区评论与分享任务均通过本机登录态直接请求领克官方接口。")
                            .font(.system(size: 11.5)).foregroundColor(InkC.sub).lineSpacing(5)
                        HStack(spacing: 8) {
                            InkButton(title: "用户协议", primary: false, height: 40, fontSize: 11.5) {
                                if let u = URL(string: "https://www.lynkco.com.cn/zh-cn/privacy") { UIApplication.shared.open(u) }
                            }
                            InkButton(title: "隐私政策", primary: false, height: 40, fontSize: 11.5) {
                                if let u = URL(string: "https://www.lynkco.com.cn/zh-cn/privacy") { UIApplication.shared.open(u) }
                            }
                        }
                        InkButton(title: "知道了", height: 44) { presentationMode.wrappedValue.dismiss() }
                    }
                    .padding(.horizontal, 18).padding(.top, 24)
                }
            }
        }
    }
}

// MARK: - 账号与安全弹窗（与安卓 1.1.22 墨夜一致：退出登录移入弹窗，防误触）
struct InkAccountSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.presentationMode) var presentationMode
    let onLogout: () -> Void

    private var nickName: String {
        let n = model.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? "领克车主" : n
    }

    var body: some View {
        ZStack {
            InkGridBackdrop {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("账号与安全").font(.system(size: 20, weight: .heavy)).foregroundColor(InkC.ink)
                        Text("当前账号：\(SkyFmt.maskPhone(model.phone)) · 凭据仅保存在本机").font(.system(size: 11.5)).foregroundColor(InkC.sub)
                        InkPanel(padding: 12) {
                            VStack(spacing: 2) {
                                InkKVRow(label: "昵称", value: nickName)
                                InkKVRow(label: "手机号", value: SkyFmt.maskPhone(model.phone), mono: true)
                                InkKVRow(label: "登录状态", value: model.loggedIn ? "已登录" : "未登录")
                            }
                        }
                        if model.loggedIn {
                            Button(action: onLogout) {
                                Text("退出登录").font(.system(size: 11.5, weight: .heavy)).foregroundColor(InkC.red).kerned(0.2)
                                    .frame(maxWidth: .infinity).frame(height: 42)
                                    .background(InkC.redBg)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(InkC.redBorder, lineWidth: 1))
                            }
                            .buttonStyle(PlainButtonStyle())
                            Spacer().frame(height: 8)
                        }
                        InkButton(title: "关闭", primary: false, height: 40, fontSize: 11.5) { presentationMode.wrappedValue.dismiss() }
                        Text("点击「退出登录」后还会再弹出确认，防止误触")
                            .font(.system(size: 9)).foregroundColor(InkC.faint)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .padding(.horizontal, 18).padding(.top, 24)
                }
            }
        }
    }
}
