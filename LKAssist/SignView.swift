import SwiftUI

struct SignView: View {
    @EnvironmentObject var model: AppModel

    private var timeBinding: Binding<Date> {
        Binding(get: {
            let f = DateFormatter(); f.dateFormat = "HH:mm"
            return f.date(from: model.autoSignTime) ?? Date()
        }, set: { newDate in
            let f = DateFormatter(); f.dateFormat = "HH:mm"
            model.setAutoSignTime(f.string(from: newDate))
        })
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                PageTitleBlock(kicker: "DAILY CHECK-IN", title: "签到", subtitle: "领克 App 每日签到 · 自动签到与分析")
                    .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 10)

                if !model.loggedIn {
                    HStack(spacing: 9) {
                        Image(systemName: "info.circle").foregroundColor(AppColor.brand)
                        Text("游客体验中 · 登录后可同步真实签到状态").font(.system(size: 12)).foregroundColor(AppColor.text2)
                        Spacer()
                        Button("去登录") { model.showLogin = true }
                            .font(.system(size: 12, weight: .bold)).foregroundColor(.white)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(AppColor.brand).clipShape(Capsule())
                    }
                    .padding(.horizontal, 11).padding(.vertical, 9)
                    .background(AppColor.brandSoft).clipShape(RoundedRectangle(cornerRadius: 14))
                    .padding(.horizontal, 16).padding(.bottom, 8)
                }

                AppCard(padding: 17, radius: 22) {
                    let weekly = min(7, max(model.streak, model.signedToday ? 1 : 0))
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("连续签到").font(.system(size: 11)).foregroundColor(AppColor.sub)
                            HStack(alignment: .firstTextBaseline, spacing: 4) {
                                Text("\(model.loggedIn ? model.streak : 6)").font(.system(size: 46, weight: .heavy)).foregroundColor(AppColor.ink).tracking(-1)
                                Text("天").font(.system(size: 15, weight: .bold)).foregroundColor(AppColor.text2)
                            }
                            HStack(spacing: 5) {
                                Image(systemName: model.signedToday ? "checkmark" : "clock").font(.system(size: 11, weight: .bold))
                                Text(model.signedToday ? "今日已签到" : "今日未签到").font(.system(size: 11, weight: .bold))
                            }
                            .foregroundColor(model.signedToday ? AppColor.greenInk : AppColor.orange)
                            .padding(.horizontal, 9).padding(.vertical, 5)
                            .background(model.signedToday ? AppColor.greenBg : AppColor.orangeBg).clipShape(Capsule())
                        }
                        Spacer()
                        ZStack {
                            Circle().stroke(AppColor.track, lineWidth: 8).frame(width: 94, height: 94)
                            Circle().trim(from: 0, to: CGFloat(weekly) / 7)
                                .stroke(LinearGradient(colors: [AppColor.brand, Color(hex: 0x62ADFF)], startPoint: .leading, endPoint: .trailing), style: StrokeStyle(lineWidth: 8, lineCap: .round))
                                .frame(width: 94, height: 94).rotationEffect(.degrees(-90))
                            VStack(spacing: 1) {
                                HStack(alignment: .firstTextBaseline, spacing: 1) {
                                    Text("\(weekly)").font(.system(size: 21, weight: .heavy)).foregroundColor(AppColor.ink)
                                    Text("/7").font(.system(size: 10, weight: .bold)).foregroundColor(AppColor.sub)
                                }
                                Text("本周").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                            }
                        }
                    }
                    Spacer().frame(height: 13)
                    Divider().background(AppColor.line)
                    Spacer().frame(height: 11)
                    HStack(spacing: 0) {
                        stat("累计签到", model.loggedIn ? "\(model.signTotal)" : "21", unit: "天")
                        stat("积分", "\(model.loggedIn ? model.points : 1260)")
                        stat("CO币", "\(model.loggedIn ? model.coCoins : 3280)")
                    }
                    Spacer().frame(height: 13)
                    PrimaryButton(title: model.signedToday ? "再次签到并查询" : (model.signing ? "签到中…" : "立即签到"),
                                  action: { Task { await model.signNow() } },
                                  disabled: !model.loggedIn || model.signing,
                                  loading: model.signing)
                }
                .padding(.horizontal, 16)

                VStack(alignment: .leading, spacing: 0) {
                    SectionTitle(title: "自动签到设置")
                    AppCard(padding: 15, radius: 18) {
                        Toggle(isOn: Binding(get: { model.autoSign }, set: { model.setAutoSign($0) })) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("每日自动签到").font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.ink)
                                Text("打开 App 时若已过设定时间且未签到，自动补签一次").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                            }
                        }
                        .toggleStyle(SwitchToggleStyle(tint: AppColor.brand))
                        Spacer().frame(height: 10)
                        Divider()
                        Spacer().frame(height: 10)
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("自动签到时间").font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.ink)
                                Text("iOS 不支持后台定时任务，只在打开 App 时补执行").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                            }
                            Spacer()
                            DatePicker("", selection: timeBinding, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                                .disabled(!model.autoSign)
                        }
                        Spacer().frame(height: 10)
                        Divider()
                        Spacer().frame(height: 10)
                        Toggle(isOn: Binding(get: { model.autoShare }, set: { model.setAutoShare($0) })) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("签到后自动分享").font(.system(size: 13, weight: .bold)).foregroundColor(AppColor.ink)
                                Text("iOS 端分享任务暂未移植，本轮仅保留开关与安卓端一致").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                            }
                        }
                        .toggleStyle(SwitchToggleStyle(tint: AppColor.brand))
                    }
                }
                .padding(.horizontal, 16).padding(.top, 2)

                HStack(alignment: .top, spacing: 7) {
                    Image(systemName: "info.circle.fill").font(.system(size: 13)).foregroundColor(AppColor.brand)
                    Text("签到数据来自领克云端。iOS 系统限制后台常驻与定时任务，自动签到只会在你打开 App 时补执行；持续稳定的后台自动签到请使用安卓端。")
                        .font(.system(size: 11)).foregroundColor(AppColor.sub).lineSpacing(4)
                }
                .padding(.horizontal, 22).padding(.top, 14)
                Spacer().frame(height: 18)
            }
        }
        .background(AppColor.bg.ignoresSafeArea())
    }

    private func stat(_ title: String, _ value: String, unit: String = "") -> some View {
        VStack(spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                Text(value).font(.system(size: 18, weight: .heavy)).foregroundColor(AppColor.ink)
                if !unit.isEmpty { Text(unit).font(.system(size: 9.5)).foregroundColor(AppColor.sub) }
            }
            Text(title).font(.system(size: 10)).foregroundColor(AppColor.sub)
        }
        .frame(maxWidth: .infinity)
    }
}
