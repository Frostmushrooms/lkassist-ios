import Foundation

struct WidgetTrendPoint: Codable {
    var label: String
    var value: Double
}

struct WidgetSnapshot: Codable {
    var loggedIn: Bool = false
    var model: String = "领克 01"
    var plate: String = ""
    var lockText: String = "车辆状态未知"
    var rangeKm: Int = -1
    var fuelText: String = "-- L"
    var fuelPct: Int? = nil
    var updatedText: String = "尚未同步"

    var maintHasData: Bool = false
    var maintKmText: String = "--"
    var maintUnit: String = "km"
    var maintDateText: String = "完善保养信息"
    var maintProgress: Double = 0
    var maintRemainPct: Int = 0
    var maintSub: String = "更换发动机机油和机滤 · 周期 10,000 km / 365 天"
    var maintLast: String = "点击打开 App 完善保养信息"
    var maintProgressText: String = "本周期进度 --"
    var maintRemainText: String = "剩余 --%"

    var fuelCount: Int = 0
    var fuelAvg: Double? = nil
    var fuelCost: Double? = nil
    var fuelTotalKm: Double = 0
    var fuelTotalLiters: Double = 0
    var fuelTotalAmount: Double = 0
    var fuelTrend: [WidgetTrendPoint] = []
    var fuelSub: String = "加满法计算 · 暂无记录"
    var fuelLatest: String = ""

    var parkAddress: String = ""
    var parkDuration: String = "--"
    var parkSub: String = "车辆状态未知"
    var parkBattery: String = "-- V"
    var latitude: Double? = nil
    var longitude: Double? = nil
}

enum WidgetSharedStore {
    static let suiteName = "group.com.frostmushrooms.suixing"
    static let key = "suixing_widget_snapshot"

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: suiteName) ?? UserDefaults.standard
    }

    static func save(_ snapshot: WidgetSnapshot) {
        if let data = try? JSONEncoder().encode(snapshot), let json = String(data: data, encoding: .utf8) {
            defaults.set(json, forKey: key)
        }
    }

    static func load() -> WidgetSnapshot {
        guard let json = defaults.string(forKey: key), let data = json.data(using: .utf8),
              let snap = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) else {
            return WidgetSnapshot()
        }
        return snap
    }
}
