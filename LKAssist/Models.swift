import Foundation
import CoreLocation

struct VehicleInfo {
    var model: String = "我的领克"
    var plate: String = ""
    var vin: String = ""
    var mileage: Int = -1
    var fuel: Int = -1
    var fuelText: String = ""
    var rangeKm: Int = -1
    var lockRaw: String = ""
    var updatedAt: Double = 0
    var statusJson: String = ""
    var colorName: String = ""
    var colorCode: String = ""
    var photoUrl: String = ""
    var seriesName: String = ""
    var itemName: String = ""

    var locked: Bool? {
        let s = lockRaw.lowercased().trimmingCharacters(in: .whitespaces)
        if s == "locked" || s == "1" || s == "true" || s == "lock" || s == "已锁车" || s == "已锁" || s == "锁车" || s == "已锁定" { return true }
        if s == "unlocked" || s == "0" || s == "false" || s == "unlock" || s == "未锁车" || s == "未锁" || s == "已解锁" || s == "解锁" { return false }
        return nil
    }
    var lockedText: String { locked == true ? "已锁车" : locked == false ? "未锁车" : "锁车状态未知" }
}

enum CommandAction: String, CaseIterable {
    case unlock, lock, horn, light, both, engineStart, engineStop

    var title: String {
        switch self {
        case .unlock: return "解锁"
        case .lock: return "锁车"
        case .horn: return "鸣笛"
        case .light: return "闪灯"
        case .both: return "鸣笛+闪灯"
        case .engineStart: return "启动引擎"
        case .engineStop: return "熄火"
        }
    }
    var serviceId: String {
        switch self {
        case .unlock: return "RDU"
        case .lock: return "RDL"
        case .horn, .light, .both: return "RHL"
        case .engineStart, .engineStop: return "RES"
        }
    }
    var command: String {
        switch self {
        case .lock: return "start"
        // 与安卓 1.1.21 一致：GRIC 通道 RES 启动必须 command="start"，
        // 旧的空 command 会被云端受理后由车辆端拒收（回执 44053 任务执行失败）。
        case .engineStart: return "start"
        case .engineStop: return "stop"
        default: return ""
        }
    }
    var param: (String, String)? {
        switch self {
        case .lock: return ("door", "all")
        case .horn: return ("rhl", "horn")
        case .light: return ("rhl", "light-flash")
        case .both: return ("rhl", "horn-light-flash")
        case .engineStop: return ("engStrtType", "1")
        default: return nil
        }
    }
    /// 远程启动需带 operationScheduling.duration=60（安卓 1.1.21 实测），否则车辆端直接拒。
    var durationSec: Int {
        switch self {
        case .engineStart: return 60
        default: return 0
        }
    }
    var confirmTitle: String {
        switch self {
        case .unlock: return "确认解锁车辆？"
        case .engineStart: return "确认远程启动引擎？"
        case .engineStop: return "确认远程熄火？"
        case .lock: return "确认锁车？"
        default: return "远程" + title
        }
    }
    var confirmText: String {
        switch self {
        case .unlock: return "请确认车辆停在安全位置。解锁后请及时锁车，避免财物损失。"
        case .engineStart: return "将远程启动发动机（原厂同款 RES 车控通道），车辆与随车空调会同步工作。请确认车辆停在安全位置、挡位在 P 挡且周围无人。"
        case .engineStop: return "将发送远程熄火指令，车辆及随车空调等会同步关闭。"
        case .lock: return "将向车辆下发锁车指令，请确认车门与车窗已关闭。"
        case .horn: return "将让车辆鸣笛，帮助你在停车场找到车辆。"
        case .light: return "将让车辆闪灯，帮助你在停车场找到车辆。"
        case .both: return "将让车辆鸣笛并闪灯，帮助你在停车场找到车辆。"
        }
    }
    var needsConfirm: Bool { self == .unlock || self == .engineStart }
}

/// 远程舒适指令：车窗 RWS / 空调 RCE（对齐安卓 1.1.25 RemoteComfort；协议与 GRIC 云端车控通道一致，
/// 与参考实现 LynkCloudClient.sendRemoteControl 逐键相同。空调温度由用户在面板动态选择，故不并入 CommandAction。）
struct RemoteComfort {
    enum Kind { case windowOpen, windowVent, windowClose, acOn, acOff }

    let kind: Kind
    let tempC: Int

    init(_ kind: Kind, tempC: Int = 22) {
        self.kind = kind
        self.tempC = tempC
    }

    /// 温度统一钳制在 17–32℃（与安卓/参考协议一致）。
    var temp: Int { min(max(tempC, 17), 32) }

    var serviceId: String { (kind == .acOn || kind == .acOff) ? "RCE" : "RWS" }

    var command: String { (kind == .windowClose || kind == .acOff) ? "stop" : "start" }

    /// 仅「开启空调」需要二次确认（会唤醒车辆、消耗油量/电量）；车窗类指令与鸣笛/闪灯同级，直接执行。
    var isConfirmRequired: Bool { kind == .acOn }

    var title: String {
        switch kind {
        case .windowOpen: return "打开车窗"
        case .windowVent: return "一键透气"
        case .windowClose: return "关闭车窗"
        case .acOn: return "开启空调 \(temp)℃"
        case .acOff: return "关闭空调"
        }
    }

    var confirmTitle: String {
        switch kind {
        case .acOn: return "确认开启远程空调？"
        case .windowOpen: return "确认打开全部车窗？"
        case .windowVent: return "确认一键透气？"
        case .windowClose: return "确认关闭全部车窗？"
        case .acOff: return "确认关闭空调？"
        }
    }

    var confirmText: String {
        switch kind {
        case .windowOpen: return "将把四扇车窗全部降下，请确认天气与周边安全；离车前记得关闭。"
        case .windowVent: return "将把四扇车窗微降留缝通风换气，请留意天气及周边安全；锁车后不会自动关闭。"
        case .windowClose: return "将把四扇车窗全部升起关闭，请确认车内无人、物品在车窗内侧。"
        case .acOn: return "将以 \(temp)℃ 开启空调（制冷/制热由车辆按温度自动执行），车辆会同步启动并消耗油量/电量。请确认车辆停在安全位置。"
        case .acOff: return "将发送远程关闭空调指令，空调会同步停止工作。"
        }
    }

    /// 云端参数：车窗 rws=all/ventilate；空调 rce.conditioner=1 + rce.temp + rce（与安卓逐键一致）。
    var params: [[String: String]] {
        switch kind {
        case .windowOpen: return [["key": "rws", "value": "all"]]
        case .windowVent: return [["key": "rws", "value": "ventilate"]]
        case .windowClose: return [["key": "rws", "value": "all"]]
        case .acOn: return [["key": "rce.conditioner", "value": "1"], ["key": "rce.temp", "value": "\(temp)"], ["key": "rce", "value": "\(temp)"]]
        case .acOff: return []
        }
    }
}

/// 将毫秒差格式化为「x天x小时 / x小时x分 / x分钟」。
func formatParkDuration(_ diffMs: Double) -> String? {
    guard diffMs >= 0, diffMs.isFinite else { return nil }
    let totalMin = Int(diffMs / 60000)
    let days = totalMin / 1440
    let hours = (totalMin % 1440) / 60
    let mins = totalMin % 60
    if days > 0 { return "\(days)天\(hours)小时" }
    if hours > 0 { return "\(hours)小时\(mins)分" }
    return "\(mins)分钟"
}

struct VehicleExtras {
    var tyre: String?
    var battery: String?
    var ac: String?
    var trunk: String?
    var door: String?
    var window: String?
    var sunroof: String?
    var seatHeat: String?
    var maintenance: String?
    var serviceKm: String?
    var serviceDays: String?
    var tyreTemp: String?
    var cabinTemp: String?
    var outTemp: String?
    var hood: String?
    var fuelPct: String?
    var fuelTankCapacity: Double?
    var latitude: Double?
    var longitude: Double?
    var locationTrusted: Bool = true
    var locationAddress: String?
    var avgSpeed: String?
    var avgFuel: String?
    var trip1: String?
    var trip2: String?
    var coolantTemp: String?
    var oilLevel: String?
    var brakeFluid: String?
    var coolantLevel: String?
    var oilPressure: String?
    var parkDuration: String?
    var parkStartMs: Double?
    var updatedText: String?
    var engineRunning: Bool = false
    // 车窗/空调面板（对齐安卓 1.1.25）：逐扇车窗开度 0–100、空调开关与云端目标温度
    var winPosDriver: Int?
    var winPosPassenger: Int?
    var winPosDriverRear: Int?
    var winPosPassengerRear: Int?
    var acOn: Bool?
    var acTargetTemp: Int?

    static func norm(_ k: String) -> String {
        k.lowercased().replacingOccurrences(of: "_", with: "").replacingOccurrences(of: "-", with: "")
    }

    static func findValue(_ node: Any?, aliases: Set<String>, depth: Int = 0) -> Any? {
        guard let node = node, depth <= 8 else { return nil }
        if let dict = node as? [String: Any] {
            for (k, v) in dict where aliases.contains(norm(k)) {
                if !(v is NSNull), primitive(v) != nil { return v }
            }
            for (_, v) in dict {
                if let r = findValue(v, aliases: aliases, depth: depth + 1) { return r }
            }
        } else if let arr = node as? [Any] {
            for v in arr {
                if let r = findValue(v, aliases: aliases, depth: depth + 1) { return r }
            }
        }
        return nil
    }

    static func primitive(_ v: Any?) -> String? {
        guard let v = v, !(v is NSNull) else { return nil }
        let s = String(describing: v).trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty || s == "null" || s == "<null>" { return nil }
        return s
    }

    static func stateText(_ v: Any?, open: String, closed: String) -> String? {
        guard let raw = primitive(v) else { return nil }
        let s = raw.lowercased()
        if s == "true" || s == "1" || s.contains("open") || s == "on" || s.contains("开启") || s.contains("打开") { return open }
        if s == "false" || s == "0" || s.contains("clos") || s == "off" || s.contains("关闭") { return closed }
        return raw
    }

    static func numericText(_ v: Any?, unit: String = "") -> String? {
        guard let raw = primitive(v) else { return nil }
        if let d = Double(raw) {
            let out = d == d.rounded() ? String(format: "%.0f", d) : raw
            return unit.isEmpty ? out : "\(out) \(unit)"
        }
        return raw
    }

    static func unitText(_ v: String?, _ unit: String) -> String? {
        guard let v = v else { return nil }
        if let d = Double(v) {
            let clean = d == d.rounded() ? String(format: "%.0f", d) : v
            return unit.isEmpty ? clean : "\(clean) \(unit)"
        }
        return unit.isEmpty ? v : "\(v) \(unit)"
    }

    static func parse(_ json: String) -> VehicleExtras {
        var out = VehicleExtras()
        guard let data = json.data(using: .utf8),
              let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return out }
        let maint = root["additionalMaintenanceStatus"] as? [String: Any]
        let safety = root["drivingSafetyStatus"] as? [String: Any]
        let climate = root["climateStatus"] as? [String: Any]
        let running = root["runningStatus"] as? [String: Any]
        let oldVs = root["vehicleStatus"] as? [String: Any]
        let basic = (root["basic"] as? [String: Any]) ?? (oldVs?["basicVehicleStatus"] as? [String: Any]) ?? (root["basicVehicleStatus"] as? [String: Any])

        let tyreWarn = ["tyrePreWarningDriver", "tyrePreWarningPassenger", "tyrePreWarningDriverRear", "tyrePreWarningPassengerRear"]
            .compactMap { k in primitive(maint?[k]) }
        if !tyreWarn.isEmpty { out.tyre = tyreWarn.contains(where: { $0 != "0" && $0 != "false" }) ? "异常" : "正常" }

        let voltage = primitive(maint?["voltage"])
        out.battery = unitText(voltage, "V") ?? numericText(findValue(root, aliases: ["batteryvoltage", "batteryvoltagevalue", "batterylevel", "12vbattery"]))
        let preClimate = primitive(climate?["preClimateActive"])
        if let p = preClimate { out.ac = (p.lowercased() == "true" || p == "1") ? "已开启" : "未开启" }
        if let trunk = primitive(safety?["trunkOpenStatus"]) {
            out.trunk = (trunk == "1" || trunk.lowercased() == "true") ? "已打开" : "已关闭"
        }
        let doorKeys = ["doorOpenStatusDriver", "doorOpenStatusPassenger", "doorOpenStatusDriverRear", "doorOpenStatusPassengerRear"]
        let doorVals = doorKeys.compactMap { primitive(safety?[$0]) }
        if !doorVals.isEmpty { out.door = doorVals.contains(where: { $0 == "1" || $0.lowercased() == "true" }) ? "有车门未关" : "全部关闭" }
        let winKeys = ["winPosDriver", "winPosPassenger", "winPosDriverRear", "winPosPassengerRear"]
        let winVals = winKeys.compactMap { primitive(climate?[$0]) }
        if !winVals.isEmpty { out.window = winVals.contains(where: { $0 != "0" && $0 != "false" }) ? "有车窗未关" : "全部关闭" }
        if let sr = primitive(climate?["sunroofOpenStatus"]) { out.sunroof = sr == "1" ? "已关闭" : sr == "0" ? "已开启" : nil }

        // 逐扇车窗开度：云端可能给 0–1 小数、0–100 百分比或 0–4096 原始值，统一归一成 0–100（对齐安卓 1.1.25）
        func winPosOf(_ raw: Any?) -> Int? {
            guard let s = primitive(raw), let d = Double(s) else { return nil }
            if d < 0 { return 0 }
            let pct: Double
            if d <= 1.0 { pct = d * 100.0 }
            else if d <= 100.0 { pct = d }
            else if d <= 4096.0 { pct = d * 100.0 / 4096.0 }
            else { return nil }
            return min(100, max(0, Int(pct.rounded())))
        }
        out.winPosDriver = winPosOf(climate?["winPosDriver"])
        out.winPosPassenger = winPosOf(climate?["winPosPassenger"])
        out.winPosDriverRear = winPosOf(climate?["winPosDriverRear"])
        out.winPosPassengerRear = winPosOf(climate?["winPosPassengerRear"])
        // 空调开关：climateStatus.preClimateActive（"true"/"1" = 已开启），缺失不臆造状态
        if let p = preClimate { out.acOn = (p.lowercased() == "true" || p == "1") }
        // 云端目标温度（如有）：用于面板温度初值（别名与 15–35 钳制与安卓一致）
        if let first = ["acTargetTemp", "targetTemp", "setTemp", "acTemp", "driverSetTemp", "climateTargetTemp"].compactMap({ primitive(climate?[$0]) }).first, let d = Double(first) {
            let t = Int(d)
            if (15...35).contains(t) { out.acTargetTemp = t }
        }

        let temps = ["tyreTempDriver", "tyreTempPassenger", "tyreTempDriverRear", "tyreTempPassengerRear"].compactMap { primitive(findValue(root, aliases: [norm($0)])) }
        let tempWarns = ["tyreTempWarningDriver", "tyreTempWarningPassenger", "tyreTempWarningDriverRear", "tyreTempWarningPassengerRear"].compactMap { primitive(findValue(root, aliases: [norm($0)])) }
        if tempWarns.contains(where: { $0 != "0" && $0.lowercased() != "false" }) {
            out.tyreTemp = "偏高"
        } else if !temps.isEmpty {
            out.tyreTemp = temps.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.joined(separator: "/") + "°C"
        }
        func tempValue(_ aliases: [String]) -> String? {
            guard let raw = primitive(findValue(root, aliases: Set(aliases.map(norm)))) else { return nil }
            return raw.contains("°") ? raw : raw + "°C"
        }
        out.cabinTemp = tempValue(["interiorTemp", "cabinTemp", "climateTemp", "inCarTemp", "smartTemp"])
        out.outTemp = tempValue(["exteriorTemp", "outTemp", "outdoorTemperature", "outsideTemp"])
        let hoodRaw = primitive(findValue(root, aliases: ["enginehoodopenstatus", "trunkhoodopenstatus"])) ?? primitive(findValue(root, aliases: ["hoodstate", "hoodlockstatus"]))
        out.hood = stateText(hoodRaw, open: "已打开", closed: "已关闭")
        if let pct = primitive(findValue(root, aliases: ["fuellevelpct", "fuellevelpctderived", "fuelpercent", "fuelpercentage"])) {
            if pct.contains("%") { out.fuelPct = pct }
            else if let d = Double(pct) { out.fuelPct = (d == d.rounded() ? String(format: "%.0f", d) : pct) + "%" }
            else { out.fuelPct = pct }
        }
        out.fuelTankCapacity = primitive(findValue(root, aliases: ["fueltankcapacity", "fueltankcap", "fueltank", "tankcapacity"])).flatMap({ Double($0) }).flatMap { $0 > 0 ? $0 : nil }
        out.serviceKm = primitive(maint?["distanceToService"])
        // 官方 daysToService 口径异常（如 1890 换算后仍与实际保养日期不符），不展示云端保养天数
        out.serviceDays = nil
        if out.serviceKm != nil {
            out.maintenance = out.serviceKm.map { "\($0) km" }
        } else {
            out.maintenance = numericText(findValue(root, aliases: ["maintenanceremainingmileage", "nextmaintenancemileage", "maintenanceremainingkm"]), unit: "km")
        }

        // 位置
        let pos = (basic?["position"] as? [String: Any]) ?? (basic?["extPosition"] as? [String: Any]) ?? (findValue(root, aliases: ["position", "extposition"]) as? [String: Any])
        func coord(_ raw: Any?, limit: Double) -> Double? {
            guard let d = primitive(raw).flatMap({ Double($0) }) else { return nil }
            let v = abs(d) > limit ? d / 1_000_000.0 : d
            return (v >= -limit && v <= limit) ? v : nil
        }
        if let lat = coord(pos?["latitude"], limit: 90), let lng = coord(pos?["longitude"], limit: 180), (lat != 0 || lng != 0) {
            let gcj = wgs84ToGcj02(lat: lat, lng: lng)
            out.latitude = gcj.0
            out.longitude = gcj.1
        }
        if let t = primitive(pos?["posCanBeTrusted"])?.lowercased() { out.locationTrusted = !(t == "0" || t == "false") }
        out.locationAddress = primitive(pos?["address"]) ?? primitive(pos?["formattedAddress"]) ?? primitive(pos?["locationAddress"])

        // 官方车辆状态新增字段
        func rawText(_ obj: [String: Any]?, _ keys: String...) -> String? {
            guard let obj = obj else { return nil }
            for k in keys { if let v = primitive(obj[k]) { return v } }
            return nil
        }
        out.avgSpeed = unitText(rawText(running, "avgSpeed", "averageSpeed"), "km/h")
        out.avgFuel = unitText(rawText(running, "aveFuelConsumption", "avgFuelConsumption", "avgFuel", "averageFuelConsumption"), "L/100km")
        func tenthsKm(_ v: String?) -> String? {
            guard let v = v else { return nil }
            guard let d = Double(v) else { return unitText(v, "km") }
            let km = d / 10.0
            let clean = km == km.rounded() ? String(format: "%.0f", km) : String(format: "%.1f", km)
            return "\(clean) km"
        }
        out.trip1 = tenthsKm(rawText(running, "tripMeter1"))
        out.trip2 = tenthsKm(rawText(running, "tripMeter2"))
        out.coolantTemp = unitText(rawText(running, "engineCoolantTemperature", "coolantTemp", "coolantTemperature"), "°C")

        func health(_ raw: Any?, warn: String) -> String? {
            guard let s = primitive(raw)?.lowercased() else { return nil }
            switch s {
            case "normal", "ok", "good", "fine", "0", "false": return "正常"
            case "warning", "warn", "alarm", "abnormal", "low", "high", "fault", "error", "1", "true": return warn
            case "unknown", "invalid", "null", "none", "unavailable": return nil
            default: return s
            }
        }
        out.oilLevel = health(findValue(root, aliases: ["engineoillevelstatus", "oillevelstatus", "engineoillevel"]), warn: "油位低")
        out.brakeFluid = health(findValue(root, aliases: ["brakefluidlevelstatus", "brakefluidlevel", "brakefluidstatus"]), warn: "液位低")
        out.coolantLevel = health(findValue(root, aliases: ["enginecoolantlevelstatus", "coolantlevelstatus", "coolantlevel"]), warn: "液位低")
        out.oilPressure = health(findValue(root, aliases: ["engineoilpressurewarning", "engineoilpressurestatus", "oilpressurewarning", "oilpressurestatus", "oilpressure"]), warn: "压力警告")

        // 停放时长：basic.parkTime（毫秒或秒时间戳）；部分车辆该字段为空，则在全量 JSON 中宽松查找
        let parkRaw = rawText(basic, "parkTime") ?? primitive(findValue(root, aliases: ["parktime", "parkstarttime", "parkedtime", "parktimestamp"]))
        if let raw = parkRaw {
            var ms: Double? = Double(raw)
            if ms == nil && raw.contains("-") {
                let pf = DateFormatter()
                pf.locale = Locale(identifier: "en_US_POSIX")
                pf.timeZone = TimeZone(identifier: "Asia/Shanghai")
                for fmt in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm:ss"] {
                    pf.dateFormat = fmt
                    if let d = pf.date(from: raw) { ms = d.timeIntervalSince1970 * 1000; break }
                }
            }
            if var t = ms {
                if t > 0 && t < 100_000_000_000 { t *= 1000 }
                let nowMs = Date().timeIntervalSince1970 * 1000
                if t >= 946_684_800_000 && t <= nowMs + 86_400_000 {
                    out.parkStartMs = t
                    let diff = nowMs - t
                    if diff >= 0 { out.parkDuration = formatParkDuration(diff) }
                }
            }
        }
        if let up = rawText(root, "updateTime").flatMap({ Double($0) }) {
            var ms = up
            if ms > 0 && ms < 100_000_000_000 { ms *= 1000 }
            if ms >= 946_684_800_000 {
                let f = DateFormatter()
                f.locale = Locale(identifier: "zh_CN")
                f.timeZone = TimeZone(identifier: "Asia/Shanghai")
                f.dateFormat = "yyyy-MM-dd HH:mm"
                out.updatedText = f.string(from: Date(timeIntervalSince1970: ms / 1000))
            }
        }
        let rawSpeed = rawText(basic, "speed").flatMap({ Double($0) }) ?? rawText(running, "engineSpeed", "engineRpm", "engineSpeedValue").flatMap({ Double($0) })
        // 熄火停车时车机偶发上报 speed=65535 等无效哨兵值，不能据此判断发动机运行
        let speed = rawSpeed.flatMap { $0 >= 0 && $0 <= 250 ? $0 : nil }
        out.engineRunning = (speed ?? 0) > 0.5
        return out
    }

    // WGS84 -> GCJ02（国内地图偏移修正，与安卓端一致）
    static func wgs84ToGcj02(lat: Double, lng: Double) -> (Double, Double) {
        let a = 6378245.0, ee = 0.00669342162296594323
        func transformLat(_ x: Double, _ y: Double) -> Double {
            var r = -100.0 + 2.0 * x + 3.0 * y + 0.2 * y * y + 0.1 * x * y + 0.2 * sqrt(abs(x))
            r += (20.0 * sin(6.0 * x * Double.pi) + 20.0 * sin(2.0 * x * Double.pi)) * 2.0 / 3.0
            r += (20.0 * sin(y * Double.pi) + 40.0 * sin(y / 3.0 * Double.pi)) * 2.0 / 3.0
            r += (160.0 * sin(y / 12.0 * Double.pi) + 320 * sin(y * Double.pi / 30.0)) * 2.0 / 3.0
            return r
        }
        func transformLng(_ x: Double, _ y: Double) -> Double {
            var r = 300.0 + x + 2.0 * y + 0.1 * x * x + 0.1 * x * y + 0.1 * sqrt(abs(x))
            r += (20.0 * sin(6.0 * x * Double.pi) + 20.0 * sin(2.0 * x * Double.pi)) * 2.0 / 3.0
            r += (20.0 * sin(x * Double.pi) + 40.0 * sin(x / 3.0 * Double.pi)) * 2.0 / 3.0
            r += (150.0 * sin(x / 12.0 * Double.pi) + 300.0 * sin(x / 30.0 * Double.pi)) * 2.0 / 3.0
            return r
        }
        var dLat = transformLat(lng - 105.0, lat - 35.0)
        var dLng = transformLng(lng - 105.0, lat - 35.0)
        let radLat = lat / 180.0 * Double.pi
        var magic = sin(radLat)
        magic = 1 - ee * magic * magic
        let sqrtMagic = sqrt(magic)
        dLat = (dLat * 180.0) / ((a * (1 - ee)) / (magic * sqrtMagic) * Double.pi)
        dLng = (dLng * 180.0) / (a / sqrtMagic * cos(radLat) * Double.pi)
        return (lat + dLat, lng + dLng)
    }
}

// 领克全系 360 车图：key -> 帧数（与安卓端 Vehicle360Data 一致）
enum Vehicle360Data {
    static let sets: [String: Int] = [
        "02hatch/orange": 36, "02hatch/grey": 36, "02hatch/black": 36, "02hatch/white": 36,
        "02hatch/silver": 36, "02hatch/blue": 36, "02hatch/red": 36,
        "01/black": 36, "01/blue": 36, "01/green": 36, "01/grey": 36, "01/red": 30, "01/white": 36,
        "03/black": 36, "03/grey": 36, "03/purple": 36, "03/red": 36, "03/silver": 36, "03/white": 36,
        "06/beige": 36, "06/blue": 30, "06/green": 36, "06/grey": 36, "06/pink": 36, "06/purple": 36, "06/white": 36,
        "07/black": 36, "07/blue": 30, "07/grey": 36, "07/purple": 36, "07/silver": 36, "07/white": 36,
        "07GT/black": 36, "07GT/blue": 36, "07GT/grey": 36, "07GT/silver": 36, "07GT/white": 36,
        "08/black": 36, "08/gold": 36, "08/green": 30, "08/grey": 36, "08/silver": 36, "08/white": 36,
        "09/black": 36, "09/blue": 30, "09/green": 36, "09/grey": 36, "09/purple": 36, "09/silver": 36, "09/white": 36,
        "10/beige": 36, "10/black": 36, "10/blue": 36, "10/gold": 36, "10/purple": 36, "10/white": 36,
        "20/beige": 36, "20/gold": 36, "20/grey": 36, "20/pink": 36, "20/purple": 36, "20/red": 36, "20/silver": 36, "20/white": 36,
        "900/black": 36, "900/blue": 36, "900/grey": 36, "900/silver": 36, "900/white": 36,
        "900L/black": 36, "900L/gold": 36, "900L/red": 36, "900L/white": 36
    ]

    static func seriesKey(_ model: String) -> String? {
        let m = model.uppercased().replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "-", with: "")
        if m.isEmpty { return nil }
        if m.contains("900L") { return "900L" }
        if m.contains("900") { return "900" }
        if m.contains("07GT") { return "07GT" }
        if m.contains("Z10") { return "10" }
        if m.contains("Z20") { return "20" }
        for (n, key) in [("10", "10"), ("20", "20"), ("02", "02hatch"), ("01", "01"), ("03", "03"), ("06", "06"), ("07", "07"), ("08", "08"), ("09", "09")] {
            if m.range(of: "(?<!\\d)\(n)(?!\\d)", options: .regularExpression) != nil { return key }
        }
        return nil
    }

    static func colorKey(_ name: String, _ code: String) -> String {
        let raw = (name + " " + code).lowercased().trimmingCharacters(in: .whitespaces)
        if raw.isEmpty { return "" }
        func detect(_ s: String) -> String? {
            if s.isEmpty { return nil }
            if s.range(of: "^[0-9\\-_]+$", options: .regularExpression) != nil { return nil }
            let pairs: [(String, String)] = [
                ("黑灰", "grey"), ("黑/灰", "grey"), ("黑绿", "green"), ("黑/绿", "green"),
                ("黑红", "red"), ("黑/红", "red"), ("黑银", "silver"), ("黑/银", "silver"),
                ("黑白", "white"), ("黑/白", "white"), ("黑橙", "gold"), ("黑/橙", "gold"), ("橙黑", "gold"), ("橙/黑", "gold"),
                ("黑粉", "pink"), ("黑/粉", "pink"), ("黑紫", "purple"), ("黑/紫", "purple"),
                ("黑蓝", "blue"), ("黑/蓝", "blue")
            ]
            for (k, v) in pairs where s.contains(k) { return v }
            let rules: [(String, String)] = [
                ("米", "beige"), ("beige", "beige"), ("黑", "black"), ("black", "black"), ("dark", "black"),
                ("曜石", "black"), ("暗夜", "black"), ("极夜", "black"), ("红", "red"), ("red", "red"), ("赤", "red"),
                ("蓝", "blue"), ("blue", "blue"), ("绿", "green"), ("green", "green"), ("银", "silver"), ("silver", "silver"),
                ("灰", "grey"), ("grey", "grey"), ("gray", "grey"), ("金", "gold"), ("黄", "gold"), ("橙", "gold"),
                ("gold", "gold"), ("yellow", "gold"), ("orange", "gold"), ("棕", "brown"), ("咖", "brown"), ("brown", "brown"),
                ("紫", "purple"), ("purple", "purple"), ("粉", "pink"), ("pink", "pink"), ("白", "white"), ("white", "white")
            ]
            for (k, v) in rules where s.contains(k) { return v }
            return nil
        }
        let parts = raw.components(separatedBy: CharacterSet(charactersIn: "/／、 ·")).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        for p in parts.reversed() { if let c = detect(p) { return c } }
        return detect(raw) ?? ""
    }

    static func key(for vehicle: VehicleInfo) -> String? {
        let hint = [vehicle.model, vehicle.seriesName, vehicle.itemName].joined(separator: " ")
        guard let s = seriesKey(hint) else { return nil }
        var c = colorKey(vehicle.colorName, vehicle.colorCode)
        if c.isEmpty { return nil }
        if s == "02hatch" && c == "gold" { c = "orange" }
        let k = "\(s)/\(c)"
        return sets[k] != nil ? k : nil
    }
}
