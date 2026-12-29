import SwiftUI
import UIKit

struct VehicleView: View {
    @EnvironmentObject var model: AppModel
    @State private var pendingConfirm: CommandAction?
    @State private var showVin = false

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                if !model.loggedIn {
                    guestStrip.padding(.horizontal, 16).padding(.bottom, 8)
                }
                if model.loggedIn, let err = model.syncError {
                    errorBanner(err).padding(.horizontal, 16).padding(.bottom, 6)
                }
                vehicleCard
                statsGrid
                FuelLogPreviewCard(onOpen: { start in model.openFuelLog(startForm: start) })
                locationCard
                Spacer().frame(height: 16)
            }
        }
        .background(AppColor.bg.ignoresSafeArea())
        .alert(pendingConfirm?.confirmTitle ?? "", isPresented: Binding(
            get: { pendingConfirm != nil },
            set: { if !$0 { pendingConfirm = nil } }
        )) {
            Button("取消", role: .cancel) { pendingConfirm = nil }
            Button(pendingConfirm?.title ?? "确认") {
                if let action = pendingConfirm {
                    pendingConfirm = nil
                    Task { await model.runControl(action) }
                }
            }
        } message: {
            Text(pendingConfirm?.confirmText ?? "")
        }
        .sheet(isPresented: $showVin) {
            VinDetailSheet(vin: model.vehicle.vin)
        }
        .onAppear { consumeWidgetAction() }
        .onChange(of: model.pendingWidgetAction) { _ in consumeWidgetAction() }
    }

    private func consumeWidgetAction() {
        guard let action = model.pendingWidgetAction else { return }
        model.pendingWidgetAction = nil
        if !model.loggedIn {
            model.showLogin = true
            return
        }
        if let busy = model.commandInProgress {
            model.toast("正在执行\(busy.title)指令，请稍候")
            return
        }
        if action.needsConfirm { pendingConfirm = action }
        else { Task { await model.runControl(action) } }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text("MY LYNK & CO")
                    .font(.system(size: 9.5, weight: .heavy)).foregroundColor(AppColor.brand).tracking(1.5)
                Text(model.loggedIn ? "我的" + model.vehicle.model.replacingOccurrences(of: "我的", with: "") : "我的领克 01")
                    .font(.system(size: 22, weight: .heavy)).foregroundColor(AppColor.ink)
                Text(subtitle).font(.system(size: 10.5)).foregroundColor(AppColor.sub)
            }
            Spacer()
            Button { Task { await model.refreshCloud(loud: true, full: true) } } label: {
                Image(systemName: "arrow.clockwise").font(.system(size: 17, weight: .bold))
                    .foregroundColor(AppColor.brand).frame(width: 38, height: 38).background(Color.white)
                    .clipShape(Circle()).overlay(Circle().stroke(AppColor.border, lineWidth: 1))
            }
            .disabled(model.syncing)
        }
        .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 10)
    }

    private var subtitle: String {
        if !model.loggedIn { return "示例数据 · 登录后同步你的爱车" }
        let v = model.vehicle
        let lock = v.locked == true ? "已锁车" : v.locked == false ? "未锁车" : "状态未知"
        return "\(lock) · \(timeAgo(v.updatedAt))更新 · 自动刷新中"
    }

    private var guestStrip: some View {
        HStack(spacing: 9) {
            Image(systemName: "info.circle").foregroundColor(AppColor.brand)
            Text("游客体验中 · 页面展示为示例数据，登录后查看你的真实车辆")
                .font(.system(size: 12)).foregroundColor(AppColor.text2)
            Spacer()
            Button("去登录") { model.showLogin = true }
                .font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(AppColor.brand).clipShape(Capsule())
        }
        .padding(.horizontal, 11).padding(.vertical, 9)
        .background(Color(hex: 0xEAF4FC))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(AppColor.border, lineWidth: 1))
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundColor(AppColor.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("车辆状态同步失败").font(.system(size: 12, weight: .bold)).foregroundColor(AppColor.ink)
                Text(message).font(.system(size: 10.5)).foregroundColor(AppColor.sub)
            }
            Spacer()
            Button("重试") { Task { await model.refreshCloud(loud: true, full: true) } }
                .font(.system(size: 11, weight: .bold)).foregroundColor(AppColor.brand)
        }
        .padding(11).background(AppColor.orangeBg).clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var vehicleCard: some View {
        AppCard(padding: 13, radius: 22) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(model.loggedIn ? "当前车辆状态" : "当前车辆状态 · 示例")
                        .font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(model.vehicle.lockedText)
                            .font(.system(size: 25, weight: .heavy))
                            .foregroundColor(model.vehicle.locked == false ? AppColor.orange : AppColor.ink)
                        if model.vehicle.locked == true {
                            Text("· 停放中").font(.system(size: 12.5, weight: .semibold)).foregroundColor(AppColor.sub)
                        }
                    }
                }
                Spacer()
                PillText(text: model.loggedIn ? (model.syncError != nil ? "缓存数据" : "实时车况") : "示例数据",
                         color: model.loggedIn ? AppColor.greenInk : AppColor.brand,
                         bg: model.loggedIn ? AppColor.greenBg : AppColor.brandSoft)
            }
            Spacer().frame(height: 7)
            HStack(spacing: 7) {
                Text(model.vehicle.plate.isEmpty ? "未绑定车牌" : model.vehicle.plate)
                    .font(.system(size: 10, weight: .heavy)).foregroundColor(AppColor.ink)
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Color(hex: 0xF2F8FC)).clipShape(RoundedRectangle(cornerRadius: 7))
                Button { showVin = true } label: {
                    HStack(spacing: 2) {
                        Text("VIN \(maskVin(model.vehicle.vin))").font(.system(size: 10.5)).foregroundColor(AppColor.sub).lineLimit(1)
                        Image(systemName: "chevron.right").font(.system(size: 8, weight: .bold)).foregroundColor(AppColor.sub)
                    }
                }
            }
            Car360View(vehicle: model.vehicle)
            Text("拖动旋转 360°").font(.system(size: 10)).foregroundColor(AppColor.sub).frame(maxWidth: .infinity)
            Spacer().frame(height: 6)
            actionRow
            if !model.lastControlTitle.isEmpty {
                Text("最近车控：\(model.lastControlTitle) · \(model.lastControlResult)")
                    .font(.system(size: 10)).foregroundColor(AppColor.sub).lineLimit(2).padding(.top, 6)
            }
        }
        .padding(.horizontal, 16)
    }

    private var actionRow: some View {
        let primary = model.vehicle.locked == false ? CommandAction.lock : CommandAction.unlock
        let engine = model.extras.engineRunning ? CommandAction.engineStop : CommandAction.engineStart
        let busy = model.commandInProgress
        return HStack(alignment: .top, spacing: 0) {
            actionButton(primary == .unlock ? "lock.open.fill" : "lock.fill", primary.title, primary: true, busy: busy == primary) { trigger(primary) }
            actionButton("speaker.wave.2.fill", "鸣笛", busy: busy == .horn) { trigger(.horn) }
            actionButton("lightbulb.fill", "闪灯", busy: busy == .light) { trigger(.light) }
            actionButton("light.beacon.max.fill", "鸣笛+闪灯", busy: busy == .both) { trigger(.both) }
            actionButton("power", engine.title, primary: model.extras.engineRunning, busy: busy == engine) { trigger(engine) }
        }
    }

    private func actionButton(_ icon: String, _ title: String, primary: Bool = false, busy: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                ZStack {
                    Circle().fill(busy ? (primary ? AppColor.brand : AppColor.brandSoft) : (primary ? AppColor.brand : AppColor.brandSoft)).frame(width: 44, height: 44)
                    if busy {
                        ProgressView().progressViewStyle(CircularProgressViewStyle(tint: primary ? Color.white : AppColor.brand)).scaleEffect(0.8)
                    } else {
                        Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundColor(primary ? Color.white : AppColor.brand)
                    }
                }
                Text(busy ? "执行中…" : title).font(.system(size: 10, weight: primary ? .bold : .semibold))
                    .foregroundColor(primary ? AppColor.ink : AppColor.text2).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func trigger(_ action: CommandAction) {
        if !model.loggedIn { model.showLogin = true; return }
        if let busy = model.commandInProgress {
            model.toast("正在执行\(busy.title)指令，请稍候")
            return
        }
        if action.needsConfirm { pendingConfirm = action }
        else { Task { await model.runControl(action) } }
    }

    private var statsGrid: some View {
        let e = model.extras
        let v = model.vehicle
        let fuelValue = v.fuelText.isEmpty ? (v.fuel >= 0 ? "\(v.fuel) L" : "—") : "\(v.fuelText) L"
        let pct: Double = Double(e.fuelPct?.replacingOccurrences(of: "%", with: "") ?? "") ?? 0
        let gaugeColor = fuelGaugeColor(pct > 0 ? pct : nil)
        let gaugeBg = pct > 50 ? AppColor.greenBg : (pct >= 20 ? AppColor.orangeBg : (pct > 0 ? AppColor.redBg : AppColor.blueBg))
        let rangePct = v.rangeKm >= 0 ? min(100, Double(v.rangeKm) / 600.0 * 100) : nil
        let rangeColor = fuelGaugeColor(rangePct)
        let rangeBg = (rangePct ?? 0) > 50 ? AppColor.greenBg : ((rangePct ?? 0) >= 20 ? AppColor.orangeBg : ((rangePct ?? 0) > 0 ? AppColor.redBg : AppColor.blueBg))
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 9), GridItem(.flexible(), spacing: 9)], spacing: 9) {
            statCard("fuelpump.fill", gaugeColor, gaugeBg, "油量", fuelValue, pct > 0 ? "约 \(Int(pct))% 剩余" : "云端油量")
            statCard("road.lanes", rangeColor, rangeBg, "续航", v.rangeKm >= 0 ? "\(v.rangeKm) km" : "—", "预计可用里程")
            statCard("gauge", e.tyre == "正常" ? AppColor.greenInk : AppColor.orange, e.tyre == "正常" ? AppColor.greenBg : AppColor.orangeBg, "胎压", e.tyre ?? "—", e.tyreTemp.map { "胎温 \($0)" } ?? "胎温暂无")
            statCard("speedometer", AppColor.brand, AppColor.brandSoft, "总里程", v.mileage >= 0 ? "\(v.mileage) km" : "—", e.serviceKm.map { "距保养 \($0) km" } ?? (e.maintenance ?? "保养暂无数据"))
        }
        .padding(.horizontal, 16).padding(.top, 10)
    }

    private func statCard(_ icon: String, _ tint: Color, _ bg: Color, _ title: String, _ value: String, _ sub: String) -> some View {
        AppCard(padding: 12, radius: 18) {
            HStack(spacing: 9) {
                IconTile(systemName: icon, tint: tint, bg: bg, size: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                    Text(value).font(.system(size: 14, weight: .heavy)).foregroundColor(AppColor.ink).lineLimit(1).minimumScaleFactor(0.7)
                    Text(sub).font(.system(size: 9.5)).foregroundColor(AppColor.sub).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private var locationCard: some View {
        let e = model.extras
        let hasPos = e.latitude != nil && e.longitude != nil
        return VStack(alignment: .leading, spacing: 0) {
            SectionTitle(title: "车辆定位")
            AppCard(padding: 14, radius: 18) {
                HStack(spacing: 10) {
                    IconTile(systemName: "location.fill", tint: AppColor.brand, bg: AppColor.brandSoft, size: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(hasPos ? (e.locationAddress ?? String(format: "%.6f, %.6f", e.latitude ?? 0, e.longitude ?? 0)) : (model.loggedIn ? "暂无定位数据" : "示例位置"))
                            .font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.ink).lineLimit(2)
                        Text(hasPos ? (e.locationTrusted ? "停车位置 · 定位可信" : "停车位置 · 定位可信度低") : "同步车辆状态后显示停车位置")
                            .font(.system(size: 10)).foregroundColor(AppColor.sub)
                    }
                    Spacer()
                }
                Spacer().frame(height: 11)
                HStack(spacing: 8) {
                    SoftButton(title: model.syncing ? "同步中…" : "刷新位置", action: { Task { await model.refreshCloud(loud: true, full: true) } }, bg: AppColor.bg, fg: AppColor.text2, height: 40, disabled: model.syncing)
                    PrimaryButton(title: "导航到车辆", action: {
                        guard let lat = e.latitude, let lng = e.longitude else { return }
                        let url = "http://maps.apple.com/?daddr=\(lat),\(lng)&dirflg=d"
                        if let u = URL(string: url) { UIApplication.shared.open(u, options: [:], completionHandler: nil) }
                    }, disabled: !hasPos)
                    .frame(height: 40)
                }
            }
        }
        .padding(.horizontal, 16).padding(.top, 4)
    }
}

func timeAgo(_ ms: Double) -> String {
    if ms <= 0 { return "刚刚" }
    let sec = max(0, Date().timeIntervalSince1970 - ms / 1000)
    if sec < 60 { return "刚刚" }
    if sec < 3600 { return "\(Int(sec / 60)) 分钟前" }
    if sec < 86400 { return "\(Int(sec / 3600)) 小时前" }
    return "\(Int(sec / 86400)) 天前"
}

func maskPhone(_ p: String) -> String {
    guard p.count >= 7 else { return p }
    return p.prefix(3) + "****" + p.suffix(4)
}

func maskVin(_ vin: String) -> String {
    if vin.isEmpty { return "未同步" }
    if vin.count <= 6 { return vin }
    return vin.prefix(4) + "••••" + vin.suffix(4)
}
