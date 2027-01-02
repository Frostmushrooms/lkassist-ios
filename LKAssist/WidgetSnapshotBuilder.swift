import Foundation
import WidgetKit

extension AppModel {
    func refreshWidgetSnapshot() {
        let prev = WidgetSharedStore.load()
        let e = extras
        let v = vehicle
        let logged = loggedIn
        var snap = WidgetSnapshot()
        snap.loggedIn = logged
        snap.model = v.model
        snap.plate = v.plate
        snap.rangeKm = logged && v.rangeKm >= 0 ? v.rangeKm : -1
        let fuelRaw = v.fuelText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !fuelRaw.isEmpty {
            snap.fuelText = fuelRaw.contains("L") ? fuelRaw : "\(fuelRaw) L"
        } else if logged && v.fuel >= 0 {
            snap.fuelText = "\(v.fuel) L"
        }
        if logged, let raw = e.fuelPct {
            snap.fuelPct = Int(Double(raw.replacingOccurrences(of: "%", with: "")) ?? 0)
        }
        if logged && v.updatedAt > 0 {
            let f = DateFormatter()
            f.locale = Locale(identifier: "zh_CN")
            f.timeZone = TimeZone(identifier: "Asia/Shanghai")
            f.dateFormat = "MM-dd HH:mm"
            snap.updatedText = f.string(from: Date(timeIntervalSince1970: v.updatedAt / 1000))
        } else {
            snap.updatedText = logged ? "尚未同步" : "点击登录"
        }
        snap.lockText = v.locked == true ? "车辆已锁车停放" : (v.locked == false ? "车辆已解锁停放" : "车辆状态未知")
        snap.latitude = logged ? e.latitude : nil
        snap.longitude = logged ? e.longitude : nil
        snap.parkAddress = e.locationAddress?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        snap.parkDuration = logged ? (parkedDurationText ?? "--") : "--"
        snap.parkBattery = e.battery ?? "-- V"
        snap.parkSub = logged ? (v.locked == true ? "车辆已锁车 · 停放中" : (v.locked == false ? "车辆未锁车 · 停放中" : "车辆状态未知")) : "未登录"

        // 保养
        let hasPlan = Store.maintLastKm >= 0 && !Store.maintLastDate.isEmpty
        var remainKm: Int? = logged ? e.serviceKm.flatMap { Int(Double($0) ?? 0) } : nil
        var remainDays: Int? = logged ? e.serviceDays.flatMap { Int(Double($0) ?? 0) } : nil
        var sourceCloud = "来源：领克云端车况 · 官方保养计划"
        var lastText = ""
        if logged && hasPlan {
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
            if let d = f.date(from: Store.maintLastDate) {
                let nextKm = Store.maintLastKm + Store.maintCycleKm
                if v.mileage >= 0 { remainKm = nextKm - v.mileage }
                let cal = Calendar(identifier: .gregorian)
                if let nd = cal.date(byAdding: .month, value: Store.maintCycleMonths, to: d) {
                    remainDays = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: nd)).day
                    let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"
                    sourceCloud = "上次保养 \(Store.maintLastDate) · \(formatCount(Store.maintLastKm)) km"
                }
            }
        }
        if remainKm != nil || remainDays != nil {
            snap.maintHasData = logged
            let cycleKm = max(1, Store.maintCycleKm)
            let cycleMonths = max(1, Store.maintCycleMonths)
            let usedKm: Int
            let progressVal: Double
            if let rk = remainKm {
                snap.maintKmText = formatCount(max(0, rk))
                snap.maintUnit = "km"
                usedKm = max(0, cycleKm - rk)
                progressVal = 1.0 - Double(rk) / Double(cycleKm)
            } else {
                snap.maintKmText = formatCount(max(0, remainDays ?? 0))
                snap.maintUnit = "天"
                usedKm = 0
                progressVal = 1.0 - Double(remainDays ?? 0) / Double(cycleMonths * 30)
            }
            let cleanProgress = min(1, max(0, progressVal))
            snap.maintProgress = cleanProgress
            snap.maintRemainPct = Int((100.0 - cleanProgress * 100.0).rounded())
            snap.maintRemainPct = min(100, max(0, snap.maintRemainPct))
            var dateText = ""
            if let rd = remainDays {
                let nd = Calendar.current.date(byAdding: .day, value: rd, to: Date()) ?? Date()
                let df = DateFormatter(); df.dateFormat = "yyyy-MM-dd"; df.timeZone = TimeZone(identifier: "Asia/Shanghai")
                dateText = "预计 \(df.string(from: nd)) 到期" + (rd >= 0 ? " · 还可行驶约 \(rd) 天" : " · 已超期 \(-rd) 天")
            } else if let rk = remainKm {
                dateText = rk <= 0 ? "已超期 \(formatCount(abs(rk))) km" : "剩余 \(formatCount(rk)) km"
            }
            snap.maintDateText = dateText.isEmpty ? "按官方保养周期计算" : dateText
            snap.maintProgressText = usedKm > 0 ? "本周期已行驶 \(formatCount(usedKm)) / \(formatCount(cycleKm)) km" : "本周期里程 \(formatCount(cycleKm)) km"
            snap.maintRemainText = "剩余 \(snap.maintRemainPct)%"
            snap.maintLast = hasPlan ? sourceCloud : "来源：领克云端车况 · 官方保养计划"
            snap.maintSub = "更换发动机机油和机滤 · 周期 \(formatCount(cycleKm)) km / \(cycleMonths == 12 ? "365 天" : "\(cycleMonths) 个月")"
        } else {
            snap.maintDateText = logged ? "完善保养信息" : "登录后查看保养提醒"
            snap.maintLast = logged ? "点击完善保养信息" : "点击登录查看保养提醒"
        }

        // 油耗
        let stats = FuelLogEngine.compute(fuelRecords)
        snap.fuelCount = stats.totalCount
        snap.fuelAvg = stats.avgConsumption
        snap.fuelCost = stats.recordsDesc.first(where: { $0.costPerKm != nil })?.costPerKm
        snap.fuelTotalKm = stats.totalDistance
        snap.fuelTotalLiters = stats.totalLiters
        snap.fuelTotalAmount = stats.totalAmount
        snap.fuelTrend = stats.trend.map { WidgetTrendPoint(label: $0.0, value: $0.1) }
        if stats.totalCount == 0 {
            snap.fuelSub = "加满法计算 · 暂无记录"
            snap.fuelLatest = "点击打开 App 记一笔油耗"
        } else if stats.fullCount >= 2 {
            snap.fuelSub = "加满法计算 · 最近 \(stats.fullCount) 次加满记录"
        } else if stats.fullCount == 1 {
            snap.fuelSub = "加满法计算 · 再加满一次即可计算"
        } else {
            snap.fuelSub = "加满法计算 · 暂无加满记录"
        }
        if let last = fuelRecords.max(by: { $0.timeMs < $1.timeMs }) {
            let f = DateFormatter(); f.dateFormat = "MM-dd"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
            snap.fuelLatest = "最近加油 \(f.string(from: Date(timeIntervalSince1970: last.timeMs / 1000))) · \(FuelLogEngine.num(last.liters, 1)) L · ¥\(FuelLogEngine.money(last.amount))"
        }
        WidgetSharedStore.save(snap)
        // 展示内容签名变化才重载小组件时间线（登录态/锁车/续航/保养/油耗/停放等真实状态变化）；
        // 「更新于」分钟级时间戳不入签名（小组件自带 30 分钟时间线策略自愈），避免 10 秒级自动刷新
        // 高频打爆 WidgetKit 刷新预算。登录/登出另有强制重载。
        if widgetSignature(snap) != widgetSignature(prev) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}

/// 小组件实际展示字段签名：变化即触发 reloadAllTimelines（见 refreshWidgetSnapshot）。
private func widgetSignature(_ s: WidgetSnapshot) -> String {
    [
        s.loggedIn.description, s.model, s.plate, s.lockText, s.rangeKm.description,
        s.fuelText, s.fuelPct?.description ?? "-",
        s.maintHasData.description, s.maintDateText, s.maintProgressText, s.maintRemainText,
        s.fuelCount.description, s.fuelSub, s.fuelLatest,
        s.parkAddress, s.parkSub, s.parkDuration, s.parkBattery,
    ].joined(separator: "|")
}
