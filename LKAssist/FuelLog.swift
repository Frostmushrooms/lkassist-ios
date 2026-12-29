import SwiftUI

// MARK: - 油耗记录数据

struct FuelRecord: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var timeMs: Double
    var odometer: Double
    var liters: Double
    var amount: Double
    var grade: String = "95#"
    var full: Bool = true
    var station: String = ""
}

struct FuelCalc: Identifiable {
    var id: String { record.id }
    let record: FuelRecord
    let prevFullOdometer: Double?
    let distanceKm: Double?
    let consumption: Double?
    let costPerKm: Double?
    let unitPrice: Double
}

struct FuelStats {
    let recordsDesc: [FuelCalc]
    let totalCount: Int
    let fullCount: Int
    let avgConsumption: Double?
    let latestConsumption: Double?
    let totalDistance: Double
    let totalLiters: Double
    let totalAmount: Double
    let trend: [(String, Double)]
}

enum FuelLogEngine {
    static func compute(_ records: [FuelRecord]) -> FuelStats {
        let asc = records.sorted { a, b in
            if a.odometer != b.odometer { return a.odometer < b.odometer }
            return a.timeMs < b.timeMs
        }
        var lastFullOdo: Double? = nil
        var sumKm = 0.0
        var sumLiters = 0.0
        var calcMap: [String: FuelCalc] = [:]
        for r in asc {
            let prev = lastFullOdo
            var distance: Double? = nil
            var consumption: Double? = nil
            var costPerKm: Double? = nil
            if r.full {
                if let p = prev, r.odometer > p {
                    let d = r.odometer - p
                    distance = d
                    consumption = r.liters / d * 100.0
                    costPerKm = d > 0 ? r.amount / d : nil
                    sumKm += d
                    sumLiters += r.liters
                }
                lastFullOdo = r.odometer
            }
            calcMap[r.id] = FuelCalc(
                record: r,
                prevFullOdometer: prev,
                distanceKm: distance,
                consumption: consumption,
                costPerKm: costPerKm,
                unitPrice: r.liters > 0 ? r.amount / r.liters : 0
            )
        }
        let desc = asc.reversed().compactMap { calcMap[$0.id] }
        let avg = sumKm > 0 ? sumLiters / sumKm * 100.0 : nil
        let latest = asc.reversed().compactMap { calcMap[$0.id]?.consumption }.first
        let totalDistance = asc.count >= 2 ? max(0, asc[asc.count - 1].odometer - asc[0].odometer) : 0
        var trend: [(String, Double)] = []
        for r in asc {
            if let v = calcMap[r.id]?.consumption {
                trend.append((fuelMonthLabel(r.timeMs), v))
            }
        }
        if trend.count > 6 { trend = Array(trend.suffix(6)) }
        return FuelStats(
            recordsDesc: desc,
            totalCount: records.count,
            fullCount: records.filter { $0.full }.count,
            avgConsumption: avg,
            latestConsumption: latest,
            totalDistance: totalDistance,
            totalLiters: records.reduce(0) { $0 + $1.liters },
            totalAmount: records.reduce(0) { $0 + $1.amount },
            trend: trend
        )
    }

    static func fuelMonthLabel(_ ms: Double) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.dateFormat = "M月"
        return f.string(from: Date(timeIntervalSince1970: ms / 1000))
    }

    static func fuelDate(_ ms: Double, pattern: String = "MM-dd") -> String {
        if ms <= 0 { return "—" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.dateFormat = pattern
        return f.string(from: Date(timeIntervalSince1970: ms / 1000))
    }

    static func num(_ v: Double, _ decimals: Int = 1) -> String {
        let s = String(format: "%.\(decimals)f", v)
        if decimals == 0 { return s }
        var out = s
        while out.hasSuffix("0") { out.removeLast() }
        if out.hasSuffix(".") { out.removeLast() }
        return out
    }

    static func km(_ v: Double) -> String {
        if v == v.rounded() { return formatCount(Int(v)) }
        return String(format: "%.1f", v)
    }

    static func money(_ v: Double) -> String {
        if v == v.rounded() { return formatCount(Int(v)) }
        return String(format: "%.2f", v)
    }
}

extension Store {
    static var disclaimerOk: Bool {
        get { d.bool(forKey: "disclaimer_ok") }
        set { d.set(newValue, forKey: "disclaimer_ok") }
    }
    static var fuelLogJson: String {
        get { d.string(forKey: "fuel_log_json") ?? "[]" }
        set { d.set(newValue, forKey: "fuel_log_json") }
    }
    static var displayName: String {
        get { d.string(forKey: "display_name") ?? "" }
        set { d.set(newValue, forKey: "display_name") }
    }
    static var avatarUrl: String {
        get { d.string(forKey: "avatar_url") ?? "" }
        set { d.set(newValue, forKey: "avatar_url") }
    }
}

enum FuelLogStore {
    static func load() -> [FuelRecord] {
        guard let data = Store.fuelLogJson.data(using: .utf8) else { return [] }
        return (try? JSONDecoder().decode([FuelRecord].self, from: data)) ?? []
    }
    static func save(_ records: [FuelRecord]) {
        if let data = try? JSONEncoder().encode(records), let s = String(data: data, encoding: .utf8) {
            Store.fuelLogJson = s
        }
    }
}

// MARK: - 车辆页预览卡片

struct FuelLogPreviewCard: View {
    @EnvironmentObject var model: AppModel
    let onOpen: (Bool) -> Void

    var body: some View {
        let stats = model.fuelStats
        VStack(alignment: .leading, spacing: 0) {
            SectionHeaderBar(title: "油耗记录", hint: stats.totalCount > 0 ? "\(stats.totalCount) 条记录" : "本机记录")
            AppCard(padding: 14, radius: 20) {
                HStack(alignment: .center, spacing: 12) {
                    IconTile(systemName: "fuelpump.fill", tint: AppColor.greenInk, bg: AppColor.greenBg, size: 40)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("实际油耗").font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.ink)
                        if let avg = stats.avgConsumption {
                            Text("平均 \(FuelLogEngine.num(avg, 1)) L/100km · 累计 \(FuelLogEngine.km(stats.totalDistance)) km")
                                .font(.system(size: 10.5)).foregroundColor(AppColor.sub).lineLimit(1)
                        } else {
                            Text(stats.totalCount == 0 ? "还没有加油记录，记一笔看看真实油耗" : "再加满一次即可计算实际油耗")
                                .font(.system(size: 10.5)).foregroundColor(AppColor.sub).lineLimit(2)
                        }
                    }
                    Spacer(minLength: 4)
                    Button {
                        onOpen(stats.totalCount == 0)
                    } label: {
                        Text(stats.totalCount == 0 ? "记一笔" : "查看")
                            .font(.system(size: 11.5, weight: .heavy))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(AppColor.brand)
                            .clipShape(Capsule())
                    }
                }
            }
        }
        .padding(.horizontal, 16)
    }
}

// MARK: - 油耗记录全屏页

struct FuelLogView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.presentationMode) var presentationMode
    @State private var filter = 0
    @State private var formOpen = false
    @State private var editing: FuelRecord? = nil
    @State private var deleteTarget: FuelRecord? = nil

    var body: some View {
        let stats = model.fuelStats
        let filtered: [FuelCalc] = stats.recordsDesc.filter { c in
            if filter == 0 { return true }
            return filter == 1 ? c.record.full : !c.record.full
        }
        ZStack {
            AppColor.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 0) {
                    header
                    if stats.totalCount == 0 {
                        emptyState
                    } else {
                        statsCard(stats)
                        trendCard(stats)
                        filterRow
                        recordList(filtered)
                    }
                    Spacer().frame(height: 30)
                }
            }
        }
        .sheet(isPresented: $formOpen) {
            FuelLogFormView(editing: editing, defaultOdometer: suggestedOdometer)
                .environmentObject(model)
        }
        .alert(item: $deleteTarget) { rec in
            Alert(
                title: Text("删除这条油耗记录？"),
                message: Text("删除后无法恢复"),
                primaryButton: .destructive(Text("删除")) { model.deleteFuelRecord(rec.id) },
                secondaryButton: .cancel(Text("取消"))
            )
        }
        .onAppear {
            if model.fuelStartForm {
                model.fuelStartForm = false
                editing = nil
                formOpen = true
            }
        }
    }

    private var suggestedOdometer: Double {
        if let maxRec = model.fuelRecords.map({ $0.odometer }).max(), maxRec > 0 { return maxRec }
        return model.vehicle.mileage >= 0 ? Double(model.vehicle.mileage) : 0
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button { presentationMode.wrappedValue.dismiss() } label: {
                    Image(systemName: "chevron.left").font(.system(size: 17, weight: .bold)).foregroundColor(AppColor.ink)
                        .frame(width: 38, height: 38).background(AppColor.card).clipShape(Circle())
                        .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
                }
                Spacer()
                Button {
                    editing = nil
                    formOpen = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus").font(.system(size: 13, weight: .heavy))
                        Text("记一笔").font(.system(size: 12.5, weight: .heavy))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 14).frame(height: 38)
                    .background(LinearGradient(colors: [Color(hex: 0x0A70B0), Color(hex: 0x38A7E2)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .clipShape(Capsule())
                }
            }
            PageTitleBlock(kicker: "FUEL LOG", title: "油耗记录", subtitle: "加满法计算 · 数据仅保存在本机")
        }
        .padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 12)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle().fill(AppColor.greenBg).frame(width: 86, height: 86)
                Image(systemName: "fuelpump.fill").font(.system(size: 34, weight: .semibold)).foregroundColor(AppColor.greenInk)
            }
            Text("还没有油耗记录").font(.system(size: 16, weight: .heavy)).foregroundColor(AppColor.ink)
            Text("每次加满油记一笔里程和油量，\n自动算出百公里油耗和每公里油费。")
                .font(.system(size: 12)).foregroundColor(AppColor.sub).multilineTextAlignment(.center).lineSpacing(4)
            Button {
                editing = nil
                formOpen = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus").font(.system(size: 13, weight: .heavy))
                    Text("记一笔油耗").font(.system(size: 13.5, weight: .heavy))
                }
                .foregroundColor(.white).padding(.horizontal, 24).frame(height: 44)
                .background(AppColor.brand).clipShape(Capsule())
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(AppColor.card)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(AppColor.line, lineWidth: 1))
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private func statsCard(_ stats: FuelStats) -> some View {
        let cost = stats.recordsDesc.first(where: { $0.costPerKm != nil })?.costPerKm
        return AppCard(padding: 16, radius: 22) {
            VStack(alignment: .leading, spacing: 12) {
                Text("平均油耗").font(.system(size: 10.5, weight: .bold)).foregroundColor(AppColor.sub)
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(stats.avgConsumption.map { FuelLogEngine.num($0, 1) } ?? "—")
                        .font(.system(size: 34, weight: .heavy)).foregroundColor(AppColor.ink)
                    Text("L/100km").font(.system(size: 11, weight: .heavy)).foregroundColor(AppColor.greenInk)
                    Spacer()
                }
                Text("每公里油费 ¥\(cost.map { String(format: "%.2f", $0) } ?? "--")")
                    .font(.system(size: 11.5, weight: .bold)).foregroundColor(AppColor.text2)
                Divider()
                HStack {
                    statItem("累计里程", "\(FuelLogEngine.km(stats.totalDistance)) km")
                    statItem("累计油量", "\(FuelLogEngine.num(stats.totalLiters, 1)) L")
                    statItem("累计油费", "¥\(FuelLogEngine.money(stats.totalAmount))")
                }
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 10)
    }

    private func statItem(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 9.5)).foregroundColor(AppColor.sub)
            Text(value).font(.system(size: 13, weight: .heavy)).foregroundColor(AppColor.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func trendCard(_ stats: FuelStats) -> some View {
        let trend = stats.trend
        let maxV = max((trend.map { $0.1 }.max() ?? 1) * 1.2, 1)
        return AppCard(padding: 14, radius: 20) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("近 6 次油耗趋势").font(.system(size: 11, weight: .bold)).foregroundColor(AppColor.sub)
                    Spacer()
                    if let avg = stats.avgConsumption {
                        Text("平均 \(FuelLogEngine.num(avg, 1)) L").font(.system(size: 10.5, weight: .heavy)).foregroundColor(AppColor.greenInk)
                    }
                }
                if trend.isEmpty {
                    HStack(spacing: 10) {
                        ForEach(0..<6, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 4).fill(AppColor.track).frame(width: 22, height: 26)
                        }
                        Text("再记几次即可看到趋势").font(.system(size: 10)).foregroundColor(AppColor.sub)
                    }
                    .frame(maxWidth: .infinity, minHeight: 66, alignment: .leading)
                } else {
                    HStack(alignment: .bottom, spacing: 0) {
                        ForEach(Array(trend.enumerated()), id: \.offset) { _, item in
                            VStack(spacing: 4) {
                                Text(FuelLogEngine.num(item.1, 1)).font(.system(size: 9, weight: .bold)).foregroundColor(AppColor.text2)
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(LinearGradient(colors: [Color(hex: 0x2FD4B0), Color(hex: 0x1D9E86)], startPoint: .top, endPoint: .bottom))
                                    .frame(height: max(10, CGFloat(item.1 / maxV) * 54))
                                Text(item.0).font(.system(size: 8.5, weight: .semibold)).foregroundColor(AppColor.sub)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 96, alignment: .bottom)
                }
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 10)
    }

    private var filterRow: some View {
        HStack(spacing: 8) {
            chip("全部", 0)
            chip("加满", 1)
            chip("未加满", 2)
            Spacer()
        }
        .padding(.horizontal, 16).padding(.bottom, 8)
    }

    private func chip(_ title: String, _ idx: Int) -> some View {
        Button { filter = idx } label: {
            Text(title)
                .font(.system(size: 11, weight: .heavy))
                .foregroundColor(filter == idx ? .white : AppColor.text2)
                .padding(.horizontal, 13).padding(.vertical, 7)
                .background(filter == idx ? AppColor.brand : AppColor.card)
                .clipShape(Capsule())
                .overlay(Capsule().stroke(filter == idx ? Color.clear : AppColor.border, lineWidth: 1))
        }
    }

    private func recordList(_ items: [FuelCalc]) -> some View {
        VStack(spacing: 9) {
            if items.isEmpty {
                Text("这个筛选下没有记录").font(.system(size: 12)).foregroundColor(AppColor.sub)
                    .padding(.vertical, 24)
            }
            ForEach(items) { c in
                recordCard(c)
            }
        }
        .padding(.horizontal, 16)
    }

    private func recordCard(_ c: FuelCalc) -> some View {
        AppCard(padding: 13, radius: 18) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    Text(FuelLogEngine.fuelDate(c.record.timeMs, pattern: "MM-dd HH:mm"))
                        .font(.system(size: 10.5, weight: .bold)).foregroundColor(AppColor.sub)
                    if !c.record.grade.isEmpty {
                        Text(c.record.grade).font(.system(size: 9, weight: .heavy)).foregroundColor(AppColor.blue)
                            .padding(.horizontal, 6).padding(.vertical, 2).background(AppColor.blueBg).clipShape(RoundedRectangle(cornerRadius: 5))
                    }
                    Text(c.record.full ? "加满" : "未加满")
                        .font(.system(size: 9, weight: .heavy))
                        .foregroundColor(c.record.full ? AppColor.greenInk : AppColor.orange)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(c.record.full ? AppColor.greenBg : AppColor.orangeBg)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                    Spacer()
                    Button {
                        editing = c.record
                        formOpen = true
                    } label: {
                        Image(systemName: "square.and.pencil").font(.system(size: 14, weight: .semibold)).foregroundColor(AppColor.brand)
                    }
                    Button {
                        deleteTarget = c.record
                    } label: {
                        Image(systemName: "trash").font(.system(size: 14, weight: .semibold)).foregroundColor(AppColor.redInk)
                    }
                }
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(c.consumption.map { FuelLogEngine.num($0, 1) } ?? "—") L/100km")
                            .font(.system(size: 20, weight: .heavy)).foregroundColor(AppColor.ink)
                        Text("里程 \(FuelLogEngine.km(c.record.odometer)) km")
                            .font(.system(size: 10)).foregroundColor(AppColor.sub)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("\(FuelLogEngine.num(c.record.liters, 1)) L · ¥\(FuelLogEngine.money(c.record.amount))")
                            .font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.ink)
                        if let d = c.distanceKm, d > 0 {
                            Text("距上次加满 \(FuelLogEngine.km(d)) km")
                                .font(.system(size: 10)).foregroundColor(AppColor.sub)
                        }
                    }
                }
                if let cost = c.costPerKm {
                    Text("每公里 ¥\(String(format: "%.2f", cost))" + (c.unitPrice > 0 ? " · 油价 ¥\(String(format: "%.2f", c.unitPrice))/L" : ""))
                        .font(.system(size: 10)).foregroundColor(AppColor.sub)
                }
                if !c.record.station.isEmpty {
                    Text(c.record.station).font(.system(size: 10)).foregroundColor(AppColor.sub)
                }
            }
        }
    }
}

// MARK: - 记一笔 / 编辑表单

struct FuelLogFormView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.presentationMode) var presentationMode
    let editing: FuelRecord?
    let defaultOdometer: Double

    @State private var odometer: String = ""
    @State private var liters: String = ""
    @State private var amount: String = ""
    @State private var grade: String = "95#"
    @State private var full: Bool = true
    @State private var station: String = ""
    @State private var initialized = false
    @State private var errorText: String = ""

    private let grades = ["92#", "95#", "98#", "0# 柴油", "充电"]

    var body: some View {
        ZStack {
            AppColor.bg.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Button { presentationMode.wrappedValue.dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 15, weight: .bold)).foregroundColor(AppColor.ink)
                            .frame(width: 36, height: 36).background(AppColor.card).clipShape(Circle())
                            .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
                    }
                    Spacer()
                    Text(editing == nil ? "记一笔油耗" : "编辑油耗记录")
                        .font(.system(size: 16, weight: .heavy)).foregroundColor(AppColor.ink)
                    Spacer()
                    Color.clear.frame(width: 36, height: 36)
                }
                .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 10)

                ScrollView {
                    VStack(spacing: 12) {
                        if let prev = prevFull {
                            HStack(spacing: 7) {
                                Image(systemName: "checkmark.circle.fill").foregroundColor(AppColor.greenInk)
                                Text("上次加满里程 \(FuelLogEngine.km(prev.odometer)) km，本次可算油耗")
                                    .font(.system(size: 11.5, weight: .semibold)).foregroundColor(AppColor.text2)
                                Spacer()
                            }
                            .padding(11).background(AppColor.greenBg).clipShape(RoundedRectangle(cornerRadius: 13))
                        }
                        inputCard(title: "当前总里程（km）", text: $odometer, placeholder: "0.0")
                        inputCard(title: "加油量（L）", text: $liters, placeholder: "0.0")
                        inputCard(title: "金额（元）", text: $amount, placeholder: "0.00")

                        AppCard(padding: 13, radius: 18) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("油品").font(.system(size: 10.5, weight: .bold)).foregroundColor(AppColor.sub)
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: 7) {
                                        ForEach(grades, id: \.self) { g in
                                            Button { grade = g } label: {
                                                Text(g).font(.system(size: 11.5, weight: .heavy))
                                                    .foregroundColor(grade == g ? .white : AppColor.text2)
                                                    .padding(.horizontal, 11).padding(.vertical, 7)
                                                    .background(grade == g ? AppColor.brand : AppColor.bg)
                                                    .clipShape(Capsule())
                                                    .overlay(Capsule().stroke(grade == g ? Color.clear : AppColor.border, lineWidth: 1))
                                            }
                                        }
                                    }
                                }
                                Toggle(isOn: $full) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("本次是否加满").font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.ink)
                                        Text("加满才能参与百公里油耗计算").font(.system(size: 10)).foregroundColor(AppColor.sub)
                                    }
                                }
                                .toggleStyle(SwitchToggleStyle(tint: AppColor.brand))
                            }
                        }

                        inputCard(title: "加油站（选填）", text: $station, placeholder: "选填")

                        if let calc = previewCalc {
                            AppCard(padding: 13, radius: 18) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("实时计算").font(.system(size: 10.5, weight: .bold)).foregroundColor(AppColor.sub)
                                    Text("\(FuelLogEngine.num(calc.consumption, 1)) L/100km")
                                        .font(.system(size: 24, weight: .heavy)).foregroundColor(AppColor.ink)
                                        Text("距上次加满 \(FuelLogEngine.km(calc.distance)) km · 每公里 ¥\(String(format: "%.2f", calc.costPerKm))")
                                            .font(.system(size: 11, weight: .semibold)).foregroundColor(AppColor.sub)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }

                        if !errorText.isEmpty {
                            Text(errorText).font(.system(size: 11.5, weight: .semibold)).foregroundColor(AppColor.redInk)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    .padding(.horizontal, 16).padding(.bottom, 20)
                }
                PrimaryButton(title: "保存记录", action: save)
                    .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 14)
                    .background(AppColor.card.shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: -2))
            }
        }
        .onAppear {
            guard !initialized else { return }
            initialized = true
            if let e = editing {
                odometer = FuelLogEngine.num(e.odometer, 1)
                liters = FuelLogEngine.num(e.liters, 1)
                amount = FuelLogEngine.money(e.amount)
                grade = e.grade
                full = e.full
                station = e.station
            } else if defaultOdometer > 0 {
                odometer = FuelLogEngine.num(defaultOdometer, 1)
            }
        }
    }

    private var prevFull: FuelRecord? {
        let candidates = model.fuelRecords.filter { $0.full && $0.id != editing?.id }
        let odo = Double(odometer) ?? .infinity
        return candidates.filter { $0.odometer < odo }.max(by: { $0.odometer < $1.odometer })
            ?? candidates.max(by: { $0.odometer < $1.odometer })
    }

    private var previewCalc: (consumption: Double, distance: Double, costPerKm: Double)? {
        guard let l = Double(liters), let o = Double(odometer), l > 0, o > 0, let prev = prevFull, full, o > prev.odometer else { return nil }
        let d = o - prev.odometer
        let amt = Double(amount) ?? 0
        return (l / d * 100.0, d, amt > 0 ? amt / d : 0)
    }

    private func inputCard(title: String, text: Binding<String>, placeholder: String) -> some View {
        AppCard(padding: 13, radius: 18) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.system(size: 10.5, weight: .bold)).foregroundColor(AppColor.sub)
                TextField(placeholder, text: text)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 20, weight: .heavy))
                    .foregroundColor(AppColor.ink)
            }
        }
    }

    private func save() {
        guard let odo = Double(odometer), odo > 0 else { errorText = "请输入正确的总里程"; return }
        guard let l = Double(liters), l > 0 else { errorText = "请输入加油量"; return }
        let amt = Double(amount) ?? 0
        if amt < 0 { errorText = "金额不能为负数"; return }
        let rec = FuelRecord(
            id: editing?.id ?? UUID().uuidString,
            timeMs: editing?.timeMs ?? (Date().timeIntervalSince1970 * 1000),
            odometer: odo,
            liters: l,
            amount: amt,
            grade: grade,
            full: full,
            station: station.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        model.saveFuelRecord(rec)
        presentationMode.wrappedValue.dismiss()
    }
}
