import SwiftUI

// MARK: - 晴空（参考版）主题：浅蓝玻璃风，独立配色，不影响其余三套主题
enum SkyC {
    static let bgTop = Color(hex: 0xD3E6F7)
    static let bgMid = Color(hex: 0xECF4FC)
    static let bgBot = Color(hex: 0xE4EFFA)
    static let ink = Color(hex: 0x16212F)
    static let ink2 = Color(hex: 0x41566C)
    static let sub = Color(hex: 0x657A92)
    static let faint = Color(hex: 0x8DA0B4)
    static let blue = Color(hex: 0x0E72AE)
    static let blueLight = Color(hex: 0x1F8FCC)
    static let blueSoft = Color(hex: 0xDCEEF9)
    static let green = Color(hex: 0x0C9C7C)
    static let greenBg = Color(hex: 0xD6F2E9)
    static let amber = Color(hex: 0xC97A12)
    static let amberBg = Color(hex: 0xFBEBD3)
    static let red = Color(hex: 0xC3453F)
    static let redBg = Color(hex: 0xF7E0DE)
    static let glass = Color(hex: 0xFFFFFF, alpha: 0.70)
    static let glassStrong = Color(hex: 0xFFFFFF, alpha: 0.88)
    static let glassBorder = Color(hex: 0xFFFFFF, alpha: 0.75)
    static let line = Color(hex: 0x82A5C4, alpha: 0.24)
    static let track = Color(hex: 0xFFFFFF, alpha: 0.80)
}

struct SkyBackdrop<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        ZStack {
            LinearGradient(colors: [SkyC.bgTop, SkyC.bgMid, SkyC.bgBot], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            RadialGradient(colors: [Color(hex: 0x7EC3F5, alpha: 0.35), .clear], center: .topTrailing, startRadius: 20, endRadius: 420).ignoresSafeArea()
            content
        }
    }
}

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 16
    var radius: CGFloat = 26
    var bg: Color = SkyC.glass
    let content: Content
    init(padding: CGFloat = 16, radius: CGFloat = 26, bg: Color = SkyC.glass, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.radius = radius
        self.bg = bg
        self.content = content()
    }
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(bg)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(SkyC.glassBorder, lineWidth: 1))
            .shadow(color: Color(hex: 0x204A70, alpha: 0.13), radius: 12, x: 0, y: 6)
    }
}

struct SkyPillText: View {
    let text: String
    var color: Color = SkyC.blue
    var bg: Color = SkyC.blueSoft
    var body: some View {
        Text(text)
            .font(.system(size: 10.5, weight: .bold))
            .foregroundColor(color)
            .lineLimit(1)
            .padding(.horizontal, 9).padding(.vertical, 5)
            .background(bg)
            .clipShape(Capsule())
    }
}

struct SkyTopTitle: View {
    let kicker: String
    let title: String
    var subtitle: String = ""
    var trailing: AnyView? = nil
    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(kicker).font(.system(size: 9, weight: .heavy)).foregroundColor(SkyC.blue).tracking(1.4)
                Text(title).font(.system(size: 23, weight: .heavy)).foregroundColor(SkyC.ink)
                if !subtitle.isEmpty {
                    Text(subtitle).font(.system(size: 11)).foregroundColor(SkyC.sub)
                }
            }
            Spacer()
            if let t = trailing { t }
        }
        .padding(.top, 8).padding(.bottom, 8)
    }
}

struct SkyRoundButton: View {
    let systemName: String
    var loading: Bool = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(Color(hex: 0xFFFFFF, alpha: 0.72)).frame(width: 40, height: 40)
                    .overlay(Circle().stroke(SkyC.glassBorder, lineWidth: 1))
                if loading {
                    ProgressView().progressViewStyle(CircularProgressViewStyle(tint: SkyC.blue)).scaleEffect(0.7)
                } else {
                    Image(systemName: systemName).font(.system(size: 16, weight: .semibold)).foregroundColor(SkyC.blue)
                }
            }
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct SkyPrimaryButton: View {
    let title: String
    var icon: String? = nil
    var height: CGFloat = 50
    var disabled: Bool = false
    var loading: Bool = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if loading { ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white)).scaleEffect(0.75) }
                else if let icon = icon { Image(systemName: icon).font(.system(size: 15, weight: .bold)) }
                Text(title).font(.system(size: 14, weight: .bold)).lineLimit(1)
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity).frame(height: height)
            .background(
                LinearGradient(colors: (disabled || loading) ? [Color(hex: 0xB9C9D8), Color(hex: 0xB9C9D8)] : [SkyC.blue, SkyC.blueLight], startPoint: .leading, endPoint: .trailing)
            )
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: (disabled || loading) ? .clear : SkyC.blue.opacity(0.32), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(disabled || loading)
    }
}

struct SkySoftButton: View {
    let title: String
    var bg: Color = Color(hex: 0xE6EEF6)
    var fg: Color = SkyC.ink2
    var height: CGFloat = 44
    var fontSize: CGFloat = 12.5
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: fontSize, weight: .bold)).foregroundColor(fg).lineLimit(1)
                .frame(maxWidth: .infinity).frame(height: height)
                .background(bg).clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct SkyChipButton: View {
    let title: String
    var color: Color = SkyC.blue
    var bg: Color = SkyC.blueSoft
    var disabled: Bool = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.system(size: 10.5, weight: .bold)).foregroundColor(color).lineLimit(1)
                .padding(.horizontal, 11).padding(.vertical, 6)
                .background(bg).clipShape(Capsule())
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(disabled)
    }
}

struct SkySegmented: View {
    let options: [String]
    @Binding var selected: Int
    var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(options.enumerated()), id: \.offset) { idx, label in
                Button { selected = idx } label: {
                    Text(label)
                        .font(.system(size: 13, weight: selected == idx ? .bold : .medium))
                        .foregroundColor(selected == idx ? SkyC.ink : SkyC.ink2)
                        .frame(maxWidth: .infinity).frame(height: 40)
                        .background(selected == idx ? Color(hex: 0xFFFFFF, alpha: 0.9) : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(4)
        .background(Color(hex: 0xAFC6DB, alpha: 0.22))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

struct SkyInputField: View {
    let placeholder: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var height: CGFloat = 46
    var body: some View {
        TextField("", text: $text, prompt: Text(placeholder).foregroundColor(SkyC.faint.opacity(0.9)))
            .keyboardType(keyboard)
            .font(.system(size: 13.5, weight: .semibold))
            .foregroundColor(SkyC.ink)
            .padding(.horizontal, 13)
            .frame(height: height)
            .background(Color(hex: 0xFFFFFF, alpha: 0.75))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color(hex: 0x89A6BF, alpha: 0.27), lineWidth: 1))
    }
}

struct SkyToggle: View {
    @Binding var isOn: Bool
    var body: some View {
        Button { isOn.toggle() } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule().fill(isOn ? SkyC.blue : Color(hex: 0xC7D5E2)).frame(width: 46, height: 28)
                Circle().fill(Color.white).frame(width: 22, height: 22).padding(3)
                    .shadow(color: Color.black.opacity(0.12), radius: 2, x: 0, y: 1)
            }
            .frame(width: 46, height: 28)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct SkyRing: View {
    let text: String
    let progress: Double
    let color: Color
    var size: CGFloat = 46
    var body: some View {
        ZStack {
            Circle().stroke(Color(hex: 0x87A9C5, alpha: 0.22), lineWidth: 4)
            Circle().trim(from: 0, to: CGFloat(min(max(progress, 0), 1)))
                .stroke(color, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(text).font(.system(size: text.count > 4 ? 9 : 11, weight: .heavy)).foregroundColor(color).lineLimit(1)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - 晴空格式化工具
enum SkyFmt {
    static func time(_ ms: Double, _ pattern: String = "MM-dd HH:mm") -> String {
        if ms <= 0 { return "—" }
        let f = DateFormatter(); f.dateFormat = pattern; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return f.string(from: Date(timeIntervalSince1970: ms / 1000.0))
    }
    static func num(_ v: Double, _ decimals: Int = 1) -> String {
        let s = String(format: "%.\(decimals)f", v)
        if decimals > 0 {
            var t = s
            while t.hasSuffix("0") { t.removeLast() }
            if t.hasSuffix(".") { t.removeLast() }
            return t
        }
        return s
    }
    static func money(_ v: Double) -> String {
        let n = NumberFormatter(); n.numberStyle = .decimal; n.minimumFractionDigits = 2; n.maximumFractionDigits = 2
        return n.string(from: NSNumber(value: v)) ?? String(format: "%.2f", v)
    }
    static func km(_ v: Double) -> String {
        if v == v.rounded() { return count(Int(v)) }
        return String(format: "%,.1f", v)
    }
    static func count(_ v: Int) -> String {
        let n = NumberFormatter(); n.numberStyle = .decimal
        return n.string(from: NSNumber(value: v)) ?? "\(v)"
    }
    static func maskPhone(_ p: String) -> String {
        if p.count >= 7 { return String(p.prefix(3)) + "****" + String(p.suffix(4)) }
        return p
    }
    static func maskVin(_ v: String) -> String {
        if v.count <= 8 { return v }
        return String(v.prefix(4)) + "••••" + String(v.suffix(4))
    }
    static func timeAgo(_ ms: Double) -> String? {
        if ms <= 0 { return nil }
        let diff = max(0, Date().timeIntervalSince1970 - ms / 1000.0)
        if diff < 60 { return "刚刚" }
        if diff < 3600 { return "\(Int(diff / 60)) 分钟前" }
        if diff < 86400 { return "\(Int(diff / 3600)) 小时前" }
        return "\(Int(diff / 86400)) 天前"
    }
}

// MARK: - 晴空底部导航（贴底玻璃胶囊）
struct SkyBottomBar: View {
    @Binding var selected: Int
    private let items: [(String, String)] = [("车况", "gauge"), ("用车", "car.fill"), ("签到", "checkmark.circle.fill"), ("我的", "person.fill")]
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                Button { selected = idx } label: {
                    VStack(spacing: 2) {
                        Image(systemName: item.1).font(.system(size: 19, weight: .semibold))
                        Text(item.0).font(.system(size: 10, weight: selected == idx ? .bold : .medium))
                    }
                    .foregroundColor(selected == idx ? SkyC.blue : SkyC.sub)
                    .frame(maxWidth: .infinity).frame(height: 52)
                    .background(selected == idx ? Color.white : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(.horizontal, 5)
        .frame(height: 64)
        .background(Color(hex: 0xFFFFFF, alpha: 0.75))
        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 32, style: .continuous).stroke(Color(hex: 0xFFFFFF, alpha: 0.8), lineWidth: 1))
        .shadow(color: Color(hex: 0x20466E, alpha: 0.20), radius: 16, x: 0, y: 8)
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }
}
