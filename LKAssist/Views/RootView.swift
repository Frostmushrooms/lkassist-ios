import SwiftUI

final class AppModel: ObservableObject {
    @Published var selectedTab: Int = 0
    @Published var showLogin: Bool = false
}

struct RootView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(hex: 0xF3F5F8).ignoresSafeArea()
            VStack(spacing: 0) {
                Text("冰霜车助 iOS")
                    .font(.system(size: 24, weight: .heavy))
                    .foregroundColor(Color(hex: 0x101418))
                    .padding(.top, 24)
                Spacer()
                Text("正在构建核心功能…")
                    .font(.system(size: 13))
                    .foregroundColor(Color(hex: 0x6B7785))
                Spacer()
            }
            HStack {
                tabButton(0, "车辆", "car.fill")
                tabButton(1, "状态", "gauge")
                tabButton(2, "签到", "checkmark.circle.fill")
                tabButton(3, "服务", "wrench.and.screwdriver")
                tabButton(4, "我的", "person")
            }
            .padding(.horizontal, 8)
            .padding(.top, 8)
            .padding(.bottom, 4)
            .background(Color.white.shadow(.drop(color: Color.black.opacity(0.06), radius: 8, y: -2)))
        }
    }

    private func tabButton(_ index: Int, _ title: String, _ icon: String) -> some View {
        Button { model.selectedTab = index } label: {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 20))
                Text(title).font(.system(size: 10, weight: .semibold))
            }
            .foregroundColor(model.selectedTab == index ? Color(hex: 0x1F5FD1) : Color(hex: 0x6B7785))
            .frame(maxWidth: .infinity)
        }
    }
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
