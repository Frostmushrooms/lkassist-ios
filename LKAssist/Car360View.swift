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

struct Car360View: View {
    let vehicle: VehicleInfo
    @State private var frameIndex = 4
    @State private var image: UIImage?
    @State private var loading = false
    @State private var dragAccum: CGFloat = 0
    @State private var lastDragValue: CGFloat = 0

    private var key: String? { Vehicle360Data.key(for: vehicle) }
    private var frameCount: Int { key.flatMap { Vehicle360Data.sets[$0] } ?? 0 }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let img = image {
                    Image(uiImage: img)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: geo.size.width, height: geo.size.height)
                } else if !vehicle.photoUrl.isEmpty {
                    RemoteImage(urlString: vehicle.photoUrl)
                        .frame(width: geo.size.width, height: geo.size.height)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "car.fill").font(.system(size: 54, weight: .semibold)).foregroundColor(AppColor.brand.opacity(0.55))
                        Text(vehicle.model).font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.text2)
                    }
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
        .frame(height: 210)
        .task(id: "\(key ?? "none")|\(vehicle.photoUrl)|\(frameIndex)") {
            if frameCount > 0 && frameIndex >= frameCount { frameIndex = 4 % max(frameCount, 1) }
            await loadCurrentFrame()
        }
        .onChange(of: vehicle.vin) { _ in
            image = nil
            frameIndex = frameCount > 0 ? 4 % max(frameCount, 1) : 4
        }
    }

    private func loadCurrentFrame() async {
        guard let key = key, frameCount > 0 else {
            if let first = await Car360ImageCache.shared.load(vehicle.photoUrl), !vehicle.photoUrl.isEmpty { image = first }
            return
        }
        let idx = ((frameIndex % frameCount) + frameCount) % frameCount
        let name = String(format: "%02d.webp", idx)
        // 与安卓一致：优先使用官网 3D 展厅采集的官方车图（720x440 WebP），旧版 car360 仅作兜底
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
