import Foundation

// MARK: - 行程路线吸附（贴路）——与安卓 1.1.20 AmapGeo.routeSnap 一致

/// 吸附结果内存缓存（按行程 tripId 去重）：同一行程重复打开、或点「重新获取轨迹」时不再重复请求高德驾车接口。
/// 说明：安卓 1.1.20 本身无此缓存（每次加载都会请求），iOS 按对齐要求增加内存去重，节省高德配额。
actor TripSnapCache {
    static let shared = TripSnapCache()
    private var map: [Int64: [TripPoint]] = [:]

    func get(_ tripId: Int64) -> [TripPoint]? { map[tripId] }

    func set(_ tripId: Int64, _ pts: [TripPoint]) {
        if map.count >= 40 { map.removeAll() } // 内存保护：条目过多时整体清空（与 TripGeoCache 同款做法）
        map[tripId] = pts
    }
}

enum TripSnap {
    /// 对轨迹点做道路吸附，返回吸附后的点序列（GCJ-02）；失败返回空数组，由调用方回退原始折线。
    /// - Parameter tripId: 仅用于内存缓存按行程去重；tripId <= 0 时不走缓存。
    /// 与安卓 1.1.20 loadTripRoute 一致：吸附失败不报错、静默回退原始折线。
    static func snap(tripId: Int64, points: [TripPoint]) async -> [TripPoint] {
        if tripId > 0, let cached = await TripSnapCache.shared.get(tripId), cached.count >= 2 {
            return cached
        }
        let snapped = await snapPoints(points)
        if tripId > 0, snapped.count >= 2 {
            await TripSnapCache.shared.set(tripId, snapped) // 只缓存成功结果；失败下次打开会重试
        }
        return snapped
    }

    /// 吸附主流程：清洗 → 分批 → 逐段请求高德驾车路线 → 拼接。与安卓 AmapGeo.routeSnap 一致。
    private static func snapPoints(_ points: [TripPoint]) async -> [TripPoint] {
        // 1) 清洗：去掉非有限坐标、合并连续重复点（与安卓一致）
        var seq: [TripPoint] = []
        for p in points {
            guard p.lat.isFinite, p.lng.isFinite else { continue }
            if let last = seq.last, last.lat == p.lat, last.lng == p.lng { continue }
            seq.append(p)
        }
        guard seq.count >= 2 else { return [] }
        // 2) 分批吸附：与安卓 i+16 步进一致——每段最多 17 个点（origin + ≤15 途经点 + destination）；
        //    下一段 origin 即上一段 destination，保证段间路线连续。119 点规模约 8 个请求。
        var out: [TripPoint] = []
        var i = 0
        while i < seq.count - 1 {
            let end = min(i + 16, seq.count - 1)
            let chunk = Array(seq[i...end])
            let waypoints = Array(chunk.dropFirst().dropLast())
            guard let snapped = await requestRoute(origin: chunk[0], dest: chunk[chunk.count - 1], waypoints: waypoints) else {
                return [] // 任一段失败整体回退原始折线，避免半截吸附线（与安卓一致）
            }
            out.append(contentsOf: snapped)
            i = end
        }
        return out
    }

    /// 单段驾车路线：高德 v3 direction/driving，origin + ≤15 途经点 + destination，拼接所有 steps 的 polyline。
    /// 请求参数与安卓 AmapGeo.requestRoute 完全一致：strategy=0&alternatives=0&output=json，坐标格式 "lng,lat"。
    private static func requestRoute(origin: TripPoint, dest: TripPoint, waypoints: [TripPoint]) async -> [TripPoint]? {
        // 高德 v3 驾车接口 waypoints 多途经点用 ";" 分隔（百分号编码 %3B，URL 解析器同样接受）；
        // 实测 "|" / %7C 会被服务端静默忽略，整段退化为 origin→destination 直线规划，
        // 绕行段（如绕湖）吸附会偏离真实轨迹。与安卓 1.1.27 修复一致。
        let wps = waypoints.map { String(format: "%.6f,%.6f", $0.lng, $0.lat) }.joined(separator: "%3B")
        var qs = "key=\(TripService.AMAP_KEY)"
            + "&origin=" + String(format: "%.6f,%.6f", origin.lng, origin.lat)
            + "&destination=" + String(format: "%.6f,%.6f", dest.lng, dest.lat)
        if !wps.isEmpty { qs += "&waypoints=\(wps)" }
        qs += "&strategy=0&alternatives=0&output=json"
        guard let url = URL(string: "https://restapi.amap.com/v3/direction/driving?\(qs)") else { return nil }
        var req = URLRequest(url: url)
        req.timeoutInterval = 8 // 对应安卓 readTimeout 8 秒（connectTimeout 6 秒）
        req.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        guard let (data, response) = try? await URLSession.shared.data(for: req) else { return nil }
        if let http = response as? HTTPURLResponse, http.statusCode != 200 { return nil }
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any], statusOK(obj) else { return nil }
        // route.paths[0].steps：把每一步的 polyline（"lng,lat;lng,lat;..."）依次拼接成吸附点序列
        guard let route = obj["route"] as? [String: Any],
              let paths = route["paths"] as? [[String: Any]],
              let steps = paths.first?["steps"] as? [[String: Any]] else { return nil }
        var pts: [TripPoint] = []
        for s in steps {
            guard let poly = s["polyline"] as? String, !poly.isEmpty else { continue }
            for pair in poly.split(separator: ";") {
                let xy = pair.split(separator: ",")
                guard xy.count == 2, let lng = Double(xy[0]), let lat = Double(xy[1]) else { continue }
                pts.append(TripPoint(lat: lat, lng: lng, timeMs: 0, speed: 0))
            }
        }
        return pts
    }

    /// status=="1" 为成功（高德 v3 可能返回字符串或数字，与安卓 optString("status") 语义一致）。
    private static func statusOK(_ obj: [String: Any]) -> Bool {
        if let s = obj["status"] as? String { return s == "1" }
        if let n = obj["status"] as? NSNumber { return n.stringValue == "1" }
        return false
    }
}
