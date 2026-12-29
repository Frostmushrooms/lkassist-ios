import SwiftUI
import UIKit

final class Car360ImageCache {
    static let shared = Car360ImageCache()
    private let cache = NSCache<NSString, UIImage>()
    private var tasks: [String: Task<UIImage?, Never>] = [:]
    private let lock = NSLock()

    func cached(_ key: String) -> UIImage? { cache.object(forKey: key as NSString) }

    func load(_ urlString: String) async -> UIImage? {
        if let img = cached(urlString) { return img }
        lock.lock()
        if let t = tasks[urlString] { lock.unlock(); return await t.value }
        let task = Task<UIImage?, Never> { [weak self] in
            guard let url = URL(string: urlString) else { return nil }
            var req = URLRequest(url: url)
            req.timeoutInterval = 15
            guard let (data, _) = try? await URLSession.shared.data(for: req) else { return nil }
            let img = UIImage(data: data).map { clearNearWhiteBackground($0) }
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

struct Car360View: View {
    let vehicle: VehicleInfo
    @State private var frameIndex = 4
    @State private var image: UIImage?
    @State private var loading = false
    @State private var dragAccum: CGFloat = 0
    @State private var lastDragValue: CGFloat = 0
    @State private var showPicker = false
    @AppStorage("car360_override") private var overrideKey = ""

    private var autoKey: String? { Vehicle360Data.key(for: vehicle) }
    private var key: String? { overrideKey.isEmpty ? autoKey : overrideKey }
    private var keyExists: Bool {
        guard let k = key else { return false }
        return Vehicle360Data.sets[k] != nil
    }
    private var frameCount: Int { key.flatMap { Vehicle360Data.sets[$0] } ?? 0 }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // 棚拍风格展示背景：垂直渐变 + 中央光晕 + 地平线 + 车底阴影
                let dark = AppTheme.isDark
                LinearGradient(
                    colors: dark ? [Color(hex: 0x242424), Color(hex: 0x050505)] : [Color(hex: 0xF5FAFF), Color(hex: 0xD3E5F4)],
                    startPoint: .top, endPoint: .bottom
                )
                Circle()
                    .fill(RadialGradient(
                        colors: [dark ? Color(hex: 0x2C7FB8).opacity(0.34) : Color.white.opacity(0.95), .clear],
                        center: .center, startRadius: 0, endRadius: geo.size.width * 0.5
                    ))
                    .frame(width: geo.size.width * 1.05, height: geo.size.width * 1.05)
                    .position(x: geo.size.width * 0.5, y: geo.size.height * 0.42)
                Rectangle()
                    .fill(dark ? Color.white.opacity(0.08) : Color(hex: 0x0A70B0).opacity(0.12))
                    .frame(width: geo.size.width * 0.84, height: 1)
                    .position(x: geo.size.width * 0.5, y: geo.size.height * 0.69)
                Ellipse()
                    .fill(dark ? Color.black.opacity(0.55) : Color(hex: 0x1C3E57).opacity(0.17))
                    .frame(width: geo.size.width * 0.6, height: geo.size.height * 0.09)
                    .position(x: geo.size.width * 0.5, y: geo.size.height * 0.80)

                if let img = image {
                    Image(uiImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: geo.size.width * 0.94, height: geo.size.height * 0.92)
                } else if !vehicle.photoUrl.isEmpty {
                    RemoteImage(urlString: vehicle.photoUrl)
                        .frame(width: geo.size.width * 0.86, height: geo.size.height * 0.78)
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
                                .foregroundColor(dark ? Color(hex: 0xCFCFCF) : Color(hex: 0x44576A))
                                .padding(.horizontal, 9).padding(.vertical, 5)
                                .background(dark ? Color(hex: 0x141414).opacity(0.72) : Color.white.opacity(0.8))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(PlainButtonStyle())
                        .padding(8)
                    }
                    Spacer()
                    Text(hintText)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(dark ? Color(hex: 0xCFCFCF) : Color(hex: 0x44576A))
                        .padding(.horizontal, 9).padding(.vertical, 3)
                        .background(dark ? Color(hex: 0x141414).opacity(0.68) : Color.white.opacity(0.8))
                        .clipShape(Capsule())
                        .padding(.bottom, 6)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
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
        .frame(height: 210)
        .task(id: "\(key ?? "none")|\(vehicle.photoUrl)|\(frameIndex)") {
            if frameCount > 0 && frameIndex >= frameCount { frameIndex = 4 % max(frameCount, 1) }
            await loadCurrentFrame()
        }
        .onChange(of: vehicle.vin) { _ in
            image = nil
            frameIndex = frameCount > 0 ? 4 % max(frameCount, 1) : 4
        }
        .sheet(isPresented: $showPicker) {
            Vehicle360PickerSheet(current: key ?? "", onSelect: { picked in
                overrideKey = picked
                image = nil
                frameIndex = 0
                showPicker = false
            }, onClear: {
                overrideKey = ""
                image = nil
                frameIndex = 4
                showPicker = false
            })
        }
    }

    private var hintText: String {
        if !overrideKey.isEmpty && (!keyExists || image == nil) { return "该车型/颜色素材暂缺 · 已回退实车图" }
        if !overrideKey.isEmpty {
            return "手动车模：\(Vehicle360Catalog.seriesLabel(Vehicle360Catalog.seriesOf(overrideKey))) · \(Vehicle360Catalog.colorLabel(Vehicle360Catalog.colorOf(overrideKey)))"
        }
        return "拖动旋转 360°"
    }

    private func loadCurrentFrame() async {
        guard let key = key, frameCount > 0 else {
            image = nil
            if !vehicle.photoUrl.isEmpty, let first = await Car360ImageCache.shared.load(vehicle.photoUrl) { image = first }
            return
        }
        let idx = ((frameIndex % frameCount) + frameCount) % frameCount
        let name = String(format: "%02d.webp", idx)
        let bases = [
            "http://nas.sxtvip.top:5050/LKAssist/car360_v3/",
            "http://10.10.1.6:5050/LKAssist/car360_v3/",
            "http://nas.sxtvip.top:5050/LKAssist/car360/",
            "http://10.10.1.6:5050/LKAssist/car360/"
        ]
        for base in bases {
            let suffix = base.contains("car360_v3/") ? "?v=2" : ""
            if let img = await Car360ImageCache.shared.load(base + key + "/" + name + suffix) {
                image = img
                return
            }
        }
        image = nil
        if !vehicle.photoUrl.isEmpty, let img = await Car360ImageCache.shared.load(vehicle.photoUrl) { image = img }
    }
}

struct Vehicle360Catalog {
    static let series: [(String, String)] = [
        ("01", "领克 01"), ("02hatch", "领克 02 Hatchback"), ("03", "领克 03"), ("05", "领克 05"),
        ("06", "领克 06"), ("07", "领克 07"), ("07GT", "领克 07 GT"), ("08", "领克 08"),
        ("09", "领克 09"), ("10", "领克 10 / Z10"), ("20", "领克 20 / Z20"), ("900", "领克 900"), ("900L", "领克 900L")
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
    static let colorLabels: [String: String] = [
        "black": "黑色", "white": "白色", "grey": "灰色", "silver": "银色", "blue": "蓝色",
        "green": "绿色", "red": "红色", "orange": "橙色", "gold": "金色", "beige": "米色",
        "pink": "粉色", "purple": "紫色"
    ]
    static func colorLabel(_ k: String) -> String { colorLabels[k] ?? k }
    static func seriesLabel(_ k: String) -> String { series.first(where: { $0.0 == k })?.1 ?? k }
    static func seriesOf(_ k: String) -> String { String(k.split(separator: "/").first ?? "") }
    static func colorOf(_ k: String) -> String { k.split(separator: "/").count > 1 ? String(k.split(separator: "/")[1]) : "" }
}

struct Vehicle360PickerSheet: View {
    @Environment(\.presentationMode) var presentationMode
    let current: String
    let onSelect: (String) -> Void
    let onClear: () -> Void
    @State private var series = "01"

    var body: some View {
        ZStack {
            AppColor.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("更换 3D 车模 / 颜色").font(.system(size: 20, weight: .heavy)).foregroundColor(AppColor.ink)
                            Text("手动选择车型与颜色；部分冷门组合官方暂无 3D 素材，选择后会回退实车图").font(.system(size: 11)).foregroundColor(AppColor.sub)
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
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(Array(Vehicle360Catalog.series.enumerated()), id: \.offset) { _, item in
                                let active = series == item.0
                                Button { series = item.0 } label: {
                                    Text(item.1.replacingOccurrences(of: "领克 ", with: ""))
                                        .font(.system(size: 11.5, weight: active ? .heavy : .semibold))
                                        .foregroundColor(active ? AppColor.brand : AppColor.text2)
                                        .padding(.horizontal, 9).padding(.vertical, 7)
                                        .background(active ? AppColor.brandSoft : AppColor.bg)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(active ? AppColor.brand : AppColor.border, lineWidth: 1))
                                }.buttonStyle(PlainButtonStyle())
                            }
                        }
                    }
                    Text("颜色").font(.system(size: 11)).foregroundColor(AppColor.sub)
                    let colors = Vehicle360Catalog.colorsForSeries[series] ?? ["black"]
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                        ForEach(colors, id: \.self) { c in
                            let key = "\(series)/\(c)"
                            let active = current == key
                            let exists = Vehicle360Data.sets[key] != nil
                            Button { onSelect(key) } label: {
                                Text(Vehicle360Catalog.colorLabel(c) + (exists ? "" : " · 缺"))
                                    .font(.system(size: 10.5, weight: active ? .heavy : .semibold))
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
        }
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
