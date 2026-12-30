import SwiftUI

struct StatusView: View {
    @EnvironmentObject var model: AppModel
    @State private var showVin = false

    var body: some View {
        let e = model.extras
        let v = model.vehicle
        ScrollView {
            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    PageTitleBlock(kicker: "VEHICLE STATUS", title: "车辆状态", subtitle: "整车状态、门窗、轮胎、电气与保养")
                    Spacer()
                    Button { Task { await model.refreshCloud(loud: true, full: true) } } label: {
                        Image(systemName: "arrow.clockwise").font(.system(size: 17, weight: .bold)).foregroundColor(AppColor.brand)
                            .frame(width: 38, height: 38).background(AppColor.card).clipShape(Circle())
                            .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
                    }
                    .disabled(model.syncing)
                }
                .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 10)

                if !model.loggedIn {
                    HStack(spacing: 9) {
                        Image(systemName: "info.circle").foregroundColor(AppColor.brand)
                        Text("游客体验中 · 当前为示例车辆状态").font(.system(size: 12)).foregroundColor(AppColor.text2)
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

                // 车辆安全卡片
                AppCard(padding: 15, radius: 22) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("车辆安全").font(.system(size: 11)).foregroundColor(AppColor.sub)
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text(v.lockedText).font(.system(size: 26, weight: .heavy))
                                    .foregroundColor(v.locked == false ? AppColor.orange : AppColor.ink)
                                if v.locked == true {
                                    Text(model.parkedDurationText.map { "· 停放 \($0)" } ?? "· 停放中")
                                        .font(.system(size: 12.5, weight: .semibold)).foregroundColor(AppColor.sub).lineLimit(1)
                                }
                            }
                            PillText(text: model.loggedIn ? "实时车况" : "示例数据",
                                     color: model.loggedIn ? AppColor.greenInk : AppColor.brand,
                                     bg: model.loggedIn ? AppColor.greenBg : AppColor.brandSoft)
                        }
                        Spacer()
                        // 锁车不是高亮态：只有已解锁（解锁成功）才用主题蓝高亮；已锁车用中性底色
                        ZStack {
                            Circle().fill(v.locked == false ? AppColor.brand : AppColor.slateBg).frame(width: 50, height: 50)
                            Image(systemName: v.locked == false ? "lock.open.fill" : "lock.fill")
                                .font(.system(size: 21, weight: .semibold))
                                .foregroundColor(v.locked == false ? .white : AppColor.text2)
                        }
                    }
                    Spacer().frame(height: 11)
                    Divider()
                    Spacer().frame(height: 10)
                    HStack {
                        Text(v.plate.isEmpty ? "未绑定车牌" : v.plate)
                            .font(.system(size: 10, weight: .heavy)).foregroundColor(AppColor.ink)
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(AppColor.bg).clipShape(RoundedRectangle(cornerRadius: 7))
                        Button { showVin = true } label: {
                            HStack(spacing: 2) {
                                Text("VIN \(maskVin(v.vin))").font(.system(size: 10.5)).foregroundColor(AppColor.sub).lineLimit(1)
                                Image(systemName: "chevron.right").font(.system(size: 8, weight: .bold)).foregroundColor(AppColor.sub)
                            }
                        }
                        Spacer()
                        Text(model.loggedIn ? timeAgo(v.updatedAt) : "示例数据").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                    }
                }
                .padding(.horizontal, 16)

                // 官方车况
                VStack(alignment: .leading, spacing: 0) {
                    SectionTitle(title: "官方车况")
                    AppCard(padding: 14, radius: 18) {
                        Text("燃油可续航里程").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                        Text(v.rangeKm >= 0 ? "\(v.rangeKm) km" : "—")
                            .font(.system(size: 22, weight: .heavy)).foregroundColor(AppColor.ink).padding(.top, 2)
                        Spacer().frame(height: 11)
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            Text("剩余油量").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                            Text(fuelValue).font(.system(size: 16, weight: .heavy)).foregroundColor(AppColor.ink)
                        }
                        Spacer().frame(height: 7)
                        let pct = (Double(e.fuelPct?.replacingOccurrences(of: "%", with: "") ?? "") ?? 0) / 100.0
                        ProgressView(value: min(max(pct, 0), 1)).progressViewStyle(LinearProgressViewStyle(tint: fuelGaugeColor(pct * 100)))
                            .scaleEffect(x: 1, y: 1.6, anchor: .center)
                        Spacer().frame(height: 14)
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("平均速度").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                                Text(e.avgSpeed ?? "—").font(.system(size: 15, weight: .heavy)).foregroundColor(AppColor.ink)
                            }
                            Spacer()
                            Button { model.openFuelLog(startForm: false) } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 3) {
                                        Text("平均油耗").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                                        Image(systemName: "chevron.right").font(.system(size: 8, weight: .bold)).foregroundColor(AppColor.sub)
                                    }
                                    Text(e.avgFuel ?? "—").font(.system(size: 15, weight: .heavy)).foregroundColor(AppColor.ink)
                                }
                            }
                            Spacer()
                        }
                        if e.trip1 != nil || e.trip2 != nil {
                            Spacer().frame(height: 10)
                            Divider()
                            Spacer().frame(height: 9)
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("小计里程 1").font(.system(size: 10)).foregroundColor(AppColor.sub)
                                    Text(e.trip1 ?? "—").font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.text2)
                                }
                                Spacer()
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("小计里程 2").font(.system(size: 10)).foregroundColor(AppColor.sub)
                                    Text(e.trip2 ?? "—").font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.text2)
                                }
                                Spacer()
                            }
                        }
                    }
                    Spacer().frame(height: 9)
                    AppCard(padding: 14, radius: 18) {
                        HStack {
                            Text("停车时长").font(.system(size: 11)).foregroundColor(AppColor.sub)
                            Spacer()
                            Text(model.loggedIn ? (model.parkedDurationText ?? "暂无数据") : "示例数据")
                                .font(.system(size: 13.5, weight: .heavy)).foregroundColor(AppColor.ink)
                        }
                        if !model.flowText.isEmpty {
                            Spacer().frame(height: 10)
                            Divider()
                            Spacer().frame(height: 10)
                            HStack {
                                Text("流量信息").font(.system(size: 12, weight: .bold)).foregroundColor(AppColor.ink)
                                Spacer()
                                Text("本月已用：\(model.flowText)").font(.system(size: 11.5)).foregroundColor(AppColor.sub)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.top, 2)

                // 发动机舱状态
                VStack(alignment: .leading, spacing: 0) {
                    SectionTitle(title: "发动机舱状态")
                    AppCard(padding: 12, radius: 18) {
                        let items: [EngineBayItem] = [
                            EngineBayItem(icon: "gauge", label: "机油油位", value: e.oilLevel),
                            EngineBayItem(icon: "shield.lefthalf.filled", label: "制动液液位", value: e.brakeFluid),
                            EngineBayItem(icon: "drop.fill", label: "冷却液液位", value: e.coolantLevel),
                            EngineBayItem(icon: "thermometer.medium", label: "冷却液温度", value: e.coolantTemp ?? "暂无"),
                            EngineBayItem(icon: "battery.75", label: "蓄电池", value: e.battery ?? "暂无"),
                            EngineBayItem(icon: "engine.combustion.fill", label: "机油压力", value: e.oilPressure)
                        ]
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(items.indices, id: \.self) { idx in
                                EngineBayCell(item: items[idx])
                            }
                        }
                    }
                    Text("数据更新于 " + (e.updatedText ?? (v.updatedAt > 0 ? timeAgo(v.updatedAt) : "暂无")))
                        .font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                        .frame(maxWidth: .infinity).padding(.top, 8)
                }
                .padding(.horizontal, 16).padding(.top, 2)

                // 车身与座舱
                VStack(alignment: .leading, spacing: 0) {
                    SectionTitle(title: "车身与座舱")
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 9), GridItem(.flexible(), spacing: 9)], spacing: 9) {
                        statusCard("door.left.hand.open", AppColor.blue, AppColor.blueBg, "车门 / 车窗",
                                   doorWindowValue, (e.door != nil || e.window != nil) ? "全部正常" : "等待车辆上报")
                        statusCard("car.side.rear.open", AppColor.brand, AppColor.brandSoft, "后备箱 / 天窗",
                                   trunkSunroofValue, (e.trunk != nil || e.sunroof != nil) ? "开闭状态" : "等待车辆上报")
                        statusCard("car.front.waves.up", AppColor.blue, AppColor.blueBg, "引擎盖", e.hood ?? "暂无数据", "前舱盖状态")
                        statusCard("thermometer.sun", AppColor.blue, AppColor.blueBg, "车内外温度", tempValue, tempSub)
                        statusCard("gauge", e.tyre == nil ? AppColor.sub : (e.tyre == "正常" ? AppColor.greenInk : AppColor.orange),
                                   e.tyre == nil ? AppColor.brandSoft : (e.tyre == "正常" ? AppColor.greenBg : AppColor.orangeBg),
                                   "胎压 / 胎温", e.tyre ?? "暂无数据", e.tyreTemp.map { "胎温 \($0)" } ?? "胎温暂无")
                        statusCard("battery.75", AppColor.brand, AppColor.brandSoft, "电瓶", e.battery ?? "暂无数据", "12V 电瓶电压")
                        statusCard("fanblades", AppColor.blue, AppColor.blueBg, "空调", e.ac ?? "暂无数据", "驻车空调状态")
                        statusCard("seatbelt", AppColor.orange, AppColor.orangeBg, "座椅加热", e.seatHeat ?? "暂无数据", "前排座椅加热")
                        statusCard("fuelpump", AppColor.orange, AppColor.orangeBg, "油量", fuelValue == "—" ? "暂无数据" : fuelValue, "燃油剩余")
                        statusCard("wrench.and.screwdriver", AppColor.orange, AppColor.orangeBg, "保养剩余",
                                   e.serviceKm.map { "\($0) km" } ?? (e.maintenance ?? "暂无数据"),
                                   e.serviceDays.map { "约 \($0) 天" } ?? "距下次保养")
                    }
                }
                .padding(.horizontal, 16).padding(.top, 2)

                HStack(alignment: .top, spacing: 7) {
                    Image(systemName: "info.circle.fill").font(.system(size: 13)).foregroundColor(AppColor.brand)
                    Text(model.loggedIn
                         ? "车辆状态来自领克云端接口，实际以车辆与官方 App 为准。OBD 蓝牙诊断（BLE/经典 SPP）仅安卓端支持。"
                         : "当前为游客示例车辆状态，登录后可同步你的真实车辆状态。OBD 蓝牙诊断仅安卓端支持。")
                        .font(.system(size: 11)).foregroundColor(AppColor.sub).lineSpacing(4)
                }
                .padding(.horizontal, 22).padding(.top, 14)
                Spacer().frame(height: 18)
            }
        }
        .sheet(isPresented: $showVin) { VinDetailSheet(vin: model.vehicle.vin) }
        .background(AppColor.bg.ignoresSafeArea())
    }

    private var fuelValue: String {
        let v = model.vehicle
        if !v.fuelText.isEmpty { return "\(v.fuelText) L" }
        return v.fuel >= 0 ? "\(v.fuel) L" : "—"
    }
    private var doorWindowValue: String {
        let e = model.extras
        if let d = e.door, let w = e.window, d == w { return d }
        let parts = [e.door, e.window].compactMap { $0 }
        return parts.isEmpty ? "暂无数据" : parts.joined(separator: " · ")
    }
    private var trunkSunroofValue: String {
        let e = model.extras
        if let t = e.trunk, let s = e.sunroof, t == s { return t }
        let parts = [e.trunk, e.sunroof].compactMap { $0 }
        return parts.isEmpty ? "暂无数据" : parts.joined(separator: " · ")
    }
    private var tempValue: String {
        let e = model.extras
        if let o = e.outTemp { return "车外 \(o)" }
        if let c = e.cabinTemp { return "车内 \(c)" }
        return "暂无数据"
    }
    private var tempSub: String {
        let e = model.extras
        if let o = e.outTemp, let c = e.cabinTemp { return "车内 \(c)" }
        return e.outTemp != nil ? "车外温度" : e.cabinTemp != nil ? "座舱温度" : "车外 / 车内温度"
    }

    private func statusCard(_ icon: String, _ tint: Color, _ bg: Color, _ title: String, _ value: String, _ sub: String) -> some View {
        AppCard(padding: 12, radius: 18) {
            HStack(alignment: .top, spacing: 8) {
                IconTile(systemName: icon, tint: tint, bg: bg, size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                    Text(value).font(.system(size: 13, weight: .heavy)).foregroundColor(AppColor.ink).lineLimit(2).minimumScaleFactor(0.75)
                    Text(sub).font(.system(size: 9.5)).foregroundColor(AppColor.sub).lineLimit(2)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

private struct EngineBayItem {
    let icon: String
    let label: String
    let value: String?
}

private struct EngineBayCell: View {
    let item: EngineBayItem
    var body: some View {
        let hasValue = !(item.value ?? "").isEmpty && item.value != "暂无"
        let v = item.value ?? ""
        let normal = hasValue && (v == "正常" || v.hasSuffix("°C") || v.hasSuffix("V") || v.hasSuffix("%"))
        VStack(spacing: 3) {
            ZStack(alignment: .bottom) {
                ZStack {
                    Circle().fill(AppColor.bg).frame(width: 44, height: 44)
                    Image(systemName: item.icon).font(.system(size: 18, weight: .semibold)).foregroundColor(AppColor.text2)
                }
                ZStack {
                    Circle().fill(normal ? Color(hex: 0x18A88E) : (hasValue ? AppColor.orange : Color(hex: 0xB9C6D0))).frame(width: 16, height: 16)
                    Text(normal ? "✓" : (hasValue ? "!" : "–")).font(.system(size: 9, weight: .heavy)).foregroundColor(.white)
                }
                .offset(y: 2)
            }
            Text(item.label).font(.system(size: 9.5)).foregroundColor(AppColor.sub).multilineTextAlignment(.center).lineLimit(2)
            if hasValue {
                Text(v).font(.system(size: 10, weight: .bold)).foregroundColor(normal ? AppColor.greenInk : AppColor.orange).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
