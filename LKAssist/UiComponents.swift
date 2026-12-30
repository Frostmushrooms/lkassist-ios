import SwiftUI
import UIKit

func fuelGaugeColor(_ pct: Double?) -> Color {
    guard let p = pct else { return AppColor.sub }
    if p > 50 { return AppColor.greenInk }
    if p >= 20 { return Color(hex: 0xD49A00) }
    return AppColor.redInk
}

func formatCount(_ n: Int) -> String {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.locale = Locale(identifier: "en_US")
    return f.string(from: NSNumber(value: n)) ?? "\(n)"
}

struct PageTitleBlock: View {
    let kicker: String
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(kicker)
                .font(.system(size: 9.5, weight: .heavy))
                .foregroundColor(AppColor.brand.opacity(0.82))
                .kerned(1.5)
            Text(title).font(.system(size: AppTheme.style == "snow" && !AppTheme.isDark ? 30 : 25, weight: .heavy)).foregroundColor(AppColor.ink)
            Text(subtitle).font(.system(size: 11.5)).foregroundColor(AppColor.sub)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SectionHeaderBar: View {
    let title: String
    var hint: String? = nil
    var body: some View {
        HStack(spacing: 7) {
            RoundedRectangle(cornerRadius: 2).fill(AppColor.brand).frame(width: 3, height: 14)
            Text(title).font(.system(size: 14, weight: .heavy)).foregroundColor(AppColor.ink)
            Spacer()
            if let h = hint, !h.isEmpty {
                Text(h).font(.system(size: 10, weight: .bold)).foregroundColor(AppColor.sub)
            }
        }
        .padding(.horizontal, 2).padding(.top, 10).padding(.bottom, 7)
    }
}

struct MenuListRow: View {
    let icon: String
    var tint: Color = AppColor.brand
    var bg: Color = AppColor.brandSoft
    let title: String
    var subtitle: String = ""
    var tag: String? = nil
    var tagColor: Color = AppColor.blue
    var tagBg: Color = AppColor.blueBg
    var showChevron: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                IconTile(systemName: icon, tint: tint, bg: bg, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 13.5, weight: .heavy)).foregroundColor(AppColor.ink)
                    if !subtitle.isEmpty {
                        Text(subtitle).font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                            .lineLimit(2).multilineTextAlignment(.leading)
                    }
                }
                Spacer(minLength: 4)
                if let t = tag, !t.isEmpty {
                    Text(t).font(.system(size: 9, weight: .heavy)).foregroundColor(tagColor)
                        .padding(.horizontal, 6).padding(.vertical, 3)
                        .background(tagBg).clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                if showChevron {
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundColor(Color(hex: 0x93A5B5))
                }
            }
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct VinDetailSheet: View {
    let vin: String
    @Environment(\.presentationMode) var presentationMode
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 11) {
                IconTile(systemName: "car.fill", tint: AppColor.blue, bg: AppColor.blueBg, size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text("车架号 VIN").font(.system(size: 19, weight: .heavy)).foregroundColor(AppColor.ink)
                    Text("默认脱敏显示 · 可复制或长按选择").font(.system(size: 11)).foregroundColor(AppColor.sub)
                }
                Spacer()
            }
            AppCard(padding: 14, radius: 16) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("完整车架号").font(.system(size: 9.5, weight: .heavy)).foregroundColor(AppColor.sub).kerned(1.1)
                    Text(vin.isEmpty ? "未同步" : vin)
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundColor(AppColor.ink)
                        .kerned(1.2)
                        .textSelection(.enabled)
                    Text("长按可选中全部或部分字符；也可点下方按钮复制到剪贴板。")
                        .font(.system(size: 10)).foregroundColor(AppColor.sub)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack(spacing: 10) {
                SoftButton(title: "关闭", action: { presentationMode.wrappedValue.dismiss() }, bg: AppColor.bg, fg: AppColor.text2, height: 46)
                PrimaryButton(title: "复制车架号", action: {
                    UIPasteboard.general.string = vin
                    copied = true
                }, disabled: vin.isEmpty)
            }
            if copied {
                Text("已复制车架号").font(.system(size: 11, weight: .bold)).foregroundColor(AppColor.greenInk)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            Spacer()
        }
        .padding(18)
        .background(AppColor.bg.ignoresSafeArea())
    }
}

extension View {
    /// 字距兼容层：iOS 16+ 使用 kerning，iOS 15 忽略（视觉差异极小）。
    @ViewBuilder func kerned(_ value: CGFloat) -> some View {
        if #available(iOS 16.0, *) {
            kerning(value)
        } else {
            self
        }
    }
}
