import SwiftUI
import UIKit

enum AppTheme {
    static var isDark: Bool = false
}

enum AppColor {
    private static func pick(_ light: UInt, _ dark: UInt) -> Color {
        Color(hex: AppTheme.isDark ? dark : light)
    }
    static var bg: Color { pick(0xF1F6FA, 0x000000) }
    static var card: Color { pick(0xFFFFFF, 0x141414) }
    static var ink: Color { pick(0x10253A, 0xFFFFFF) }
    static var text2: Color { pick(0x40566A, 0xE8E8E8) }
    static var sub: Color { pick(0x566B7B, 0xA8A8A8) }
    static var hint: Color { pick(0x5B7080, 0x8F8F8F) }
    static var line: Color { pick(0xE8F0F6, 0x262626) }
    static var border: Color { pick(0xD9E6EF, 0x333333) }
    static var green: Color { pick(0x00805A, 0x34D399) }
    static var greenInk: Color { pick(0x006B4B, 0x5EE6B0) }
    static var greenBg: Color { pick(0xE7F5EE, 0x0E2E22) }
    static var red: Color { pick(0xC43A3A, 0xFF6B6B) }
    static var redInk: Color { pick(0xA92F2F, 0xFF8A8A) }
    static var redBg: Color { pick(0xFCEDEC, 0x3A1717) }
    static var orange: Color { pick(0xA55F00, 0xFFB25B) }
    static var orangeBg: Color { pick(0xFFF2E1, 0x33240F) }
    static var blue: Color { pick(0x2D6DB8, 0x6DB7FF) }
    static var blueBg: Color { pick(0xE8F1FC, 0x10263D) }
    static var brand: Color { pick(0x0A70B0, 0x4FA8E0) }
    static var brandSoft: Color { pick(0xE3F1FA, 0x162B3D) }
    static var track: Color { pick(0xE3EBF2, 0x222222) }
    static var slate: Color { pick(0x4B5A61, 0xB8B8B8) }
    static var slateBg: Color { pick(0xEDF2F4, 0x1E1E1E) }
    static var mapBg: Color { pick(0xEAF2F8, 0x101010) }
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
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppColor.card)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(AppColor.line, lineWidth: 1))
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
                            Text("显示模式").font(.system(size: 20, weight: .heavy)).foregroundColor(AppColor.ink)
                            Text("支持跟随系统，也可以手动固定浅色或深色").font(.system(size: 11.5)).foregroundColor(AppColor.sub)
                        }
                        Spacer()
                        Button { presentationMode.wrappedValue.dismiss() } label: {
                            Image(systemName: "xmark").font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.ink)
                                .frame(width: 34, height: 34).background(AppColor.card).clipShape(Circle())
                                .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
                        }
                    }
                    .padding(.top, 14)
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
                .padding(.horizontal, 16)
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
