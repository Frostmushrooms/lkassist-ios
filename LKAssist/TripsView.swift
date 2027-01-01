import SwiftUI
import MapKit
import Foundation
import UIKit
import Combine

// MARK: - Models

struct TripPoint: Identifiable, Equatable {
    let id = UUID()
    var lat: Double
    var lng: Double
    var timeMs: Double = 0
    var speed: Double = 0
}

struct TripItem: Identifiable, Equatable {
    var id: Int64
    var tripId: Int64
    var title: String
    var subtitle: String
    var meta: String
    var startTimeMs: Double
    var endTimeMs: Double
    var distanceKm: Double
    var durationMin: Int
    var avgSpeed: Double?
    var fuelL: Double?
    var startLat: Double?
    var startLng: Double?
    var endLat: Double?
    var endLng: Double?
    var startAddress: String = ""
    var endAddress: String = ""
    var points: [TripPoint] = []
    /// 高德驾车路线吸附后的贴路点序列（GCJ-02）；为空表示未吸附、画原始折线。与安卓 1.1.20 TripItem.snappedPoints 一致。
    var snappedPoints: [TripPoint] = []
    var routeLoading: Bool = false
    var routeLoaded: Bool = false
    var routeError: String? = nil
}

// MARK: - API / parsing

/// 最近一次行程结束时间（毫秒）缓存：TripStore 刷新时写入，供非隔离上下文（如组件快照）读取。
enum TripEndCache {
    static var latestEndMs: Double = 0
}

enum TripService {
    static let GRIC_HF = "https://gric-hf-api.geely.com"
    static let GRIC = "https://gric-api.geely.com"
    static let AMAP_KEY = "1504e1b32cf5ef347d10ebfda3f68c5b"

    static func dbl(_ v: Any?) -> Double? {
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String { return Double(s) }
        return nil
    }
    static func str(_ v: Any?) -> String {
        if let s = v as? String { return s }
        if let n = v as? NSNumber { return n.stringValue }
        return ""
    }
    static func ms(_ v: Double) -> Double {
        if v >= 1 && v < 99_999_999_999 { return v * 1000 }
        return v
    }
    static func normCoord(_ lat0: Double, _ lng0: Double) -> (Double, Double)? {
        if lat0 == 0 || lng0 == 0 || !lat0.isFinite || !lng0.isFinite { return nil }
        func norm(_ v: Double) -> Double {
            if abs(v) > 10_000_000 { return v / 3_600_000.0 }
            if abs(v) > 1_000 { return v / 1_000_000.0 }
            return v
        }
        let lat = norm(lat0), lng = norm(lng0)
        if lat >= 3 && lat <= 60 && lng >= 60 && lng <= 150 { return (lat, lng) }
        return nil
    }
    static func parsePoints(_ r: [String: Any]) -> [TripPoint] {
        let raw = (r["trackPoints"] as? [[String: Any]]) ?? (r["trackpoints"] as? [[String: Any]]) ?? []
        let tripMars = (r["marsCoordinates"] as? Bool) ?? false
        var out: [TripPoint] = []
        for p in raw {
            guard let lat0 = dbl(p["latitude"] ?? p["lat"]), let lng0 = dbl(p["longitude"] ?? p["lng"]) else { continue }
            guard let c = normCoord(lat0, lng0) else { continue }
            // 统一成高德 GCJ-02：marsCoordinates=true 已是 GCJ-02，不能再二次偏移；false 才是 WGS84
            let mars = (p["marsCoordinates"] as? Bool) ?? tripMars
            let g = mars ? c : TripMapCalc.wgs84ToGcj02(c.0, c.1)
            out.append(TripPoint(lat: g.0, lng: g.1, timeMs: ms(dbl(p["systemTime"] ?? p["time"]) ?? 0), speed: dbl(p["speed"]) ?? 0))
        }
        return out
    }
    static func parseTrips(_ j: [String: Any]) -> [TripItem] {
        func pick(_ o: [String: Any]) -> [[String: Any]]? {
            for k in ["data", "rows", "records", "list", "content", "items", "result"] {
                if let a = o[k] as? [[String: Any]] { return a }
            }
            return nil
        }
        let dataObj = j["data"] as? [String: Any]
        var arr: [[String: Any]] = pick(j) ?? dataObj.flatMap { pick($0) } ?? []
        if arr.isEmpty, let d = dataObj, let page = (d["page"] as? [String: Any]) ?? (d["pageInfo"] as? [String: Any]) {
            arr = pick(page) ?? []
        }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.dateFormat = "MM-dd HH:mm"
        var out: [TripItem] = []
        for (i, o) in arr.enumerated() {
            let r = (o["trip"] as? [String: Any]) ?? (o["tripInfo"] as? [String: Any]) ?? o
            let startAt = ms(dbl(r["startTime"]) ?? 0)
            let endAt = ms(dbl(r["endTime"]) ?? 0)
            var dist = dbl(r["traveledDistance"] ?? r["distance"] ?? r["mileage"] ?? r["tripDistance"] ?? r["totalMileage"] ?? r["mileageKm"])
            if (dist == nil || (dist ?? 0) <= 0), let end = dbl(r["endOdometer"]), let start = dbl(r["startOdometer"]) {
                let d = end - start
                if d > 0 { dist = d }
            }
            let avg = dbl(r["avgSpeed"] ?? r["averageSpeed"] ?? r["calAvgSpeed"])
            let fuel = dbl(r["fuelConsumption"] ?? r["fuel"] ?? r["fuelUsed"])
            let durationMin = startAt > 0 && endAt > startAt ? Int((endAt - startAt) / 60000) : 0
            let title: String
            if startAt > 0 {
                title = f.string(from: Date(timeIntervalSince1970: startAt / 1000))
            } else {
                let fallback = str(r["startTime"] ?? r["beginTime"] ?? r["startDate"])
                title = fallback.isEmpty ? "行程 \(i + 1)" : fallback
            }
            var parts: [String] = []
            if let d = dist {
                parts.append((d == d.rounded() ? String(format: "%.0f", d) : String(format: "%.1f", d)) + " km")
            } else { parts.append("里程未知") }
            if durationMin > 0 {
                parts.append(durationMin >= 60 ? "\(durationMin / 60) 小时 \(durationMin % 60) 分" : "\(durationMin) 分钟")
            } else { parts.append("时长未知") }
            if let a = avg { parts.append("均速 \(Int(a.rounded())) km/h") }
            let meta: String
            if let fu = fuel {
                let s = fu == fu.rounded() ? String(format: "%.0f", fu) : String(format: "%.1f", fu)
                meta = "油耗 \(s) L"
            } else { meta = "" }
            let points = parsePoints(r)
            let first = points.first, last = points.last
            let tripId = Int64(dbl(r["tripId"] ?? r["journalLogId"] ?? r["id"]) ?? (startAt > 0 ? startAt / 1000 : Double(i + 1)))
            out.append(TripItem(
                id: tripId, tripId: tripId, title: title, subtitle: parts.joined(separator: " · "), meta: meta,
                startTimeMs: startAt, endTimeMs: endAt, distanceKm: dist ?? 0, durationMin: durationMin,
                avgSpeed: avg, fuelL: fuel,
                startLat: first?.lat, startLng: first?.lng, endLat: last?.lat, endLng: last?.lng,
                points: points
            ))
        }
        return out
    }

    static func fetchTrips() async throws -> [TripItem] {
        guard !Store.gricToken.isEmpty else { throw LynkError.message("未登录") }
        guard !Store.vin.isEmpty else { throw LynkError.message("还没有同步到车辆") }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let end = Date()
        let start = end.addingTimeInterval(-3 * 365 * 86400)
        let body: [String: Any] = [
            "vin": Store.vin, "pageNum": 1, "pageSize": 30,
            "startTime": f.string(from: start), "endTime": f.string(from: end)
        ]
        let bodyStr = LynkClient.jsonString(body)
        let path = "/ms-vehicle-trail/api/v1.0/journalLog/trip/listForPage"
        var lastJ: [String: Any] = [:]
        var lastTxt = ""
        var firstErr: Error? = nil
        for base in [GRIC_HF, GRIC] {
            do {
                let txt = try await LynkClient.gricCall(method: "POST", base: base, path: path, query: "", body: bodyStr)
                let j = LynkClient.json(txt)
                let code = LynkClient.str(j, "code")
                if code.isEmpty || code == "0" || code == "success" || code == "1000" {
                    return parseTrips(j)
                }
                lastJ = j; lastTxt = txt
            } catch {
                if firstErr == nil { firstErr = error }
            }
        }
        if !lastJ.isEmpty {
            throw LynkError.message(LynkClient.msgOf(lastTxt, lastJ))
        }
        throw firstErr ?? LynkError.message("行程读取失败")
    }

    static func fetchTrackPoints(trip: TripItem) async throws -> [TripPoint] {
        guard trip.tripId > 0 && trip.startTimeMs > 0 && trip.endTimeMs > 0 else { return [] }
        let vin = Store.vin.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")) ?? Store.vin
        let q = "endTime=\(Int64(trip.endTimeMs))&startTime=\(Int64(trip.startTimeMs))&tripId=\(trip.tripId)&vin=\(vin)"
        let txt = try await LynkClient.gricCall(method: "GET", base: GRIC_HF, path: "/ms-vehicle-trail/api/v1.0/journalLog/trackpoint/list", query: q, body: nil)
        let j = LynkClient.json(txt)
        let arr = j["data"] as? [[String: Any]] ?? []
        var out: [TripPoint] = []
        for p in arr {
            guard let lat0 = dbl(p["latitude"]), let lng0 = dbl(p["longitude"]) else { continue }
            guard let c = normCoord(lat0, lng0) else { continue }
            let mars = (p["marsCoordinates"] as? Bool) ?? false
            let g = mars ? c : TripMapCalc.wgs84ToGcj02(c.0, c.1)
            out.append(TripPoint(lat: g.0, lng: g.1, timeMs: dbl(p["systemTime"]) ?? 0, speed: dbl(p["speed"]) ?? 0))
        }
        return out
    }

    static func reverseGeocode(lat: Double, lng: Double) async -> String {
        let key = String(format: "%.4f,%.4f", lat, lng)
        if let cached = await TripGeoCache.shared.get(key) { return cached }
        let urlStr = String(format: "https://restapi.amap.com/v3/geocode/regeo?key=%@&location=%.6f,%.6f&coordsys=gcj02&output=json&extensions=base", AMAP_KEY, lng, lat)
        guard let url = URL(string: urlStr) else { return "" }
        var req = URLRequest(url: url)
        req.timeoutInterval = 6
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              (obj["status"] as? String) == "1",
              let rg = obj["regeocode"] as? [String: Any],
              let addr = rg["formatted_address"] as? String, !addr.isEmpty else { return "" }
        await TripGeoCache.shared.set(key, addr)
        return addr
    }
}

actor TripGeoCache {
    static let shared = TripGeoCache()
    private var map: [String: String] = [:]
    private let defaultsKey = "amap_geo_cache_ios"
    init() {
        if let d = UserDefaults.standard.dictionary(forKey: "amap_geo_cache_ios") as? [String: String] { map = d }
    }
    func get(_ k: String) -> String? { map[k] }
    func set(_ k: String, _ v: String) {
        map[k] = v
        if map.count > 300 { map.removeAll() }
        UserDefaults.standard.set(map, forKey: defaultsKey)
    }
}

// MARK: - Store

@MainActor
final class TripStore: ObservableObject {
    static let shared = TripStore()
    @Published var items: [TripItem] = []
    @Published var loading: Bool = false
    @Published var loaded: Bool = false
    @Published var error: String? = nil
    private var geocoding = false

    func reload(force: Bool = false) async {
        if loading { return }
        if Store.gricToken.isEmpty { return }
        if loaded && !force && !items.isEmpty { return }
        loading = true
        error = nil
        do {
            let list = try await TripService.fetchTrips()
            items = list
            TripEndCache.latestEndMs = list.map { $0.endTimeMs }.filter { $0 > 0 }.max() ?? 0
            loaded = true
            loading = false
            Task { await geocodeEnds() }
        } catch {
            self.error = error.localizedDescription
            loading = false
        }
    }

    func geocodeEnds() async {
        if geocoding { return }
        geocoding = true
        defer { geocoding = false }
        let ids = items.prefix(8).map { $0.id }
        for id in ids {
            guard let idx = items.firstIndex(where: { $0.id == id }) else { continue }
            var t = items[idx]
            if t.startAddress.isEmpty, let lat = t.startLat, let lng = t.startLng {
                let addr = await TripService.reverseGeocode(lat: lat, lng: lng)
                if !addr.isEmpty, let i = items.firstIndex(where: { $0.id == id }) { items[i].startAddress = addr }
            }
            if t.endAddress.isEmpty, let lat = t.endLat, let lng = t.endLng {
                let addr = await TripService.reverseGeocode(lat: lat, lng: lng)
                if !addr.isEmpty, let i = items.firstIndex(where: { $0.id == id }) { items[i].endAddress = addr }
            }
            t = items[idx]
        }
    }

    func loadRoute(_ id: Int64) async {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        if items[idx].routeLoading { return }
        items[idx].routeLoading = true
        items[idx].routeError = nil
        let item = items[idx]
        var pts: [TripPoint] = []
        var err: String? = nil
        do {
            pts = try await TripService.fetchTrackPoints(trip: item)
        } catch {
            err = error.localizedDescription
        }
        let use = pts.count >= 2 ? pts : item.points
        // 道路吸附（与安卓 1.1.20 loadTripRoute 一致）：云端采样稀疏（约 1 分钟 1 点），直连必在弯道切角；
        // 用高德驾车路线接口分批吸附（119 点规模约 8 个请求），结果按 tripId 内存缓存去重；
        // 任一段失败返回空数组，自动回退原始折线。吸附约增加 4-6 秒，期间 routeLoading 保持 true，
        // 由「正在获取轨迹…」加载浮层覆盖（与安卓一致）。
        let snapped = use.count >= 2 ? await TripSnap.snap(tripId: item.tripId, points: use) : []
        let first = use.first, last = use.last
        var sa = item.startAddress
        var ea = item.endAddress
        if sa.isEmpty, let f = first { sa = await TripService.reverseGeocode(lat: f.lat, lng: f.lng) }
        if ea.isEmpty, let l = last { ea = await TripService.reverseGeocode(lat: l.lat, lng: l.lng) }
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        var updated = items[i]
        updated.points = use
        updated.snappedPoints = snapped // 吸附成功时地图优先画贴路路线；为空则回退原始折线（与安卓 1.1.20 一致）
        updated.startLat = first?.lat ?? updated.startLat
        updated.startLng = first?.lng ?? updated.startLng
        updated.endLat = last?.lat ?? updated.endLat
        updated.endLng = last?.lng ?? updated.endLng
        updated.startAddress = sa
        updated.endAddress = ea
        updated.routeLoaded = true
        updated.routeLoading = false
        updated.routeError = pts.count >= 2 ? nil : (err ?? "未获取到完整轨迹点，显示起终点连线")
        items[i] = updated
    }
}

// MARK: - Map math

enum TripMapCalc {
    struct Viewport {
        let centerLat: Double
        let centerLng: Double
        let zoom: Int
    }
    static let width: Double = 750
    static let height: Double = 440

    static func wgs84ToGcj02(_ lat: Double, _ lng: Double) -> (Double, Double) {
        if lng < 72.004 || lng > 137.8347 || lat < 0.8293 || lat > 55.8271 { return (lat, lng) }
        let a = 6378245.0, ee = 0.00669342162296594323
        func tLat(_ x: Double, _ y: Double) -> Double {
            var ret = -100.0 + 2.0 * x + 3.0 * y + 0.2 * y * y + 0.1 * x * y + 0.2 * sqrt(abs(x))
            ret += (20.0 * sin(6.0 * x * .pi) + 20.0 * sin(2.0 * x * .pi)) * 2.0 / 3.0
            ret += (20.0 * sin(y * .pi) + 40.0 * sin(y / 3.0 * .pi)) * 2.0 / 3.0
            ret += (160.0 * sin(y / 12.0 * .pi) + 320.0 * sin(y * .pi / 30.0)) * 2.0 / 3.0
            return ret
        }
        func tLng(_ x: Double, _ y: Double) -> Double {
            var ret = 300.0 + x + 2.0 * y + 0.1 * x * x + 0.1 * x * y + 0.1 * sqrt(abs(x))
            ret += (20.0 * sin(6.0 * x * .pi) + 20.0 * sin(2.0 * x * .pi)) * 2.0 / 3.0
            ret += (20.0 * sin(x * .pi) + 40.0 * sin(x / 3.0 * .pi)) * 2.0 / 3.0
            ret += (150.0 * sin(x / 12.0 * .pi) + 300.0 * sin(x / 30.0 * .pi)) * 2.0 / 3.0
            return ret
        }
        var dLat = tLat(lng - 105.0, lat - 35.0)
        var dLng = tLng(lng - 105.0, lat - 35.0)
        let radLat = lat / 180.0 * .pi
        var magic = sin(radLat)
        magic = 1 - ee * magic * magic
        let sqrtMagic = sqrt(magic)
        dLat = (dLat * 180.0) / ((a * (1 - ee)) / (magic * sqrtMagic) * .pi)
        dLng = (dLng * 180.0) / (a / sqrtMagic * cos(radLat) * .pi)
        return (lat + dLat, lng + dLng)
    }
    static func mercX(_ lng: Double) -> Double { (lng + 180.0) / 360.0 }
    static func mercY(_ lat: Double) -> Double {
        let s = sin(min(max(lat, -85), 85) * .pi / 180.0)
        return 0.5 - log((1 + s) / (1 - s)) / (4 * .pi)
    }
    static func viewport(points: [TripPoint]) -> Viewport? {
        if points.isEmpty { return nil }
        // 行程点解析时已统一为 GCJ-02，这里不再二次转换
        let gcj = points.map { ($0.lat, $0.lng) }
        let minLat = gcj.map { $0.0 }.min() ?? 0, maxLat = gcj.map { $0.0 }.max() ?? 0
        let minLng = gcj.map { $0.1 }.min() ?? 0, maxLng = gcj.map { $0.1 }.max() ?? 0
        let cx = (minLng + maxLng) / 2, cy = (minLat + maxLat) / 2
        let x1 = mercX(minLng), x2 = mercX(maxLng), y1 = mercY(maxLat), y2 = mercY(minLat)
        var zoom = 15
        for z in stride(from: 16, through: 3, by: -1) {
            let world = 256.0 * pow(2.0, Double(z))
            let w = abs(x2 - x1) * world / width
            let h = abs(y2 - y1) * world / height
            if max(w, h) <= 0.72 { zoom = z; break }
        }
        return Viewport(centerLat: cy, centerLng: cx, zoom: zoom)
    }
    static func staticMapURL(vp: Viewport) -> URL? {
        let loc = String(format: "%.6f,%.6f", vp.centerLng, vp.centerLat)
        let s = "https://restapi.amap.com/v3/staticmap?key=\(TripService.AMAP_KEY)&location=\(loc)&zoom=\(vp.zoom)&size=750*440&scale=2"
        return URL(string: s)
    }
    static func projectFraction(_ lat: Double, _ lng: Double, _ vp: Viewport) -> CGPoint {
        // lat/lng 已是 GCJ-02，直接投影避免二次偏移
        let world = 256.0 * pow(2.0, Double(vp.zoom))
        let xf = 0.5 + (mercX(lng) - mercX(vp.centerLng)) * world / width
        let yf = 0.5 + (mercY(lat) - mercY(vp.centerLat)) * world / height
        return CGPoint(x: xf, y: yf)
    }
}

final class TripImageCache {
    static let shared = TripImageCache()
    private let cache = NSCache<NSString, UIImage>()
    private var tasks: [String: Task<UIImage?, Never>] = [:]
    private let lock = NSLock()
    func cached(_ k: String) -> UIImage? { cache.object(forKey: k as NSString) }
    func load(_ urlString: String) async -> UIImage? {
        if let img = cached(urlString) { return img }
        lock.lock()
        if let t = tasks[urlString] { lock.unlock(); return await t.value }
        let task = Task<UIImage?, Never> { [weak self] in
            guard let url = URL(string: urlString) else { return nil }
            var req = URLRequest(url: url)
            req.timeoutInterval = 12
            guard let (data, _) = try? await URLSession.shared.data(for: req) else { return nil }
            let img = UIImage(data: data)
            if let img = img { self?.cache.setObject(img, forKey: urlString as NSString) }
            return img
        }
        tasks[urlString] = task
        lock.unlock()
        let img = await task.value
        lock.lock(); tasks.removeValue(forKey: urlString); lock.unlock()
        return img
    }
}

// MARK: - Map views（MapKit + 高德瓦片：原生缩放/拖动，底图与轨迹同一投影）

final class AmapTileOverlay: MKTileOverlay {
    init() {
        super.init(urlTemplate: "https://webrd01.is.autonavi.com/appmaptile?lang=zh_cn&size=1&scale=1&style=8&x={x}&y={y}&z={z}")
        canReplaceMapContent = true
        minimumZ = 3
        maximumZ = 18
        tileSize = CGSize(width: 256, height: 256)
    }

    override func url(forTilePath path: MKTileOverlayPath) -> URL {
        let n = ((abs(Int(path.x) + Int(path.y)) % 4) + 1)
        let s = "https://webrd0\(n).is.autonavi.com/appmaptile?lang=zh_cn&size=1&scale=1&style=8&x=\(path.x)&y=\(path.y)&z=\(path.z)"
        return URL(string: s) ?? URL(string: "https://webrd01.is.autonavi.com/")!
    }
}

final class TripPointAnnotation: NSObject, MKAnnotation {
    @objc dynamic var coordinate: CLLocationCoordinate2D
    @objc dynamic var title: String?
    var kind: String = "start"

    init(coordinate: CLLocationCoordinate2D, title: String, kind: String) {
        self.coordinate = coordinate
        self.title = title
        self.kind = kind
    }
}

final class TripMapController: ObservableObject {
    weak var mapView: MKMapView?

    /// 初始区域：按轨迹点包围盒留 45% 边距，与安卓瓦片地图视野接近
    static func region(for points: [TripPoint]) -> MKCoordinateRegion {
        let lats = points.map { $0.lat }
        let lngs = points.map { $0.lng }
        let minLat = lats.min() ?? 0, maxLat = lats.max() ?? 0
        let minLng = lngs.min() ?? 0, maxLng = lngs.max() ?? 0
        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLng + maxLng) / 2)
        let latDelta = min(max((maxLat - minLat) * 1.45, 0.004), 60)
        let lngDelta = min(max((maxLng - minLng) * 1.45, 0.004), 120)
        return MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lngDelta))
    }

    func zoom(by factor: Double) {
        guard let mv = mapView else { return }
        var region = mv.region
        region.span.latitudeDelta = min(60, max(0.0005, region.span.latitudeDelta * factor))
        region.span.longitudeDelta = min(120, max(0.0005, region.span.longitudeDelta * factor))
        mv.setRegion(region, animated: true)
    }
}

struct AmapTripMapRepresentable: UIViewRepresentable {
    let trip: TripItem
    @ObservedObject var controller: TripMapController

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MKMapView {
        let mv = MKMapView(frame: .zero)
        mv.delegate = context.coordinator
        mv.isRotateEnabled = false
        mv.isPitchEnabled = false
        mv.showsCompass = false
        mv.showsScale = false
        mv.showsUserLocation = false
        mv.overrideUserInterfaceStyle = .light
        mv.pointOfInterestFilter = .excludingAll
        let tile = AmapTileOverlay()
        mv.addOverlay(tile)
        controller.mapView = mv
        context.coordinator.update(mapView: mv, trip: trip)
        return mv
    }

    func updateUIView(_ uiView: MKMapView, context: Context) {
        controller.mapView = uiView
        context.coordinator.update(mapView: uiView, trip: trip)
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        private var renderedKey = ""
        private var regionKey = "" // 仅原始轨迹点集变化时重置视野；吸附结果到达只重绘线，不动用户的平移/缩放

        func update(mapView: MKMapView, trip: TripItem) {
            let pts = trip.points
            let snapped = trip.snappedPoints
            // 与安卓 1.1.20（TripTileMap）一致：优先画吸附后的贴路路线；无吸附结果时回退原始折线
            let linePts = snapped.count >= 2 ? snapped : pts
            let first = pts.first
            let last = pts.last
            let mid = pts.count > 2 ? pts[pts.count / 2] : first
            let sFirst = snapped.first
            let sLast = snapped.last
            // 渲染键包含吸附结果：异步吸附完成后 updateUIView 会带新 trip 进来，触发重绘
            let key = "\(trip.id)-\(pts.count)-\(first?.lat ?? 0)-\(first?.lng ?? 0)-\(last?.lat ?? 0)-\(last?.lng ?? 0)-\(mid?.lat ?? 0)-\(snapped.count)-\(sFirst?.lat ?? 0)-\(sFirst?.lng ?? 0)-\(sLast?.lat ?? 0)-\(sLast?.lng ?? 0)"
            if key == renderedKey { return }
            renderedKey = key
            mapView.removeOverlays(mapView.overlays.filter { !($0 is AmapTileOverlay) })
            mapView.removeAnnotations(mapView.annotations.filter { !($0 is MKUserLocation) })
            guard pts.count >= 2, let f = first, let l = last else {
                if let p = pts.first {
                    mapView.setRegion(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: p.lat, longitude: p.lng), latitudinalMeters: 1200, longitudinalMeters: 1200), animated: false)
                }
                return
            }
            let coords = linePts.map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lng) }
            let under = MKPolyline(coordinates: coords, count: coords.count)
            under.title = "route-under"
            let line = MKPolyline(coordinates: coords, count: coords.count)
            line.title = "route"
            mapView.addOverlay(under, level: .aboveLabels)
            mapView.addOverlay(line, level: .aboveLabels)
            // 起终点标记不变：仍取原始轨迹点的首末点（与安卓 1.1.20 一致，吸附只改折线不改标记）
            let anns: [MKAnnotation] = [
                TripPointAnnotation(coordinate: CLLocationCoordinate2D(latitude: f.lat, longitude: f.lng), title: "起", kind: "start"),
                TripPointAnnotation(coordinate: CLLocationCoordinate2D(latitude: l.lat, longitude: l.lng), title: "终", kind: "end")
            ]
            mapView.addAnnotations(anns)
            // 视野跟随原始轨迹点包围盒：点集不变（仅吸附结果到达）时不重置区域
            let pointKey = "\(trip.id)-\(pts.count)-\(f.lat)-\(f.lng)-\(l.lat)-\(l.lng)-\(mid?.lat ?? 0)"
            if pointKey != regionKey {
                regionKey = pointKey
                let region = TripMapController.region(for: pts)
                mapView.setRegion(region, animated: false)
                // 首次创建时地图可能还没完成布局，下一帧再按实际尺寸适配一次
                DispatchQueue.main.async { [weak mapView] in
                    mapView?.setRegion(region, animated: false)
                }
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tile = overlay as? MKTileOverlay {
                return MKTileOverlayRenderer(tileOverlay: tile)
            }
            if let line = overlay as? MKPolyline {
                let r = MKPolylineRenderer(polyline: line)
                if line.title == "route-under" {
                    r.strokeColor = UIColor.white.withAlphaComponent(0.9)
                    r.lineWidth = 7
                } else {
                    r.strokeColor = UIColor(red: 0, green: 0.749, blue: 0.647, alpha: 1)
                    r.lineWidth = 4
                }
                r.lineCap = .round
                r.lineJoin = .round
                return r
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let a = annotation as? TripPointAnnotation else { return nil }
            let id = "tripPoint"
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: id) as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: a, reuseIdentifier: id)
            view.annotation = a
            view.glyphText = a.title
            view.markerTintColor = a.kind == "start"
                ? UIColor(red: 0.0, green: 0.502, blue: 0.353, alpha: 1.0)
                : UIColor(red: 0.647, green: 0.373, blue: 0.0, alpha: 1.0)
            view.displayPriority = .required
            view.titleVisibility = .hidden
            view.subtitleVisibility = .hidden
            return view
        }
    }
}

struct TripTileMapView: View {
    let trip: TripItem
    var allowFullscreen: Bool = true
    var onFullscreen: (() -> Void)? = nil
    var onClose: (() -> Void)? = nil
    @StateObject private var controller = TripMapController()

    var body: some View {
        ZStack {
            AmapTripMapRepresentable(trip: trip, controller: controller)
            VStack {
                HStack(spacing: 6) {
                    Spacer()
                    mapChip("－") { controller.zoom(by: 2.0) }
                    mapChip("＋") { controller.zoom(by: 0.5) }
                    if allowFullscreen, let onFs = onFullscreen { mapChip("全屏") { onFs() } }
                    if let onClose = onClose { mapChip("关闭") { onClose() } }
                }
                .padding(8)
                Spacer()
                HStack {
                    Text("双指缩放 · 拖动平移")
                        .font(.system(size: 9)).foregroundColor(AppColor.text2)
                        .padding(.horizontal, 6).padding(.vertical, 3)
                        .background(AppColor.card.opacity(0.8)).clipShape(RoundedRectangle(cornerRadius: 5))
                    Spacer()
                    Text("高德地图").font(.system(size: 8)).foregroundColor(Color(hex: 0x40566A).opacity(0.7))
                }
                .padding(6)
            }
            if trip.points.count < 2 && !trip.routeLoading {
                Text("该行程暂无轨迹点").font(.system(size: 12)).foregroundColor(AppColor.sub)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(AppColor.card.opacity(0.9)).clipShape(Capsule())
            }
            if trip.routeLoading {
                HStack(spacing: 6) {
                    ProgressView().scaleEffect(0.7)
                    Text("正在获取轨迹…").font(.system(size: 11)).foregroundColor(AppColor.text2)
                }
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(AppColor.card.opacity(0.92)).clipShape(Capsule())
            }
        }
    }

    private func mapChip(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 11, weight: .bold)).foregroundColor(AppColor.text2)
                .padding(.horizontal, 9).padding(.vertical, 6)
                .background(AppColor.card.opacity(0.92)).clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
}

struct TripMapView: View {
    let trip: TripItem
    @State private var showFull = false

    var body: some View {
        ZStack {
            TripTileMapView(trip: trip, allowFullscreen: true, onFullscreen: { showFull = true })
        }
        .aspectRatio(750.0 / 440.0, contentMode: .fit)
        .background(AppColor.mapBg)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .fullScreenCover(isPresented: $showFull) {
            ZStack {
                Color(hex: 0x0B1620).ignoresSafeArea()
                VStack(spacing: 8) {
                    HStack {
                        Text("行程轨迹 · \(trip.title)").font(.system(size: 15, weight: .heavy)).foregroundColor(.white)
                        Spacer()
                    }
                    .padding(.horizontal, 14).padding(.top, 8)
                    TripTileMapView(trip: trip, allowFullscreen: false, onClose: { showFull = false })
                        .aspectRatio(750.0 / 440.0, contentMode: .fit)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .padding(.horizontal, 10)
                    Spacer()
                }
            }
        }
    }
}

// MARK: - Trip list / detail UI

private func shortTripPlace(_ raw: String) -> String {
    var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if s.isEmpty { return "" }
    s = s.replacingOccurrences(of: #"[（(][^）)]*[）)]"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    s = s.replacingOccurrences(of: #"^[^省市]{2,8}(省|自治区)"#, with: "", options: .regularExpression)
    for _ in 0..<2 { s = s.replacingOccurrences(of: #"^[^市]{2,10}市"#, with: "", options: .regularExpression) }
    s = s.replacingOccurrences(of: #"^[^区县]{2,10}(区|县)"#, with: "", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    if s.isEmpty { s = raw }
    return s.count > 12 ? String(s.prefix(11)) + "…" : s
}

struct TripRowView: View {
    let item: TripItem
    var showDivider: Bool = true
    var onTap: (() -> Void)? = nil
    private var shortRoute: String {
        if !item.startAddress.isEmpty || !item.endAddress.isEmpty {
            let a = shortTripPlace(item.startAddress)
            let b = shortTripPlace(item.endAddress)
            return "\(a.isEmpty ? "起点" : a) → \(b.isEmpty ? "终点" : b)"
        }
        if item.startLat != nil, item.endLat != nil { return "起点 → 终点" }
        return ""
    }
    private var shortStats: String {
        item.subtitle.replacingOccurrences(of: #"\s*·\s*均速.*$"#, with: "", options: .regularExpression)
    }
    var body: some View {
        VStack(spacing: 0) {
            Button(action: { onTap?() }) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .center, spacing: 6) {
                        Text(item.title).font(.system(size: 12, weight: .heavy)).foregroundColor(AppColor.ink)
                        Spacer(minLength: 4)
                        if !item.meta.isEmpty {
                            Text(item.meta).font(.system(size: 10, weight: .bold)).foregroundColor(AppColor.text2)
                                .padding(.horizontal, 7).padding(.vertical, 3)
                                .background(AppColor.bg).clipShape(RoundedRectangle(cornerRadius: 8))
                                .lineLimit(1)
                        }
                        if onTap != nil {
                            Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundColor(AppColor.sub)
                        }
                    }
                    if !shortRoute.isEmpty {
                        Text(shortRoute).font(.system(size: 10.5, weight: .semibold)).foregroundColor(AppColor.text2)
                            .lineLimit(1)
                    }
                    Text(shortStats).font(.system(size: 10)).foregroundColor(AppColor.sub).lineLimit(1)
                }
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(onTap == nil)
            if showDivider { Divider().padding(.vertical, 0) }
        }
    }
}

struct TripsPreviewCard: View {
    @ObservedObject var store: TripStore
    var loggedIn: Bool
    var onOpenAll: () -> Void
    var onOpenTrip: (Int64) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(title: "行程记录")
            AppCard(padding: 14, radius: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 9) {
                        IconTile(systemName: "point.topleft.down.to.point.bottomright.curvepath.fill", tint: AppColor.blue, bg: AppColor.blueBg, size: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("最近行程").font(.system(size: 13, weight: .heavy)).foregroundColor(AppColor.ink)
                            Text(loggedIn ? (store.items.isEmpty ? "领克云端行程记录" : "领克云端行程 · 已读取 \(store.items.count) 条 · 点击看轨迹地图") : "登录后同步你的领克行程")
                                .font(.system(size: 10)).foregroundColor(AppColor.sub)
                        }
                        Spacer()
                        SoftButton(title: store.loading ? "读取中…" : "刷新", action: { Task { await store.reload(force: true) } }, bg: AppColor.bg, fg: AppColor.text2, height: 30, disabled: store.loading || !loggedIn)
                            .frame(width: 64)
                    }
                    Divider()
                    if !loggedIn {
                        Text("登录后查看每次行程的里程、时长、均速、油耗与起终点轨迹地图").font(.system(size: 11)).foregroundColor(AppColor.sub).padding(.vertical, 6)
                    } else if store.loading && store.items.isEmpty {
                        HStack(spacing: 7) { ProgressView().scaleEffect(0.7); Text("正在读取行程记录…").font(.system(size: 11)).foregroundColor(AppColor.sub) }
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8)
                    } else if let err = store.error, store.items.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(err).font(.system(size: 11)).foregroundColor(AppColor.orange)
                            SoftButton(title: "重试", action: { Task { await store.reload(force: true) } }, height: 32).frame(width: 80)
                        }
                    } else if store.items.isEmpty {
                        Text("暂无行程记录").font(.system(size: 11)).foregroundColor(AppColor.sub).padding(.vertical, 6)
                    } else {
                        let shown = Array(store.items.prefix(3))
                        ForEach(Array(shown.enumerated()), id: \.element.id) { idx, item in
                            TripRowView(item: item, showDivider: idx < shown.count - 1, onTap: { onOpenTrip(item.id) })
                        }
                        if store.items.count > shown.count {
                            SoftButton(title: "查看全部 \(store.items.count) 条行程", action: onOpenAll, height: 36)
                                .padding(.top, 2)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .task(id: loggedIn) {
            if loggedIn { await store.reload() }
        }
    }
}

struct TripDetailView: View {
    let tripId: Int64
    var onBack: (() -> Void)? = nil
    @ObservedObject var store: TripStore

    var body: some View {
        ScrollView {
            if let trip = store.items.first(where: { $0.id == tripId }) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        if let onBack = onBack {
                            SoftButton(title: "返回", action: onBack, bg: AppColor.bg, fg: AppColor.text2, height: 34).frame(width: 64)
                        }
                        Text("行程轨迹").font(.system(size: 19, weight: .heavy)).foregroundColor(AppColor.ink)
                        Spacer()
                        IconTile(systemName: "point.topleft.down.to.point.bottomright.curvepath.fill", tint: AppColor.blue, bg: AppColor.blueBg, size: 34)
                    }
                    Text(trip.title).font(.system(size: 15, weight: .heavy)).foregroundColor(AppColor.ink)
                    Text(trip.subtitle).font(.system(size: 11)).foregroundColor(AppColor.sub)
                    TripMapView(trip: trip)
                    if let err = trip.routeError, !err.isEmpty {
                        Text(err).font(.system(size: 10.5)).foregroundColor(AppColor.orange)
                    }
                    AppCard(padding: 12, radius: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .top, spacing: 8) {
                                Text("起").font(.system(size: 10, weight: .heavy)).foregroundColor(.white)
                                    .frame(width: 22, height: 22).background(AppColor.green).clipShape(Circle())
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("出发地").font(.system(size: 9.5)).foregroundColor(AppColor.sub)
                                    Text(trip.startAddress.isEmpty ? (trip.startLat.map { String(format: "%.6f, %.6f", $0, trip.startLng ?? 0) } ?? "地址解析中…") : trip.startAddress)
                                        .font(.system(size: 12, weight: .bold)).foregroundColor(AppColor.ink)
                                }
                                Spacer(minLength: 0)
                            }
                            HStack(alignment: .top, spacing: 8) {
                                Text("终").font(.system(size: 10, weight: .heavy)).foregroundColor(.white)
                                    .frame(width: 22, height: 22).background(AppColor.orange).clipShape(Circle())
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("目的地").font(.system(size: 9.5)).foregroundColor(AppColor.sub)
                                    Text(trip.endAddress.isEmpty ? (trip.endLat.map { String(format: "%.6f, %.6f", $0, trip.endLng ?? 0) } ?? "地址解析中…") : trip.endAddress)
                                        .font(.system(size: 12, weight: .bold)).foregroundColor(AppColor.ink)
                                }
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    AppCard(padding: 11, radius: 16) {
                        HStack(spacing: 0) {
                            tripStat("里程", trip.distanceKm > 0 ? (trip.distanceKm == trip.distanceKm.rounded() ? String(format: "%.0f km", trip.distanceKm) : String(format: "%.1f km", trip.distanceKm)) : "—")
                            tripStat("时长", trip.durationMin <= 0 ? "—" : (trip.durationMin >= 60 ? "\(trip.durationMin / 60)小时\(trip.durationMin % 60)分" : "\(trip.durationMin) 分钟"))
                            tripStat("平均速度", trip.avgSpeed.map { "\(Int($0.rounded())) km/h" } ?? "—")
                            tripStat("油耗", trip.fuelL.map { String(format: "%.1f L", $0) } ?? "—")
                        }
                    }
                    HStack(spacing: 10) {
                        SoftButton(title: "关闭", action: { onBack?() }, bg: AppColor.bg, fg: AppColor.text2, height: 46)
                            .opacity(onBack == nil ? 0.35 : 1)
                            .disabled(onBack == nil)
                        PrimaryButton(title: trip.routeLoading ? "获取中…" : "重新获取轨迹", action: { Task { await store.loadRoute(trip.id) } }, disabled: trip.routeLoading)
                    }
                }
                .padding(16)
            } else {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("行程不存在或已刷新").font(.system(size: 12)).foregroundColor(AppColor.sub)
                    if let onBack = onBack { SoftButton(title: "返回", action: onBack, height: 40).frame(width: 100) }
                }.padding(30)
            }
        }
        .background(AppColor.bg.ignoresSafeArea())
        .task(id: tripId) { await store.loadRoute(tripId) }
    }

    private func tripStat(_ label: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 13, weight: .heavy)).foregroundColor(AppColor.ink).lineLimit(1).minimumScaleFactor(0.7)
            Text(label).font(.system(size: 9.5)).foregroundColor(AppColor.sub)
        }
        .frame(maxWidth: .infinity)
    }
}

struct TripsSheet: View {
    @ObservedObject var store: TripStore
    @State private var selectedId: Int64? = nil
    var body: some View {
        ZStack {
            AppColor.bg.ignoresSafeArea()
            if let id = selectedId {
                TripDetailView(tripId: id, onBack: { selectedId = nil }, store: store)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("行程记录").font(.system(size: 19, weight: .heavy)).foregroundColor(AppColor.ink)
                            Spacer()
                            if !store.items.isEmpty { PillText(text: "\(store.items.count) 条", color: AppColor.brand, bg: AppColor.brandSoft) }
                            Button("关闭") { dismissSheet() }.font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.brand)
                        }
                        Text("数据来自领克官方云端行程接口，点击任意行程查看起终点地址与轨迹地图").font(.system(size: 11)).foregroundColor(AppColor.sub)
                        AppCard(padding: 4, radius: 16) {
                            VStack(spacing: 0) {
                                if store.loading && store.items.isEmpty {
                                    HStack(spacing: 7) { ProgressView().scaleEffect(0.7); Text("正在读取行程记录…").font(.system(size: 12)).foregroundColor(AppColor.sub) }.padding(14)
                                } else if let err = store.error, store.items.isEmpty {
                                    Text(err).font(.system(size: 12)).foregroundColor(AppColor.orange).padding(14)
                                } else if store.items.isEmpty {
                                    Text("暂无行程记录").font(.system(size: 12)).foregroundColor(AppColor.sub).padding(14)
                                } else {
                                    ForEach(Array(store.items.enumerated()), id: \.element.id) { idx, item in
                                        VStack(spacing: 0) {
                                            TripRowView(item: item, showDivider: false, onTap: { selectedId = item.id })
                                                .padding(.horizontal, 10)
                                            if idx < store.items.count - 1 { Divider().padding(.horizontal, 10) }
                                        }
                                    }
                                }
                            }
                        }
                        HStack(spacing: 10) {
                            SoftButton(title: "关闭", action: { dismissSheet() }, bg: AppColor.bg, fg: AppColor.text2, height: 46)
                            PrimaryButton(title: store.loading ? "刷新中…" : "刷新", action: { Task { await store.reload(force: true) } }, disabled: store.loading)
                        }
                    }
                    .padding(16)
                }
            }
        }
    }
    @Environment(\.dismiss) private var dismiss
    private func dismissSheet() { dismiss() }
}
