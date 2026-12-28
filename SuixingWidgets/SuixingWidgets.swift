import WidgetKit
import SwiftUI

private enum WColor {
    static let ink = Color(hex: 0xF3FBFF)
    static let sub = Color(hex: 0xA8C0D0)
    static let muted = Color(hex: 0x7590A2)
    static let accent = Color(hex: 0x7FC9F0)
    static let green = Color(hex: 0x72E6CA)
    static let amber = Color(hex: 0xF5BD66)
    static let red = Color(hex: 0xFF8A80)
}

private extension Color {
    init(hex: UInt) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}

private struct WidgetBG: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x102131), Color(hex: 0x132B3E), Color(hex: 0x0B1926)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [Color(hex: 0x3FA2DB).opacity(0.24), .clear],
                           center: .topLeading, startRadius: 0, endRadius: 180)
            RadialGradient(colors: [Color(hex: 0x236692).opacity(0.28), .clear],
                           center: .bottomTrailing, startRadius: 0, endRadius: 180)
        }
    }
}

private extension View {
    @ViewBuilder
    func suixingWidgetBackground() -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            self.containerBackground(for: .widget) { WidgetBG() }
        } else {
            self.background(WidgetBG())
        }
    }
}

private extension WidgetSnapshot {
    static var demo: WidgetSnapshot {
        var s = WidgetSnapshot()
        s.loggedIn = true
        s.model = "领克 01"
        s.plate = "苏LB831X"
        s.lockText = "车辆已锁车停放"
        s.rangeKm = 690
        s.fuelText = "51.2 L"
        s.fuelPct = 95
        s.updatedText = "12-28 22:00"
        s.maintHasData = true
        s.maintKmText = "7,335"
        s.maintUnit = "km"
        s.maintDateText = "预计 2027-12-18 到期 · 还可行驶约 355 天"
        s.maintProgress = 0.266
        s.maintRemainPct = 73
        s.maintLast = "来源：领克云端车况 · 官方保养计划"
        s.maintProgressText = "本周期已行驶 2,665 / 10,000 km"
        s.maintRemainText = "剩余 73%"
        s.fuelCount = 2
        s.fuelAvg = 8.3
        s.fuelCost = 0.68
        s.fuelTotalKm = 542
        s.fuelTotalLiters = 85
        s.fuelTotalAmount = 686
        s.fuelTrend = [WidgetTrendPoint(label: "11月", value: 8.4), WidgetTrendPoint(label: "12月", value: 8.3)]
        s.fuelSub = "加满法计算 · 最近 2 次加满记录"
        s.fuelLatest = "最近加油 12-20 · 45 L · ¥366"
        s.parkAddress = "镇江市京口区 · 武将路"
        s.parkDuration = "8小时26分"
        s.parkSub = "车辆已锁车 · 停放中"
        s.parkBattery = "12.6 V"
        return s
    }
}

struct SuixingEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct SuixingProvider: TimelineProvider {
    func placeholder(in context: Context) -> SuixingEntry {
        SuixingEntry(date: Date(), snapshot: .demo)
    }

    func getSnapshot(in context: Context, completion: @escaping (SuixingEntry) -> Void) {
        let snap = context.isPreview ? WidgetSnapshot.demo : WidgetSharedStore.load()
        completion(SuixingEntry(date: Date(), snapshot: snap))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SuixingEntry>) -> Void) {
        let snap = WidgetSharedStore.load()
        let entry = SuixingEntry(date: Date(), snapshot: snap)
        let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

// MARK: - 共用小部件

private struct WHeader: View {
    let title: String
    let sub: String
    let time: String
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .top) {
                Text(title).font(.system(size: 15, weight: .heavy)).foregroundColor(WColor.ink)
                Spacer(minLength: 4)
                Text(time).font(.system(size: 9, weight: .semibold)).foregroundColor(WColor.muted).lineLimit(1)
            }
            Text(sub).font(.system(size: 9.5, weight: .semibold)).foregroundColor(WColor.sub).lineLimit(1)
        }
    }
}

private struct FuelBar: View {
    let pct: Int?
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.14))
                Capsule().fill(fuelColor).frame(width: geo.size.width * CGFloat(min(max(pct ?? 0, 0), 100)) / 100.0)
            }
        }
        .frame(height: 5)
    }
    private var fuelColor: Color {
        guard let p = pct else { return WColor.accent }
        if p > 50 { return WColor.green }
        if p >= 20 { return WColor.amber }
        return WColor.red
    }
}

// MARK: - 1 车况续航

struct VehicleWidgetView: View {
    @Environment(\.widgetFamily) var family
    let snap: WidgetSnapshot

    var body: some View {
        Group {
            if family == .systemSmall { small } else { medium }
        }
        .padding(14)
        .suixingWidgetBackground()
        .widgetURL(URL(string: "suixing://vehicle"))
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            WHeader(title: "我的爱车", sub: snap.loggedIn ? snap.lockText : "未登录 · 点击登录", time: snap.updatedText)
            Spacer(minLength: 8)
            Text("续航里程").font(.system(size: 9)).foregroundColor(WColor.sub)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(snap.rangeKm >= 0 ? "\(snap.rangeKm)" : "--")
                    .font(.system(size: 30, weight: .heavy)).foregroundColor(WColor.ink)
                Text("km").font(.system(size: 10, weight: .bold)).foregroundColor(Color(hex: 0xD7E9F4))
            }
            Spacer(minLength: 6)
            FuelBar(pct: snap.fuelPct)
            Text("\(snap.fuelText) · \(snap.fuelPct.map { "\($0)%" } ?? "--%")")
                .font(.system(size: 9, weight: .bold)).foregroundColor(Color(hex: 0xB3C8D6)).padding(.top, 5)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 8) {
            WHeader(title: "我的爱车", sub: snap.loggedIn ? (snap.lockText + (snap.plate.isEmpty ? "" : " · \(snap.plate)")) : "未登录 · 点击登录", time: snap.updatedText)
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("续航里程").font(.system(size: 9.5)).foregroundColor(WColor.sub)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(snap.rangeKm >= 0 ? "\(snap.rangeKm)" : "--")
                            .font(.system(size: 32, weight: .heavy)).foregroundColor(WColor.ink)
                        Text("km").font(.system(size: 11, weight: .bold)).foregroundColor(Color(hex: 0xD7E9F4))
                    }
                    FuelBar(pct: snap.fuelPct).frame(width: 110)
                    Text("\(snap.fuelText) · \(snap.fuelPct.map { "\($0)%" } ?? "--%")")
                        .font(.system(size: 9.5, weight: .bold)).foregroundColor(Color(hex: 0xB3C8D6))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 5) {
                    Image(systemName: snap.lockText.contains("解锁") ? "lock.open.fill" : "lock.fill")
                        .font(.system(size: 22, weight: .semibold)).foregroundColor(WColor.accent)
                    Text(snap.plate.isEmpty ? "我的爱车" : snap.plate)
                        .font(.system(size: 11, weight: .heavy)).foregroundColor(WColor.ink)
                }
            }
            Spacer(minLength: 2)
            HStack(spacing: 6) {
                controlLink("解锁", "lock.open.fill", "suixing://control/toggle_lock")
                controlLink("启动", "power", "suixing://control/start")
                controlLink("鸣笛", "speaker.wave.2.fill", "suixing://control/horn")
                controlLink("闪灯", "lightbulb.fill", "suixing://control/light")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func controlLink(_ title: String, _ icon: String, _ url: String) -> some View {
        Link(destination: URL(string: url)!) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 10, weight: .bold))
                Text(title).font(.system(size: 9.5, weight: .heavy))
            }
            .foregroundColor(title == "启动" ? Color(hex: 0xB9EDFF) : Color(hex: 0xC4DCE9))
            .frame(maxWidth: .infinity).frame(height: 28)
            .background(title == "启动" ? Color(hex: 0x4FB8EB).opacity(0.24) : Color.white.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.white.opacity(0.10), lineWidth: 1))
        }
    }
}

struct VehicleWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "VehicleWidget", provider: SuixingProvider()) { entry in
            VehicleWidgetView(snap: entry.snapshot)
        }
        .configurationDisplayName("车况续航")
        .description("显示续航、油量、停车状态，点击可进入 App 使用车控")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - 2 下次保养

struct MaintenanceWidgetView: View {
    @Environment(\.widgetFamily) var family
    let snap: WidgetSnapshot

    var body: some View {
        Group {
            if family == .systemSmall { small } else { medium }
        }
        .padding(14)
        .suixingWidgetBackground()
        .widgetURL(URL(string: "suixing://service"))
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            WHeader(title: "下次保养", sub: "机油机滤 · 10,000 km / 365 天", time: snap.updatedText)
            Spacer(minLength: 8)
            Text("距下次保养").font(.system(size: 9)).foregroundColor(WColor.sub)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(snap.maintHasData ? snap.maintKmText : "--")
                    .font(.system(size: 27, weight: .heavy)).foregroundColor(WColor.ink)
                Text(snap.maintHasData ? snap.maintUnit : "km").font(.system(size: 10, weight: .bold)).foregroundColor(WColor.amber)
            }
            Text(snap.maintDateText).font(.system(size: 8.5, weight: .semibold)).foregroundColor(Color(hex: 0xB9CEDB))
                .lineLimit(1).minimumScaleFactor(0.75).padding(.top, 3)
            Spacer(minLength: 6)
            ProgressView(value: snap.maintHasData ? snap.maintProgress : 0)
                .progressViewStyle(LinearProgressViewStyle(tint: WColor.amber))
            Text(snap.maintHasData ? "剩余 \(snap.maintRemainPct)%" : snap.maintRemainText)
                .font(.system(size: 8.5, weight: .heavy)).foregroundColor(WColor.ink).padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var medium: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                WHeader(title: "下次保养", sub: "更换发动机机油和机滤 · 周期 10,000 km / 365 天", time: snap.updatedText)
                Text("距下次保养").font(.system(size: 9.5)).foregroundColor(WColor.sub)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(snap.maintHasData ? snap.maintKmText : "--")
                        .font(.system(size: 32, weight: .heavy)).foregroundColor(WColor.ink)
                    Text(snap.maintHasData ? snap.maintUnit : "km").font(.system(size: 11, weight: .bold)).foregroundColor(WColor.amber)
                }
                Text(snap.maintHasData ? snap.maintDateText : "完善保养信息")
                    .font(.system(size: 9.5, weight: .semibold)).foregroundColor(Color(hex: 0xB9CEDB))
                    .lineLimit(2).minimumScaleFactor(0.8)
                ProgressView(value: snap.maintHasData ? snap.maintProgress : 0)
                    .progressViewStyle(LinearProgressViewStyle(tint: WColor.amber))
                HStack {
                    Text(snap.maintHasData ? snap.maintProgressText : "本周期进度 --")
                        .font(.system(size: 8.5, weight: .semibold)).foregroundColor(Color(hex: 0x9DB6C6)).lineLimit(1)
                    Spacer(minLength: 2)
                    Text(snap.maintHasData ? "剩余 \(snap.maintRemainPct)%" : "剩余 --%")
                        .font(.system(size: 8.5, weight: .heavy)).foregroundColor(WColor.ink)
                }
            }
            Spacer(minLength: 0)
            ZStack {
                Circle().stroke(Color.white.opacity(0.12), lineWidth: 9)
                Circle().trim(from: 0, to: max(0.001, CGFloat(snap.maintRemainPct) / 100.0))
                    .stroke(snap.maintHasData ? WColor.amber : WColor.muted, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 2) {
                    Image(systemName: "wrench.and.screwdriver.fill").font(.system(size: 15, weight: .bold)).foregroundColor(WColor.amber)
                    Text(snap.maintHasData ? "\(snap.maintRemainPct)%" : "--%")
                        .font(.system(size: 18, weight: .heavy)).foregroundColor(WColor.ink)
                    Text("保养周期剩余").font(.system(size: 7.5)).foregroundColor(WColor.sub)
                }
            }
            .frame(width: 92, height: 92)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct MaintenanceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MaintenanceWidget", provider: SuixingProvider()) { entry in
            MaintenanceWidgetView(snap: entry.snapshot)
        }
        .configurationDisplayName("下次保养")
        .description("显示距下次保养的公里数、预计日期与周期进度")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - 3 实际油耗

struct FuelLogWidgetView: View {
    @Environment(\.widgetFamily) var family
    let snap: WidgetSnapshot

    var body: some View {
        Group {
            if family == .systemSmall { small } else { medium }
        }
        .padding(14)
        .suixingWidgetBackground()
        .widgetURL(URL(string: "suixing://fuel"))
    }

    private var avgText: String {
        guard let avg = snap.fuelAvg else { return "--" }
        return String(format: "%.1f", avg)
    }

    private var costText: String {
        guard let c = snap.fuelCost else { return "¥--" }
        return String(format: "¥%.2f", c)
    }

    private func barHeight(_ value: Double, maxV: Double, maxHeight: CGFloat) -> CGFloat {
        CGFloat(max(0.08, min(1.0, value / max(maxV, 1.0)))) * maxHeight
    }

    private var small: some View {
        let maxV = max((snap.fuelTrend.map { $0.value }.max() ?? 1) * 1.2, 1)
        return VStack(alignment: .leading, spacing: 0) {
            WHeader(title: "实际油耗", sub: snap.fuelSub, time: snap.updatedText)
            Spacer(minLength: 6)
            Text("百公里油耗").font(.system(size: 9)).foregroundColor(WColor.sub)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(avgText).font(.system(size: 28, weight: .heavy)).foregroundColor(WColor.ink)
                Text("L/100km").font(.system(size: 9, weight: .bold)).foregroundColor(WColor.green)
            }
            Text("每公里油费 \(costText)").font(.system(size: 9, weight: .bold)).foregroundColor(Color(hex: 0xC2D7E5)).padding(.top, 2)
            Spacer(minLength: 4)
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(Array(snap.fuelTrend.enumerated()), id: \.offset) { _, item in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(LinearGradient(colors: [WColor.green, Color(hex: 0x1D9E86)], startPoint: .top, endPoint: .bottom))
                        .frame(width: 11, height: barHeight(item.value, maxV: maxV, maxHeight: 28))
                }
                Spacer()
                Text("累计 \(Int(snap.fuelTotalKm)) km").font(.system(size: 8.5, weight: .bold)).foregroundColor(WColor.sub)
            }
            .frame(height: 30, alignment: .bottom)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var medium: some View {
        let maxV = max((snap.fuelTrend.map { $0.value }.max() ?? 1) * 1.2, 1)
        return VStack(alignment: .leading, spacing: 8) {
            WHeader(title: "实际油耗", sub: snap.fuelSub, time: snap.updatedText)
            HStack(alignment: .bottom, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("百公里油耗").font(.system(size: 9.5)).foregroundColor(WColor.sub)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(avgText).font(.system(size: 32, weight: .heavy)).foregroundColor(WColor.ink)
                        Text("L/100km").font(.system(size: 10, weight: .bold)).foregroundColor(WColor.green)
                    }
                    Text("每公里油费 \(costText)").font(.system(size: 10, weight: .bold)).foregroundColor(Color(hex: 0xC2D7E5))
                    HStack(spacing: 14) {
                        stat("累计里程", "\(Int(snap.fuelTotalKm)) km")
                        stat("累计油量", "\(String(format: "%.0f", snap.fuelTotalLiters)) L")
                        stat("累计油费", "¥\(String(format: "%.0f", snap.fuelTotalAmount))")
                    }
                }
                Spacer(minLength: 0)
                if snap.fuelTrend.isEmpty {
                    Text(snap.fuelCount == 0 ? "暂无油耗记录\n去记一笔" : "再加满一次\n即可计算实际油耗")
                        .font(.system(size: 9.5, weight: .semibold)).foregroundColor(WColor.sub)
                        .multilineTextAlignment(.center).frame(width: 92, alignment: .center)
                } else {
                    HStack(alignment: .bottom, spacing: 7) {
                        ForEach(Array(snap.fuelTrend.enumerated()), id: \.offset) { _, item in
                            VStack(spacing: 3) {
                                Text(String(format: "%.1f", item.value))
                                    .font(.system(size: 8, weight: .bold)).foregroundColor(Color(hex: 0xC7DDE9))
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(LinearGradient(colors: [WColor.green, Color(hex: 0x1D9E86)], startPoint: .top, endPoint: .bottom))
                                    .frame(width: 12, height: barHeight(item.value, maxV: maxV, maxHeight: 46))
                                Text(item.label).font(.system(size: 7.5, weight: .semibold)).foregroundColor(WColor.sub)
                            }
                        }
                    }
                    .frame(width: 104, height: 84, alignment: .bottom)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.system(size: 8)).foregroundColor(WColor.sub)
            Text(value).font(.system(size: 10, weight: .heavy)).foregroundColor(Color(hex: 0xEDFAFF))
        }
    }
}

struct FuelLogWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FuelLogWidget", provider: SuixingProvider()) { entry in
            FuelLogWidgetView(snap: entry.snapshot)
        }
        .configurationDisplayName("实际油耗")
        .description("显示本机实际百公里油耗、每公里油费与近期趋势")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - 4 停车位置

struct ParkingWidgetView: View {
    @Environment(\.widgetFamily) var family
    let snap: WidgetSnapshot

    private var mapURL: URL? {
        if let lat = snap.latitude, let lng = snap.longitude {
            return URL(string: "http://maps.apple.com/?daddr=\(lat),\(lng)&dirflg=d")
        }
        return URL(string: "suixing://vehicle")
    }

    var body: some View {
        Group {
            if family == .systemSmall { small } else { medium }
        }
        .padding(14)
        .suixingWidgetBackground()
        .widgetURL(URL(string: "suixing://vehicle"))
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            WHeader(title: "停车位置", sub: snap.parkAddress.isEmpty ? "车辆位置已上报" : snap.parkAddress, time: snap.updatedText)
            Spacer(minLength: 8)
            Text("停车时长").font(.system(size: 9)).foregroundColor(WColor.sub)
            Text(snap.parkDuration).font(.system(size: 23, weight: .heavy)).foregroundColor(WColor.ink).lineLimit(1).minimumScaleFactor(0.7)
            Text(snap.parkSub).font(.system(size: 8.5, weight: .semibold)).foregroundColor(Color(hex: 0x93ADBD)).padding(.top, 2)
            Spacer(minLength: 6)
            HStack(spacing: 6) {
                cell("续航", snap.rangeKm >= 0 ? "\(snap.rangeKm) km" : "-- km")
                cell("油量", snap.fuelPct.map { "\($0)%" } ?? "--%")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var medium: some View {
        VStack(alignment: .leading, spacing: 8) {
            WHeader(title: "停车位置", sub: snap.parkAddress.isEmpty ? "车辆位置已上报" : snap.parkAddress, time: snap.updatedText)
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("停车时长").font(.system(size: 9.5)).foregroundColor(WColor.sub)
                    Text(snap.parkDuration).font(.system(size: 26, weight: .heavy)).foregroundColor(WColor.ink).lineLimit(1).minimumScaleFactor(0.75)
                    Text(snap.parkSub).font(.system(size: 9, weight: .semibold)).foregroundColor(Color(hex: 0x93ADBD))
                    HStack(spacing: 16) {
                        stat("续航", snap.rangeKm >= 0 ? "\(snap.rangeKm) km" : "-- km")
                        stat("油量", "\(snap.fuelText) · \(snap.fuelPct.map { "\($0)%" } ?? "--%")")
                        stat("电瓶", snap.parkBattery)
                    }
                    .padding(.top, 3)
                }
                Spacer(minLength: 0)
            }
            Spacer(minLength: 2)
            Link(destination: mapURL ?? URL(string: "suixing://vehicle")!) {
                HStack(spacing: 5) {
                    Image(systemName: "location.fill").font(.system(size: 11, weight: .bold))
                    Text("导航到车辆").font(.system(size: 10, weight: .heavy))
                }
                .foregroundColor(WColor.accent).padding(.horizontal, 12).frame(height: 30)
                .background(WColor.accent.opacity(0.16)).clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(WColor.accent.opacity(0.35), lineWidth: 1))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func cell(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.system(size: 8)).foregroundColor(WColor.sub)
            Text(value).font(.system(size: 10, weight: .heavy)).foregroundColor(Color(hex: 0xEAF8FF))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(6)
        .background(Color.white.opacity(0.06)).clipShape(RoundedRectangle(cornerRadius: 9))
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.system(size: 8)).foregroundColor(WColor.sub)
            Text(value).font(.system(size: 10.5, weight: .heavy)).foregroundColor(Color(hex: 0xEAF8FF))
        }
    }
}

struct ParkingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ParkingWidget", provider: SuixingProvider()) { entry in
            ParkingWidgetView(snap: entry.snapshot)
        }
        .configurationDisplayName("停车位置")
        .description("显示车辆位置、停车时长与导航到车辆")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct SuixingWidgetsBundle: WidgetBundle {
    var body: some Widget {
        VehicleWidget()
        MaintenanceWidget()
        FuelLogWidget()
        ParkingWidget()
    }
}
