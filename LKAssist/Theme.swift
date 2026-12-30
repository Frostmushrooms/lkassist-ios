import SwiftUI
import UIKit

enum AppTheme {
    static var isDark: Bool = false
    static var style: String = "snow"   // snow / ink / glacier
    static var isInk: Bool { style == "ink" }
    static var isGlacier: Bool { style == "glacier" }
}

enum AppColor {
    private static func pick(_ snowL: UInt, _ snowD: UInt, _ ink: UInt, _ glacierL: UInt, _ glacierD: UInt) -> Color {
        switch AppTheme.style {
        case "ink": return Color(hex: ink)
        case "glacier": return Color(hex: AppTheme.isDark ? glacierD : glacierL)
        default: return Color(hex: AppTheme.isDark ? snowD : snowL)
        }
    }
    static var bg: Color { pick(0xF4F7FB, 0x0B111B, 0x080B10, 0xEDF3FA, 0x08111D) }
    static var card: Color { pick(0xFFFFFF, 0x151C28, 0x161B23, 0xFFFFFF, 0x101B2B) }
    static var ink: Color { pick(0x0B1B2B, 0xFFFFFF, 0xF5F8FC, 0x0E2136, 0xF5FAFF) }
    static var text2: Color { pick(0x40566A, 0xDCE5F0, 0xCBD5E3, 0x3E556E, 0xDCE7F4) }
    static var sub: Color { pick(0x61748A, 0x9AA9BB, 0x9AA8BB, 0x5E738A, 0x9BB0C6) }
    static var hint: Color { pick(0x73869B, 0x7F90A4, 0x7F8EA3, 0x72869B, 0x8196AC) }
    static var line: Color { pick(0xE8EFF6, 0x242E3C, 0x232B36, 0xE4EDF7, 0x1E3046) }
    static var border: Color { pick(0xDFE9F3, 0x2E3948, 0x2D3745, 0xD8E5F2, 0x273C54) }
    static var green: Color { pick(0x0BAE8A, 0x34D399, 0x38DFA6, 0x0FA57D, 0x38DFA6) }
    static var greenInk: Color { pick(0x008A6C, 0x5EE6B0, 0x4BE3B1, 0x008A68, 0x4BE3B1) }
    static var greenBg: Color { pick(0xE8F9F2, 0x0E2E22, 0x12352B, 0xE8F9F2, 0x12352B) }
    static var red: Color { pick(0xD9534F, 0xFF6B6B, 0xFF7373, 0xD9534F, 0xFF7373) }
    static var redInk: Color { pick(0xB23A36, 0xFF8A8A, 0xFF9090, 0xB23A36, 0xFF9090) }
    static var redBg: Color { pick(0xFCEEEC, 0x3A1717, 0x3A1A1D, 0xFCEEEC, 0x3A1A1D) }
    static var orange: Color { pick(0xC97A12, 0xFFB25B, 0xFFB65C, 0xD88622, 0xFFB65C) }
    static var orangeBg: Color { pick(0xFFF3E3, 0x33240F, 0x3A2A14, 0xFFF1DF, 0x3A2A14) }
    static var blue: Color { pick(0x2E7CF6, 0x6DB7FF, 0x5AA7FF, 0x2F7CF3, 0x6DB7FF) }
    static var blueBg: Color { pick(0xEAF3FF, 0x10263D, 0x172A42, 0xEAF3FF, 0x14243A) }
    static var brand: Color { pick(0x2E7CF6, 0x6DB7FF, 0x5AA7FF, 0x2F7CF3, 0x6DB7FF) }
    static var brandSoft: Color { pick(0xE3F0FF, 0x152941, 0x1B2B3F, 0xE8F2FF, 0x142941) }
    static var track: Color { pick(0xE6EEF6, 0x232D3A, 0x242C37, 0xDCE8F4, 0x232D3A) }
    static var slate: Color { pick(0x5B6E82, 0xB8B8B8, 0x9FB0C2, 0x5A6E85, 0xA9BACD) }
    static var slateBg: Color { pick(0xEDF2F7, 0x1E1E1E, 0x1B222C, 0xEEF3F9, 0x1A2430) }
    static var mapBg: Color { pick(0xEAF2F8, 0x101010, 0x0F141B, 0xEAF2F8, 0x0F1722) }
}

extension Color {
    init(hex: UInt, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

struct AppCard<Content: View>: View {
    var padding: CGFloat = 14
    var radius: CGFloat = 18
    let content: Content
    init(padding: CGFloat = 14, radius: CGFloat = 18, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.radius = radius
        self.content = content()
    }
    var body: some View {
        let r = AppTheme.isInk ? radius : radius + 6
        let snow = AppTheme.style == "snow" && !AppTheme.isDark
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColor.card)
            .clipShape(shape)
            .overlay(shape.stroke(AppColor.border.opacity(snow ? 0.55 : 0.8), lineWidth: 1))
            .shadow(color: snow ? Color(hex: 0x285288, alpha: 0.10) : Color.clear, radius: 9, x: 0, y: 4)
    }
}

struct SectionTitle: View {
    let title: String
    var body: some View {
        HStack(spacing: 7) {
            RoundedRectangle(cornerRadius: 2).fill(AppColor.brand).frame(width: 3, height: 14)
            Text(title).font(.system(size: 16, weight: .heavy)).foregroundColor(AppColor.ink)
            Spacer()
        }
        .padding(.horizontal, 4).padding(.vertical, 8)
    }
}

struct PillText: View {
    let text: String
    var color: Color = AppColor.brand
    var bg: Color = AppColor.brandSoft
    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(text).font(.system(size: 11, weight: .bold)).foregroundColor(color).lineLimit(1)
        }
        .padding(.horizontal, 9).padding(.vertical, 4)
        .background(bg).clipShape(Capsule())
    }
}

struct IconTile: View {
    let systemName: String
    var tint: Color = AppColor.brand
    var bg: Color = AppColor.brandSoft
    var size: CGFloat = 36
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).fill(bg)
            Image(systemName: systemName).font(.system(size: size * 0.48, weight: .semibold)).foregroundColor(tint)
        }
        .frame(width: size, height: size)
    }
}

struct SoftButton: View {
    let title: String
    let action: () -> Void
    var bg: Color = AppColor.brandSoft
    var fg: Color = AppColor.brand
    var height: CGFloat = 44
    var disabled: Bool = false
    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 13, weight: .bold)).foregroundColor(fg)
                .frame(maxWidth: .infinity).frame(height: height)
                .background(bg).clipShape(RoundedRectangle(cornerRadius: AppTheme.isInk ? 12 : 15, style: .continuous))
        }
        .disabled(disabled)
        .opacity(disabled ? 0.6 : 1)
    }
}

struct PrimaryButton: View {
    let title: String
    let action: () -> Void
    var disabled: Bool = false
    var loading: Bool = false
    var body: some View {
        let ink = AppTheme.isInk
        let shape = RoundedRectangle(cornerRadius: ink ? 14 : 18, style: .continuous)
        let active = !disabled && !loading
        Button(action: action) {
            HStack(spacing: 8) {
                if loading { ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white)).scaleEffect(0.8) }
                Text(title).font(.system(size: 14, weight: .bold)).foregroundColor(.white)
            }
            .frame(maxWidth: .infinity).frame(height: 48)
            .background(
                Group {
                    if !active {
                        Color(hex: 0xC6D6E2)
                    } else if ink {
                        AppColor.brand
                    } else {
                        LinearGradient(colors: [Color(hex: 0x4F9EFF), AppColor.brand], startPoint: .leading, endPoint: .trailing)
                    }
                }
            )
            .clipShape(shape)
            .shadow(color: (active && !ink) ? AppColor.brand.opacity(0.28) : Color.clear, radius: 10, x: 0, y: 5)
        }
        .disabled(disabled || loading)
    }
}

struct ToastView: View {
    let text: String
    let error: Bool
    var body: some View {
        Text(text)
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(error ? AppColor.red.opacity(0.95) : Color(hex: 0x20364A).opacity(0.95))
            .clipShape(Capsule())
            .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 3)
    }
}


struct AppearanceModeSheet: View {
    @Environment(\.presentationMode) var presentationMode
    @AppStorage("ui_theme") private var uiTheme = "snow"
    private let themes: [(String, String, String)] = [
        ("snow", "雪境", "浅色留白 · 数据环 · 通透卡片"),
        ("ink", "墨夜", "仪表舱深色 · 网格底 · 等宽数字"),
        ("glacier", "冰川仪表", "深色车模卡 · 彩色 Bento 宫格"),
        ("sky", "晴空", "浅蓝玻璃 · 参考版四页签布局")
    ]
    var body: some View {
        let dark = uiTheme == "ink"
        ZStack {
            AppColor.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("APPEARANCE").font(.system(size: 9.5, weight: .heavy)).foregroundColor(AppColor.brand.opacity(0.82)).tracking(1.5)
                            Text("外观与主题").font(.system(size: 23, weight: .heavy)).foregroundColor(AppColor.ink)
                            Text("点击卡片立即切换，全局页面同步生效").font(.system(size: 11)).foregroundColor(AppColor.sub)
                        }
                        Spacer()
                        Button { presentationMode.wrappedValue.dismiss() } label: {
                            Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.ink)
                                .frame(width: 36, height: 36).background(AppColor.card).clipShape(Circle())
                                .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
                        }
                    }
                    .padding(.top, 14)
                    Text("选择主题").font(.system(size: 12, weight: .heavy)).foregroundColor(AppColor.ink).padding(.horizontal, 2).padding(.top, 6)
                    VStack(spacing: 12) {
                        ForEach(0..<((themes.count + 1) / 2), id: \.self) { row in
                            HStack(spacing: 12) {
                                ForEach(0..<2, id: \.self) { col in
                                    let idx = row * 2 + col
                                    if idx < themes.count {
                                        let t = themes[idx]
                                        ThemePickCard(theme: t, active: uiTheme == t.0, dark: dark) { uiTheme = t.0 }
                                    } else {
                                        Color.clear.frame(maxWidth: .infinity)
                                    }
                                }
                            }
                        }
                    }
                    AppCard(padding: 13, radius: 16) {
                        HStack(alignment: .top, spacing: 9) {
                            IconTile(systemName: "info.circle.fill", tint: AppColor.brand, bg: AppColor.brandSoft, size: 32)
                            Text("雪境 / 冰川仪表 / 晴空 为浅色界面，墨夜为深色界面。切换主题后立即生效，所有页面同步更新，无需重启 App。")
                                .font(.system(size: 11)).foregroundColor(AppColor.sub).lineSpacing(3)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
    }
}

// MARK: - 外观页大预览卡

private struct ThemePickCard: View {
    let theme: (String, String, String)
    let active: Bool
    let dark: Bool
    let onSelect: () -> Void
    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 9) {
                ThemeMiniPreview(key: theme.0)
                    .frame(height: 150)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(alignment: .topTrailing) {
                        if active {
                            Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundColor(.white)
                                .frame(width: 22, height: 22).background(Circle().fill(Color(hex: 0x2E7CF6)))
                                .offset(x: 5, y: -5)
                        }
                    }
                HStack(spacing: 6) {
                    Text(theme.1).font(.system(size: 13, weight: .heavy)).foregroundColor(dark ? Color(hex: 0xEAF2FC) : Color(hex: 0x1B2534))
                    if active {
                        Text("使用中").font(.system(size: 9, weight: .bold)).foregroundColor(.white)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color(hex: 0x2E7CF6)))
                    }
                }
                Text(theme.2).font(.system(size: 9.5)).foregroundColor(dark ? Color(hex: 0x8B9AAD) : Color(hex: 0x8A97A8)).lineSpacing(2)
            }
            .padding(10).frame(maxWidth: .infinity)
            .background(dark ? Color(hex: 0x0E1219) : Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(active ? Color(hex: 0x2E7CF6) : (dark ? Color.white.opacity(0.08) : Color.clear), lineWidth: 2))
        }
        .buttonStyle(PlainButtonStyle())
    }
}

// MARK: - 迷你主题预览

struct ThemeMiniPreview: View {
    let key: String
    var body: some View {
        ZStack(alignment: .bottom) {
            switch key {
            case "ink": InkMiniPreview()
            case "glacier": GlacierMiniPreview()
            case "sky": SkyMiniPreview()
            default: SnowMiniPreview()
            }
        }
    }
}

private struct MiniHeader: View {
    let title: String
    let titleHex: UInt
    let chip: String
    let chipBgHex: UInt
    let chipFgHex: UInt
    var mono = false
    var body: some View {
        HStack {
            Text(title).font(.system(size: 10, weight: .heavy, design: mono ? .monospaced : .default)).foregroundColor(Color(hex: titleHex))
            Spacer()
            Text(chip).font(.system(size: 7, weight: .bold)).foregroundColor(Color(hex: chipFgHex))
                .padding(.horizontal, 5).padding(.vertical, 1.5)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color(hex: chipBgHex)))
        }
        .padding(.horizontal, 9).padding(.top, 8).padding(.bottom, 5)
    }
}

private struct MiniDock: View {
    let labels: [String]
    let active: Int
    let bg: Color
    let normal: Color
    let accent: Color
    var topLine: Color? = nil
    var topBorder: Color? = nil
    var body: some View {
        VStack(spacing: 0) {
            if let tb = topBorder { tb.frame(height: 0.5) }
            HStack(spacing: 0) {
                ForEach(0..<labels.count, id: \.self) { i in
                    VStack(spacing: 1) {
                        if i == active, let tl = topLine { Rectangle().fill(tl).frame(width: 14, height: 1.5) }
                        Text(labels[i]).font(.system(size: 6.5)).foregroundColor(i == active ? accent : normal)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 2.5)
        }
        .background(bg)
    }
}

private struct MiniBox: View {
    let height: CGFloat
    let bg: Color
    var border: Color? = nil
    var radius: CGFloat = 6
    var body: some View {
        RoundedRectangle(cornerRadius: radius)
            .fill(bg)
            .overlay(border.map { RoundedRectangle(cornerRadius: radius).stroke($0, lineWidth: 1) })
            .frame(height: height)
    }
}

private struct SnowMiniPreview: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [Color(hex: 0xF2F7FE), Color(hex: 0xFBFDFF)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 0) {
                MiniHeader(title: "车况", titleHex: 0x1E3A5F, chip: "苏LB831X", chipBgHex: 0xE3EEFC, chipFgHex: 0x2E7CF6)
                ZStack {
                    Circle().stroke(Color(hex: 0xDCE9FA), lineWidth: 4.5)
                    Circle().trim(from: 0, to: 0.62).stroke(Color(hex: 0x2E7CF6), style: StrokeStyle(lineWidth: 4.5, lineCap: .round)).rotationEffect(.degrees(-90))
                    Circle().fill(Color.white).frame(width: 22, height: 22)
                    Text("62%").font(.system(size: 7, weight: .heavy)).foregroundColor(Color(hex: 0x2E7CF6))
                }
                .frame(width: 36, height: 36)
                .padding(.vertical, 6)
                HStack(spacing: 5) {
                    MiniBox(height: 22, bg: .white, border: Color(hex: 0xE6EEF7)).frame(maxWidth: .infinity)
                    MiniBox(height: 22, bg: .white, border: Color(hex: 0xE6EEF7)).frame(width: 40)
                }
                .padding(.horizontal, 9)
                HStack(spacing: 5) {
                    MiniBox(height: 14, bg: .white, border: Color(hex: 0xE6EEF7)).frame(maxWidth: .infinity)
                    MiniBox(height: 14, bg: .white, border: Color(hex: 0xE6EEF7)).frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 9).padding(.top, 5)
                Spacer(minLength: 0)
            }
            MiniDock(labels: ["车况", "状态", "签到", "服务", "我的"], active: 0, bg: .white, normal: Color(hex: 0x9AA8BA), accent: Color(hex: 0x2E7CF6), topBorder: Color(hex: 0xEAF1F9))
        }
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0xE3ECF6), lineWidth: 1))
    }
}

private struct InkMiniPreview: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            Color(hex: 0x06080C)
            GeometryReader { geo in
                Path { p in
                    var x: CGFloat = 14
                    while x < geo.size.width { p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: geo.size.height)); x += 14 }
                    var y: CGFloat = 14
                    while y < geo.size.height { p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: geo.size.width, y: y)); y += 14 }
                }
                .stroke(Color(hex: 0x5AA7FF).opacity(0.06), lineWidth: 1)
            }
            VStack(spacing: 0) {
                MiniHeader(title: "CAR STATUS", titleHex: 0xEAF1FA, chip: "苏LB831X", chipBgHex: 0x131A24, chipFgHex: 0x5AA7FF, mono: true)
                Text("FUEL 62% · 430km").font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundColor(Color(hex: 0x5AA7FF))
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 9)
                HStack(spacing: 5) {
                    MiniBox(height: 26, bg: Color(hex: 0x0E1219), border: Color.white.opacity(0.07), radius: 3).frame(maxWidth: .infinity)
                    MiniBox(height: 26, bg: Color(hex: 0x0E1219), border: Color.white.opacity(0.07), radius: 3).frame(width: 40)
                }
                .padding(.horizontal, 9).padding(.top, 5)
                HStack(spacing: 5) {
                    MiniBox(height: 16, bg: Color(hex: 0x0E1219), border: Color.white.opacity(0.07), radius: 3).frame(maxWidth: .infinity)
                    MiniBox(height: 16, bg: Color(hex: 0x0E1219), border: Color.white.opacity(0.07), radius: 3).frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 9).padding(.top, 5)
                HStack(spacing: 5) {
                    MiniBox(height: 16, bg: Color(hex: 0x0E1219), border: Color.white.opacity(0.07), radius: 3).frame(maxWidth: .infinity)
                    MiniBox(height: 16, bg: Color(hex: 0x0E1219), border: Color.white.opacity(0.07), radius: 3).frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 9).padding(.top, 5)
                Spacer(minLength: 0)
            }
            MiniDock(labels: ["车况", "状态", "签到", "服务", "我的"], active: 0, bg: Color(hex: 0x0A0E14), normal: Color(hex: 0x4A5568), accent: Color(hex: 0x5AA7FF), topLine: Color(hex: 0x5AA7FF), topBorder: Color.white.opacity(0.07))
        }
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0x1C2430), lineWidth: 1))
    }
}

private struct GlacierMiniPreview: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [Color(hex: 0xEDF3FA), Color(hex: 0xF7FAFD)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 0) {
                MiniHeader(title: "车辆状态", titleHex: 0x12233D, chip: "已驻车", chipBgHex: 0x12233D, chipFgHex: 0x8FC2FF)
                RoundedRectangle(cornerRadius: 8)
                    .fill(LinearGradient(colors: [Color(hex: 0x12233D), Color(hex: 0x1D3B63)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(height: 42)
                    .overlay(Text("LYNK & CO 01").font(.system(size: 8, weight: .bold)).foregroundColor(.white).tracking(1))
                    .padding(.horizontal, 9)
                HStack(spacing: 5) {
                    MiniBox(height: 20, bg: Color(hex: 0xDDEBFF), radius: 5).frame(maxWidth: .infinity)
                    MiniBox(height: 20, bg: Color(hex: 0xE4F6EC), radius: 5).frame(maxWidth: .infinity)
                    MiniBox(height: 20, bg: Color(hex: 0xFFF1DE), radius: 5).frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 9).padding(.top, 6)
                HStack(spacing: 5) {
                    MiniBox(height: 18, bg: .white, border: Color(hex: 0xE4EDF7), radius: 5).frame(maxWidth: .infinity)
                    MiniBox(height: 18, bg: .white, border: Color(hex: 0xE4EDF7), radius: 5).frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 9).padding(.top, 5)
                Spacer(minLength: 0)
            }
            MiniDock(labels: ["车况", "状态", "签到", "服务", "我的"], active: 0, bg: .white, normal: Color(hex: 0x9AA8BA), accent: Color(hex: 0x2F7CF3), topBorder: Color(hex: 0xE8EFF7))
        }
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0xDFE9F4), lineWidth: 1))
    }
}

private struct SkyMiniPreview: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [Color(hex: 0xCFE4F7), Color(hex: 0xE8F2FB), Color(hex: 0xD8EAF9)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: 0) {
                MiniHeader(title: "车况", titleHex: 0x0E3A5C, chip: "车况", chipBgHex: 0xFFFFFF, chipFgHex: 0x0F72AE)
                MiniBox(height: 30, bg: .white.opacity(0.68), border: .white).frame(maxWidth: .infinity).padding(.horizontal, 9)
                HStack(spacing: 5) {
                    MiniBox(height: 18, bg: .white.opacity(0.68), border: .white).frame(maxWidth: .infinity)
                    MiniBox(height: 18, bg: .white.opacity(0.68), border: .white).frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 9).padding(.top, 5)
                HStack(spacing: 5) {
                    MiniBox(height: 18, bg: .white.opacity(0.68), border: .white).frame(maxWidth: .infinity)
                    MiniBox(height: 18, bg: .white.opacity(0.68), border: .white).frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 9).padding(.top, 5)
                Spacer(minLength: 0)
            }
            MiniDock(labels: ["车况", "用车", "签到", "我的"], active: 0, bg: .white.opacity(0.8), normal: Color(hex: 0x7E9AB2), accent: Color(hex: 0x0F72AE))
        }
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0xC9DEF1), lineWidth: 1))
    }
}


enum AppVersionInfo {
    static var short: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.3"
    }
    static var build: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? ""
    }
    static var display: String {
        build.isEmpty ? short : "\(short) (\(build))"
    }
}
