import SwiftUI

struct RootView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ZStack(alignment: .bottom) {
            AppColor.bg.ignoresSafeArea()
            Group {
                if !model.disclaimerOk {
                    DisclaimerView()
                } else {
                    ZStack(alignment: .bottom) {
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
                }
            }
            if !model.disclaimerOk, let toast = model.toastText {
                VStack {
                    Spacer()
                    ToastView(text: toast, error: model.toastError).padding(.bottom, 40)
                }
                .allowsHitTesting(false)
            }
        }
        .fullScreenCover(isPresented: $model.showLogin) {
            LoginView()
                .environmentObject(model)
        }
        .fullScreenCover(isPresented: $model.showFuelLog, onDismiss: { model.closeFuelLog() }) {
            FuelLogView()
                .environmentObject(model)
        }
        .onOpenURL { url in
            model.handleDeepLink(url)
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
                        Circle().fill(LinearGradient(colors: [Color(hex: 0x0A70B0), Color(hex: 0x38A7E2)], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 46, height: 46)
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

struct DisclaimerView: View {
    @EnvironmentObject var model: AppModel

    private let items: [(String, String)] = [
        ("1", "本应用为车友技术交流作品，非领克官方项目，与领克汽车无关联。"),
        ("2", "车辆远程控制受网络、车辆状态与官方接口影响，请确认车辆停在安全位置后再操作，并自行评估使用风险。"),
        ("3", "账号凭据与车辆数据只保存在本机，不会上传到第三方服务器；应用不收集通讯录、位置、相册等信息。"),
        ("4", "车辆状态、签到、保养与行车记录数据均来自领克云端接口，仅用于本人账号下的车辆；部分字段受官方接口限制可能暂未返回。"),
        ("5", "使用即表示你理解并接受以上说明。")
    ]

    var body: some View {
        ZStack {
            AppColor.bg.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 13, style: .continuous)
                                .fill(LinearGradient(colors: [Color(hex: 0x0967A7), Color(hex: 0x58C7F1)], startPoint: .topLeading, endPoint: .bottomTrailing))
                            Image(systemName: "car.side.fill").font(.system(size: 21, weight: .bold)).foregroundColor(.white)
                        }
                        .frame(width: 46, height: 46)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("冰霜随行").font(.system(size: 20, weight: .heavy)).foregroundColor(AppColor.ink)
                            Text("使用前须知").font(.system(size: 11)).foregroundColor(AppColor.sub)
                        }
                        Spacer()
                    }
                    .padding(.top, 24)

                    Text("请先阅读以下说明，再开始使用冰霜随行")
                        .font(.system(size: 13, weight: .semibold)).foregroundColor(AppColor.text2)
                        .padding(.top, 4)

                    VStack(spacing: 0) {
                        ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                            HStack(alignment: .top, spacing: 10) {
                                Text(item.0)
                                    .font(.system(size: 11, weight: .heavy)).foregroundColor(.white)
                                    .frame(width: 22, height: 22).background(AppColor.brand).clipShape(Circle())
                                Text(item.1)
                                    .font(.system(size: 12.5)).foregroundColor(AppColor.text2).lineSpacing(4)
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 12)
                            if idx < items.count - 1 { Divider() }
                        }
                    }
                    .padding(.horizontal, 14)
                    .background(Color.white)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(AppColor.line, lineWidth: 1))

                    PrimaryButton(title: "已读并了解", action: { model.acceptDisclaimer() })
                        .padding(.top, 6)
                    Spacer().frame(height: 24)
                }
                .padding(.horizontal, 20)
            }
        }
    }
}
