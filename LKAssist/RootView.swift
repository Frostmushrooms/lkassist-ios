import SwiftUI

struct RootView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ZStack(alignment: .bottom) {
            AppColor.bg.ignoresSafeArea()
            Group {
                switch model.selectedTab {
                case 0: VehicleView()
                case 1: StatusView()
                case 2: SignView()
                case 3: ServiceView()
                default: ProfileView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, 62)

            tabBar

            if let toast = model.toastText {
                VStack {
                    Spacer()
                    ToastView(text: toast, error: model.toastError)
                        .padding(.bottom, 86)
                        .transition(.opacity)
                }
                .animation(.easeInOut(duration: 0.2), value: model.toastText)
                .allowsHitTesting(false)
            }
        }
        .fullScreenCover(isPresented: $model.showLogin) {
            LoginView()
                .environmentObject(model)
        }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            tabButton(0, "车辆", "car.fill")
            tabButton(1, "状态", "gauge")
            Button {
                model.selectedTab = 2
            } label: {
                VStack(spacing: 2) {
                    ZStack {
                        Circle().fill(AppColor.brand).frame(width: 46, height: 46)
                            .shadow(color: AppColor.brand.opacity(0.3), radius: 6, x: 0, y: 3)
                        Image(systemName: "checkmark").font(.system(size: 20, weight: .bold)).foregroundColor(.white)
                    }
                    .offset(y: -8)
                    Text("签到").font(.system(size: 10, weight: .semibold)).foregroundColor(model.selectedTab == 2 ? AppColor.brand : AppColor.sub)
                        .offset(y: -6)
                }
                .frame(maxWidth: .infinity)
            }
            tabButton(3, "服务", "wrench.and.screwdriver.fill")
            tabButton(4, "我的", "person.fill")
        }
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(Color.white.shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: -2))
    }

    private func tabButton(_ index: Int, _ title: String, _ icon: String) -> some View {
        Button {
            model.selectedTab = index
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 19))
                Text(title).font(.system(size: 10, weight: .semibold))
            }
            .foregroundColor(model.selectedTab == index ? AppColor.brand : AppColor.sub)
            .frame(maxWidth: .infinity)
        }
    }
}
