import SwiftUI

enum AppColor {
    static let bg = Color(hex: 0xF1F6FA)
    static let card = Color.white
    static let ink = Color(hex: 0x10253A)
    static let text2 = Color(hex: 0x40566A)
    static let sub = Color(hex: 0x566B7B)
    static let hint = Color(hex: 0x5B7080)
    static let line = Color(hex: 0xE8F0F6)
    static let border = Color(hex: 0xD9E6EF)
    static let green = Color(hex: 0x00805A)
    static let greenInk = Color(hex: 0x006B4B)
    static let greenBg = Color(hex: 0xE7F5EE)
    static let red = Color(hex: 0xC43A3A)
    static let redInk = Color(hex: 0xA92F2F)
    static let redBg = Color(hex: 0xFCEDEC)
    static let orange = Color(hex: 0xA55F00)
    static let orangeBg = Color(hex: 0xFFF2E1)
    static let blue = Color(hex: 0x2D6DB8)
    static let blueBg = Color(hex: 0xE8F1FC)
    static let brand = Color(hex: 0x0A70B0)
    static let brandSoft = Color(hex: 0xE3F1FA)
    static let track = Color(hex: 0xE3EBF2)
    static let slate = Color(hex: 0x4B5A61)
    static let slateBg = Color(hex: 0xEDF2F4)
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
