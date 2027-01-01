import SwiftUI
import UIKit

struct ProfileView: View {
    @EnvironmentObject var model: AppModel
    @State private var showAbout = false
    @State private var showLogoutConfirm = false
    @State private var showAccount = false
    @State private var showVin = false
    @State private var showExport = false
    @State private var showAppearance = false
    @AppStorage("ui_theme") private var uiTheme = "snow"

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                PageTitleBlock(kicker: "ACCOUNT", title: "我的", subtitle: "账号、车辆与偏好设置")
                    .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 10)

                if model.loggedIn {
                    AppCard(padding: 15, radius: 22) {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle().fill(LinearGradient(colors: [Color(hex: 0x0A70B0), Color(hex: 0x38A7E2)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 52, height: 52)
                                    if let u = URL(string: model.avatarUrl), !model.avatarUrl.isEmpty {
                                        AsyncImage(url: u) { img in
                                            img.resizable().aspectRatio(contentMode: .fill)
                                        } placeholder: {
                                            Text(avatarLetter).font(.system(size: 21, weight: .heavy)).foregroundColor(.white)
                                        }
                                        .frame(width: 52, height: 52).clipShape(Circle())
                                    } else {
                                        Text(avatarLetter).font(.system(size: 21, weight: .heavy)).foregroundColor(.white)
                                    }
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(displayName).font(.system(size: 17, weight: .heavy)).foregroundColor(AppColor.ink)
                                        PillText(text: "已登录", color: AppColor.greenInk, bg: AppColor.greenBg)
                                    }
                                    Text("登录账号 \(maskPhone(model.phone))").font(.system(size: 11)).foregroundColor(AppColor.sub)
                                }
                                Spacer()
                            }
                            HStack(spacing: 8) {
                                Text(model.vehicle.model).font(.system(size: 11, weight: .heavy)).foregroundColor(AppColor.ink)
                                    .padding(.horizontal, 8).padding(.vertical, 4).background(AppColor.bg).clipShape(RoundedRectangle(cornerRadius: 7))
                                Text(model.vehicle.plate.isEmpty ? "未绑定车牌" : model.vehicle.plate)
                                    .font(.system(size: 11, weight: .semibold)).foregroundColor(AppColor.text2)
                                Spacer()
                            }
                            Button { showVin = true } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "number").font(.system(size: 11, weight: .bold)).foregroundColor(AppColor.brand)
                                    Text("VIN \(maskVin(model.vehicle.vin))").font(.system(size: 11, weight: .semibold)).foregroundColor(AppColor.sub)
                                    Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold)).foregroundColor(AppColor.sub)
                                    Spacer()
                                }
                                .padding(.horizontal, 10).padding(.vertical, 8)
                                .background(AppColor.bg).clipShape(RoundedRectangle(cornerRadius: 11))
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .onTapGesture { showAccount = true } // 点头像卡打开账号弹窗（与安卓 1.1.22 一致）

                    HStack(spacing: 9) {
                        statCard("连续签到", "\(model.streak)", "天")
                        statCard("累计签到", "\(model.signTotal)", "天")
                        statCard("积分", "\(model.points)", "签到积分")
                    }
                    .padding(.horizontal, 16).padding(.top, 10)
                } else {
                    AppCard(padding: 15, radius: 22) {
                        VStack(alignment: .leading, spacing: 11) {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle().fill(AppColor.brandSoft).frame(width: 52, height: 52)
                                    Text("游").font(.system(size: 21, weight: .heavy)).foregroundColor(AppColor.brand)
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text("游客体验").font(.system(size: 17, weight: .heavy)).foregroundColor(AppColor.ink)
                                        PillText(text: "未登录", color: AppColor.sub, bg: AppColor.bg)
                                    }
                                    Text("先逛逛，觉得好用再登录").font(.system(size: 11)).foregroundColor(AppColor.sub)
                                }
                                Spacer()
                            }
                            Button { model.showLogin = true } label: {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("登录 / 注册领克账号").font(.system(size: 13.5, weight: .heavy)).foregroundColor(.white)
                                    Text("同步真实车况，开启远程车控与自动签到").font(.system(size: 10.5)).foregroundColor(.white.opacity(0.88))
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(LinearGradient(colors: [Color(hex: 0x0A70B0), Color(hex: 0x38A7E2)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }

                VStack(alignment: .leading, spacing: 10) {
                    SectionHeaderBar(title: "账号与车辆")
                    AppCard(padding: 0, radius: 20) {
                        VStack(spacing: 0) {
                            MenuListRow(icon: "person.text.rectangle", tint: AppColor.brand, bg: AppColor.brandSoft,
                                        title: "账号与安全",
                                        subtitle: model.loggedIn ? "已保存账号 · 本机钥匙串记住密码" : "登录后查看账号信息") {
                                if !model.loggedIn { model.showLogin = true } else { showAccount = true }
                            }
                            Divider().padding(.leading, 58)
                            MenuListRow(icon: "clock.arrow.circlepath", tint: AppColor.orange, bg: AppColor.orangeBg,
                                        title: "自动签到", subtitle: "iOS 打开 App 时按时间自动补签") { model.selectedTab = 2 }
                            if model.loggedIn {
                                Divider().padding(.leading, 58)
                                MenuListRow(icon: "number", tint: AppColor.blue, bg: AppColor.blueBg,
                                            title: "车架号 VIN", subtitle: "查看完整 VIN 并复制") { showVin = true }
                            }
                            Divider().padding(.leading, 58)
                            MenuListRow(icon: "fuelpump.fill", tint: AppColor.greenInk, bg: AppColor.greenBg,
                                        title: "油耗记录", subtitle: model.fuelRecords.isEmpty ? "还没有记录 · 记一笔真实油耗" : "\(model.fuelRecords.count) 条本机记录") {
                                model.openFuelLog(startForm: model.fuelRecords.isEmpty)
                            }
                        }
                        .padding(.horizontal, 14).padding(.vertical, 2)
                    }

                    SectionHeaderBar(title: "应用与支持")
                    AppCard(padding: 0, radius: 20) {
                        VStack(spacing: 0) {
                            MenuListRow(icon: "square.grid.2x2.fill", tint: AppColor.blue, bg: AppColor.blueBg,
                                        title: "桌面小组件", subtitle: "车况续航 / 下次保养 / 实际油耗 / 停车位置") {
                                model.toast("在 iPhone 桌面长按空白处 → 添加小组件 → 搜索「冰霜随行」")
                            }
                            Divider().padding(.leading, 58)
                            MenuListRow(icon: "bubble.left.and.bubble.right.fill", tint: AppColor.brand, bg: AppColor.brandSoft,
                                        title: "QQ 交流群", subtitle: "1121650239 · 点击复制群号") {
                                UIPasteboard.general.string = "1121650239"
                                model.toast("已复制 QQ 群号：1121650239")
                            }
                            Divider().padding(.leading, 58)
                            MenuListRow(icon: "circle.lefthalf.filled", tint: AppColor.orange, bg: AppColor.orangeBg,
                                        title: "外观与主题", subtitle: themeName + (uiTheme == "ink" ? " · 固定深色" : " · 固定浅色")) {
                                showAppearance = true
                            }
                            Divider().padding(.leading, 58)
                            MenuListRow(icon: "square.and.arrow.up", tint: AppColor.blue, bg: AppColor.blueBg,
                                        title: "导出我的数据", subtitle: "导出手动保养计划/履历与油耗记录") {
                                showExport = true
                            }
                            Divider().padding(.leading, 58)
                            MenuListRow(icon: "arrow.down.circle", tint: AppColor.greenInk, bg: AppColor.greenBg,
                                        title: "检查更新", subtitle: "当前 iOS \(AppVersionInfo.display)") {
                                model.toast("当前 iOS \(AppVersionInfo.display) · 更新请下载新版 IPA 覆盖安装")
                            }
                            Divider().padding(.leading, 58)
                            MenuListRow(icon: "info.circle", tint: AppColor.blue, bg: AppColor.blueBg,
                                        title: "关于冰霜随行", subtitle: "免责声明 · 用户协议 · 隐私政策") { showAbout = true }
                        }
                        .padding(.horizontal, 14).padding(.vertical, 2)
                    }

                    // 退出登录已移入头像/账号弹窗（与安卓 1.1.22 一致，防误触）
                    Text(model.loggedIn ? "登录凭据仅保存在本机 · 不会上传第三方" : "游客模式不请求云端接口、不保存账号信息\n随时可以点击上方按钮登录")
                        .font(.system(size: 10.5)).foregroundColor(AppColor.sub).multilineTextAlignment(.center).frame(maxWidth: .infinity)
                        .padding(.top, 4)
                    Spacer().frame(height: 20)
                }
                .padding(.horizontal, 16).padding(.top, 4)
            }
        }
        .background(AppColor.bg.ignoresSafeArea())
        .sheet(isPresented: $showAbout) { AboutView() }
        .sheet(isPresented: $showVin) { VinDetailSheet(vin: model.vehicle.vin) }
        .sheet(isPresented: $showExport) { ActivitySheet(items: [DataExport.buildText()]) }
        .sheet(isPresented: $showAppearance) { AppearanceModeSheet() }
        .sheet(isPresented: $showAccount) { AccountInfoSheet(onLogout: { showAccount = false; showLogoutConfirm = true }).environmentObject(model) }
        .alert("确认退出登录？", isPresented: $showLogoutConfirm) {
            Button("取消", role: .cancel) {}
            Button("退出登录", role: .destructive) { model.logout() }
        } message: {
            Text("退出后将清除本机保存的登录凭据与密码，并回到游客体验模式。")
        }
    }

    private var themeName: String {
        switch uiTheme {
        case "ink": return "墨夜"
        case "glacier": return "冰川仪表"
        case "sky": return "晴空"
        default: return "雪境"
        }
    }

    private var displayName: String {
        let n = model.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !n.isEmpty { return n }
        return "领克车主"
    }

    private var avatarLetter: String {
        let n = displayName
        return String(n.prefix(1)).uppercased()
    }

    private func statCard(_ title: String, _ value: String, _ sub: String) -> some View {
        AppCard(padding: 12, radius: 18) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 9.5)).foregroundColor(AppColor.sub)
                Text(value).font(.system(size: 16, weight: .heavy)).foregroundColor(AppColor.ink).lineLimit(1).minimumScaleFactor(0.7)
                Text(sub).font(.system(size: 8.5)).foregroundColor(AppColor.sub).lineLimit(1)
            }
        }
    }
}

private struct AboutView: View {
    @Environment(\.presentationMode) var presentationMode
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack {
                    Text("关于冰霜随行").font(.system(size: 20, weight: .heavy)).foregroundColor(AppColor.ink)
                    Spacer()
                    Button("关闭") { presentationMode.wrappedValue.dismiss() }
                        .font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.brand)
                }
                AppCard(padding: 15, radius: 16) {
                    Text("冰霜随行 iOS \(AppVersionInfo.display)").font(.system(size: 15, weight: .heavy)).foregroundColor(AppColor.ink)
                    Text("冰霜随行 iOS \(AppVersionInfo.short)：全新冰蓝视觉与图标、密码/验证码登录与极验滑块、云端车况与发动机舱状态、远程解锁/锁车/鸣笛/闪灯/启动/熄火、全系 360 车图、定位导航、签到与积分/CO币、保养概览与原生维保履历、油耗记录（加满法计算/趋势/编辑删除）、车架号完整查看与复制、原生售后预约/进度/记录/服务商城与保养标准。")
                        .font(.system(size: 12)).foregroundColor(AppColor.sub).lineSpacing(4).padding(.top, 6)
                    Text("桌面小组件：iOS 提供车况续航、下次保养、实际油耗、停车位置四个小组件（小/中尺寸）；首次使用请在桌面长按空白处添加。")
                        .font(.system(size: 12)).foregroundColor(AppColor.sub).lineSpacing(4).padding(.top, 6)
                    Text("说明：iPhone 不支持经典蓝牙 SPP，OBD 诊断仅在安卓端提供；iOS 后台定时任务受限，自动签到只在打开 App 时补执行。")
                        .font(.system(size: 12)).foregroundColor(AppColor.sub).lineSpacing(4).padding(.top, 6)
                    Text("免责声明：车辆状态、车控、签到与售后数据均来自领克云端接口，仅用于本人账号下的车辆；实际以车机与官方 App 为准。相关操作风险由用户自行承担。")
                        .font(.system(size: 11.5)).foregroundColor(AppColor.sub).lineSpacing(4).padding(.top, 6)
                }
                AppCard(padding: 0, radius: 16) {
                    VStack(spacing: 0) {
                        Button {
                            UIPasteboard.general.string = "1121650239"
                        } label: {
                            Text("QQ 交流群：1121650239（点击复制）").font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.brand)
                                .frame(maxWidth: .infinity).frame(height: 44)
                        }
                        Divider().padding(.leading, 14)
                        Link("用户协议 / 隐私政策（领克官网）", destination: URL(string: "https://www.lynkco.com.cn/zh-cn/privacy")!)
                        .font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.brand)
                        .frame(maxWidth: .infinity).frame(height: 46)
                    }
                }
                Spacer()
            }
            .padding(18)
        }
        .background(AppColor.bg.ignoresSafeArea())
    }
}

// MARK: - 账号与安全弹窗（与安卓 1.1.22 一致：退出登录移入弹窗，防误触）
private struct AccountInfoSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.presentationMode) var presentationMode
    @State private var showVin = false
    let onLogout: () -> Void

    private var nickName: String {
        let n = model.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? "领克车主" : n
    }
    private var boundVehicle: String {
        if !model.vehicle.plate.isEmpty { return model.vehicle.plate }
        if !model.vehicle.model.isEmpty { return model.vehicle.model }
        return "未同步"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("账号与安全").font(.system(size: 19, weight: .heavy)).foregroundColor(AppColor.ink)
                        Text("凭据仅保存在本机，用于向领克云端请求本人车辆数据").font(.system(size: 11)).foregroundColor(AppColor.sub)
                    }
                    Spacer()
                }
                AppCard(padding: 0, radius: 16) {
                    VStack(spacing: 0) {
                        AccountKvRow(label: "账号昵称", value: nickName)
                        Divider().padding(.leading, 14)
                        AccountKvRow(label: "登录手机号", value: maskPhone(model.phone))
                        Divider().padding(.leading, 14)
                        AccountKvRow(label: "登录方式", value: "领克账号中心")
                        Divider().padding(.leading, 14)
                        AccountKvRow(label: "登录状态", value: model.loggedIn ? "已登录" : "未登录")
                        Divider().padding(.leading, 14)
                        AccountKvRow(label: "绑定车辆", value: boundVehicle)
                        Divider().padding(.leading, 14)
                        AccountKvRow(label: "VIN", value: model.vehicle.vin.isEmpty ? "未同步" : maskVin(model.vehicle.vin)) {
                            if !model.vehicle.vin.isEmpty { showVin = true }
                        }
                    }
                    .padding(.vertical, 2)
                }
                if model.loggedIn {
                    Button(action: onLogout) {
                        Text("退出登录").font(.system(size: 14, weight: .heavy)).foregroundColor(AppColor.redInk)
                            .frame(maxWidth: .infinity).frame(height: 48)
                            .background(AppColor.redBg).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(PlainButtonStyle())
                }
                Button(action: { presentationMode.wrappedValue.dismiss() }) {
                    Text("关闭").font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.text2)
                        .frame(maxWidth: .infinity).frame(height: 46)
                        .background(AppColor.bg).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(PlainButtonStyle())
                Text("点击「退出登录」后还会再弹出确认，防止误触")
                    .font(.system(size: 10)).foregroundColor(AppColor.sub)
            }
            .padding(18)
        }
        .background(AppColor.bg.ignoresSafeArea())
        .sheet(isPresented: $showVin) { VinDetailSheet(vin: model.vehicle.vin) }
    }
}

private struct AccountKvRow: View {
    let label: String
    let value: String
    var onTap: (() -> Void)? = nil
    var body: some View {
        Button(action: { onTap?() }) {
            HStack(spacing: 6) {
                Text(label).font(.system(size: 12)).foregroundColor(AppColor.sub)
                Spacer()
                Text(value).font(.system(size: 12.5, weight: .bold)).foregroundColor(AppColor.ink).lineLimit(1)
                if onTap != nil {
                    Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold)).foregroundColor(AppColor.sub)
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(onTap == nil)
    }
}
