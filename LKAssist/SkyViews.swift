import SwiftUI
import UIKit

// MARK: - 晴空主题根视图（四页签：车况 / 用车 / 签到 / 我的）
struct SkyRootView: View {
    @EnvironmentObject var model: AppModel
    @State private var tab: Int = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            SkyBackdrop {
                Group {
                    switch tab {
                    case 0: SkyCarView()
                    case 1: SkyUseView()
                    case 2: SkySignView()
                    default: SkyProfileView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            SkyBottomBar(selected: $tab)
            if let toast = model.toastText {
                VStack {
                    Spacer()
                    ToastView(text: toast, error: model.toastError)
                        .padding(.bottom, 96)
                }
                .allowsHitTesting(false)
            }
        }
    }
}

// MARK: - 车况（首页）
struct SkyCarView: View {
    @EnvironmentObject var model: AppModel
    @State private var showVin = false
    @State private var pendingConfirm: CommandAction? = nil
    @State private var showConfirm = false

    private var v: VehicleInfo { model.vehicle }
    private var ex: VehicleExtras { model.extras }
    private var guest: Bool { !model.loggedIn }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 10) {
                heroCard
                if !guest, let err = model.syncError {
                    errorBanner(err)
                }
                statGrid
                fuelCard
                parkingCard
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 116)
        }
        .alert(pendingConfirm?.confirmTitle ?? "", isPresented: $showConfirm) {
            Button("取消", role: .cancel) { pendingConfirm = nil }
            Button("确认") {
                if let a = pendingConfirm { pendingConfirm = nil; run(a) }
            }
        } message: {
            Text(pendingConfirm?.confirmText ?? "")
        }
    }

    private func trigger(_ action: CommandAction) {
        if !model.loggedIn { model.showLogin = true; return }
        if model.commandInProgress != nil { model.toast("上一条指令执行中，请稍候"); return }
        if action.needsConfirm {
            pendingConfirm = action
            showConfirm = true
        } else {
            run(action)
        }
    }

    private func run(_ action: CommandAction) {
        Task { await model.runControl(action) }
    }

    private var lockAction: CommandAction { v.locked == true ? .unlock : .lock }
    private var engineAction: CommandAction { ex.engineRunning ? .engineStop : .engineStart }

    private var heroCard: some View {
        GlassCard(padding: 0, radius: 30) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("MY LYNK & CO").font(.system(size: 10, weight: .heavy)).foregroundColor(SkyC.blue).kerned(1.6)
                        HStack(spacing: 8) {
                            Text(guest ? "我的领克 01" : (v.model.isEmpty ? "领克 01" : v.model))
                                .font(.system(size: 24, weight: .heavy)).foregroundColor(SkyC.ink).lineLimit(1)
                            lockPill
                        }
                        Text(subtitleText).font(.system(size: 11.5)).foregroundColor(SkyC.sub).lineLimit(2)
                    }
                    Spacer(minLength: 4)
                    SkyRoundButton(systemName: "arrow.clockwise", loading: model.syncing && model.loggedIn) {
                        if !model.loggedIn { model.showLogin = true } else { Task { await model.refreshCloud(loud: true) } }
                    }
                }
                .padding(.horizontal, 16).padding(.top, 15)
                Spacer().frame(height: 10)
                HStack(spacing: 10) {
                    Text(v.plate.isEmpty ? "未绑定车牌" : v.plate)
                        .font(.system(size: 12, weight: .heavy)).foregroundColor(SkyC.ink)
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Color(hex: 0xE3EDF6, alpha: 0.6)).clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    Text(v.vin.isEmpty ? "未同步" : (showVin ? v.vin : "VIN " + SkyFmt.maskVin(v.vin)))
                        .font(.system(size: 10, weight: .semibold)).foregroundColor(SkyC.sub).lineLimit(1)
                    Spacer(minLength: 4)
                    if !v.vin.isEmpty {
                        Button { showVin.toggle() } label: {
                            Image(systemName: showVin ? "eye.slash" : "info.circle").font(.system(size: 15, weight: .semibold)).foregroundColor(SkyC.sub)
                                .frame(width: 26, height: 26)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
                .padding(.horizontal, 16)
                Spacer().frame(height: 8)
                ZStack {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(LinearGradient(colors: [Color(hex: 0xEAF4FD, alpha: 0.6), Color(hex: 0xF7FBFF, alpha: 0.4)], startPoint: .top, endPoint: .bottom))
                        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color(hex: 0xFFFFFF, alpha: 0.6), lineWidth: 1))
                    Car360View(vehicle: v).frame(height: 180)
                }
                .frame(height: 190)
                .padding(.horizontal, 16)
                Spacer().frame(height: 10)
                HStack(spacing: 0) {
                    controlButton(
                        icon: v.locked == false ? "lock.open.fill" : "lock.fill",
                        label: v.locked == true ? "已锁车" : (v.locked == false ? "未锁车" : "锁车"),
                        primary: v.locked == false,
                        busy: model.commandInProgress == lockAction
                    ) { trigger(lockAction) }
                    controlButton(icon: "megaphone.fill", label: "鸣笛", primary: false, busy: model.commandInProgress == .horn) { trigger(.horn) }
                    controlButton(icon: "lightbulb.fill", label: "闪灯", primary: false, busy: model.commandInProgress == .light) { trigger(.light) }
                    controlButton(icon: "bell.and.waves.left.and.right.fill", label: "鸣笛闪灯", primary: false, busy: model.commandInProgress == .both) { trigger(.both) }
                    controlButton(icon: "power", label: ex.engineRunning ? "熄火" : "启动", primary: ex.engineRunning, busy: model.commandInProgress == engineAction) { trigger(engineAction) }
                }
                .padding(.horizontal, 8).padding(.bottom, 4)
                // 全部控制：车窗（RWS）/ 空调（RCE）半屏面板；右对齐胶囊入口（对齐安卓 1.1.25）
                HStack {
                    Spacer()
                    ComfortEntryButton(style: .sky) { model.openAllControls() }
                }
                .padding(.horizontal, 16).padding(.top, 5).padding(.bottom, 6)
                if !model.lastControlTitle.isEmpty {
                    Text("最近车控：\(model.lastControlTitle) · \(model.lastControlResult)")
                        .font(.system(size: 10)).foregroundColor(SkyC.sub).lineLimit(2)
                        .padding(.horizontal, 16).padding(.bottom, 10)
                }
            }
        }
    }

    private var lockPill: some View {
        let text: String = guest ? "示例数据" : (v.locked == true ? "已锁车" : (v.locked == false ? "未锁车" : "状态未知"))
        let color: Color = guest ? SkyC.blue : (v.locked == true ? SkyC.green : (v.locked == false ? SkyC.amber : SkyC.sub))
        let bg: Color = guest ? SkyC.blueSoft : (v.locked == true ? SkyC.greenBg : (v.locked == false ? SkyC.amberBg : Color(hex: 0xE7EEF5)))
        return SkyPillText(text: text, color: color, bg: bg)
    }

    private var subtitleText: String {
        if guest { return "示例数据 · 登录后同步你的爱车" }
        var parts: [String] = []
        if v.locked == true { parts.append("车辆已上锁") } else if v.locked == false { parts.append("车辆已解锁") } else { parts.append("状态未知") }
        if let p = model.parkedDurationText { parts.append("停车 \(p)") }
        if let a = SkyFmt.timeAgo(v.updatedAt) { parts.append("\(a)更新") }
        return parts.joined(separator: " · ")
    }

    private func errorBanner(_ err: String) -> some View {
        GlassCard(padding: 12, radius: 20, bg: Color(hex: 0xFFF6E8, alpha: 0.85)) {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundColor(SkyC.amber)
                VStack(alignment: .leading, spacing: 2) {
                    Text("车辆状态同步失败").font(.system(size: 12, weight: .bold)).foregroundColor(SkyC.ink)
                    Text(err).font(.system(size: 10)).foregroundColor(SkyC.sub).lineLimit(2)
                }
                Spacer()
                SkyChipButton(title: "重试") { Task { await model.refreshCloud(loud: true) } }
            }
        }
    }

    private func controlButton(icon: String, label: String, primary: Bool, busy: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                ZStack {
                    Circle()
                        .fill(primary ? AnyShapeStyle(LinearGradient(colors: [SkyC.blue, SkyC.blueLight], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(Color(hex: 0xFFFFFF, alpha: 0.9)))
                        .frame(width: 48, height: 48)
                        .overlay(Circle().stroke(primary ? Color.clear : Color(hex: 0xFFFFFF, alpha: 0.8), lineWidth: 1))
                    if busy {
                        ProgressView().progressViewStyle(CircularProgressViewStyle(tint: primary ? .white : SkyC.blue)).scaleEffect(0.7)
                    } else {
                        Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundColor(primary ? .white : SkyC.ink)
                    }
                }
                Text(busy ? "执行中" : label)
                    .font(.system(size: 11, weight: primary ? .bold : .semibold))
                    .foregroundColor(primary ? SkyC.blue : SkyC.ink2).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PlainButtonStyle())
    }

    private var fuelPct: Double? {
        if let s = ex.fuelPct, let d = Double(s.replacingOccurrences(of: "%", with: "").trimmingCharacters(in: .whitespaces)) { return d }
        guard let f = Double(v.fuelText), let tank = ex.fuelTankCapacity, tank > 0 else { return nil }
        return f / tank * 100.0
    }

    private var tyreState: (text: String, ok: Bool, warn: Bool) {
        let t = ex.tyre ?? ""
        if guest { return (t.isEmpty ? "正常" : t, true, false) }
        if t == "正常" { return ("胎压正常", true, false) }
        if t.isEmpty || t == "暂无数据" { return ("胎压未同步", false, false) }
        return (t, false, true)
    }

    private var doorState: (text: String, sub: String) {
        if ex.door == nil && ex.window == nil { return ("暂无数据", "等待车辆上报") }
        let open = (ex.door ?? "").contains("未") || (ex.window ?? "").contains("未")
        return open ? ("未关闭", "车门或车窗未关闭") : ("已关闭", "车门、车窗已关闭")
    }

    private var trunkState: (text: String, sub: String) {
        if ex.sunroof == nil && ex.trunk == nil { return ("暂无数据", "等待车辆上报") }
        let sr = ex.sunroof ?? ""
        let tr = ex.trunk ?? ""
        let open = (sr.contains("开") && sr != "已关闭") || (!tr.isEmpty && tr != "已关闭")
        return open ? ("未关闭", "天窗或后备箱未关闭") : ("已关闭", "天窗、后备箱已关闭")
    }

    private var serviceRemainPct: Double? {
        guard let s = ex.serviceKm, let km = Double(s) else { return nil }
        let cycle = Double(max(Store.maintCycleKm, 1))
        return min(max(km / cycle, 0), 1)
    }

    private var statGrid: some View {
        let tank = ex.fuelTankCapacity ?? (Store.fuelTankOfficial > 0 ? Store.fuelTankOfficial : 0)
        let pct = fuelPct
        let tyre = tyreState
        let door = doorState
        let trunk = trunkState
        let fuelValue = v.fuelText.isEmpty ? "—" : v.fuelText + " L"
        let rangePct = v.rangeKm >= 0 ? min(max(Double(v.rangeKm) / 600.0 * 100.0, 0), 100) : 0
        let serviceText: String = ex.serviceKm.map { "距保养 \($0) km" } ?? (ex.maintenance ?? "保养暂无数据")
        return VStack(spacing: 9) {
            HStack(spacing: 9) {
                ringCard(title: "油量", value: fuelValue,
                         sub: pct != nil ? "\(Int(pct!))% 剩余 · \(tank > 0 ? "\(Int(tank))L 油箱" : "云端油量")" : "油量未同步",
                         ringText: pct != nil ? "\(Int(pct!))%" : "—", progress: (pct ?? 0) / 100.0)
                ringCard(title: "续航", value: v.rangeKm >= 0 ? "\(v.rangeKm) km" : "—", sub: "预计可用里程",
                         ringText: v.rangeKm >= 0 ? "\(v.rangeKm)" : "—", progress: rangePct / 100.0)
            }
            HStack(spacing: 9) {
                iconCard(title: "胎压", value: tyre.text, sub: ex.tyreTemp.map { "胎温 \($0)" } ?? "四轮监测",
                         ok: tyre.ok, warn: tyre.warn, neutral: !tyre.ok && !tyre.warn, icon: tyre.warn ? "exclamationmark.triangle.fill" : "checkmark")
                ringCard(title: "总里程", value: v.mileage >= 0 ? "\(SkyFmt.count(v.mileage)) km" : "—", sub: serviceText,
                         ringText: serviceRemainPct.map { "\(Int($0 * 100))%" } ?? "—", progress: serviceRemainPct ?? 0)
            }
            HStack(spacing: 9) {
                iconCard(title: "车内温度", value: ex.cabinTemp ?? "--", sub: ex.cabinTemp == nil ? "温度未同步" : "座舱温度",
                         ok: ex.cabinTemp != nil, warn: false, neutral: ex.cabinTemp == nil, icon: "fanblades.fill", ringText: "°C")
                iconCard(title: "电瓶电压", value: ex.battery ?? "--", sub: "12V 蓄电池",
                         ok: ex.battery != nil, warn: false, neutral: ex.battery == nil, icon: "battery.75")
            }
            HStack(spacing: 9) {
                iconCard(title: "车门 / 车窗", value: door.text, sub: door.sub,
                         ok: door.text == "已关闭", warn: door.text == "未关闭", neutral: door.text == "暂无数据",
                         icon: door.text == "未关闭" ? "exclamationmark.triangle.fill" : "checkmark")
                iconCard(title: "天窗 / 后备箱", value: trunk.text, sub: trunk.sub,
                         ok: trunk.text == "已关闭", warn: trunk.text == "未关闭", neutral: trunk.text == "暂无数据",
                         icon: trunk.text == "未关闭" ? "exclamationmark.triangle.fill" : "checkmark")
            }
        }
    }

    private func ringCard(title: String, value: String, sub: String, ringText: String, progress: Double) -> some View {
        GlassCard(padding: 12, radius: 24) {
            HStack(spacing: 9) {
                SkyRing(text: ringText, progress: progress, color: SkyC.blue, size: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 10.5)).foregroundColor(SkyC.sub).lineLimit(1)
                    Text(value).font(.system(size: 16, weight: .heavy)).foregroundColor(SkyC.ink).lineLimit(1).minimumScaleFactor(0.75)
                    Text(sub).font(.system(size: 9)).foregroundColor(SkyC.sub).lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func iconCard(title: String, value: String, sub: String, ok: Bool, warn: Bool, neutral: Bool, icon: String, ringText: String? = nil) -> some View {
        let ringColor: Color = warn ? SkyC.red : (neutral ? SkyC.faint : (ok ? SkyC.green : SkyC.blue))
        let bg: Color = warn ? SkyC.redBg : (neutral ? Color(hex: 0xE7EEF5, alpha: 0.6) : SkyC.greenBg)
        return GlassCard(padding: 12, radius: 24) {
            HStack(spacing: 9) {
                ZStack {
                    Circle().fill(bg).frame(width: 46, height: 46)
                        .overlay(Circle().stroke(ringColor.opacity(0.75), lineWidth: 2))
                    if let rt = ringText {
                        Text(rt).font(.system(size: 11, weight: .heavy)).foregroundColor(SkyC.sub)
                    } else {
                        Image(systemName: icon).font(.system(size: 17, weight: .bold)).foregroundColor(ringColor)
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 10.5)).foregroundColor(SkyC.sub).lineLimit(1)
                    Text(value).font(.system(size: 16, weight: .heavy)).foregroundColor(warn ? SkyC.red : (ok ? SkyC.green : SkyC.ink)).lineLimit(1).minimumScaleFactor(0.7)
                    Text(sub).font(.system(size: 9)).foregroundColor(SkyC.sub).lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var fuelCard: some View {
        let stats = FuelLogEngine.compute(model.fuelRecords)
        let official = (ex.avgFuel ?? "").replacingOccurrences(of: "L/100km", with: "").trimmingCharacters(in: .whitespaces)
        return GlassCard(padding: 14, radius: 26) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 7) {
                    Image(systemName: "fuelpump.fill").font(.system(size: 15, weight: .semibold)).foregroundColor(SkyC.blue)
                    Text("平均油耗").font(.system(size: 15, weight: .heavy)).foregroundColor(SkyC.ink)
                    Spacer()
                    Text("官方数据与手动计算分开统计").font(.system(size: 9.5)).foregroundColor(SkyC.faint).lineLimit(1)
                }
                Spacer().frame(height: 12)
                HStack(alignment: .center, spacing: 0) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("官方平均油耗").font(.system(size: 11)).foregroundColor(SkyC.sub)
                        HStack(alignment: .lastTextBaseline, spacing: 4) {
                            Text(official.isEmpty ? "—" : official).font(.system(size: 28, weight: .heavy)).foregroundColor(SkyC.ink)
                            Text("L/100km").font(.system(size: 10)).foregroundColor(SkyC.sub)
                        }
                        Text("官方 App 车况数据").font(.system(size: 10)).foregroundColor(SkyC.sub)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Rectangle().fill(SkyC.line).frame(width: 1, height: 58)
                    Button {
                        if model.loggedIn { model.openFuelLog(startForm: false) } else { model.showLogin = true }
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("手动计算油耗").font(.system(size: 11)).foregroundColor(SkyC.sub)
                            HStack(alignment: .lastTextBaseline, spacing: 4) {
                                Text(stats.avgConsumption != nil ? SkyFmt.num(stats.avgConsumption!, 1) : "--").font(.system(size: 28, weight: .heavy)).foregroundColor(SkyC.ink)
                                Text("L/100km").font(.system(size: 10)).foregroundColor(SkyC.sub)
                            }
                            Text(stats.avgConsumption != nil ? "基于本地加油记录 · 共 \(stats.totalCount) 条" : "至少 2 条加油记录后计算")
                                .font(.system(size: 10)).foregroundColor(SkyC.sub).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 14)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
        }
    }

    private var parkingCard: some View {
        let lat = ex.latitude ?? 0
        let lng = ex.longitude ?? 0
        let hasPos = lat != 0 || lng != 0
        let address: String = guest ? "苏州市工业园区 · 星湖街 328 号（示例）" : ((ex.locationAddress ?? "").isEmpty ? (hasPos ? "车辆已上报停放位置" : "暂未获取到停车位置") : ex.locationAddress!)
        let parked: String = guest ? "已停车 5 小时 12 分（示例）" : (model.parkedDurationText.map { "已停车 \($0)" } ?? (v.locked == false ? "车辆未锁车 · 无法计算停放" : "停车时长未知"))
        return GlassCard(padding: 14, radius: 26) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 11) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous).fill(SkyC.blueSoft).frame(width: 40, height: 40)
                        Image(systemName: "location.fill").font(.system(size: 17, weight: .semibold)).foregroundColor(SkyC.blue)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("停车位置").font(.system(size: 13, weight: .heavy)).foregroundColor(SkyC.ink)
                        Text(address).font(.system(size: 12, weight: .semibold)).foregroundColor(SkyC.ink2).lineLimit(2)
                        if !guest && hasPos {
                            Text(String(format: "%.4f°N, %.4f°E", lat, lng)).font(.system(size: 10)).foregroundColor(SkyC.sub)
                        }
                    }
                    Spacer(minLength: 0)
                }
                Spacer().frame(height: 11)
                HStack(spacing: 6) {
                    HStack(spacing: 6) {
                        Image(systemName: "parkingsign").font(.system(size: 13, weight: .semibold)).foregroundColor(SkyC.blue)
                        Text(parked).font(.system(size: 11, weight: .bold)).foregroundColor(SkyC.ink2).lineLimit(1)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color(hex: 0xE3EDF7, alpha: 0.5)).clipShape(Capsule())
                    SkyChipButton(title: "刷新", disabled: model.syncing) {
                        if !model.loggedIn { model.showLogin = true } else { Task { await model.refreshCloud(loud: true) } }
                    }
                    SkyChipButton(title: "导航到车辆", color: hasPos ? SkyC.blue : SkyC.faint, bg: hasPos ? SkyC.blueSoft : Color(hex: 0xE3EDF7, alpha: 0.5)) {
                        if !model.loggedIn { model.showLogin = true; return }
                        if hasPos, let url = URL(string: "http://maps.apple.com/?daddr=\(lat),\(lng)") {
                            UIApplication.shared.open(url)
                        } else {
                            model.toast("暂未获取到停车位置", error: true)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - 用车（油耗 / 保养 / 行程）
struct SkyUseView: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject private var tripStore = TripStore.shared
    @State private var tab: Int = 0
    @State private var showPlan = false
    @State private var selectedTrip: TripItem? = nil

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("USE & CARE").font(.system(size: 9, weight: .heavy)).foregroundColor(SkyC.blue).kerned(1.4)
                        Text("用车").font(.system(size: 23, weight: .heavy)).foregroundColor(SkyC.ink)
                    }
                    Spacer()
                    if tab == 2 {
                        SkyRoundButton(systemName: "arrow.clockwise", loading: tripStore.loading) {
                            if !model.loggedIn { model.showLogin = true } else { Task { await tripStore.reload(force: true) } }
                        }
                    }
                }
                .padding(.top, 8)
                SkySegmented(options: ["油耗", "保养", "行程"], selected: $tab)
                if tab == 0 { fuelTab }
                else if tab == 1 { maintTab }
                else { tripsTab }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 116)
        }
        .onAppear {
            if tab == 2 && model.loggedIn && !tripStore.loaded && !tripStore.loading {
                Task { await tripStore.reload() }
            }
        }
        .onChange(of: tab) { newValue in
            if newValue == 2 && model.loggedIn && !tripStore.loaded && !tripStore.loading {
                Task { await tripStore.reload() }
            }
        }
        .sheet(isPresented: $showPlan) {
            MaintenancePlanSheet().environmentObject(model)
        }
        .sheet(item: $selectedTrip) { trip in
            ZStack {
                SkyBackdrop {
                    TripDetailView(tripId: trip.id, onBack: { selectedTrip = nil }, store: tripStore)
                        .environmentObject(model)
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                }
            }
        }
    }

    private var fuelTab: some View {
        let stats = FuelLogEngine.compute(model.fuelRecords)
        return VStack(spacing: 10) {
            GlassCard(padding: 16, radius: 28) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 7) {
                        Image(systemName: "fuelpump.fill").font(.system(size: 15, weight: .semibold)).foregroundColor(SkyC.blue)
                        Text("手动计算油耗").font(.system(size: 15, weight: .heavy)).foregroundColor(SkyC.ink)
                    }
                    Spacer().frame(height: 12)
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        Text(stats.avgConsumption != nil ? SkyFmt.num(stats.avgConsumption!, 1) : "--").font(.system(size: 32, weight: .heavy)).foregroundColor(SkyC.ink)
                        Text("L/100km").font(.system(size: 11)).foregroundColor(SkyC.sub)
                    }
                    Text(stats.totalCount > 0 ? "基于 \(stats.totalCount) 条本地加油记录 · \(stats.fullCount) 次加满" : "基于本地加油记录 · 至少两条记录后生成统计")
                        .font(.system(size: 11)).foregroundColor(SkyC.sub).padding(.top, 3)
                    if stats.totalCount > 0 {
                        Divider().background(SkyC.line).padding(.vertical, 10)
                        HStack(spacing: 0) {
                            miniStat("累计花费", "¥\(SkyFmt.money(stats.totalAmount))")
                            miniStat("累计加油", "\(SkyFmt.num(stats.totalLiters, 1)) L")
                            miniStat("统计里程", "\(SkyFmt.km(stats.totalDistance)) km")
                        }
                    }
                }
            }
            SkyPrimaryButton(title: "记一笔", icon: "plus", height: 52) {
                if !model.loggedIn { model.showLogin = true } else { model.openFuelLog(startForm: true) }
            }
            HStack {
                Text("加油记录").font(.system(size: 18, weight: .heavy)).foregroundColor(SkyC.ink)
                Spacer()
                if stats.totalCount > 0 {
                    Button { model.openFuelLog(startForm: false) } label: {
                        Text("管理 ›").font(.system(size: 11, weight: .bold)).foregroundColor(SkyC.blue)
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding(.horizontal, 4).padding(.top, 2)
            if stats.totalCount == 0 {
                GlassCard(padding: 18, radius: 24) {
                    Text("还没有加油记录，点击「记一笔」记录第一次加油吧。").font(.system(size: 12)).foregroundColor(SkyC.sub)
                }
            } else {
                GlassCard(padding: 0, radius: 24) {
                    VStack(spacing: 0) {
                        ForEach(Array(stats.recordsDesc.prefix(12).enumerated()), id: \.element.id) { idx, calc in
                            if idx > 0 { Divider().background(SkyC.line) }
                            Button { model.openFuelLog(startForm: false) } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 6) {
                                            Text(SkyFmt.time(calc.record.timeMs, "yyyy-MM-dd")).font(.system(size: 11, weight: .bold)).foregroundColor(SkyC.sub)
                                            SkyPillText(text: calc.record.full ? "加满" : "未加满", color: calc.record.full ? SkyC.green : SkyC.amber, bg: calc.record.full ? SkyC.greenBg : SkyC.amberBg)
                                        }
                                        Text("\(SkyFmt.num(calc.record.liters, 2)) L · \(SkyFmt.time(calc.record.timeMs, "HH:mm")) · \(SkyFmt.count(Int(calc.record.odometer))) km")
                                            .font(.system(size: 11.5, weight: .semibold)).foregroundColor(SkyC.ink2)
                                    }
                                    Spacer()
                                    VStack(alignment: .trailing, spacing: 3) {
                                        Text("¥\(SkyFmt.money(calc.record.amount))").font(.system(size: 14, weight: .heavy)).foregroundColor(SkyC.ink)
                                        Text(calc.consumption != nil ? "\(SkyFmt.num(calc.consumption!, 1)) L/100km" : (calc.record.full ? "待下次加满" : "未参与计算"))
                                            .font(.system(size: 9.5)).foregroundColor(SkyC.sub)
                                    }
                                }
                                .padding(.horizontal, 14).padding(.vertical, 10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }
            }
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "info.circle.fill").font(.system(size: 12)).foregroundColor(SkyC.sub)
                Text("连续两次加满即可算出真实百公里油耗；未加满的记录只做金额统计，不参与油耗计算。").font(.system(size: 10)).foregroundColor(SkyC.sub)
            }
            .padding(.horizontal, 4).padding(.top, 2)
        }
    }

    private func miniStat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(size: 14, weight: .heavy)).foregroundColor(SkyC.ink).lineLimit(1).minimumScaleFactor(0.75)
            Text(label).font(.system(size: 9.5)).foregroundColor(SkyC.sub)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var maintCalc: (km: Int?, days: Int?, source: String, lastText: String, manual: Bool) {
        let ex = model.extras
        let manual = Store.maintLastKm >= 0 || !Store.maintLastDate.isEmpty
        if manual {
            var km: Int? = nil
            var days: Int? = nil
            let lastText = [Store.maintLastDate, Store.maintLastKm >= 0 ? "\(SkyFmt.count(Store.maintLastKm)) km" : ""].filter { !$0.isEmpty }.joined(separator: " · ")
            if Store.maintLastKm >= 0 && model.vehicle.mileage >= 0 {
                km = max(Store.maintLastKm + Store.maintCycleKm - model.vehicle.mileage, 0)
            }
            if !Store.maintLastDate.isEmpty {
                let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
                if let d = f.date(from: Store.maintLastDate) {
                    var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
                    if let due = cal.date(byAdding: .month, value: Store.maintCycleMonths, to: d) {
                        days = Int(ceil(due.timeIntervalSinceNow / 86400.0))
                    }
                }
            }
            return (km, days, "手动填写 · 本地保养计划", lastText.isEmpty ? "手动填写" : lastText, true)
        }
        return (Int(ex.serviceKm ?? ""), Int(ex.serviceDays ?? ""), "来自车辆云端保养提示", "未设置", false)
    }

    private var maintTab: some View {
        let calc = maintCalc
        let dueText: String = {
            if calc.km == nil && calc.days == nil { return "暂无保养数据" }
            if (calc.km ?? 1) <= 0 || (calc.days ?? 1) <= 0 { return "已超期" }
            if (calc.km ?? 99999) <= 1000 || (calc.days ?? 99999) <= 30 { return "即将到期" }
            return "状态良好"
        }()
        let dueColor: Color = dueText == "已超期" ? SkyC.red : (dueText == "即将到期" ? SkyC.amber : (dueText == "状态良好" ? SkyC.green : SkyC.sub))
        let dueBg: Color = dueText == "已超期" ? SkyC.redBg : (dueText == "即将到期" ? SkyC.amberBg : (dueText == "状态良好" ? SkyC.greenBg : Color(hex: 0xE7EEF5)))
        let progress: Double = calc.km != nil ? min(max(Double(calc.km!) / Double(max(Store.maintCycleKm, 1)), 0.01), 1.0) : 0.67
        return VStack(spacing: 10) {
            GlassCard(padding: 16, radius: 28) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Image(systemName: "wrench.and.screwdriver.fill").font(.system(size: 15, weight: .semibold)).foregroundColor(SkyC.blue)
                        Text("下次保养").font(.system(size: 15, weight: .heavy)).foregroundColor(SkyC.ink)
                        Spacer()
                        SkyPillText(text: dueText, color: dueColor, bg: dueBg)
                    }
                    Spacer().frame(height: 10)
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        Text(calc.km != nil ? SkyFmt.count(calc.km!) : "—").font(.system(size: 36, weight: .heavy)).foregroundColor(SkyC.ink)
                        Text("km").font(.system(size: 12, weight: .bold)).foregroundColor(SkyC.sub)
                    }
                    if let d = calc.days {
                        Text(d >= 0 ? "距保养到期还有 \(d) 天" : "已超期 \(-d) 天").font(.system(size: 11.5)).foregroundColor(SkyC.sub).padding(.top, 3)
                    } else {
                        Text("距保养到期天数暂无").font(.system(size: 11.5)).foregroundColor(SkyC.sub).padding(.top, 3)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color(hex: 0x87A9C5, alpha: 0.22)).frame(height: 5)
                            Capsule().fill(LinearGradient(colors: [SkyC.blue, SkyC.blueLight], startPoint: .leading, endPoint: .trailing))
                                .frame(width: geo.size.width * CGFloat(progress), height: 5)
                        }
                    }
                    .frame(height: 5).padding(.top, 12)
                    HStack {
                        Text(calc.source).font(.system(size: 9.5)).foregroundColor(SkyC.sub).lineLimit(1)
                        Spacer()
                        Text("\(Int(progress * 100))%").font(.system(size: 9.5)).foregroundColor(SkyC.sub)
                    }
                    .padding(.top, 6)
                    Divider().background(SkyC.line).padding(.vertical, 8)
                    kv("上次保养", calc.lastText)
                    kv("保养周期", "默认 \(SkyFmt.count(Store.maintCycleKm)) km / \(Store.maintCycleMonths) 个月")
                    kv("云端提示", (calc.km != nil || calc.days != nil) ? "距下次保养约 \(calc.km.map { "\(SkyFmt.count($0)) km" } ?? "—") / \(calc.days.map { "\($0) 天" } ?? "—")" : "暂无")
                    kv("主要项目", "更换发动机机油和机滤")
                    if calc.manual {
                        SkyPillText(text: "手动填写 · 覆盖云端计算", color: SkyC.amber, bg: SkyC.amberBg).padding(.top, 6)
                    }
                }
            }
            SkyPrimaryButton(title: "设置保养计划", icon: "wrench.fill", height: 52) {
                if !model.loggedIn { model.showLogin = true } else { showPlan = true }
            }
            GlassCard(padding: 14, radius: 26) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("保养建议").font(.system(size: 15, weight: .heavy)).foregroundColor(SkyC.ink).padding(.bottom, 6)
                    kv("机油 · 机滤", "每 \(SkyFmt.count(Store.maintCycleKm)) km / \(Store.maintCycleMonths) 个月")
                    kv("空气滤芯", "每 20,000 km")
                    kv("空调滤芯", "每 10,000 km")
                    kv("制动液", "每 2 年")
                }
            }
        }
    }

    private func kv(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label).font(.system(size: 12.5)).foregroundColor(SkyC.ink2).frame(width: 76, alignment: .leading)
            Spacer(minLength: 8)
            Text(value).font(.system(size: 12.5, weight: .semibold)).foregroundColor(SkyC.sub).multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 6)
    }

    private var tripsTab: some View {
        let items = tripStore.items
        let totalKm = items.reduce(0.0) { $0 + $1.distanceKm }
        let latest = items.max { $0.startTimeMs < $1.startTimeMs }
        let mileageKm = model.loggedIn && model.vehicle.mileage > 0 ? Double(model.vehicle.mileage) : totalKm
        let kmText: String = mileageKm >= 10000 ? String(format: "%.2f万", mileageKm / 10000.0) : SkyFmt.num(mileageKm, 1)
        return VStack(spacing: 10) {
            GlassCard(padding: 16, radius: 28) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 7) {
                        Image(systemName: "point.topleft.down.to.point.bottomright.curvepath.fill").font(.system(size: 15, weight: .semibold)).foregroundColor(SkyC.blue)
                        Text("近期行程").font(.system(size: 15, weight: .heavy)).foregroundColor(SkyC.ink)
                        Spacer()
                        if tripStore.loading { ProgressView().scaleEffect(0.7) }
                    }
                    Spacer().frame(height: 13)
                    HStack(alignment: .top, spacing: 0) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(alignment: .lastTextBaseline, spacing: 3) {
                                Text("\(items.count)").font(.system(size: 26, weight: .heavy)).foregroundColor(SkyC.ink)
                                Text("次").font(.system(size: 11)).foregroundColor(SkyC.sub)
                            }
                            Text("行程次数").font(.system(size: 10.5)).foregroundColor(SkyC.sub)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(alignment: .lastTextBaseline, spacing: 3) {
                                Text(kmText).font(.system(size: 26, weight: .heavy)).foregroundColor(SkyC.ink)
                                Text("km").font(.system(size: 11)).foregroundColor(SkyC.sub)
                            }
                            Text("累计里程").font(.system(size: 10.5)).foregroundColor(SkyC.sub)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(latest != nil ? SkyFmt.time(latest!.startTimeMs, "MM-dd HH:mm") : "—").font(.system(size: 17, weight: .heavy)).foregroundColor(SkyC.ink).lineLimit(1)
                            Text("最新行程").font(.system(size: 10.5)).foregroundColor(SkyC.sub)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            HStack {
                Text("行程明细").font(.system(size: 18, weight: .heavy)).foregroundColor(SkyC.ink)
                Spacer()
                Button {
                    if !model.loggedIn { model.showLogin = true } else { Task { await tripStore.reload(force: true) } }
                } label: {
                    Text(tripStore.loading ? "同步中…" : "共 \(items.count) 条 · 刷新").font(.system(size: 11, weight: .bold)).foregroundColor(SkyC.blue)
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(.horizontal, 4).padding(.top, 2)
            if !model.loggedIn {
                GlassCard(padding: 18, radius: 24) {
                    Text("登录后可查看领克云端行程记录与轨迹。").font(.system(size: 12)).foregroundColor(SkyC.sub)
                }
            } else if let err = tripStore.error, items.isEmpty {
                GlassCard(padding: 16, radius: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("行程同步失败：\(err)").font(.system(size: 12)).foregroundColor(SkyC.red)
                        SkyChipButton(title: "重新加载") { Task { await tripStore.reload(force: true) } }
                    }
                }
            } else if items.isEmpty && tripStore.loading {
                GlassCard(padding: 18, radius: 24) {
                    HStack(spacing: 8) {
                        ProgressView().scaleEffect(0.8)
                        Text("正在加载行程记录…").font(.system(size: 12)).foregroundColor(SkyC.sub)
                    }
                }
            } else if items.isEmpty {
                GlassCard(padding: 18, radius: 24) {
                    Text("暂无行程记录，行程数据来自车辆云端，驾驶后会自动同步。").font(.system(size: 12)).foregroundColor(SkyC.sub)
                }
            } else {
                GlassCard(padding: 0, radius: 24) {
                    VStack(spacing: 0) {
                        ForEach(Array(items.prefix(20).enumerated()), id: \.element.id) { idx, trip in
                            if idx > 0 { Divider().background(SkyC.line) }
                            Button { selectedTrip = trip } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 5) {
                                        Text(trip.startTimeMs > 0 ? SkyFmt.time(trip.startTimeMs, "MM-dd HH:mm") : (trip.title.isEmpty ? "行程" : trip.title))
                                            .font(.system(size: 13, weight: .heavy)).foregroundColor(SkyC.ink)
                                        Spacer()
                                        if let f = trip.fuelL {
                                            SkyPillText(text: "油耗 \(SkyFmt.num(f, 1)) L", color: SkyC.amber, bg: SkyC.amberBg)
                                        }
                                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundColor(SkyC.faint)
                                    }
                                    if !trip.startAddress.isEmpty || !trip.endAddress.isEmpty {
                                        Text("\(trip.startAddress.isEmpty ? "起点" : trip.startAddress) → \(trip.endAddress.isEmpty ? "终点" : trip.endAddress)")
                                            .font(.system(size: 10.5)).foregroundColor(SkyC.sub).lineLimit(1)
                                    }
                                    HStack(alignment: .top, spacing: 0) {
                                        tripMetric("\(SkyFmt.num(trip.distanceKm, 1)) km", "里程", 1)
                                        tripMetric(trip.durationMin >= 60 ? "\(trip.durationMin / 60) 小时 \(trip.durationMin % 60) 分" : "\(trip.durationMin) 分钟", "时长", 1.3)
                                        tripMetric(trip.avgSpeed != nil ? "\(SkyFmt.num(trip.avgSpeed!, 0)) km/h" : "—", "均速", 1)
                                    }
                                    .padding(.top, 5)
                                }
                                .padding(.horizontal, 14).padding(.vertical, 11)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                }
            }
        }
    }

    private func tripMetric(_ value: String, _ label: String, _ weight: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(size: 13, weight: .heavy)).foregroundColor(SkyC.ink).lineLimit(1).minimumScaleFactor(0.75)
            Text(label).font(.system(size: 9.5)).foregroundColor(SkyC.sub)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
