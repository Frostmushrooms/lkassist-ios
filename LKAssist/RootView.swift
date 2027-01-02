import SwiftUI

struct RootView: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("ui_theme") private var uiTheme = "snow"

    var body: some View {
        ZStack(alignment: .bottom) {
            AppColor.bg.ignoresSafeArea()
            Group {
                if !model.disclaimerOk {
                    DisclaimerView()
                } else if uiTheme == "ink" {
                    InkRootView()
                } else if uiTheme == "sky" {
                    SkyRootView()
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
                        .padding(.bottom, 78)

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
            // 「全部控制」半屏面板（车窗 RWS / 空调 RCE），三套壳共用，蒙在页签栏之上（对齐安卓 Dialog 层级）
            if model.showAllControls {
                AllControlsSheet(onDismiss: { model.showAllControls = false })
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
        let snow = AppTheme.style == "snow" && !AppTheme.isDark
        return HStack(spacing: 0) {
            tabButton(0, "车辆", "car.fill")
            tabButton(1, "状态", "gauge")
            Button {
                model.selectedTab = 2
            } label: {
                VStack(spacing: 1) {
                    ZStack {
                        Circle().fill(LinearGradient(colors: [Color(hex: 0x62ADFF), AppColor.brand], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 50, height: 50)
                            .overlay(Circle().stroke(Color.white, lineWidth: 3))
                            .shadow(color: AppColor.brand.opacity(snow ? 0.42 : 0.3), radius: 8, x: 0, y: 4)
                        Image(systemName: "checkmark").font(.system(size: 20, weight: .bold)).foregroundColor(.white)
                    }
                    .offset(y: -5)
                    Text("签到").font(.system(size: 9.5, weight: model.selectedTab == 2 ? .bold : .semibold))
                        .foregroundColor(model.selectedTab == 2 ? AppColor.brand : AppColor.sub)
                        .offset(y: -2)
                }
                .frame(maxWidth: .infinity).frame(height: 64)
            }
            tabButton(3, "服务", "wrench.and.screwdriver.fill")
            tabButton(4, "我的", "person.fill")
        }
        .padding(.horizontal, 6)
        .frame(height: 64)
        .background(snow ? Color(hex: 0xFFFFFF, alpha: 0.95) : AppColor.card)
        .clipShape(RoundedRectangle(cornerRadius: 33, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 33, style: .continuous).stroke(snow ? Color.white : AppColor.border.opacity(0.85), lineWidth: 1))
        .shadow(color: Color.black.opacity(AppTheme.isDark ? 0.38 : 0.13), radius: 16, x: 0, y: 8)
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }

    private func tabButton(_ index: Int, _ title: String, _ icon: String) -> some View {
        let active = model.selectedTab == index
        return Button {
            model.selectedTab = index
        } label: {
            VStack(spacing: 2) {
                Image(systemName: icon).font(.system(size: 19))
                Text(title).font(.system(size: 9.5, weight: active ? .bold : .semibold))
            }
            .foregroundColor(active ? AppColor.brand : AppColor.sub)
            .frame(maxWidth: .infinity).frame(height: 50)
            .background(active ? AppColor.brandSoft.opacity(0.9) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(active ? RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(AppColor.brand.opacity(0.10), lineWidth: 1) : nil)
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
                        Image("AppLogo")
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 46, height: 46)
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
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
                    .background(AppColor.card)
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
