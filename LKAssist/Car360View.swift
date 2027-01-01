import SwiftUI
import UIKit

final class Car360ImageCache {
    static let shared = Car360ImageCache()
    private let cache = NSCache<NSString, UIImage>()
    private var tasks: [String: Task<UIImage?, Never>] = [:]
    private let lock = NSLock()
    private var prefetchedKeys = Set<String>()

    init() {
        cache.countLimit = 128
        cache.totalCostLimit = 96 * 1024 * 1024
    }

    func cached(_ key: String) -> UIImage? { cache.object(forKey: key as NSString) }

    func load(_ urlString: String) async -> UIImage? {
        if let img = cached(urlString) { return img }
        lock.lock()
        if let t = tasks[urlString] { lock.unlock(); return await t.value }
        let task = Task.detached(priority: .userInitiated) { [weak self] () -> UIImage? in
            guard let url = URL(string: urlString) else { return nil }
            var req = URLRequest(url: url)
            req.timeoutInterval = 15
            guard let (data, _) = try? await URLSession.shared.data(for: req) else { return nil }
            // v4 官方透明帧在采集时已隐藏车底阴影并透明背景直出，直接使用；旧白底图才做抠白底
            let img = UIImage(data: data).map { urlString.contains("/car360_v4/") ? $0 : clearNearWhiteBackground($0) }
            if let img = img {
                let cost = Int(img.size.width * img.size.height * img.scale * img.scale * 4)
                self?.cache.setObject(img, forKey: urlString as NSString, cost: cost)
            }
            return img
        }
        tasks[urlString] = task
        lock.unlock()
        let img = await task.value
        lock.lock(); tasks.removeValue(forKey: urlString); lock.unlock()
        return img
    }

    /// 后台预热整组 360 帧：下载 + 抠白底 + 缓存到内存，拖动时直接命中内存不再等待网络。
    func prefetchFrames(baseKey: String, preferOld: Bool, count: Int) {
        guard count > 0, !baseKey.isEmpty else { return }
        let token = "\(baseKey)|\(preferOld)|\(count)"
        lock.lock()
        if prefetchedKeys.contains(token) { lock.unlock(); return }
        prefetchedKeys.insert(token)
        lock.unlock()
        let v4 = ["http://nas.sxtvip.top:5050/LKAssist/car360_v4/", "http://10.10.1.6:5050/LKAssist/car360_v4/"]
        let v3 = ["http://nas.sxtvip.top:5050/LKAssist/car360_v3/", "http://10.10.1.6:5050/LKAssist/car360_v3/"]
        let old = ["http://nas.sxtvip.top:5050/LKAssist/car360/", "http://10.10.1.6:5050/LKAssist/car360/"]
        let bases = preferOld ? (old + v3) : (v4 + v3 + old)
        Task.detached(priority: .utility) { [weak self] in
            guard let self = self else { return }
            let indices = Array(0..<count)
            var start = 0
            while start < indices.count {
                let end = min(start + 4, indices.count)
                await withTaskGroup(of: Void.self) { group in
                    for idx in indices[start..<end] {
                        let name = String(format: "%02d.webp", idx)
                        group.addTask {
                            for base in bases {
                                let suffix = base.contains("car360_v3/") ? "?v=2" : ""
                                if await self.load(base + baseKey + "/" + name + suffix) != nil { break }
                            }
                        }
                    }
                }
                start = end
            }
        }
    }
}

struct Car360View: View {
    let vehicle: VehicleInfo
    @State private var frameIndex = 0
    @State private var image: UIImage?
    @State private var loading = false
    @State private var dragAccum: CGFloat = 0
    @State private var lastDragValue: CGFloat = 0
    @State private var showPicker = false
    @AppStorage("car360_override") private var overrideKey = ""

    private var autoKey: String? { Vehicle360Data.key(for: vehicle) }
    private var chosen: String { overrideKey.isEmpty ? (autoKey ?? "") : overrideKey }
    private var preferOld: Bool { chosen.hasSuffix("@old") }
    private var baseKey: String { String(chosen.split(separator: "@").first ?? "") }
    private var keyExists: Bool { !baseKey.isEmpty && Vehicle360Data.sets[baseKey] != nil }
    private var frameCount: Int { Vehicle360Data.sets[baseKey] ?? 0 }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // 冰川仪表主题：深色车模展示卡；其他主题保持纯透明车模
                if AppTheme.isGlacier {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(LinearGradient(
                            colors: AppTheme.isDark ? [Color(hex: 0x0D2644), Color(hex: 0x071422)] : [Color(hex: 0x12365F), Color(hex: 0x0C1E35)],
                            startPoint: .topLeading, endPoint: .bottomTrailing))
                }
                if let img = image {
                    Image(uiImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: geo.size.width * 0.96, height: geo.size.height * 0.92)
                } else if !vehicle.photoUrl.isEmpty {
                    RemoteImage(urlString: vehicle.photoUrl)
                        .frame(width: geo.size.width * 0.88, height: geo.size.height * 0.78)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "car.fill").font(.system(size: 54, weight: .semibold)).foregroundColor(AppColor.brand.opacity(0.55))
                        Text(vehicle.model).font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.text2)
                    }
                }
                VStack {
                    HStack {
                        Spacer()
                        Button { showPicker = true } label: {
                            Text("换车模")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundColor(AppTheme.isGlacier ? Color.white.opacity(0.9) : AppColor.text2)
                                .padding(.horizontal, 9).padding(.vertical, 5)
                                .background(AppTheme.isGlacier ? Color.white.opacity(0.14) : AppColor.bg)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(PlainButtonStyle())
                        .padding(2)
                    }
                    Spacer()
                    Text(hintText)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(AppTheme.isGlacier ? Color.white.opacity(0.88) : AppColor.sub)
                        .padding(.horizontal, 9).padding(.vertical, 3)
                        .background(AppTheme.isGlacier ? Color.white.opacity(0.14) : AppColor.bg)
                        .clipShape(Capsule())
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { value in
                        guard frameCount > 0 else { return }
                        let dx = value.translation.width - lastDragValue
                        lastDragValue = value.translation.width
                        dragAccum += dx
                        let step: CGFloat = 8
                        if abs(dragAccum) >= step {
                            let delta = Int(dragAccum / step)
                            dragAccum -= CGFloat(delta) * step
                            var next = frameIndex + delta
                            next = ((next % frameCount) + frameCount) % frameCount
                            if next != frameIndex { frameIndex = next }
                        }
                    }
                    .onEnded { _ in
                        lastDragValue = 0
                        dragAccum = 0
                    }
            )
        }
        .frame(height: 198)
        .task(id: "prefetch-\(chosen)") {
            if !baseKey.isEmpty {
                Car360ImageCache.shared.prefetchFrames(baseKey: baseKey, preferOld: preferOld, count: frameCount)
            }
        }
        .task(id: "\(chosen)|\(vehicle.photoUrl)|\(frameIndex)") {
            if frameCount > 0 && frameIndex >= frameCount { frameIndex = 0 }
            await loadCurrentFrame()
        }
        .onChange(of: vehicle.vin) { _ in
            image = nil
            frameIndex = 0
        }
        .sheet(isPresented: $showPicker) {
            Vehicle360PickerSheet(vin: vehicle.vin, current: chosen, onSelect: { picked in
                overrideKey = picked
                image = nil
                frameIndex = 0
                showPicker = false
            }, onClear: {
                overrideKey = ""
                image = nil
                frameIndex = 0
                showPicker = false
            })
        }
    }

    private var hintText: String {
        if !overrideKey.isEmpty && (!keyExists || (image == nil && !vehicle.photoUrl.isEmpty)) { return "该车型/颜色素材暂缺 · 已回退实车图" }
        if !overrideKey.isEmpty {
            return "手动车模：\(Vehicle360Catalog.seriesLabel(Vehicle360Catalog.seriesOf(baseKey))) · \(Vehicle360Catalog.colorLabel(Vehicle360Catalog.colorOf(baseKey)))" + (preferOld ? " · 经典外观" : "")
        }
        return "拖动旋转 360°"
    }

    private func loadCurrentFrame() async {
        guard !baseKey.isEmpty, frameCount > 0 else {
            image = nil
            if !vehicle.photoUrl.isEmpty, let first = await Car360ImageCache.shared.load(vehicle.photoUrl) { image = first }
            return
        }
        let idx = ((frameIndex % frameCount) + frameCount) % frameCount
        let name = String(format: "%02d.webp", idx)
        let v4 = [
            "http://nas.sxtvip.top:5050/LKAssist/car360_v4/",
            "http://10.10.1.6:5050/LKAssist/car360_v4/"
        ]
        let v3 = [
            "http://nas.sxtvip.top:5050/LKAssist/car360_v3/",
            "http://10.10.1.6:5050/LKAssist/car360_v3/"
        ]
        let old = [
            "http://nas.sxtvip.top:5050/LKAssist/car360/",
            "http://10.10.1.6:5050/LKAssist/car360/"
        ]
        let bases = preferOld ? (old + v3) : (v4 + v3 + old)
        // 已预热过的帧直接同步取出，拖动跟手不卡顿
        for base in bases {
            let suffix = base.contains("car360_v3/") ? "?v=2" : ""
            if let img = Car360ImageCache.shared.cached(base + baseKey + "/" + name + suffix) {
                image = img
                return
            }
        }
        for base in bases {
            let suffix = base.contains("car360_v3/") ? "?v=2" : ""
            if let img = await Car360ImageCache.shared.load(base + baseKey + "/" + name + suffix) {
                image = img
                return
            }
        }
        image = nil
        if !vehicle.photoUrl.isEmpty, let img = await Car360ImageCache.shared.load(vehicle.photoUrl) { image = img }
    }
}

struct RemoteImage: View {
    let urlString: String
    @State private var image: UIImage?
    var body: some View {
        Group {
            if let img = image {
                Image(uiImage: img).resizable().aspectRatio(contentMode: .fit)
            } else {
                Color.clear
            }
        }
        .task(id: urlString) {
            if let cached = Car360ImageCache.shared.cached(urlString) { image = cached; return }
            image = await Car360ImageCache.shared.load(urlString)
        }
    }
}


/// 把官方 3D 车图四周的白色背景抠成透明，方便叠加在渐变展示背景上。
private func clearNearWhiteBackground(_ image: UIImage) -> UIImage {
    guard let cg = image.cgImage else { return image }
    let w = cg.width, h = cg.height
    if w <= 0 || h <= 0 { return image }
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                              space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
    guard let raw = ctx.data else { return image }
    let p = raw.bindMemory(to: UInt8.self, capacity: w * h * 4)
    func isBg(_ idx: Int) -> Bool {
        let o = idx * 4
        let r = Int(p[o]), g = Int(p[o + 1]), b = Int(p[o + 2])
        let mn = min(r, g, b), mx = max(r, g, b)
        return mn >= 240 && mx - mn <= 14
    }
    var queue = [Int]()
    queue.reserveCapacity(w * h)
    func seed(_ idx: Int) {
        let o = idx * 4
        if p[o + 3] != 0 && isBg(idx) {
            p[o] = 0; p[o + 1] = 0; p[o + 2] = 0; p[o + 3] = 0
            queue.append(idx)
        }
    }
    for x in 0..<w { seed(x); seed((h - 1) * w + x) }
    if h > 2 { for y in 1..<(h - 1) { seed(y * w); seed(y * w + w - 1) } }
    var head = 0
    while head < queue.count {
        let idx = queue[head]; head += 1
        let x = idx % w, y = idx / w
        if x > 0 { seed(idx - 1) }
        if x < w - 1 { seed(idx + 1) }
        if y > 0 { seed(idx - w) }
        if y < h - 1 { seed(idx + w) }
    }
    guard let out = ctx.makeImage() else { return image }
    return UIImage(cgImage: out, scale: image.scale, orientation: image.imageOrientation)
}


struct Vehicle360Catalog {
    static let series: [(String, String)] = [
        ("01", "领克 01 / PHEV"), ("02hatch", "领克 02 Hatchback"), ("03", "领克 03 / PHEV"), ("05", "领克 05 / PHEV"),
        ("06", "领克 06 / EM-P"), ("07", "领克 07 EM-P"), ("07GT", "领克 07 GT"), ("08", "领克 08 EM-P"),
        ("09", "领克 09 / EM-P"), ("10", "领克 10 / Z10"), ("20", "领克 20 / Z20"), ("900", "领克 900"), ("900L", "领克 900L")
    ]
    static let colorsForSeries: [String: [String]] = [
        "01": ["black", "white", "grey", "blue", "green", "red", "silver", "gold"],
        "02hatch": ["orange", "black", "white", "grey", "blue", "red", "silver"],
        "03": ["black", "white", "grey", "blue", "purple", "red", "silver", "green"],
        "05": ["black", "white", "grey", "silver", "red", "blue", "gold"],
        "06": ["beige", "white", "grey", "blue", "green", "pink", "purple", "black"],
        "07": ["black", "white", "grey", "blue", "purple", "silver", "green"],
        "07GT": ["black", "white", "grey", "blue", "silver"],
        "08": ["black", "white", "grey", "silver", "gold", "green", "blue"],
        "09": ["black", "white", "grey", "silver", "blue", "green", "purple"],
        "10": ["black", "white", "grey", "blue", "gold", "purple", "beige", "silver"],
        "20": ["black", "white", "grey", "silver", "blue", "gold", "beige", "pink", "purple", "red"],
        "900": ["black", "white", "grey", "silver", "blue"],
        "900L": ["black", "gold", "red", "white", "silver", "blue"]
    ]
    static let oldSets: Set<String> = [
        "01/black", "01/blue", "01/green", "01/grey", "01/red", "01/white",
        "03/black", "03/grey", "03/purple", "03/red", "03/silver", "03/white",
        "06/blue", "06/green", "06/grey", "06/pink", "06/white",
        "07/black", "07/blue", "07/grey", "07/purple", "07/silver", "07/white",
        "07GT/black", "07GT/blue", "07GT/grey", "07GT/silver", "07GT/white",
        "08/black", "08/gold", "08/green", "08/grey", "08/silver", "08/white",
        "09/black", "09/blue", "09/green", "09/purple", "09/silver", "09/white",
        "10/beige", "10/black", "10/blue", "10/gold", "10/purple", "10/white",
        "20/beige", "20/gold", "20/purple", "20/red", "20/silver",
        "900/black", "900/blue", "900/grey", "900/silver", "900/white",
        "900L/black", "900L/gold", "900L/red", "900L/white"
    ]
    static let colorLabels: [String: String] = [
        "black": "黑色", "white": "白色", "grey": "灰色", "silver": "银色", "blue": "蓝色",
        "green": "绿色", "red": "红色", "orange": "橙色", "gold": "金色", "beige": "米色",
        "pink": "粉色", "purple": "紫色"
    ]
    static func colorLabel(_ k: String) -> String { colorLabels[k] ?? k }
    static func seriesLabel(_ k: String) -> String { series.first(where: { $0.0 == k })?.1 ?? k }
    static func seriesOf(_ k: String) -> String { String(k.split(separator: "/").first ?? "") }
    static func colorOf(_ k: String) -> String {
        let base = k.split(separator: "@").first.map(String.init) ?? k
        let parts = base.split(separator: "/")
        return parts.count > 1 ? String(parts[1]) : ""
    }
    static func isOld(_ k: String) -> Bool { k.hasSuffix("@old") }
    static func yearFromVin(_ vin: String) -> Int? {
        let chars = Array(vin.uppercased())
        if chars.count < 11 { return nil }
        let table: [Character: Int] = ["A": 2010, "B": 2011, "C": 2012, "D": 2013, "E": 2014, "F": 2015, "G": 2016, "H": 2017, "J": 2018, "K": 2019, "L": 2020, "M": 2021, "N": 2022, "P": 2023, "R": 2024, "S": 2025, "T": 2026]
        return table[chars[9]]
    }
}

struct Vehicle360PickerSheet: View {
    @Environment(\.presentationMode) var presentationMode
    let vin: String
    let current: String
    let onSelect: (String) -> Void
    let onClear: () -> Void
    @State private var series = "01"
    @State private var classic = false

    private var vinYear: Int? { Vehicle360Catalog.yearFromVin(vin) }

    var body: some View {
        ZStack {
            AppColor.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("更换 3D 车模 / 颜色 / 外观版本").font(.system(size: 20, weight: .heavy)).foregroundColor(AppColor.ink)
                            Text((vinYear.map { "VIN 识别年款约 \($0) 年。" } ?? "") + "同型号不同年款外观可能不同，可切换新版/经典外观；部分组合官方暂无 3D 素材，选择后会回退实车图")
                                .font(.system(size: 11)).foregroundColor(AppColor.sub)
                        }
                        Spacer()
                        Button { presentationMode.wrappedValue.dismiss() } label: {
                            Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.ink)
                                .frame(width: 34, height: 34).background(AppColor.card).clipShape(Circle())
                                .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
                        }
                    }
                    .padding(.top, 14)
                    Text("车型").font(.system(size: 11)).foregroundColor(AppColor.sub)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                        ForEach(Array(Vehicle360Catalog.series.enumerated()), id: \.offset) { _, item in
                            let active = series == item.0
                            Button { series = item.0 } label: {
                                Text(item.1.replacingOccurrences(of: "领克 ", with: ""))
                                    .font(.system(size: 10.5, weight: active ? .heavy : .semibold))
                                    .foregroundColor(active ? AppColor.brand : AppColor.text2)
                                    .lineLimit(1).minimumScaleFactor(0.7)
                                    .frame(maxWidth: .infinity).frame(height: 34)
                                    .background(active ? AppColor.brandSoft : AppColor.bg)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(active ? AppColor.brand : AppColor.border, lineWidth: 1))
                            }.buttonStyle(PlainButtonStyle())
                        }
                    }
                    Text("外观版本").font(.system(size: 11)).foregroundColor(AppColor.sub)
                    HStack(spacing: 8) {
                        ForEach([false, true], id: \.self) { old in
                            let active = classic == old
                            Button { classic = old } label: {
                                Text(old ? "经典外观（旧款）" : "新版外观（官方 3D）").font(.system(size: 10.5, weight: active ? .heavy : .semibold))
                                    .foregroundColor(active ? AppColor.brand : AppColor.text2)
                                    .frame(maxWidth: .infinity).frame(height: 36)
                                    .background(active ? AppColor.brandSoft : AppColor.bg)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(active ? AppColor.brand : AppColor.border, lineWidth: 1))
                            }.buttonStyle(PlainButtonStyle())
                        }
                    }
                    Text("颜色" + (classic ? "（旧版缺少的颜色会自动尝试新版）" : "")).font(.system(size: 11)).foregroundColor(AppColor.sub)
                    let colors = Vehicle360Catalog.colorsForSeries[series] ?? ["black"]
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                        ForEach(colors, id: \.self) { c in
                            let baseKey = "\(series)/\(c)"
                            let fullKey = classic ? baseKey + "@old" : baseKey
                            let active = current == fullKey
                            let exists = Vehicle360Data.sets[baseKey] != nil || (classic && Vehicle360Catalog.oldSets.contains(baseKey))
                            let oldHas = Vehicle360Catalog.oldSets.contains(baseKey)
                            Button { onSelect(fullKey) } label: {
                                Text(Vehicle360Catalog.colorLabel(c) + (Vehicle360Data.sets[baseKey] == nil ? " · 缺" : (classic && !oldHas ? " · 新版" : "")))
                                    .font(.system(size: 10, weight: active ? .heavy : .semibold))
                                    .foregroundColor(active ? AppColor.brand : (exists ? AppColor.text2 : AppColor.sub))
                                    .frame(maxWidth: .infinity).frame(height: 34)
                                    .background(active ? AppColor.brandSoft : AppColor.bg)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(active ? AppColor.brand : AppColor.border, lineWidth: 1))
                            }.buttonStyle(PlainButtonStyle())
                        }
                    }
                    HStack(spacing: 8) {
                        SoftButton(title: "恢复自动识别", action: onClear, bg: AppColor.bg, fg: AppColor.text2, height: 42)
                        SoftButton(title: "关闭", action: { presentationMode.wrappedValue.dismiss() }, bg: AppColor.brandSoft, fg: AppColor.brand, height: 42)
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 24)
            }
        }
        .onAppear {
            let s = Vehicle360Catalog.seriesOf(current)
            if Vehicle360Catalog.colorsForSeries[s] != nil { series = s }
            classic = Vehicle360Catalog.isOld(current)
        }
    }
}
