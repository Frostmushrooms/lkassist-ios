import SwiftUI

// MARK: - 「全部控制」入口胶囊（主卡内右对齐，对齐安卓 1.1.25 效果图方案 C）

enum ComfortEntryStyle {
    case classic   // 雪境 / 冰川：品牌浅底 + 品牌色
    case ink       // 墨夜：深色面板底 + 墨夜蓝
    case sky       // 晴空：浅白半透底 + 晴空蓝
}

struct ComfortEntryButton: View {
    let style: ComfortEntryStyle
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "square.grid.2x2").font(.system(size: 13, weight: .semibold))
                Text("全部控制 · 车窗 / 空调").font(.system(size: 11, weight: .heavy))
            }
            .foregroundColor(fg)
            .padding(.horizontal, 13).padding(.vertical, 8)
            .background(bg)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(border, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
    }

    private var fg: Color {
        switch style {
        case .classic: return AppColor.brand
        case .ink: return InkC.blue
        case .sky: return SkyC.blue
        }
    }

    private var bg: Color {
        switch style {
        case .classic: return AppColor.brandSoft
        case .ink: return InkC.panel
        case .sky: return Color(hex: 0xE9F2FB, alpha: 0.5)
        }
    }

    private var border: Color {
        switch style {
        case .classic: return AppColor.brand.opacity(0.14)
        case .ink: return InkC.line
        case .sky: return Color(hex: 0xFFFFFF, alpha: 0.4)
        }
    }
}

// MARK: - 面板顶部圆角形状（iOS 15 兼容，等价 Android topStart/topEnd 26dp）

struct ComfortTopRounded: Shape {
    var radius: CGFloat
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let r = min(radius, rect.height / 2, rect.width / 2)
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - 「全部控制」半屏面板（效果图方案 C）：车窗（RWS）+ 空调（RCE）云端远程指令
// 雪境/冰川、墨夜、晴空三套壳共用；配色走 AppColor 主题令牌（晴空下回落为浅色中性配色，与安卓一致）。
// 交互约定：车窗指令直接下发；开启空调需二次确认（温度取自面板当前选择）；
// 指令失败原样透出云端回执（面板内橙色横幅），温度选择保留可直接重试。

struct AllControlsSheet: View {
    @EnvironmentObject var model: AppModel
    let onDismiss: () -> Void

    @State private var pendingConfirm: RemoteComfort? = nil

    private var extras: VehicleExtras { model.extras }
    private var guest: Bool { !model.loggedIn }
    private var busy: RemoteComfort? { model.comfortPending }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                Color(hex: 0x081C2E, alpha: 0.46)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onDismiss)
                panel
                    .frame(width: geo.size.width, height: geo.size.height * 0.92)
                if let c = pendingConfirm {
                    ComfortConfirmSheet(
                        comfort: c,
                        loading: busy != nil,
                        onConfirm: {
                            pendingConfirm = nil
                            model.executeComfort(c)
                        },
                        onDismiss: {
                            if busy == nil { pendingConfirm = nil }
                        }
                    )
                }
            }
        }
        .ignoresSafeArea()
    }

    // ---------- 状态汇总 ----------

    private var winPill: (text: String, color: Color, bg: Color) {
        let wins = [extras.winPosDriver, extras.winPosPassenger, extras.winPosDriverRear, extras.winPosPassengerRear]
        let known = wins.compactMap { $0 }
        if known.isEmpty { return ("暂无数据", AppColor.sub, AppColor.slateBg) }
        if known.contains(where: { $0 > 0 }) { return ("有车窗未关", AppColor.orange, AppColor.orangeBg) }
        return ("全部关闭", AppColor.greenInk, AppColor.greenBg)
    }

    private var acPill: (text: String, color: Color, bg: Color) {
        switch extras.acOn {
        case true: return ("运行中", AppColor.greenInk, AppColor.greenBg)
        case false: return ("未开启", AppColor.slate, AppColor.slateBg)
        case nil: return ("暂无数据", AppColor.sub, AppColor.slateBg)
        }
    }

    private var modeText: String {
        let t = min(max(model.comfortTemp, 17), 32)
        if t <= 20 { return "制冷" }
        if t >= 28 { return "制热" }
        return "自动"
    }

    private var tempSub: String {
        var parts: [String] = []
        if let c = extras.cabinTemp { parts.append("座舱 \(c)") }
        if let o = extras.outTemp { parts.append("车外 \(o)") }
        return parts.isEmpty ? "等待车辆上报座舱温度" : parts.joined(separator: " · ")
    }

    private func runComfort(_ c: RemoteComfort) {
        if guest { model.showLogin = true; return }
        if busy != nil { return }
        if c.isConfirmRequired { pendingConfirm = c } else { model.executeComfort(c) }
    }

    // ---------- 面板主体 ----------

    private var panel: some View {
        VStack(spacing: 0) {
            Capsule().fill(AppColor.track).frame(width: 38, height: 4).padding(.top, 9)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    Spacer().frame(height: 13)
                    HStack {
                        Text("全部控制").font(.system(size: 17, weight: .heavy)).foregroundColor(AppColor.ink)
                        Spacer()
                        Button(action: onDismiss) {
                            Text("✕").font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.text2)
                                .frame(width: 30, height: 30)
                                .background(AppColor.slateBg).clipShape(Circle())
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                    Spacer().frame(height: 13)
                    windowCard
                    Spacer().frame(height: 10)
                    acCard
                    Spacer().frame(height: 10)
                    if let err = model.comfortError {
                        errorBanner(err)
                        Spacer().frame(height: 10)
                    }
                    Text("指令经云端下发到车辆，是否支持以云端判定为准；不支持或失败时会原样提示原因，温度选择会保留，可直接重试。")
                        .font(.system(size: 10)).foregroundColor(AppColor.hint).lineSpacing(4)
                        .padding(.horizontal, 4).padding(.vertical, 4)
                    Spacer().frame(height: 24)
                }
                .padding(.horizontal, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(AppColor.bg)
        .clipShape(ComfortTopRounded(radius: 26))
    }

    private func errorBanner(_ error: String) -> some View {
        HStack(alignment: .center, spacing: 7) {
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 13)).foregroundColor(AppColor.orange)
            Text("上一次指令失败：\(error)")
                .font(.system(size: 10)).foregroundColor(AppColor.orange).lineSpacing(3)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(AppColor.orangeBg)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(AppColor.orange.opacity(0.25), lineWidth: 1))
    }

    // ---------- 车窗卡片 ----------

    private var windowCard: some View {
        AppCard(padding: 13, radius: 20) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: "car.fill").font(.system(size: 14, weight: .semibold)).foregroundColor(AppColor.brand)
                    Text("车窗").font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.ink)
                    PillText(text: winPill.text, color: winPill.color, bg: winPill.bg)
                }
                Spacer().frame(height: 11)
                HStack(spacing: 6) {
                    WinCell(name: "前左", pos: extras.winPosDriver)
                    WinCell(name: "前右", pos: extras.winPosPassenger)
                    WinCell(name: "后左", pos: extras.winPosDriverRear)
                    WinCell(name: "后右", pos: extras.winPosPassengerRear)
                    SunroofCell(sunroof: extras.sunroof)
                }
                Spacer().frame(height: 11)
                HStack(spacing: 7) {
                    ComfortBtn(label: "全部打开", kind: .windowOpen) { runComfort(RemoteComfort(.windowOpen)) }
                    ComfortBtn(label: "一键透气", kind: .windowVent) { runComfort(RemoteComfort(.windowVent)) }
                    ComfortBtn(label: "全部关闭", kind: .windowClose, primary: true) { runComfort(RemoteComfort(.windowClose)) }
                }
            }
        }
    }

    // ---------- 空调卡片 ----------

    private var acCard: some View {
        AppCard(padding: 13, radius: 20) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: "fan.fill").font(.system(size: 14, weight: .semibold)).foregroundColor(AppColor.brand)
                    Text("空调").font(.system(size: 12.5, weight: .heavy)).foregroundColor(AppColor.ink)
                    PillText(text: acPill.text, color: acPill.color, bg: acPill.bg)
                }
                Spacer().frame(height: 11)
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(extras.acOn == true ? AppColor.brand : AppColor.track)
                            .frame(width: 44, height: 44)
                            .overlay(Circle().stroke(extras.acOn == true ? Color.clear : AppColor.border, lineWidth: 1))
                        Image(systemName: "fan.fill").font(.system(size: 19, weight: .semibold))
                            .foregroundColor(extras.acOn == true ? .white : AppColor.sub)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(extras.acOn == true ? "空调运行中" : (extras.acOn == false ? "空调已关闭" : "空调状态未知"))
                            .font(.system(size: 12.5, weight: .bold)).foregroundColor(AppColor.ink)
                        Text(tempSub).font(.system(size: 10)).foregroundColor(AppColor.sub)
                    }
                    Spacer(minLength: 0)
                }
                Spacer().frame(height: 10)
                HStack(alignment: .lastTextBaseline, spacing: 5) {
                    Text("\(min(max(model.comfortTemp, 17), 32))")
                        .font(.system(size: 34, weight: .heavy)).foregroundColor(AppColor.ink)
                    Text("℃ · " + (extras.acOn == true ? modeText : "目标温度"))
                        .font(.system(size: 12, weight: .bold)).foregroundColor(AppColor.sub)
                        .padding(.bottom, 4)
                }
                TempSlider(temp: $model.comfortTemp)
                    .frame(height: 28)
                    .padding(.top, 4)
                HStack {
                    Text("17℃ 制冷")
                    Spacer()
                    Text("24℃")
                    Spacer()
                    Text("32℃ 制热")
                }
                .font(.system(size: 9.5)).foregroundColor(AppColor.hint)
                Spacer().frame(height: 10)
                HStack(spacing: 6) {
                    TempPreset(title: "17℃", sub: "强劲制冷", value: 17)
                    TempPreset(title: "24℃", sub: "舒适", value: 24)
                    TempPreset(title: "30℃", sub: "制热", value: 30)
                }
                Spacer().frame(height: 12)
                acButtons
            }
        }
    }

    private var acButtons: some View {
        GeometryReader { geo in
            let spacing: CGFloat = 8
            let total = max(geo.size.width - spacing, 0)
            HStack(spacing: spacing) {
                // 关闭空调
                Button(action: { runComfort(RemoteComfort(.acOff)) }) {
                    Text("关闭空调").font(.system(size: 12, weight: .bold)).foregroundColor(AppColor.redInk)
                        .frame(maxWidth: .infinity).frame(height: 42)
                        .background(AppColor.redBg)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(PlainButtonStyle())
                .frame(width: total / 2.2)
                .opacity(guest || busy != nil ? 0.5 : 1)
                .disabled(guest || busy != nil)
                // 开启 / 应用（已开启时为远程改温）
                Button(action: { runComfort(RemoteComfort(.acOn, tempC: model.comfortTemp)) }) {
                    HStack(spacing: 6) {
                        if busy?.kind == .acOn {
                            ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white)).scaleEffect(0.7)
                        } else {
                            Image(systemName: "fan.fill").font(.system(size: 13, weight: .semibold))
                            Text(extras.acOn == true ? "应用 \(min(max(model.comfortTemp, 17), 32))℃" : "开启 \(min(max(model.comfortTemp, 17), 32))℃")
                                .font(.system(size: 12, weight: .heavy)).lineLimit(1).minimumScaleFactor(0.8)
                        }
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity).frame(height: 42)
                    .background(AppColor.brand)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(PlainButtonStyle())
                .frame(width: total * 1.2 / 2.2)
                .disabled(guest || busy != nil)
            }
        }
        .frame(height: 42)
    }
}

// MARK: - 单扇车窗状态格：开度 0–100，0 视为已关

struct WinCell: View {
    let name: String
    let pos: Int?

    var body: some View {
        // ViewBuilder 闭包内不能 if/else 赋值，先经局部闭包算出元组
        let (text, color): (String, Color) = {
            if let p = pos {
                return p <= 0 ? ("已关", AppColor.greenInk) : ("开 \(p)%", AppColor.orange)
            }
            return ("—", AppColor.sub)
        }()
        VStack(spacing: 3) {
            Text(name).font(.system(size: 9, weight: .bold)).foregroundColor(AppColor.sub)
            Text(text).font(.system(size: 9.5, weight: .heavy)).foregroundColor(color).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(AppColor.bg)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(AppColor.line, lineWidth: 1))
    }
}

struct SunroofCell: View {
    let sunroof: String?

    var body: some View {
        // ViewBuilder 闭包内不能 if/else 赋值，先经局部闭包算出元组
        let (text, color): (String, Color) = {
            if let s = sunroof {
                if s == "已关闭" { return ("已关", AppColor.greenInk) }
                if s == "已开启" { return ("开启", AppColor.orange) }
                return (s, AppColor.sub)
            }
            return ("—", AppColor.sub)
        }()
        VStack(spacing: 3) {
            Text("天窗").font(.system(size: 9, weight: .bold)).foregroundColor(AppColor.sub)
            Text(text).font(.system(size: 9.5, weight: .heavy)).foregroundColor(color).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(AppColor.bg)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(AppColor.line, lineWidth: 1))
    }
}

// MARK: - 面板内的车控按键：primary 用品牌色填充；有指令在飞时其余按键置灰、执行中的显示转圈

struct ComfortBtn: View {
    let label: String
    let kind: RemoteComfort.Kind
    var primary: Bool = false
    let action: () -> Void

    @EnvironmentObject var model: AppModel

    var body: some View {
        let isBusy = model.comfortPending?.kind == kind
        Button(action: action) {
            Group {
                if isBusy {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: primary ? .white : AppColor.brand))
                        .scaleEffect(0.75)
                } else {
                    Text(label).font(.system(size: 11.5, weight: .heavy))
                        .foregroundColor(primary ? .white : AppColor.text2)
                }
            }
            .frame(maxWidth: .infinity).frame(height: 38)
            .background(primary ? AppColor.brand : AppColor.bg)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(primary ? Color.clear : AppColor.border, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(model.comfortPending != nil)
        .opacity(model.comfortPending != nil && !isBusy ? 0.5 : 1)
        .frame(maxWidth: .infinity)
    }
}

struct TempPreset: View {
    let title: String
    let sub: String
    let value: Int

    @EnvironmentObject var model: AppModel

    var body: some View {
        let on = min(max(model.comfortTemp, 17), 32) == value
        Button(action: { model.comfortTemp = value }) {
            VStack(spacing: 1) {
                Text(title).font(.system(size: 11, weight: .heavy)).foregroundColor(on ? AppColor.brand : AppColor.ink)
                Text(sub).font(.system(size: 8.5)).foregroundColor(on ? AppColor.brand : AppColor.sub)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(on ? AppColor.brandSoft : AppColor.bg)
            .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(on ? AppColor.brand.opacity(0.35) : AppColor.line, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 温度滑杆（对齐效果图方案 C）：8pt 渐变轨道（冷蓝 → 暖橙）+ 白底品牌色描边圆钮；
// 支持点按与拖动，步进 1℃（17–32）。

struct TempSlider: View {
    @Binding var temp: Int

    var body: some View {
        GeometryReader { geo in
            let w = max(geo.size.width, 1)
            let frac = min(max(Double(temp - 17), 0), 15) / 15.0
            let knobX = CGFloat(frac) * w
            let cy = geo.size.height / 2
            ZStack {
                Capsule()
                    .fill(LinearGradient(
                        colors: [Color(hex: 0x5AA7FF), Color(hex: 0x9EDCFF), Color(hex: 0xFFC98A), Color(hex: 0xFF9D6B)],
                        startPoint: .leading, endPoint: .trailing))
                    .frame(height: 8)
                    .frame(maxWidth: .infinity)
                Circle()
                    .fill(Color(hex: 0x143C6E, alpha: 0.18))
                    .frame(width: 22, height: 22)
                    .position(x: knobX, y: cy + 1.5)
                Circle()
                    .fill(Color.white)
                    .frame(width: 22, height: 22)
                    .position(x: knobX, y: cy)
                Circle()
                    .stroke(AppColor.brand, lineWidth: 2.5)
                    .frame(width: 19.5, height: 19.5)
                    .position(x: knobX, y: cy)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { v in
                        let x = min(max(v.location.x, 0), w)
                        let t = Int((17.0 + (x / w) * 15.0).rounded())
                        temp = min(max(t, 17), 32)
                    }
            )
        }
    }
}

// MARK: - 开启空调二次确认（对齐安卓 ConfirmSheet：底部卡片 + 图标 + 取消/确认）

struct ComfortConfirmSheet: View {
    let comfort: RemoteComfort
    let loading: Bool
    let onConfirm: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(hex: 0x081C2E, alpha: 0.46)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { if !loading { onDismiss() } }
            VStack(spacing: 0) {
                Capsule().fill(Color(hex: 0xD6E0E6)).frame(width: 38, height: 4).padding(.top, 9)
                Spacer().frame(height: 16)
                IconTile(systemName: "fan.fill", tint: AppColor.brand, bg: AppColor.brandSoft, size: 50)
                    .padding(.leading, 20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer().frame(height: 12)
                Text(comfort.confirmTitle)
                    .font(.system(size: 20, weight: .heavy)).foregroundColor(AppColor.ink)
                    .padding(.horizontal, 20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer().frame(height: 7)
                Text(comfort.confirmText)
                    .font(.system(size: 12.5)).foregroundColor(AppColor.sub).lineSpacing(6)
                    .padding(.horizontal, 20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer().frame(height: 18)
                GeometryReader { geo in
                    let spacing: CGFloat = 10
                    let total = max(geo.size.width - spacing, 0)
                    HStack(spacing: spacing) {
                        Button(action: onDismiss) {
                            Text("取消").font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.text2)
                                .frame(maxWidth: .infinity).frame(height: 48)
                                .background(AppColor.bg)
                                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                        }
                        .buttonStyle(PlainButtonStyle())
                        .frame(width: total / 2.25)
                        .disabled(loading)
                        .opacity(loading ? 0.6 : 1)
                        Button(action: onConfirm) {
                            HStack(spacing: 8) {
                                if loading {
                                    ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white)).scaleEffect(0.8)
                                } else {
                                    Image(systemName: "fan.fill").font(.system(size: 14, weight: .semibold))
                                }
                                Text(loading ? "正在下发…" : comfort.title)
                                    .font(.system(size: 14, weight: .bold)).foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.8)
                            }
                            .frame(maxWidth: .infinity).frame(height: 48)
                            .background(LinearGradient(colors: [Color(hex: 0x4F9EFF), AppColor.brand], startPoint: .leading, endPoint: .trailing))
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .shadow(color: AppColor.brand.opacity(0.28), radius: 10, x: 0, y: 5)
                        }
                        .buttonStyle(PlainButtonStyle())
                        .frame(width: total * 1.25 / 2.25)
                        .disabled(loading)
                    }
                }
                .frame(height: 48)
                .padding(.horizontal, 20)
                Spacer().frame(height: 22)
            }
            .background(AppColor.card)
            .clipShape(ComfortTopRounded(radius: 26))
        }
    }
}