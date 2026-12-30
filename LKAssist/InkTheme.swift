import SwiftUI

// MARK: - 墨夜 v2（仪表舱风格）：直角模块、1px 细描边、网格底、等宽读数、贴底 Dock
enum InkC {
    static let bg = Color(hex: 0x06080C)
    static let panel = Color(hex: 0x0E1219)
    static let panel2 = Color(hex: 0x131A24)
    static let panel3 = Color(hex: 0x18212E)
    static let field = Color(hex: 0x0A0E14)
    static let dock = Color(hex: 0x080A0E, alpha: 0.97)
    static let line = Color(hex: 0xFFFFFF, alpha: 0.075)
    static let line2 = Color(hex: 0xFFFFFF, alpha: 0.14)
    static let line3 = Color(hex: 0xFFFFFF, alpha: 0.22)
    static let ink = Color(hex: 0xF5F8FC)
    static let txt2 = Color(hex: 0xC3CFDC)
    static let sub = Color(hex: 0x8B9AAD)
    static let faint = Color(hex: 0x5F6D7E)
    static let blue = Color(hex: 0x5AA7FF)
    static let blue2 = Color(hex: 0x7CC0FF)
    static let blueDeep = Color(hex: 0x3D8BFF)
    static let blueBg = Color(hex: 0x5AA7FF, alpha: 0.14)
    static let blueBorder = Color(hex: 0x5AA7FF, alpha: 0.30)
    static let green = Color(hex: 0x38DFA6)
    static let greenInk = Color(hex: 0x4BE3B1)
    static let greenBg = Color(hex: 0x38DFA6, alpha: 0.12)
    static let greenBorder = Color(hex: 0x38DFA6, alpha: 0.25)
    static let amber = Color(hex: 0xFFB65C)
    static let amberBg = Color(hex: 0xFFB65C, alpha: 0.12)
    static let amberBorder = Color(hex: 0xFFB65C, alpha: 0.25)
    static let red = Color(hex: 0xFF7373)
    static let redBg = Color(hex: 0xFF7373, alpha: 0.12)
    static let redBorder = Color(hex: 0xFF7373, alpha: 0.25)
    static let onPrimary = Color(hex: 0x06121F)
    static let ghost = Color(hex: 0xFFFFFF, alpha: 0.04)
}

struct InkGridBackdrop<Content: View>: View {
    let content: Content
    init(@ViewBuilder content: () -> Content) { self.content = content() }
    var body: some View {
        ZStack {
            InkC.bg.ignoresSafeArea()
            Canvas { ctx, size in
                let step: CGFloat = 24
                var x: CGFloat = 0
                while x <= size.width {
                    var p = Path(); p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height))
                    ctx.stroke(p, with: .color(Color(hex: 0xFFFFFF, alpha: 0.022)), lineWidth: 1)
                    x += step
                }
                var y: CGFloat = 0
                while y <= size.height {
                    var p = Path(); p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y))
                    ctx.stroke(p, with: .color(Color(hex: 0xFFFFFF, alpha: 0.022)), lineWidth: 1)
                    y += step
                }
                let top = CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.5)
                ctx.fill(Path(top), with: .radialGradient(
                    Gradient(colors: [Color(hex: 0x5AA7FF, alpha: 0.16), .clear]),
                    center: CGPoint(x: size.width * 0.84, y: -20), startRadius: 0, endRadius: size.width * 0.7
                ))
                let bottom = CGRect(x: 0, y: 0, width: size.width, height: size.height)
                ctx.fill(Path(bottom), with: .radialGradient(
                    Gradient(colors: [Color(hex: 0x38DFA6, alpha: 0.055), .clear]),
                    center: CGPoint(x: -10, y: size.height * 1.02), startRadius: 0, endRadius: size.width * 0.6
                ))
            }
            .ignoresSafeArea()
            content
        }
    }
}

struct InkPanel<Content: View>: View {
    var padding: CGFloat = 13
    var tick: Bool = false
    var bg: Color = InkC.panel
    var border: Color = InkC.line
    var radius: CGFloat = 12
    let content: Content
    init(padding: CGFloat = 13, tick: Bool = false, bg: Color = InkC.panel, border: Color = InkC.line, radius: CGFloat = 12, @ViewBuilder content: () -> Content) {
        self.padding = padding; self.tick = tick; self.bg = bg; self.border = border; self.radius = radius
        self.content = content()
    }
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(bg)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(border, lineWidth: 1))
            .overlay(tickOverlay)
    }
    @ViewBuilder private var tickOverlay: some View {
        if tick {
            GeometryReader { geo in
                let len: CGFloat = 11
                Path { p in
                    p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: len, y: 0))
                    p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: 0, y: len))
                    p.move(to: CGPoint(x: geo.size.width, y: geo.size.height)); p.addLine(to: CGPoint(x: geo.size.width - len, y: geo.size.height))
                    p.move(to: CGPoint(x: geo.size.width, y: geo.size.height)); p.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height - len))
                }
                .stroke(InkC.blue, style: StrokeStyle(lineWidth: 1.5, lineCap: .square))
            }
        }
    }
}

struct InkMicro: View {
    let text: String
    var color: Color = InkC.faint
    var body: some View {
        Text(text).font(.system(size: 8.5, weight: .heavy)).foregroundColor(color).tracking(1.4).lineLimit(1).minimumScaleFactor(0.7)
    }
}

struct InkNum: View {
    let value: String
    var size: CGFloat = 19
    var unit: String? = nil
    var color: Color = InkC.ink
    var unitSize: CGFloat = 10
    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            Text(value).font(.system(size: size, weight: .bold, design: .monospaced)).foregroundColor(color).tracking(-0.6).lineLimit(1).minimumScaleFactor(0.7)
            if let u = unit, !u.isEmpty {
                Text(u).font(.system(size: unitSize, weight: .semibold)).foregroundColor(InkC.sub)
                    .padding(.bottom, size * 0.1)
            }
        }
    }
}

struct InkChip: View {
    let text: String
    var color: Color = InkC.txt2
    var bg: Color = InkC.ghost
    var border: Color = InkC.line2
    var dot: Color? = nil
    var small: Bool = false
    var body: some View {
        HStack(spacing: 5) {
            if let d = dot { Circle().fill(d).frame(width: 6, height: 6) }
            Text(text).font(.system(size: small ? 9 : 10, weight: .bold)).foregroundColor(color).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(.horizontal, small ? 6 : 8).padding(.vertical, small ? 3 : 5)
        .background(bg)
        .clipShape(RoundedRectangle(cornerRadius: small ? 5 : 6, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: small ? 5 : 6, style: .continuous).stroke(border, lineWidth: 1))
    }
}

struct InkSection: View {
    let title: String
    var more: String? = nil
    var body: some View {
        HStack(spacing: 7) {
            Text("//").font(.system(size: 10, weight: .heavy, design: .monospaced)).foregroundColor(InkC.blue)
            Text(title).font(.system(size: 13, weight: .heavy)).foregroundColor(InkC.ink).tracking(0.2)
            Spacer()
            if let m = more { Text(m).font(.system(size: 9.5, weight: .bold)).foregroundColor(InkC.sub).tracking(0.3) }
        }
        .padding(.horizontal, 2).padding(.top, 11).padding(.bottom, 7)
    }
}

struct InkSquareButton<Icon: View>: View {
    var acc: Bool = false
    let action: () -> Void
    @ViewBuilder let icon: () -> Icon
    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(acc ? AnyShapeStyle(LinearGradient(colors: [InkC.blue2, InkC.blueDeep], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(InkC.panel))
                    .frame(width: 38, height: 38)
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(acc ? Color(hex: 0xA0D2FF, alpha: 0.5) : InkC.line2, lineWidth: 1))
                icon().foregroundColor(acc ? InkC.onPrimary : InkC.txt2)
            }
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct InkButton: View {
    let title: String
    var icon: String? = nil
    var primary: Bool = true
    var height: CGFloat = 44
    var disabled: Bool = false
    var loading: Bool = false
    var fontSize: CGFloat = 13
    let action: () -> Void
    private var active: Bool { !disabled && !loading }
    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if loading { ProgressView().progressViewStyle(CircularProgressViewStyle(tint: primary ? InkC.onPrimary : InkC.txt2)).scaleEffect(0.7) }
                else if let icon = icon { Image(systemName: icon).font(.system(size: 14, weight: .bold)) }
                Text(title).font(.system(size: fontSize, weight: .heavy)).lineLimit(1).tracking(0.2)
            }
            .foregroundColor(primary && active ? InkC.onPrimary : (active ? InkC.txt2 : InkC.faint))
            .frame(maxWidth: .infinity).frame(height: height)
            .background(
                Group {
                    if primary && active {
                        LinearGradient(colors: [InkC.blue2, InkC.blueDeep], startPoint: .topLeading, endPoint: .bottomTrailing)
                    } else {
                        InkC.panel2
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(primary && active ? Color(hex: 0xFFFFFF, alpha: 0.2) : InkC.line2, lineWidth: 1))
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(!active)
    }
}

struct InkSwitch: View {
    @Binding var isOn: Bool
    var body: some View {
        Button { isOn.toggle() } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isOn ? Color(hex: 0x5AA7FF, alpha: 0.26) : Color(hex: 0xFFFFFF, alpha: 0.08))
                    .frame(width: 38, height: 22)
                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).stroke(isOn ? Color(hex: 0x5AA7FF, alpha: 0.55) : InkC.line2, lineWidth: 1))
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(isOn ? InkC.blue2 : Color(hex: 0xE9F1FA))
                    .frame(width: 15, height: 15)
                    .padding(.horizontal, 2.5)
            }
            .frame(width: 38, height: 22)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct InkProgressBar: View {
    let fraction: Double
    var color: Color = InkC.blue
    var height: CGFloat = 3
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2).fill(Color(hex: 0xFFFFFF, alpha: 0.08)).frame(height: height)
                RoundedRectangle(cornerRadius: 2)
                    .fill(LinearGradient(colors: color == InkC.green ? [Color(hex: 0x1FAE88), InkC.green] : (color == InkC.amber ? [Color(hex: 0xD98A2B), InkC.amber] : [InkC.blue, InkC.blue2]), startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * CGFloat(min(max(fraction, 0), 1)), height: height)
            }
        }
        .frame(height: height)
    }
}

struct InkKVRow: View {
    let label: String
    let value: String
    var mono: Bool = false
    var valueColor: Color = InkC.txt2
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(label).font(.system(size: 11.5)).foregroundColor(InkC.sub).frame(width: 76, alignment: .leading)
            Spacer(minLength: 0)
            Text(value)
                .font(.system(size: 11.5, weight: .bold, design: mono ? .monospaced : .default))
                .foregroundColor(valueColor).multilineTextAlignment(.trailing).lineLimit(2)
        }
        .padding(.vertical, 5)
    }
}

struct InkHeader: View {
    let kicker: String
    let title: String
    var subtitle: String = ""
    var trailing: AnyView? = nil
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 0) {
                    InkMicro(text: kicker, color: InkC.blue)
                    InkMicro(text: " / INK", color: InkC.faint)
                }
                Text(title).font(.system(size: 24, weight: .heavy)).foregroundColor(InkC.ink).tracking(-0.5)
                if !subtitle.isEmpty { Text(subtitle).font(.system(size: 11)).foregroundColor(InkC.sub) }
            }
            Spacer(minLength: 4)
            if let t = trailing { t }
        }
        .padding(.top, 4).padding(.bottom, 8)
    }
}

struct InkBottomDock: View {
    @Binding var selected: Int
    private let items: [(String, String)] = [("车况", "car.fill"), ("状态", "gauge"), ("签到", "checkmark"), ("服务", "wrench.and.screwdriver.fill"), ("我的", "person.fill")]
    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                Button { selected = idx } label: {
                    ZStack(alignment: .top) {
                        if selected == idx && idx != 2 {
                            Rectangle().fill(InkC.blue).frame(width: 22, height: 2)
                        }
                        VStack(spacing: 3) {
                            if idx == 2 {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                                        .fill(LinearGradient(colors: [InkC.blue2, InkC.blueDeep], startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 32, height: 32)
                                        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(selected == 2 ? Color(hex: 0xAAD7FF, alpha: 0.7) : Color.clear, lineWidth: 1))
                                    Image(systemName: item.1).font(.system(size: 14, weight: .heavy)).foregroundColor(InkC.onPrimary)
                                }
                                .padding(.top, 5)
                            } else {
                                Image(systemName: item.1).font(.system(size: 17, weight: .semibold)).foregroundColor(selected == idx ? InkC.blue : InkC.faint)
                                    .padding(.top, 10)
                            }
                            Text(item.0).font(.system(size: 9, weight: .semibold)).foregroundColor(selected == idx ? Color(hex: 0xEAF2FC) : InkC.faint)
                            Spacer(minLength: 0)
                        }
                    }
                    .frame(maxWidth: .infinity).frame(height: 54)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .frame(height: 54)
        .background(InkC.dock.ignoresSafeArea(edges: .bottom))
        .overlay(Rectangle().fill(InkC.line).frame(height: 1), alignment: .top)
    }
}
