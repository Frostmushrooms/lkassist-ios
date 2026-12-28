import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var model: AppModel
    @State private var showAbout = false
    @State private var webTarget: WebTarget?
    @State private var showLogoutConfirm = false

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                HStack {
                    Text("我的").font(.system(size: 25, weight: .heavy)).foregroundColor(AppColor.ink)
                    Spacer()
                }
                .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 10)

                if model.loggedIn {
                    AppCard(padding: 15, radius: 20) {
                        HStack(spacing: 11) {
                            ZStack {
                                Circle().fill(AppColor.brandSoft).frame(width: 48, height: 48)
                                Text("领").font(.system(size: 20, weight: .heavy)).foregroundColor(AppColor.brand)
                            }
                            VStack(alignment: .leading, spacing: 3) {
                                Text(maskPhone(model.phone)).font(.system(size: 16, weight: .heavy)).foregroundColor(AppColor.ink)
                                Text("\(model.vehicle.model) · \(model.vehicle.plate.isEmpty ? "未绑定车牌" : model.vehicle.plate)")
                                    .font(.system(size: 11.5)).foregroundColor(AppColor.sub)
                            }
                            Spacer()
                            PillText(text: "已登录", color: AppColor.greenInk, bg: AppColor.greenBg)
                        }
                    }
                    .padding(.horizontal, 16)
                } else {
                    AppCard(padding: 15, radius: 20) {
                        HStack(spacing: 11) {
                            ZStack {
                                Circle().fill(AppColor.brandSoft).frame(width: 48, height: 48)
                                Text("游").font(.system(size: 20, weight: .heavy)).foregroundColor(AppColor.brand)
                            }
                            VStack(alignment: .leading, spacing: 3) {
                                Text("游客体验").font(.system(size: 16, weight: .heavy)).foregroundColor(AppColor.ink)
                                Text("先逛逛，觉得好用再登录").font(.system(size: 11.5)).foregroundColor(AppColor.sub)
                            }
                            Spacer()
                            Button("去登录") { model.showLogin = true }
                                .font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                                .padding(.horizontal, 13).padding(.vertical, 8)
                                .background(AppColor.brand).clipShape(Capsule())
                        }
                    }
                    .padding(.horizontal, 16)
                }

                VStack(spacing: 10) {
                    menuCard {
                        menuRow("person.text.rectangle", AppColor.brand, AppColor.brandSoft, "账号与安全",
                                model.loggedIn ? "已保存账号 · 本机钥匙串记住密码" : "登录后查看账号信息") {
                            if !model.loggedIn { model.showLogin = true } else { model.toast("凭据仅保存在本机钥匙串") }
                        }
                        Divider().padding(.leading, 52)
                        menuRow("clock.arrow.circlepath", AppColor.orange, AppColor.orangeBg, "自动签到",
                                "iOS 打开 App 时按时间自动补签") { model.selectedTab = 2 }
                    }
                    menuCard {
                        menuRow("arrow.down.circle", AppColor.greenInk, AppColor.greenBg, "检查更新",
                                "发现新版本会提示下载新版 IPA") { model.toast("当前 iOS 0.2.0 · 对齐安卓 0.3.1，更新请下载新版 IPA") }
                        Divider().padding(.leading, 52)
                        menuRow("info.circle", AppColor.blue, AppColor.blueBg, "关于冰霜车助", "免责声明 · 用户协议 · 隐私政策") { showAbout = true }
                    }
                    if model.loggedIn {
                        AppCard(padding: 0, radius: 16) {
                            Button(action: { showLogoutConfirm = true }) {
                                Text("退出登录").font(.system(size: 14, weight: .bold)).foregroundColor(AppColor.redInk)
                                    .frame(maxWidth: .infinity).frame(height: 48)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    Text(model.loggedIn ? "登录凭据仅保存在本机 · 不会上传第三方" : "游客模式不请求云端接口、不保存账号信息\n随时可以点击上方按钮登录")
                        .font(.system(size: 10.5)).foregroundColor(AppColor.sub).multilineTextAlignment(.center).padding(.top, 4)
                }
                .padding(.top, 10)
                Spacer().frame(height: 18)
            }
        }
        .background(AppColor.bg.ignoresSafeArea())
        .sheet(isPresented: $showAbout) {
            AboutView()
        }
        .sheet(item: $webTarget) { t in
            OfficialWebPage(title: t.title, urlString: t.url)
        }
        .alert("确认退出登录？", isPresented: $showLogoutConfirm) {
            Button("取消", role: .cancel) {}
            Button("退出登录", role: .destructive) { model.logout() }
        } message: {
            Text("退出后将清除本机保存的登录凭据与密码，并回到游客体验模式。")
        }
    }

    private func menuCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .padding(.horizontal, 14).padding(.vertical, 4)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(AppColor.line, lineWidth: 1))
            .padding(.horizontal, 16)
    }

    private func menuRow(_ icon: String, _ tint: Color, _ bg: Color, _ title: String, _ sub: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                IconTile(systemName: icon, tint: tint, bg: bg, size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 13.5, weight: .bold)).foregroundColor(AppColor.ink)
                    Text(sub).font(.system(size: 10.5)).foregroundColor(AppColor.sub).lineLimit(2)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundColor(AppColor.sub)
            }
            .padding(.vertical, 10)
        }
    }
}

private struct AboutView: View {
    @Environment(\.presentationMode) var presentationMode
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack {
                    Text("关于冰霜车助").font(.system(size: 20, weight: .heavy)).foregroundColor(AppColor.ink)
                    Spacer()
                    Button("关闭") { presentationMode.wrappedValue.dismiss() }
                        .font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.brand)
                }
                AppCard(padding: 15, radius: 16) {
                    Text("冰霜车助 iOS 0.2.0").font(.system(size: 15, weight: .heavy)).foregroundColor(AppColor.ink)
                    Text("对齐安卓 0.3.1 功能：密码/验证码登录、极验滑块、云端车况与发动机舱状态、远程解锁/锁车/鸣笛/闪灯/启动/熄火、全系 360 车图、定位导航、签到与积分/CO币、官方售后页面。")
                        .font(.system(size: 12)).foregroundColor(AppColor.sub).lineSpacing(4).padding(.top, 6)
                    Text("OBD 蓝牙：iPhone 不支持经典蓝牙 SPP，仅安卓端提供 OBD 诊断。iOS 后台定时任务受限，自动签到只在打开 App 时补执行。")
                        .font(.system(size: 12)).foregroundColor(AppColor.sub).lineSpacing(4).padding(.top, 6)
                    Text("免责声明：车辆状态、车控、签到与售后数据均来自领克云端接口，仅用于本人账号下的车辆；实际以车机与官方 App 为准。OBD 与自动签到等操作风险由用户自行承担。")
                        .font(.system(size: 11.5)).foregroundColor(AppColor.sub).lineSpacing(4).padding(.top, 6)
                }
                AppCard(padding: 0, radius: 16) {
                    Link("用户协议 / 隐私政策（领克官网）", destination: URL(string: "https://www.lynkco.com.cn/zh-cn/privacy")!)
                        .font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.brand)
                        .frame(maxWidth: .infinity).frame(height: 46)
                }
                Spacer()
            }
            .padding(18)
        }
        .background(AppColor.bg.ignoresSafeArea())
    }
}
