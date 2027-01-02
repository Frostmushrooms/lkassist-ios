import SwiftUI
import UIKit

// MARK: - 墨夜 v2 根视图（五页签：车况 / 状态 / 签到 / 服务 / 我的）
struct InkRootView: View {
    @EnvironmentObject var model: AppModel
    @State private var tab: Int = 0

    var body: some View {
        ZStack(alignment: .bottom) {
            InkGridBackdrop {
                Group {
                    switch tab {
                    case 0: InkCarView()
                    case 1: InkStatusView()
                    case 2: InkSignView()
                    case 3: InkServiceView()
                    default: InkProfileView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            InkBottomDock(selected: $tab)
            if let toast = model.toastText {
                VStack {
                    Spacer()
                    ToastView(text: toast, error: model.toastError).padding(.bottom, 88)
                }
                .allowsHitTesting(false)
            }
        }
    }
}

// MARK: - 车况
struct InkCarView: View {
    @EnvironmentObject var model: AppModel
    @State private var pendingConfirm: CommandAction? = nil
    @State private var showConfirm = false
    @State private var showTrips = false

    private var v: VehicleInfo { model.vehicle }
    private var ex: VehicleExtras { model.extras }
    private var guest: Bool { !model.loggedIn }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 8) {
                InkHeader(kicker: "MY LYNK & CO", title: guest ? "我的领克 01" : "我的领克 01", subtitle: subtitle, trailing: AnyView(
                    InkSquareButton(action: {
                        if !model.loggedIn { model.showLogin = true } else { Task { await model.refreshCloud(loud: true) } }
                    }) {
                        if model.syncing && model.loggedIn { ProgressView().scaleEffect(0.6) } else { Image(systemName: "arrow.clockwise").font(.system(size: 16, weight: .semibold)) }
                    }
                ))
                readoutStrip
                heroPanel
                if !guest, let err = model.syncError { syncBanner(err) }
                commandDeck
                // 全部控制：车窗（RWS）/ 空调（RCE）半屏面板；右对齐胶囊入口（对齐安卓 1.1.25）
                HStack {
                    Spacer()
                    ComfortEntryButton(style: .ink) { model.openAllControls() }
                }
                .padding(.horizontal, 4)
                fuelDoorPanel
                indexPanel
            }
            .padding(.horizontal, 14)
            .padding(.top, 6)
            .padding(.bottom, 96)
        }
        .alert(pendingConfirm?.confirmTitle ?? "", isPresented: $showConfirm) {
            Button("取消", role: .cancel) { pendingConfirm = nil }
            Button("确认") { if let a = pendingConfirm { pendingConfirm = nil; Task { await model.runControl(a) } } }
        } message: { Text(pendingConfirm?.confirmText ?? "") }
        .sheet(isPresented: $showTrips) {
            InkTripsSheet().environmentObject(model)
        }
    }

    private var subtitle: String {
        if guest { return "示例数据 · 登录后同步你的爱车" }
        var parts: [String] = [v.plate.isEmpty ? "未绑定车牌" : v.plate]
        parts.append(v.locked == true ? "已锁车" : (v.locked == false ? "已解锁" : "状态未知"))
        if let p = model.parkedDurationText { parts.append("停放 \(p)") }
        return parts.joined(separator: " · ")
    }

    private func trigger(_ action: CommandAction) {
        if !model.loggedIn { model.showLogin = true; return }
        if model.commandInProgress != nil { model.toast("上一条指令执行中，请稍候"); return }
        if action.needsConfirm { pendingConfirm = action; showConfirm = true }
        else { Task { await model.runControl(action) } }
    }

    private var fuelPct: Double? {
        if let s = ex.fuelPct, let d = Double(s.replacingOccurrences(of: "%", with: "").trimmingCharacters(in: .whitespaces)) { return d }
        guard let f = Double(v.fuelText), let tank = ex.fuelTankCapacity, tank > 0 else { return nil }
        return f / tank * 100.0
    }

    private var readoutStrip: some View {
        let pct = fuelPct
        let fuelValue: String = pct != nil ? "\(Int(pct!.rounded()))" : (v.fuelText.isEmpty ? "—" : v.fuelText)
        let fuelUnit: String = pct != nil ? "%" : "L"
        let odo = v.mileage >= 0 ? Double(v.mileage) : 0
        return InkPanel(padding: 0) {
            HStack(spacing: 0) {
                InkReadoutCell(label: "油量 · FUEL", value: fuelValue, unit: fuelUnit, fraction: (pct ?? 0) / 100, barColor: InkC.blue)
                    .padding(.leading, 13).padding(.trailing, 8)
                Rectangle().fill(InkC.line).frame(width: 1, height: 40)
                InkReadoutCell(label: "续航 · RANGE", value: v.rangeKm >= 0 ? "\(v.rangeKm)" : "—", unit: "km", fraction: v.rangeKm >= 0 ? min(max(Double(v.rangeKm) / 600.0, 0), 1) : 0, barColor: InkC.green)
                    .padding(.horizontal, 11)
                Rectangle().fill(InkC.line).frame(width: 1, height: 40)
                InkReadoutCell(label: "总里程 · ODO", value: v.mileage >= 0 ? SkyFmt.count(v.mileage) : "—", unit: "km", fraction: odo > 0 ? min(max((odo.truncatingRemainder(dividingBy: 10000)) / 10000.0, 0.05), 1) : 0, barColor: InkC.blue)
                    .padding(.leading, 11).padding(.trailing, 13)
            }
            .padding(.vertical, 10)
        }
    }

    private var heroPanel: some View {
        InkPanel(padding: 11, tick: true) {
            VStack(spacing: 0) {
                HStack {
                    InkChip(text: v.plate.isEmpty ? "未绑定车牌" : v.plate)
                    Spacer()
                    let lockText: String = guest ? "示例数据" : (v.locked == true ? "已锁车" + (model.parkedDurationText.map { " · 停放 \($0)" } ?? "") : (v.locked == false ? "已解锁" : "状态未知"))
                    if v.locked == false && !guest {
                        InkChip(text: lockText, color: InkC.amber, bg: InkC.amberBg, border: InkC.amberBorder, dot: InkC.amber)
                    } else {
                        InkChip(text: lockText, color: InkC.greenInk, bg: InkC.greenBg, border: InkC.greenBorder, dot: guest ? nil : InkC.green)
                    }
                }
                ZStack {
                    Car360View(vehicle: v).frame(height: 150)
                }
                .frame(height: 160)
            }
        }
    }

    private func syncBanner(_ err: String) -> some View {
        InkPanel(padding: 10, bg: Color(hex: 0x15110B), border: InkC.amberBorder) {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundColor(InkC.amber)
                VStack(alignment: .leading, spacing: 2) {
                    Text("车况同步失败").font(.system(size: 11.5, weight: .bold)).foregroundColor(InkC.ink)
                    Text(err).font(.system(size: 9.5)).foregroundColor(InkC.sub).lineLimit(2)
                }
                Spacer()
                Button { Task { await model.refreshCloud(loud: true) } } label: {
                    Text("重试").font(.system(size: 9, weight: .bold)).foregroundColor(InkC.amber)
                        .padding(.horizontal, 8).padding(.vertical, 5)
                        .background(InkC.amberBg).clipShape(RoundedRectangle(cornerRadius: 5)).overlay(RoundedRectangle(cornerRadius: 5).stroke(InkC.amberBorder, lineWidth: 1))
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
    }

    @ViewBuilder private var commandDeck: some View {
        let lockAction: CommandAction = v.locked == true ? .unlock : .lock
        let engineAction: CommandAction = ex.engineRunning ? .engineStop : .engineStart
        HStack(spacing: 7) {
            Button { trigger(lockAction) } label: {
                VStack(alignment: .leading, spacing: 5) {
                    if model.commandInProgress == lockAction {
                        ProgressView().scaleEffect(0.65)
                    } else {
                        Image(systemName: v.locked == false ? "lock.open.fill" : "lock.fill").font(.system(size: 21, weight: .semibold)).foregroundColor(InkC.blue)
                    }
                    Text(v.locked == true ? "已锁车" : (v.locked == false ? "已解锁" : "锁车")).font(.system(size: 12.5, weight: .heavy)).foregroundColor(InkC.ink)
                    Text(v.locked == true ? "点击解锁" : "点击锁车").font(.system(size: 9, weight: .semibold)).foregroundColor(InkC.faint)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .background(InkC.panel)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(InkC.line, lineWidth: 1))
            }
            .buttonStyle(PlainButtonStyle())
            .frame(height: 111)
            VStack(spacing: 7) {
                HStack(spacing: 7) {
                    InkCmdButton(icon: "megaphone.fill", label: "鸣笛", busy: model.commandInProgress == .horn) { trigger(.horn) }
                    InkCmdButton(icon: "lightbulb.fill", label: "闪灯", busy: model.commandInProgress == .light) { trigger(.light) }
                }
                HStack(spacing: 7) {
                    InkCmdButton(icon: "bell.and.waves.left.and.right.fill", label: "鸣笛 + 闪灯", busy: model.commandInProgress == .both) { trigger(.both) }
                    InkCmdButton(icon: "power", label: ex.engineRunning ? "熄火" : "引擎", busy: model.commandInProgress == engineAction) { trigger(engineAction) }
                }
            }
            .frame(height: 111)
        }
    }

    private var fuelDoorPanel: some View {
        let official = (ex.avgFuel ?? "").replacingOccurrences(of: "L/100km", with: "").trimmingCharacters(in: .whitespaces)
        let sparks: [CGFloat] = [0.38, 0.52, 0.46, 0.64, 0.50, 0.58]
        return InkPanel(padding: 0) {
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        InkMicro(text: "官方油耗 · AVG FUEL")
                        InkNum(value: official.isEmpty ? "—" : official, size: 17, unit: "L/100km")
                    }
                    Spacer()
                    HStack(alignment: .bottom, spacing: 3) {
                        ForEach(Array(sparks.enumerated()), id: \.offset) { idx, h in
                            RoundedRectangle(cornerRadius: 1).fill(idx % 2 == 1 ? InkC.amber : InkC.amber.opacity(0.55))
                                .frame(width: 4, height: 26 * h)
                        }
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 9)
                Rectangle().fill(InkC.line).frame(height: 1)
                VStack(alignment: .leading, spacing: 6) {
                    InkMicro(text: "车门 / 车窗 · DOORS")
                    HStack(spacing: 5) {
                        InkDoorChip(label: "四门", raw: ex.door)
                        InkDoorChip(label: "车窗", raw: ex.window)
                        InkDoorChip(label: "后备箱", raw: ex.trunk)
                        InkDoorChip(label: "天窗", raw: ex.sunroof)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 9)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var indexPanel: some View {
        InkPanel(padding: 0) {
            VStack(spacing: 0) {
                InkIndexRow(index: "01", title: "油耗记录", sub: "手动记账 · 自动计算百公里油耗", go: "＋ 记一笔") { model.openFuelLog(startForm: true) }
                Rectangle().fill(InkC.line).frame(height: 1)
                InkIndexRow(index: "02", title: "行程记录", sub: "领克云端行程记录", go: "全部 ›") { showTrips = true }
                Rectangle().fill(InkC.line).frame(height: 1)
                let hasPos = (ex.latitude ?? 0) != 0 || (ex.longitude ?? 0) != 0
                let addr: String = guest ? "示例位置 · 登录后定位真实车辆" : ((ex.locationAddress ?? "").isEmpty ? (hasPos ? "车辆已上报位置" : "暂未获取到停车位置") : ex.locationAddress!)
                InkIndexRow(index: "03", title: "车辆定位", sub: addr, go: "导航 ›") {
                    if !model.loggedIn { model.showLogin = true; return }
                    if hasPos, let url = URL(string: "http://maps.apple.com/?daddr=\(ex.latitude ?? 0),\(ex.longitude ?? 0)") { UIApplication.shared.open(url) }
                    else { model.toast("暂未获取到停车位置", error: true) }
                }
            }
        }
    }
}

private struct InkReadoutCell: View {
    let label: String
    let value: String
    let unit: String
    let fraction: Double
    let barColor: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            InkMicro(text: label)
            Spacer().frame(height: 5)
            InkNum(value: value, size: 19, unit: unit)
            Spacer().frame(height: 6)
            InkProgressBar(fraction: fraction, color: barColor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct InkCmdButton: View {
    let icon: String
    let label: String
    let busy: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                if busy { ProgressView().scaleEffect(0.55) }
                else { Image(systemName: icon).font(.system(size: 15, weight: .semibold)).foregroundColor(InkC.blue) }
                Text(label).font(.system(size: 9.5, weight: .bold)).foregroundColor(InkC.txt2).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity).frame(height: 52)
            .background(InkC.panel)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(InkC.line, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
    }
}

private struct InkDoorChip: View {
    let label: String
    let raw: String?
    var body: some View {
        let s = (raw ?? "").trimmingCharacters(in: .whitespaces)
        let none = s.isEmpty || s == "暂无数据"
        let closed = !none && (s == "已关闭" || (!s.contains("未") && !s.contains("开")))
        let text = none ? "\(label) —" : (closed ? "\(label) 关" : "\(label) 开")
        if none { InkChip(text: text, color: InkC.sub, small: true) }
        else if closed { InkChip(text: text, color: InkC.greenInk, bg: InkC.greenBg, border: InkC.greenBorder, dot: InkC.green, small: true) }
        else { InkChip(text: text, color: InkC.red, bg: InkC.redBg, border: InkC.redBorder, dot: InkC.red, small: true) }
    }
}

private struct InkIndexRow: View {
    let index: String
    let title: String
    let sub: String
    let go: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(index).font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundColor(InkC.faint).frame(width: 24, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 12.5, weight: .heavy)).foregroundColor(InkC.ink)
                    Text(sub).font(.system(size: 9.5)).foregroundColor(InkC.sub).lineLimit(1)
                }
                Spacer(minLength: 4)
                Text(go).font(.system(size: 10, weight: .bold)).foregroundColor(InkC.blue).lineLimit(1)
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - 车辆状态
struct InkStatusView: View {
    @EnvironmentObject var model: AppModel
    @State private var showVin = false

    private var v: VehicleInfo { model.vehicle }
    private var ex: VehicleExtras { model.extras }
    private var guest: Bool { !model.loggedIn }

    private func stateText(_ raw: String?, none: String = "暂无数据") -> String {
        guard let s = raw?.trimmingCharacters(in: .whitespaces), !s.isEmpty else { return none }
        return (s.contains("未") || s == "打开" || (s.contains("开") && s != "已关闭")) ? "未关闭" : "已关闭"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                InkHeader(kicker: "VEHICLE STATUS / OBD", title: "车辆状态", subtitle: "整车状态、门窗、轮胎、电气与保养", trailing: AnyView(
                    HStack(spacing: 7) {
                        InkChip(text: "OBD", small: false)
                        InkSquareButton(action: {
                            if !model.loggedIn { model.showLogin = true } else { Task { await model.refreshCloud(loud: true, full: true) } }
                        }) {
                            if model.syncing && model.loggedIn { ProgressView().scaleEffect(0.6) } else { Image(systemName: "arrow.clockwise").font(.system(size: 16, weight: .semibold)) }
                        }
                    }
                ))
                lockPanel
                InkSection(title: "行驶信息", more: "TELEMETRY")
                telemetryPanel
                InkSection(title: "发动机舱状态", more: "ENGINE BAY")
                engineGrid
                InkSection(title: "车身与座舱", more: "CABIN")
                cabinChips
                Spacer().frame(height: 20)
            }
            .padding(.horizontal, 14)
            .padding(.top, 6)
            .padding(.bottom, 96)
        }
        .sheet(isPresented: $showVin) {
            VinDetailSheet(vin: v.vin)
        }
    }

    private var lockPanel: some View {
        let unlocked = v.locked == false
        let door = (ex.door == nil && ex.window == nil) ? "暂无数据" : (((ex.door ?? "").contains("未") || (ex.window ?? "").contains("未")) ? "未关闭" : "全部关闭")
        let trunk = stateText(ex.trunk, none: ex.sunroof == nil && ex.trunk == nil ? "暂无数据" : "已关闭")
        let hood = stateText(ex.hood)
        return InkPanel(tick: true) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 0) {
                        InkMicro(text: "VEHICLE SAFETY")
                        Spacer().frame(height: 6)
                        HStack(alignment: .lastTextBaseline, spacing: 8) {
                            Text(guest ? "示例数据" : (v.locked == true ? "已锁车" : (v.locked == false ? "已解锁" : "状态未知")))
                                .font(.system(size: 26, weight: .bold, design: .monospaced)).foregroundColor(InkC.ink).kerned(-0.8)
                            if let p = model.parkedDurationText {
                                Text("停放 \(p)").font(.system(size: 11, weight: .bold)).foregroundColor(InkC.sub)
                            }
                        }
                        Spacer().frame(height: 8)
                        if guest { InkChip(text: "示例数据", color: InkC.blue, bg: InkC.blueBg, border: InkC.blueBorder, dot: InkC.blue) }
                        else { InkChip(text: "实时车况", color: InkC.greenInk, bg: InkC.greenBg, border: InkC.greenBorder, dot: InkC.green) }
                    }
                    Spacer()
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(unlocked ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x7CC0FF, alpha: 0.27), Color(hex: 0x3D8BFF, alpha: 0.18)], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(InkC.panel2))
                            .frame(width: 56, height: 56)
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(unlocked ? InkC.blueBorder : InkC.line2, lineWidth: 1))
                        Image(systemName: unlocked ? "lock.open.fill" : "lock.fill").font(.system(size: 24, weight: .semibold)).foregroundColor(unlocked ? InkC.blue2 : InkC.sub)
                    }
                }
                Spacer().frame(height: 11)
                Rectangle().fill(InkC.line).frame(height: 1)
                HStack(spacing: 0) {
                    InkStateCell(label: "车门 / 车窗", value: door)
                    Rectangle().fill(InkC.line).frame(width: 1, height: 32)
                    InkStateCell(label: "后备箱 / 天窗", value: trunk).padding(.leading, 10)
                    Rectangle().fill(InkC.line).frame(width: 1, height: 32)
                    InkStateCell(label: "引擎盖", value: hood).padding(.leading, 10)
                }
                .padding(.top, 10)
                Spacer().frame(height: 11)
                Rectangle().fill(InkC.line).frame(height: 1)
                HStack {
                    InkChip(text: v.plate.isEmpty ? "未绑定车牌" : v.plate, small: true)
                    if !v.vin.isEmpty {
                        Button { showVin = true } label: {
                            Text("VIN \(SkyFmt.maskVin(v.vin)) ›").font(.system(size: 9.5, design: .monospaced)).foregroundColor(InkC.sub)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    Spacer()
                    Text("\(SkyFmt.time(v.updatedAt, "HH:mm")) 更新").font(.system(size: 9)).foregroundColor(InkC.sub)
                }
                .padding(.top, 9)
            }
        }
    }

    private var telemetryPanel: some View {
        let official = (ex.avgFuel ?? "").replacingOccurrences(of: "L/100km", with: "").trimmingCharacters(in: .whitespaces)
        return InkPanel(padding: 0) {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    InkTelemetryCell(label: "平均速度", value: InkHelp.strip(ex.avgSpeed, "km/h").isEmpty ? "0" : InkHelp.strip(ex.avgSpeed, "km/h"), unit: "km/h").padding(.leading, 13).padding(.trailing, 6)
                    Rectangle().fill(InkC.line).frame(width: 1, height: 32)
                    InkTelemetryCell(label: "平均油耗", value: official.isEmpty ? "—" : official, unit: "L/100km").padding(.horizontal, 10)
                    Rectangle().fill(InkC.line).frame(width: 1, height: 32)
                    InkTelemetryCell(label: "本月流量", value: InkHelp.strip(model.flowText, "GB").isEmpty ? "—" : InkHelp.strip(model.flowText, "GB"), unit: "GB").padding(.leading, 10).padding(.trailing, 13)
                }
                .padding(.vertical, 11)
                Rectangle().fill(InkC.line).frame(height: 1)
                HStack(spacing: 0) {
                    InkTelemetryCell(label: "小计里程 1", value: InkHelp.strip(ex.trip1, "km").isEmpty ? "—" : InkHelp.strip(ex.trip1, "km"), unit: "km").padding(.leading, 13).padding(.trailing, 6)
                    Rectangle().fill(InkC.line).frame(width: 1, height: 32)
                    InkTelemetryCell(label: "小计里程 2", value: InkHelp.strip(ex.trip2, "km").isEmpty ? "—" : InkHelp.strip(ex.trip2, "km"), unit: "km").padding(.leading, 10).padding(.trailing, 13)
                }
                .padding(.vertical, 11)
            }
        }
    }

    private var engineGrid: some View {
        VStack(spacing: 1) {
            HStack(spacing: 1) {
                InkEngineCell(icon: "gauge", name: "机油油位", raw: ex.oilLevel)
                InkEngineCell(icon: "checkmark.shield.fill", name: "制动液液位", raw: ex.brakeFluid)
                InkEngineCell(icon: "fanblades.fill", name: "冷却液液位", raw: ex.coolantLevel)
            }
            HStack(spacing: 1) {
                InkEngineCell(icon: "fanblades.fill", name: "冷却液温度", raw: ex.coolantTemp)
                InkEngineCell(icon: "battery.75", name: "蓄电池", raw: ex.battery)
                InkEngineCell(icon: "engine.combustion.fill", name: "机油压力", raw: ex.oilPressure)
            }
        }
        .background(InkC.line)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(InkC.line, lineWidth: 1))
    }

    private var cabinChips: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if ex.tyre == "正常" { InkChip(text: "胎压 正常", color: InkC.greenInk, bg: InkC.greenBg, border: InkC.greenBorder, dot: InkC.green) }
                else if let t = ex.tyre, !t.isEmpty, t != "暂无数据" { InkChip(text: "胎压 \(t)", color: InkC.red, bg: InkC.redBg, border: InkC.redBorder, dot: InkC.red) }
                else { InkChip(text: "胎压 —") }
                if let b = ex.battery, !b.isEmpty { InkChip(text: "电瓶 \(b)", color: InkC.greenInk, bg: InkC.greenBg, border: InkC.greenBorder, dot: InkC.green) }
                else { InkChip(text: "电瓶 —") }
            }
            HStack(spacing: 6) {
                InkChip(text: "空调 \((ex.ac ?? "").isEmpty ? "—" : ex.ac!)")
                InkChip(text: "座椅加热 \((ex.seatHeat ?? "").isEmpty ? "—" : ex.seatHeat!)")
                InkChip(text: "车外 \((ex.outTemp ?? "").isEmpty ? "—" : ex.outTemp!)")
            }
            HStack(spacing: 6) {
                if let sk = ex.serviceKm, !sk.isEmpty { InkChip(text: "保养剩余 \(sk) km", color: InkC.amber, bg: InkC.amberBg, border: InkC.amberBorder, dot: InkC.amber) }
                InkChip(text: "车内温度 \((ex.cabinTemp ?? "").isEmpty ? "—" : ex.cabinTemp!)")
            }
        }
    }
}

enum InkHelp {
    static func strip(_ raw: String?, _ unit: String) -> String {
        guard var t = raw?.trimmingCharacters(in: .whitespaces) else { return "" }
        if t.lowercased().hasSuffix(unit.lowercased()) { t = String(t.dropLast(unit.count)).trimmingCharacters(in: .whitespaces) }
        return t
    }
}

private struct InkStateCell: View {
    let label: String
    let value: String
    var body: some View {
        let good = value == "全部关闭" || value == "已关闭"
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.system(size: 9.5)).foregroundColor(InkC.sub).lineLimit(1)
            Text(value).font(.system(size: 12, weight: .heavy)).foregroundColor(good ? InkC.greenInk : (value == "未关闭" ? InkC.red : InkC.sub)).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct InkTelemetryCell: View {
    let label: String
    let value: String
    let unit: String
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            InkMicro(text: label)
            InkNum(value: value, size: 17, unit: unit, unitSize: 8.5)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct InkEngineCell: View {
    let icon: String
    let name: String
    let raw: String?
    var body: some View {
        let value = (raw ?? "").trimmingCharacters(in: .whitespaces)
        let none = value.isEmpty || value == "暂无数据" || value == "—"
        let bad = value.contains("低") || value.contains("异常") || value.contains("高") || value.contains("报警") || value.contains("不足") || value.contains("未")
        let shown = none ? "—" : ((value.lowercased() == "normal" || value.lowercased() == "ok") ? "正常" : value)
        let color: Color = none ? InkC.sub : (bad ? InkC.red : InkC.greenInk)
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous).fill(InkC.ghost).frame(width: 28, height: 28)
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(InkC.line, lineWidth: 1))
                    Image(systemName: icon).font(.system(size: 13, weight: .semibold)).foregroundColor(InkC.txt2)
                }
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(none ? InkC.ghost : (bad ? InkC.redBg : InkC.greenBg))
                        .frame(width: 16, height: 16)
                        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(none ? InkC.line2 : (bad ? InkC.redBorder : InkC.greenBorder), lineWidth: 1))
                    Image(systemName: bad ? "exclamationmark.triangle.fill" : "checkmark").font(.system(size: 8, weight: .heavy)).foregroundColor(color)
                }
            }
            Spacer().frame(height: 6)
            Text(name).font(.system(size: 9.5)).foregroundColor(InkC.sub).lineLimit(1)
            Spacer().frame(height: 3)
            Text(shown).font(.system(size: 10.5, weight: .heavy)).foregroundColor(color).lineLimit(1)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(InkC.panel)
    }
}

// MARK: - 行程记录（墨夜）
struct InkTripsSheet: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject private var tripStore = TripStore.shared
    @Environment(\.presentationMode) var presentationMode
    @State private var selectedTripId: Int64? = nil

    var body: some View {
        ZStack {
            InkGridBackdrop {
                VStack(spacing: 0) {
                    if let id = selectedTripId, tripStore.items.contains(where: { $0.id == id }) {
                        TripDetailView(tripId: id, onBack: { selectedTripId = nil }, store: tripStore)
                            .environmentObject(model)
                            .padding(.horizontal, 12)
                            .padding(.top, 10)
                    } else {
                        listView
                    }
                }
            }
        }
        .onAppear {
            if model.loggedIn && !tripStore.loaded && !tripStore.loading { Task { await tripStore.reload() } }
        }
    }

    private var listView: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("行程记录").font(.system(size: 18, weight: .heavy)).foregroundColor(InkC.ink)
                    Text("数据来自领克官方云端行程接口").font(.system(size: 10)).foregroundColor(InkC.sub)
                }
                Spacer()
                InkChip(text: "\(tripStore.items.count) 条", color: InkC.blue, bg: InkC.blueBg, border: InkC.blueBorder, small: true)
                InkSquareButton(action: {
                    if !model.loggedIn { model.showLogin = true } else { Task { await tripStore.reload(force: true) } }
                }) {
                    if tripStore.loading { ProgressView().scaleEffect(0.55) } else { Image(systemName: "arrow.clockwise").font(.system(size: 14, weight: .semibold)) }
                }
            }
            .padding(.horizontal, 16).padding(.top, 18).padding(.bottom, 10)
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    if !model.loggedIn {
                        Text("登录后可查看领克云端行程记录与轨迹。").font(.system(size: 11.5)).foregroundColor(InkC.sub).padding(14)
                    } else if tripStore.loading && tripStore.items.isEmpty {
                        HStack(spacing: 8) { ProgressView().scaleEffect(0.8); Text("正在加载行程记录…").font(.system(size: 11.5)).foregroundColor(InkC.sub) }.padding(14)
                    } else if let err = tripStore.error, tripStore.items.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("行程同步失败：\(err)").font(.system(size: 11.5)).foregroundColor(InkC.red)
                            InkButton(title: "重新加载", primary: false, height: 38) { Task { await tripStore.reload(force: true) } }
                        }.padding(14)
                    } else if tripStore.items.isEmpty {
                        Text("暂无行程记录，行程数据来自车辆云端，驾驶后会自动同步。").font(.system(size: 11.5)).foregroundColor(InkC.sub).padding(14)
                    } else {
                        InkPanel(padding: 0) {
                            VStack(spacing: 0) {
                                ForEach(Array(tripStore.items.sorted { $0.startTimeMs > $1.startTimeMs }.enumerated()), id: \.element.id) { idx, trip in
                                    if idx > 0 { Rectangle().fill(InkC.line).frame(height: 1) }
                                    Button { selectedTripId = trip.id } label: {
                                        HStack(spacing: 8) {
                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(SkyFmt.time(trip.startTimeMs, "MM-dd")).font(.system(size: 14, weight: .bold, design: .monospaced)).foregroundColor(InkC.ink)
                                                InkMicro(text: SkyFmt.time(trip.startTimeMs, "HH:mm"))
                                            }
                                            .frame(width: 58, alignment: .leading)
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(!trip.startAddress.isEmpty || !trip.endAddress.isEmpty ? "\(trip.startAddress.isEmpty ? "起点" : trip.startAddress) → \(trip.endAddress.isEmpty ? "终点" : trip.endAddress)" : (trip.title.isEmpty ? "行程" : trip.title))
                                                    .font(.system(size: 11, weight: .bold)).foregroundColor(InkC.ink).lineLimit(2)
                                                Text("\(SkyFmt.num(trip.distanceKm, 1)) km · \(trip.durationMin >= 60 ? "\(trip.durationMin / 60) 小时 \(trip.durationMin % 60) 分" : "\(trip.durationMin) 分钟")" + (trip.avgSpeed != nil ? " · 均速 \(SkyFmt.num(trip.avgSpeed!, 0)) km/h" : ""))
                                                    .font(.system(size: 9.5)).foregroundColor(InkC.sub).lineLimit(1)
                                            }
                                            Spacer(minLength: 4)
                                            if let f = trip.fuelL {
                                                InkChip(text: "\(SkyFmt.num(f, 1)) L", color: InkC.amber, bg: InkC.amberBg, border: InkC.amberBorder, small: true)
                                            }
                                            Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundColor(InkC.faint)
                                        }
                                        .padding(.horizontal, 12).padding(.vertical, 9)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                    }
                }
                .padding(.bottom, 16)
            }
            InkButton(title: "关闭", primary: false, height: 42) { presentationMode.wrappedValue.dismiss() }
                .padding(.horizontal, 16).padding(.bottom, 16)
        }
    }
}
