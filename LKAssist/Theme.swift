import SwiftUI
import UIKit

enum AppColor {
    private static func dynamic(_ light: UInt, _ dark: UInt) -> Color {
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                           green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                           blue: CGFloat(hex & 0xFF) / 255.0,
                           alpha: 1.0)
        })
    }
    static let bg = dynamic(0xF1F6FA, 0x0E151D)
    static let card = dynamic(0xFFFFFF, 0x16212B)
    static let ink = dynamic(0x10253A, 0xE8F1F8)
    static let text2 = dynamic(0x40566A, 0xC2D0DB)
    static let sub = dynamic(0x566B7B, 0x93A6B6)
    static let hint = dynamic(0x5B7080, 0x8A9DAE)
    static let line = dynamic(0xE8F0F6, 0x243342)
    static let border = dynamic(0xD9E6EF, 0x2A3B4B)
    static let green = dynamic(0x00805A, 0x2BBF8A)
    static let greenInk = dynamic(0x006B4B, 0x4CD6A4)
    static let greenBg = dynamic(0xE7F5EE, 0x123328)
    static let red = dynamic(0xC43A3A, 0xE06767)
    static let redInk = dynamic(0xA92F2F, 0xFF8A8A)
    static let redBg = dynamic(0xFCEDEC, 0x3A1C20)
    static let orange = dynamic(0xA55F00, 0xFFB25B)
    static let orangeBg = dynamic(0xFFF2E1, 0x3A2A15)
    static let blue = dynamic(0x2D6DB8, 0x6DB7FF)
    static let blueBg = dynamic(0xE8F1FC, 0x152B42)
    static let brand = dynamic(0x0A70B0, 0x4FA8E0)
    static let brandSoft = dynamic(0xE3F1FA, 0x16324A)
    static let track = dynamic(0xE3EBF2, 0x223140)
    static let slate = dynamic(0x4B5A61, 0xAAB8C2)
    static let slateBg = dynamic(0xEDF2F4, 0x1E2A34)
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
