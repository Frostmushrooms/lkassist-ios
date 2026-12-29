import SwiftUI
import UIKit

struct VehicleView: View {
    @EnvironmentObject var model: AppModel
    @State private var pendingConfirm: CommandAction?
    @State private var showVin = false
    @State private var showAllTrips = false
    @State private var selectedTripId: Int64? = nil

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
                TripsPreviewCard(store: TripStore.shared, loggedIn: model.loggedIn,
                                 onOpenAll: { showAllTrips = true },
                                 onOpenTrip: { selectedTripId = $0 })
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
        .sheet(isPresented: $showAllTrips) {
            TripsSheet(store: TripStore.shared)
        }
        .sheet(isPresented: Binding(get: { selectedTripId != nil }, set: { if !$0 { selectedTripId = nil } })) {
            ZStack {
                AppColor.bg.ignoresSafeArea()
                if let id = selectedTripId {
                    TripDetailView(tripId: id, onBack: { selectedTripId = nil }, store: TripStore.shared)
                }
            }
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
                    .foregroundColor(AppColor.brand).frame(width: 38, height: 38).background(AppColor.card)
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
        .background(AppColor.brandSoft)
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
                            Text(model.extras.parkDuration.map { "· 停放中 · 停车 \($0)" } ?? "· 停放中")
                                .font(.system(size: 12.5, weight: .semibold)).foregroundColor(AppColor.sub).lineLimit(1)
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
                    .background(AppColor.bg).clipShape(RoundedRectangle(cornerRadius: 7))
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
        // 锁车按钮图标/文案显示“当前状态”，点击执行相反动作（与安卓一致）
        let lockAction: CommandAction = model.vehicle.locked == true ? CommandAction.unlock : CommandAction.lock
        let lockIcon = model.vehicle.locked == true ? "lock.fill" : "lock.open.fill"
        let lockTitle = model.vehicle.locked == true ? "已锁车" : (model.vehicle.locked == false ? "未锁车" : "锁车")
        let lockWarn = model.vehicle.locked == false
        let engine = model.extras.engineRunning ? CommandAction.engineStop : CommandAction.engineStart
        let busy = model.commandInProgress
        return HStack(alignment: .top, spacing: 0) {
            actionButton(lockIcon, lockTitle, primary: false, warn: lockWarn, busy: busy == lockAction) { trigger(lockAction) }
            actionButton("speaker.wave.2.fill", "鸣笛", busy: busy == .horn) { trigger(.horn) }
            actionButton("lightbulb.fill", "闪灯", busy: busy == .light) { trigger(.light) }
            actionButton("light.beacon.max.fill", "鸣笛+闪灯", busy: busy == .both) { trigger(.both) }
            actionButton("power", engine.title, primary: model.extras.engineRunning, busy: busy == engine) { trigger(engine) }
        }
    }

    private func actionButton(_ icon: String, _ title: String, primary: Bool = false, warn: Bool = false, busy: Bool = false, action: @escaping () -> Void) -> some View {
        let ink = AppTheme.isInk
        let snow = AppTheme.style == "snow"
        let circleBg: Color = warn ? AppColor.orangeBg : (primary ? AppColor.brand : (ink ? AppColor.bg : (snow ? AppColor.card : AppColor.brandSoft)))
        let fg: Color = (primary || warn) ? (primary ? Color.white : AppColor.orange) : AppColor.brand
        return Button(action: action) {
            VStack(spacing: 5) {
                ZStack {
                    if ink {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(busy ? (primary ? AppColor.brand : AppColor.bg) : circleBg)
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(AppColor.border, lineWidth: primary ? 0 : 1))
                            .frame(width: 42, height: 42)
                    } else {
                        Circle().fill(busy ? (primary ? AppColor.brand : AppColor.brandSoft) : circleBg).frame(width: 44, height: 44)
                    }
                    if busy {
                        ProgressView().progressViewStyle(CircularProgressViewStyle(tint: primary ? Color.white : AppColor.brand)).scaleEffect(0.8)
                    } else {
                        Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundColor(fg)
                    }
                }
                Text(busy ? "执行中…" : title).font(.system(size: 10, weight: primary ? .bold : .semibold))
                    .foregroundColor(primary ? AppColor.ink : (warn ? AppColor.orange : AppColor.text2)).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, ink ? 7 : 0)
            .background(ink ? AppColor.card : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(ink ? RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(AppColor.border, lineWidth: 1) : nil)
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

    private func tankCapacity(_ model: String) -> Double {
        let m = model.lowercased().replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "-", with: "").replacingOccurrences(of: "_", with: "")
        if m.isEmpty { return 0 }
        let phev = m.contains("phev") || m.contains("emp") || m.contains("插电") || m.contains("混动") || m.contains("新能源")
        if m.contains("900") { return 70 }
        if m.contains("09") { return m.contains("emp") ? 70 : (phev ? 50 : 71) }
        if m.contains("08") { return 70 }
        if m.contains("07") { return 60 }
        if m.contains("06") { return m.contains("emp") ? 51 : (phev ? 40 : 51) }
        if m.contains("05") { return phev ? 42 : 54 }
        if m.contains("03") { return phev ? 40 : 50 }
        if m.contains("02") { return phev ? 42 : 50 }
        if m.contains("01") { return phev ? 42 : 54 }
        if m.contains("10") { return 60 }
        if m.contains("20") || m.contains("z20") { return 0 }
        return 0
    }

    private var statsGrid: some View {
        let e = model.extras
        let v = model.vehicle
        let fuelValue = v.fuelText.isEmpty ? (v.fuel >= 0 ? "\(v.fuel) L" : "—") : "\(v.fuelText) L"
        let officialTank = Store.fuelTankOfficial
        let tank = e.fuelTankCapacity ?? (officialTank > 0 ? officialTank : tankCapacity(v.model))
        let liters = Double(v.fuelText.isEmpty ? "\(v.fuel)" : v.fuelText) ?? (v.fuel >= 0 ? Double(v.fuel) : nil)
        let pctFromApi = Double(e.fuelPct?.replacingOccurrences(of: "%", with: "") ?? "")
        let estimatedPct: Double? = (pctFromApi == nil && liters != nil && tank > 0) ? min(100, max(0, (liters! / tank) * 100)) : nil
        let pct: Double? = pctFromApi ?? estimatedPct
        let gaugeColor = fuelGaugeColor(pct)
        let fuelSub: String = {
            if tank > 0 { return "\(Int(tank.rounded())) L 油箱" }
            return model.loggedIn ? "云端油量" : "示例油量"
        }()
        let rangePct: Double? = v.rangeKm >= 0 ? min(100, Double(v.rangeKm) / 600.0 * 100) : nil
        let rangeColor = fuelGaugeColor(rangePct)
        let serviceKm = e.serviceKm
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 9), GridItem(.flexible(), spacing: 9)], spacing: 9) {
            ringStatCard("fuelpump.fill", gaugeColor, "油量", fuelValue, fuelSub, (pct ?? 0) / 100, pct != nil ? "\(Int(pct!.rounded()))%" : "—")
            ringStatCard("road.lanes", rangeColor, "续航", v.rangeKm >= 0 ? "\(v.rangeKm) km" : "—", "预计可用里程", (rangePct ?? 0) / 100, v.rangeKm >= 0 ? "\(v.rangeKm)" : "—")
            ringStatCard("gauge", e.tyre == "正常" ? AppColor.greenInk : AppColor.orange, "胎压", e.tyre ?? "—", e.tyreTemp.map { "胎温 \($0)" } ?? "胎温暂无", e.tyre == "正常" ? 1 : (e.tyre != nil ? 0.45 : 0), e.tyre == "正常" ? "✓" : (e.tyre != nil ? "!" : "—"))
            ringStatCard("speedometer", AppColor.brand, "总里程", v.mileage >= 0 ? "\(v.mileage) km" : "—", e.serviceKm.map { "距保养 \($0) km" } ?? (e.maintenance ?? "保养暂无数据"), serviceKm.flatMap { Double($0) }.map { min(1, max(0.05, $0 / 10000.0)) } ?? 0, serviceKm.flatMap { Double($0) }.map { "\(Int(min(100, max(0, $0 / 10000.0 * 100))))%" } ?? "—")
        }
        .padding(.horizontal, 16).padding(.top, 10)
    }

    private func ringStatCard(_ systemName: String, _ tint: Color, _ title: String, _ value: String, _ sub: String, _ progress: Double, _ ringText: String) -> some View {
        AppCard(padding: 11, radius: 18) {
            HStack(spacing: 9) {
                ZStack {
                    Circle().stroke(AppColor.track, lineWidth: 5).frame(width: 42, height: 42)
                    Circle().trim(from: 0, to: CGFloat(min(1, max(0, progress))))
                        .stroke(tint, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .frame(width: 42, height: 42)
                        .rotationEffect(.degrees(-90))
                    Text(ringText).font(.system(size: ringText.count > 4 ? 9 : 11, weight: .heavy)).foregroundColor(tint).lineLimit(1).minimumScaleFactor(0.7)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                    Text(value).font(.system(size: 14, weight: .heavy)).foregroundColor(AppColor.ink).lineLimit(1).minimumScaleFactor(0.65)
                    Text(sub).font(.system(size: 9)).foregroundColor(AppColor.sub).lineLimit(2).multilineTextAlignment(.leading).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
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
