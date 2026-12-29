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
    static var bg: Color { pick(0xF2F5FA, 0x0B111B, 0x080B10, 0xEDF3FA, 0x08111D) }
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
        let r = AppTheme.isInk ? radius : radius + 5
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColor.card)
            .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: r, style: .continuous).stroke(AppColor.border.opacity(0.8), lineWidth: 1))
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
    var height: CGFloat = 42
    var disabled: Bool = false
    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 13, weight: .bold)).foregroundColor(fg)
                .frame(maxWidth: .infinity).frame(height: height)
                .background(bg).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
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
        Button(action: action) {
            HStack(spacing: 8) {
                if loading { ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white)).scaleEffect(0.8) }
                Text(title).font(.system(size: 14, weight: .bold)).foregroundColor(.white)
            }
            .frame(maxWidth: .infinity).frame(height: 46)
            .background(disabled ? Color(hex: 0xC6D6E2) : AppColor.brand)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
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
    @AppStorage("appearance_mode") private var mode = "system"
    @AppStorage("ui_theme") private var uiTheme = "snow"
    private let themes: [(String, String, String)] = [
        ("snow", "雪境", "浅色留白 · 苹果通透 + 数据环"),
        ("ink", "墨夜", "石墨深色 · 方形车控磁贴"),
        ("glacier", "冰川仪表", "深色车模卡 + 彩色 Bento")
    ]
    private let options: [(String, String, String, String)] = [
        ("system", "跟随系统", "随手机系统自动切换日夜间", "circle.lefthalf.filled"),
        ("light", "浅色模式", "始终使用浅色界面", "sun.max.fill"),
        ("dark", "深色模式", "始终使用深色界面", "moon.fill")
    ]
    var body: some View {
        ZStack {
            AppColor.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("外观与主题").font(.system(size: 20, weight: .heavy)).foregroundColor(AppColor.ink)
                            Text("三套界面主题自由切换，立即可用，无需重启 App").font(.system(size: 11.5)).foregroundColor(AppColor.sub)
                        }
                        Spacer()
                        Button { presentationMode.wrappedValue.dismiss() } label: {
                            Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.ink)
                                .frame(width: 34, height: 34).background(AppColor.card).clipShape(Circle())
                                .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
                        }
                    }
                    .padding(.top, 14)
                    Text("界面主题").font(.system(size: 12, weight: .heavy)).foregroundColor(AppColor.ink).padding(.horizontal, 2)
                    HStack(spacing: 8) {
                        ForEach(Array(themes.enumerated()), id: \.offset) { _, t in
                            let active = uiTheme == t.0
                            let previewBg: Color = t.0 == "ink" ? Color(hex: 0x080B10) : (t.0 == "glacier" ? Color(hex: 0xEDF3FA) : Color(hex: 0xF2F5FA))
                            let previewCard: Color = t.0 == "ink" ? Color(hex: 0x1D2531) : Color.white
                            let previewAccent: Color = t.0 == "ink" ? Color(hex: 0x5AA7FF) : (t.0 == "glacier" ? Color(hex: 0x2F7CF3) : Color(hex: 0x2E7CF6))
                            Button {
                                uiTheme = t.0
                                mode = t.0 == "ink" ? "dark" : "light"
                            } label: {
                                VStack(spacing: 6) {
                                    VStack(spacing: 4) {
                                        HStack(spacing: 4) {
                                            RoundedRectangle(cornerRadius: 5).fill(previewCard).frame(height: 16)
                                            RoundedRectangle(cornerRadius: 5).fill(previewAccent).frame(width: 16, height: 16)
                                        }
                                        HStack(spacing: 4) {
                                            RoundedRectangle(cornerRadius: 4).fill(previewCard).frame(height: 12)
                                            RoundedRectangle(cornerRadius: 4).fill(t.0 == "glacier" ? Color(hex: 0xD9ECFF) : previewCard).frame(height: 12)
                                        }
                                    }
                                    .padding(6).frame(height: 48).background(previewBg).clipShape(RoundedRectangle(cornerRadius: 10))
                                    Text(t.1).font(.system(size: 12, weight: .heavy)).foregroundColor(active ? AppColor.brand : AppColor.ink)
                                    Text(t.2).font(.system(size: 8.2)).foregroundColor(AppColor.sub).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.75)
                                }
                                .padding(8).frame(maxWidth: .infinity)
                                .background(active ? AppColor.brandSoft : AppColor.bg)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .overlay(RoundedRectangle(cornerRadius: 16).stroke(active ? AppColor.brand : AppColor.border, lineWidth: active ? 1.4 : 1))
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    Text("显示模式").font(.system(size: 12, weight: .heavy)).foregroundColor(AppColor.ink).padding(.horizontal, 2).padding(.top, 4)
                    if uiTheme == "ink" {
                        AppCard(padding: 14, radius: 18) {
                            Text("墨夜主题为固定石墨深色界面；如需浅色界面，可切换到雪境或冰川仪表。")
                                .font(.system(size: 11)).foregroundColor(AppColor.sub)
                        }
                    } else {
                        AppCard(padding: 4, radius: 18) {
                            VStack(spacing: 0) {
                                ForEach(Array(options.enumerated()), id: \.offset) { idx, opt in
                                    Button {
                                        mode = opt.0
                                    } label: {
                                        HStack(spacing: 11) {
                                            IconTile(systemName: opt.3, tint: mode == opt.0 ? AppColor.brand : AppColor.sub, bg: mode == opt.0 ? AppColor.brandSoft : AppColor.bg, size: 36)
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(opt.1).font(.system(size: 13.5, weight: .heavy)).foregroundColor(AppColor.ink)
                                                Text(opt.2).font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                                            }
                                            Spacer()
                                            if mode == opt.0 {
                                                Image(systemName: "checkmark.circle.fill").font(.system(size: 18)).foregroundColor(AppColor.brand)
                                            }
                                        }
                                        .padding(.horizontal, 12).padding(.vertical, 11)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(PlainButtonStyle())
                                    if idx < options.count - 1 { Divider().padding(.leading, 59) }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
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
