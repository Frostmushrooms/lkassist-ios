import SwiftUI

struct LoginView: View {
    @EnvironmentObject var model: AppModel
    @State private var mode = "password"
    @State private var phone: String = Store.savedPhone
    @State private var password: String = ""
    @State private var code: String = ""
    @State private var showPassword = false
    @State private var rememberPassword = true
    @State private var agree = false
    @State private var phoneError: String?
    @State private var passwordError: String?
    @State private var smsError: String?
    @State private var smsMessage: String?
    @State private var busy = false
    @State private var sendingSms = false
    @State private var countdown = 0
    @State private var certifyId = ""
    @State private var captchaConfig: String?
    @State private var captchaScene = "passwordLogin"
    @State private var captchaBusy = false
    @State private var showWeb = false
    @State private var webTitle = ""
    @State private var webURL = ""

    var body: some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 10) {
                        Button(action: { model.showLogin = false }) {
                            Image(systemName: "chevron.left").font(.system(size: 16, weight: .bold)).foregroundColor(AppColor.brand)
                                .frame(width: 38, height: 38).background(Color.white).clipShape(Circle())
                                .overlay(Circle().stroke(AppColor.border, lineWidth: 1))
                        }
                        Text("登录").font(.system(size: 14, weight: .bold)).foregroundColor(AppColor.text2)
                        Spacer()
                    }
                    .padding(.top, 12)
                    Spacer().frame(height: 14)
                    HStack(spacing: 11) {
                        Image("AppLogo")
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 48, height: 48)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("冰霜随行").font(.system(size: 19, weight: .heavy)).foregroundColor(AppColor.ink)
                            Text("把爱车装进手机里").font(.system(size: 11)).foregroundColor(AppColor.sub)
                        }
                        Spacer()
                    }
                    Spacer().frame(height: 14)
                    Text("登录你的\n领克账号").font(.system(size: 28, weight: .heavy)).foregroundColor(AppColor.ink).lineSpacing(2)
                    Spacer().frame(height: 8)
                    Text("登录后同步真实车辆状态，并解锁远程车控与自动签到。").font(.system(size: 12.5)).foregroundColor(AppColor.sub)
                    Spacer().frame(height: 16)

                    HStack(spacing: 4) {
                        modeButton("password", "密码登录")
                        modeButton("code", "验证码登录")
                    }
                    .padding(4)
                    .background(Color(hex: 0xE7EDF4))
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    Spacer().frame(height: 12)

                    AppCard(padding: 15, radius: 22) {
                        Text(mode == "password" ? "领克账号" : "手机号")
                            .font(.system(size: 11)).foregroundColor(AppColor.sub)
                            .padding(.bottom, 5)
                        HStack(spacing: 8) {
                            if mode == "code" {
                                Text("+86").font(.system(size: 14, weight: .bold)).foregroundColor(AppColor.text2)
                                Rectangle().fill(Color(hex: 0xD4E2EE)).frame(width: 1, height: 20)
                            }
                            TextField(mode == "password" ? "请输入领克账号（手机号）" : "请输入手机号", text: Binding(
                                get: { phone },
                                set: { phone = String($0.filter { $0.isNumber }.prefix(11)); phoneError = nil; model.authError = nil }
                            ))
                            .keyboardType(.numberPad)
                            .font(.system(size: 15, weight: .medium))
                        }
                        .padding(.horizontal, 13).frame(height: 50)
                        .background(Color(hex: 0xF4F8FB))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(phoneError != nil ? AppColor.red : Color(hex: 0xE0EBF3), lineWidth: 1))
                        if let e = phoneError { Text(e).font(.system(size: 11.5)).foregroundColor(AppColor.redInk).padding(.top, 6) }

                        Spacer().frame(height: 11)
                        if mode == "password" {
                            Text("登录密码").font(.system(size: 11)).foregroundColor(AppColor.sub).padding(.bottom, 5)
                            HStack(spacing: 8) {
                                Group {
                                    if showPassword {
                                        TextField("请输入领克 App 登录密码", text: Binding(
                                            get: { password },
                                            set: { password = String($0.prefix(40)); passwordError = nil; model.authError = nil }
                                        ))
                                    } else {
                                        SecureField("请输入领克 App 登录密码", text: Binding(
                                            get: { password },
                                            set: { password = String($0.prefix(40)); passwordError = nil; model.authError = nil }
                                        ))
                                    }
                                }
                                .font(.system(size: 15, weight: .medium))
                                .padding(.horizontal, 13).frame(height: 50)
                                .background(Color(hex: 0xF4F8FB))
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0xE0EBF3), lineWidth: 1))
                                Button(showPassword ? "隐藏" : "显示") { showPassword.toggle() }
                                    .font(.system(size: 12, weight: .bold)).foregroundColor(AppColor.brand)
                            }
                            if let e = passwordError { Text(e).font(.system(size: 11.5)).foregroundColor(AppColor.redInk).padding(.top, 7) }
                            Spacer().frame(height: 10)
                            Button(action: { rememberPassword.toggle() }) {
                                HStack(alignment: .top, spacing: 7) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 5).fill(rememberPassword ? AppColor.brand : Color.white).frame(width: 17, height: 17)
                                        RoundedRectangle(cornerRadius: 5).stroke(rememberPassword ? AppColor.brand : Color(hex: 0xA9BECE), lineWidth: 1.5).frame(width: 17, height: 17)
                                        if rememberPassword { Image(systemName: "checkmark").font(.system(size: 9, weight: .heavy)).foregroundColor(.white) }
                                    }
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text("记住密码并自动登录").font(.system(size: 12, weight: .semibold)).foregroundColor(AppColor.text2)
                                        Text("密码使用本机钥匙串加密保存，仅用于下次自动登录").font(.system(size: 10)).foregroundColor(AppColor.sub)
                                    }
                                    Spacer()
                                }
                            }
                            if let e = model.authError {
                                Text(e).font(.system(size: 11.5)).foregroundColor(AppColor.redInk).padding(.top, 7).lineSpacing(3)
                            }
                            Spacer().frame(height: 13)
                            PrimaryButton(title: busy || model.authLoading ? "正在登录…" : "登录", action: startPasswordLogin,
                                          disabled: !(agree && phone.count == 11 && !password.isEmpty && !busy), loading: model.authLoading)
                        } else {
                            Text("短信验证码").font(.system(size: 11)).foregroundColor(AppColor.sub).padding(.bottom, 5)
                            HStack(spacing: 8) {
                                TextField("请输入 6 位验证码", text: Binding(
                                    get: { code },
                                    set: { code = String($0.filter { $0.isNumber }.prefix(6)); smsError = nil; model.authError = nil }
                                ))
                                .keyboardType(.numberPad).font(.system(size: 15, weight: .medium))
                                .padding(.horizontal, 13).frame(height: 50)
                                .background(Color(hex: 0xF4F8FB)).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color(hex: 0xE0EBF3), lineWidth: 1))
                                let canSend = !sendingSms && countdown == 0
                                Button(action: { startSms() }) {
                                    Text(sendingSms ? "获取中…" : countdown > 0 ? "重新获取 \(countdown)s" : "获取验证码")
                                        .font(.system(size: 12.5, weight: .bold))
                                        .foregroundColor(canSend ? AppColor.brand : AppColor.sub)
                                        .padding(.horizontal, 11).frame(height: 50)
                                        .background(canSend ? AppColor.brandSoft : Color(hex: 0xE7EEF3))
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .disabled(!canSend)
                            }
                            if let e = smsError { Text(e).font(.system(size: 11.5)).foregroundColor(AppColor.redInk).padding(.top, 7) }
                            else if let m = smsMessage { Text(m).font(.system(size: 11.5)).foregroundColor(AppColor.greenInk).padding(.top, 7) }
                            if let e = model.authError { Text(e).font(.system(size: 11.5)).foregroundColor(AppColor.redInk).padding(.top, 8) }
                            Spacer().frame(height: 14)
                            PrimaryButton(title: model.authLoading ? "正在登录…" : "登录 / 注册", action: {
                                if !agree { smsError = "请先阅读并同意用户协议和隐私政策"; return }
                                if phone.count != 11 { phoneError = "请输入 11 位手机号"; return }
                                if code.isEmpty { smsError = "请输入短信验证码"; return }
                                Task { await model.loginWithCode(phone: phone, code: code, certifyId: certifyId) }
                            }, disabled: !(agree && phone.count == 11 && code.count >= 4), loading: model.authLoading)
                        }
                        Spacer().frame(height: 11)
                        HStack(alignment: .top, spacing: 7) {
                            Button(action: { agree.toggle(); if agree { smsError = nil } }) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 5).fill(agree ? AppColor.brand : Color.white).frame(width: 17, height: 17)
                                    RoundedRectangle(cornerRadius: 5).stroke(agree ? AppColor.brand : Color(hex: 0xA9BECE), lineWidth: 1.5).frame(width: 17, height: 17)
                                    if agree { Image(systemName: "checkmark").font(.system(size: 9, weight: .heavy)).foregroundColor(.white) }
                                }
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 0) {
                                    Text("我已阅读并同意 ").font(.system(size: 11.5)).foregroundColor(AppColor.sub)
                                    Button("《用户协议》") { openWeb("用户协议", "https://www.lynkco.com.cn/zh-cn/privacy") }
                                        .font(.system(size: 11.5, weight: .bold)).foregroundColor(AppColor.brand)
                                    Text(" 和 ").font(.system(size: 11.5)).foregroundColor(AppColor.sub)
                                    Button("《隐私政策》") { openWeb("隐私政策", "https://www.lynkco.com.cn/zh-cn/privacy") }
                                        .font(.system(size: 11.5, weight: .bold)).foregroundColor(AppColor.brand)
                                }
                                Text("登录即同意上述协议 · 凭据仅保存在本机").font(.system(size: 10.5)).foregroundColor(AppColor.sub)
                            }
                            Spacer()
                        }
                    }

                    Spacer().frame(height: 16)
                    Button(action: { model.showLogin = false }) {
                        Text("还没想好？返回继续逛逛").font(.system(size: 12.5)).foregroundColor(AppColor.sub)
                            .frame(maxWidth: .infinity).padding(.vertical, 10)
                    }
                    HStack(spacing: 14) {
                        Label("凭据仅保存在本机", systemImage: "checkmark.shield").font(.system(size: 11)).foregroundColor(AppColor.sub)
                        Label("仅限本人账号", systemImage: "lock").font(.system(size: 11)).foregroundColor(AppColor.sub)
                    }.frame(maxWidth: .infinity)
                    Spacer().frame(height: 20)
                }
                .padding(.horizontal, 20)
            }
            .background(AppColor.bg.ignoresSafeArea())
            .onAppear {
                if phone.isEmpty { phone = Store.savedPhone }
                if password.isEmpty { password = KeychainStore.loadPassword() }
            }
            .task(id: countdown) {
                if countdown > 0 {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    if !Task.isCancelled { countdown -= 1 }
                }
            }
            .sheet(isPresented: $showWeb) {
                OfficialWebPage(title: webTitle, urlString: webURL)
            }

            if let cfg = captchaConfig {
                CaptchaOverlay(configJson: cfg, busy: captchaBusy,
                               onClose: { if !captchaBusy { captchaConfig = nil } },
                               onReady: { payload in handleCaptcha(payload) },
                               onError: { msg in
                                   if !captchaBusy {
                                       captchaConfig = nil
                                       if mode == "password" { passwordError = "滑块验证加载失败：\(msg)，请重试" }
                                       else { smsError = "滑块验证加载失败：\(msg)，请重试" }
                                       sendingSms = false
                                   }
                               })
            }
        }
    }

    private func modeButton(_ m: String, _ label: String) -> some View {
        Button(action: { mode = m; model.authError = nil; passwordError = nil; smsError = nil }) {
            Text(label).font(.system(size: 13, weight: .bold))
                .foregroundColor(mode == m ? AppColor.brand : AppColor.sub)
                .frame(maxWidth: .infinity).frame(height: 36)
                .background(mode == m ? Color.white : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private func openWeb(_ title: String, _ url: String) {
        webTitle = title; webURL = url; showWeb = true
    }

    private func startPasswordLogin() {
        if phone.count != 11 { phoneError = "请输入正确的领克账号（11 位手机号）"; return }
        if password.isEmpty { passwordError = "请输入登录密码"; return }
        if !agree { passwordError = "请先阅读并同意用户协议和隐私政策"; return }
        phoneError = nil; passwordError = nil; model.authError = nil
        busy = true
        captchaScene = "passwordLogin"
        Task { await prepareCaptcha() }
    }

    private func startSms() {
        if phone.count != 11 { phoneError = "请输入 11 位手机号"; return }
        phoneError = nil; smsError = nil; smsMessage = nil
        sendingSms = true
        captchaScene = "mobileLoginSendsms"
        Task { await prepareCaptcha(sms: true) }
    }

    private func prepareCaptcha(sms: Bool = false) async {
        do {
            let cfg = try await LynkClient.securityConfig()
            let captchaId = (cfg["captchaId"] as? String) ?? ""
            if captchaId.isEmpty { throw LynkError.message("没有拿到滑块验证配置") }
            let api = (cfg["apiServer"] as? String) ?? "https://captcha4.geely.com"
            let host = api.replacingOccurrences(of: "https://", with: "").replacingOccurrences(of: "http://", with: "").replacingOccurrences(of: "/", with: "")
            let obj: [String: Any] = ["code": "success", "captchaId": captchaId, "apiServer": api, "apiServerHost": host, "scene": captchaScene]
            let data = try JSONSerialization.data(withJSONObject: obj)
            await MainActor.run {
                captchaConfig = String(data: data, encoding: .utf8)
                busy = false
                sendingSms = false
            }
        } catch {
            await MainActor.run {
                busy = false
                sendingSms = false
                if sms { smsError = "获取滑块验证失败：\(error.localizedDescription)" }
                else { passwordError = "获取滑块验证失败：\(error.localizedDescription)" }
            }
        }
    }

    private func handleCaptcha(_ payloadJson: String) {
        let scene = captchaScene
        captchaBusy = true
        Task {
            do {
                var payload: [String: Any] = [:]
                if let d = payloadJson.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] { payload = o }
                payload["scene"] = scene
                let cid = try await LynkClient.validateCaptcha(payload: payload)
                if scene == "passwordLogin" {
                    await MainActor.run { captchaBusy = false; captchaConfig = nil; passwordError = nil }
                    await model.loginWithPassword(phone: phone, password: password, certifyId: cid, remember: rememberPassword)
                } else {
                    try await LynkClient.sendSms(mobile: phone, certifyId: cid)
                    await MainActor.run {
                        certifyId = cid
                        captchaBusy = false
                        captchaConfig = nil
                        countdown = 60
                        smsMessage = "验证码已发送至 \(maskPhone(phone))"
                        smsError = nil
                    }
                }
            } catch {
                await MainActor.run {
                    captchaBusy = false
                    captchaConfig = nil
                    if scene == "passwordLogin" { passwordError = "登录失败：\(error.localizedDescription)" }
                    else { smsError = "发送验证码失败：\(error.localizedDescription)" }
                }
            }
        }
    }

    private func maskPhone(_ p: String) -> String {
        guard p.count >= 7 else { return p }
        return p.prefix(3) + "****" + p.suffix(4)
    }
}
