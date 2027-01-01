import SwiftUI
import UIKit

private func skyChineseWeekday(_ weekday: Int) -> String {
    switch weekday {
    case 1: return "周日"
    case 2: return "周一"
    case 3: return "周二"
    case 4: return "周三"
    case 5: return "周四"
    case 6: return "周五"
    default: return "周六"
    }
}

private func skyMinutes(_ hm: String, _ fallback: Int) -> Int {
    let p = hm.split(separator: ":")
    if p.count == 2, let h = Int(p[0]), let m = Int(p[1]), h >= 0, h <= 23, m >= 0, m <= 59 { return h * 60 + m }
    return fallback
}

private func skyHm(_ minutes: Int) -> String {
    String(format: "%02d:%02d", minutes / 60, minutes % 60)
}

// MARK: - 签到（晴空主题）
struct SkySignView: View {
    @EnvironmentObject var model: AppModel
    @State private var pendingSupplement: String? = nil
    @State private var poolPreview: String = ""
    @State private var showPoolEditor = false
    @State private var showSignTime = false
    @State private var showCommunityTime = false

    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        return c
    }
    private var today: Date { Date() }
    private var year: Int { cal.component(.year, from: today) }
    private var month: Int { cal.component(.month, from: today) }
    private var todayDay: Int { cal.component(.day, from: today) }
    private var daysInMonth: Int { cal.range(of: .day, in: .month, for: today)?.count ?? 30 }
    private var monthPrefix: String { String(format: "%04d-%02d-", year, month) }
    private var firstOffset: Int {
        var comp = DateComponents(); comp.year = year; comp.month = month; comp.day = 1
        let d = cal.date(from: comp) ?? today
        let wd = cal.component(.weekday, from: d) // 1=Sun
        return (wd + 5) % 7 // Mon=0
    }
    private var todayStr: String {
        String(format: "%04d-%02d-%02d", year, month, todayDay)
    }
    private var signedSet: Set<Int> {
        var out = Set<Int>()
        for s in model.signMonthSigned {
            if s.hasPrefix(monthPrefix), let d = Int(s.dropFirst(monthPrefix.count)) { out.insert(d) }
        }
        if model.signedToday && model.signMonthKey == String(format: "%04d-%02d", year, month) { out.insert(todayDay) }
        if out.isEmpty, Store.signedDate.hasPrefix(monthPrefix), let d = Int(Store.signedDate.dropFirst(monthPrefix.count)) { out.insert(d) }
        return out
    }
    private var missedDays: [Int] {
        let ss = signedSet
        return (1..<max(todayDay, 1)).filter { !ss.contains($0) }
    }
    private var poolLines: [String] { LynkClient.commentPoolLines() }
    private var shareDone: Bool { model.lastShareDate == model.cleanToday }
    private var commentDone: Bool { model.lastCommentDate == model.cleanToday }

    var body: some View {
        let signed = signedSet
        let missed = missedDays
        let signedCount = signed.count
        let missedCount = missed.count
        let rate = todayDay > 1 ? min(99, signedCount * 100 / todayDay) : (signedCount > 0 ? 100 : 0)
        let doneCount = [model.signedToday, shareDone, commentDone].filter { $0 }.count
        return ScrollView(showsIndicators: false) {
            VStack(spacing: 10) {
                SkyTopTitle(kicker: "DAILY CHECK-IN", title: "签到", subtitle: "每日签到 · 分享 · 评论", trailing: AnyView(
                    SkyRoundButton(systemName: "clock.arrow.circlepath", loading: model.signOverviewLoading) {
                        if !model.loggedIn { model.showLogin = true } else { Task { await loadAll() } }
                    }
                ))
                overviewCard(signedCount: signedCount, rate: rate)
                signButton
                tasksCard(doneCount: doneCount)
                poolCard
                calendarCard(signed: signed, missed: missed, signedCount: signedCount, missedCount: missedCount)
                autoCard
                logsCard
                GlassCard(padding: 12, radius: 22) {
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "info.circle.fill").font(.system(size: 12)).foregroundColor(SkyC.blue)
                        Text("签到、能量体、Co 积分与补签卡数据来自领克云端签到中心；自动签到与社区任务依赖本机与登录态，请保持账号有效。")
                            .font(.system(size: 10)).foregroundColor(SkyC.sub).lineSpacing(3)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 116)
        }
        .onAppear {
            poolPreview = poolLines.randomElement() ?? ""
            if model.loggedIn { Task { await loadAll() } }
        }
        .alert(pendingSupplement.map { skySupplementTitle($0) } ?? "补签确认", isPresented: Binding(
            get: { pendingSupplement != nil },
            set: { if !$0 { pendingSupplement = nil } }
        )) {
            Button("取消", role: .cancel) { pendingSupplement = nil }
            Button("确认补签") {
                if let d = pendingSupplement { pendingSupplement = nil; Task { await model.supplementSign(d) } }
            }
        } message: {
            Text(model.signCardNumber > 0 ? "补签会消耗 1 张补签卡，提交后由官方服务端校验并刷新签到日历。" : "当前没有可用的补签卡（剩余 \(model.signCardNumber) 张），暂时无法补签。")
        }
        .sheet(isPresented: $showPoolEditor) {
            SkyPoolEditorView().environmentObject(model)
        }
        .sheet(isPresented: $showSignTime) {
            SkyTimePickerSheet(title: "自动签到时间", desc: "每天在该时刻之后自动完成签到，每天只执行一次。", time: model.autoSignTime) { t in
                model.setAutoSignTime(t)
            }
        }
        .sheet(isPresented: $showCommunityTime) {
            SkyTimePickerSheet(title: "社区任务时间", desc: "每天到点后在打开 App 时自动执行已开启的分享热爱 / 随机评论任务（每天最多一次）。", time: model.communityAutoTime) { t in
                model.setCommunityAutoTime(t)
            }
        }
    }

    private func skySupplementTitle(_ dateStr: String) -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        if let d = f.date(from: dateStr) {
            let comp = cal.dateComponents([.month, .day, .weekday], from: d)
            let wd = skyChineseWeekday(comp.weekday ?? 1)
            return "使用 1 张补签卡补签 \(comp.month ?? 0)月\(comp.day ?? 0)日 \(wd)？"
        }
        return "使用 1 张补签卡补签 \(dateStr)？"
    }

    private func loadAll() async {
        await model.loadSignInfo(silent: true)
        await model.loadSignOverview()
    }

    // ===== 顶部总览 =====
    private func overviewCard(signedCount: Int, rate: Int) -> some View {
        GlassCard(padding: 16, radius: 28) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 7) {
                    Image(systemName: "calendar").font(.system(size: 15, weight: .semibold)).foregroundColor(SkyC.blue)
                    Text("连续签到").font(.system(size: 15, weight: .heavy)).foregroundColor(SkyC.ink)
                    Spacer()
                    SkyPillText(text: model.signedToday ? "今日已签到" : "今日未签到", color: model.signedToday ? SkyC.green : SkyC.amber, bg: model.signedToday ? SkyC.greenBg : SkyC.amberBg)
                }
                Spacer().frame(height: 10)
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .lastTextBaseline, spacing: 5) {
                            Text("\(model.loggedIn ? model.streak : 0)").font(.system(size: 46, weight: .heavy)).foregroundColor(SkyC.ink)
                            Text("天").font(.system(size: 14, weight: .bold)).foregroundColor(SkyC.sub)
                        }
                        if let err = model.signOverviewError, !err.isEmpty {
                            Text(err).font(.system(size: 9.5)).foregroundColor(SkyC.amber).lineLimit(2)
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("累计签到 \(model.loggedIn ? model.signTotal : 0) 天").font(.system(size: 12, weight: .semibold)).foregroundColor(SkyC.ink2)
                        Text("最长连续 \(model.streak) 天 · 本月签到率 \(rate)%").font(.system(size: 10.5)).foregroundColor(SkyC.sub)
                    }
                }
                Spacer().frame(height: 12)
                HStack(spacing: 8) {
                    balanceCell("Co 客积分", "\(model.signCoPoints > 0 ? model.signCoPoints : model.points)", "分", "可用余额")
                    balanceCell("能量体", model.signEnergy > 0 ? "\(model.signEnergy)" : "—", model.signEnergy > 0 ? "点" : "", model.signEnergyLevel.isEmpty ? (model.signEnergy > 0 ? "成长等级" : "等级未知") : model.signEnergyLevel)
                    balanceCell("补签卡", "\(model.signCardNumber)", "张", model.signCardNumber > 0 ? "可补签漏签" : "暂无补签卡")
                }
            }
        }
    }

    private func balanceCell(_ label: String, _ value: String, _ unit: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).font(.system(size: 10)).foregroundColor(SkyC.sub).lineLimit(1)
            Spacer().frame(height: 5)
            HStack(alignment: .lastTextBaseline, spacing: 2) {
                Text(value).font(.system(size: 20, weight: .heavy)).foregroundColor(label == "能量体" ? SkyC.blue : SkyC.ink).lineLimit(1).minimumScaleFactor(0.7)
                if !unit.isEmpty { Text(unit).font(.system(size: 9.5)).foregroundColor(SkyC.sub) }
            }
            Spacer().frame(height: 4)
            Text(sub).font(.system(size: 9)).foregroundColor(SkyC.sub).lineLimit(1).minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 10).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: 0xDDEBF7, alpha: 0.5))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(hex: 0xFFFFFF, alpha: 0.6), lineWidth: 1))
    }

    private var signButton: some View {
        VStack(spacing: 10) {
            Button {
                if !model.loggedIn { model.showLogin = true; return }
                Task { await model.signNow() }
            } label: {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: model.signedToday ? [Color(hex: 0x27B08B), Color(hex: 0x0B8A6C)] : [SkyC.blue, SkyC.blueLight], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 116, height: 116)
                    if model.signing {
                        ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white)).scaleEffect(1.2)
                    } else {
                        Image(systemName: model.signedToday ? "checkmark" : "calendar").font(.system(size: 40, weight: .bold)).foregroundColor(.white)
                    }
                }
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(model.signing)
            Text(!model.loggedIn ? "登录后同步真实签到状态" : (model.signing ? "正在签到…" : (model.signedToday ? "今日已签到 · 明天再来" : "点击签到 · 积分 +5")))
                .font(.system(size: 13, weight: .bold)).foregroundColor(SkyC.ink)
            if model.signedToday {
                Text("今日已签到，可继续完成下方任务获取更多积分").font(.system(size: 10)).foregroundColor(SkyC.sub)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    // ===== 今日任务 =====
    private func tasksCard(doneCount: Int) -> some View {
        GlassCard(padding: 14, radius: 28) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(SkyC.blueSoft).frame(width: 40, height: 40)
                        Image(systemName: "chart.bar.fill").font(.system(size: 16, weight: .semibold)).foregroundColor(SkyC.blue)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("今日任务").font(.system(size: 17, weight: .heavy)).foregroundColor(SkyC.ink)
                        Text("签到 · 分享 · 评论 一站完成").font(.system(size: 10.5)).foregroundColor(SkyC.sub)
                    }
                    Spacer()
                    SkyPillText(text: "\(doneCount)/3 已完成", color: SkyC.blue, bg: SkyC.blueSoft)
                }
                Spacer().frame(height: 6)
                Divider().background(SkyC.line)
                taskRow(icon: "calendar", title: "每日签到",
                        status: model.signedToday ? "今日已签到" : "待签到",
                        sub: model.loggedIn ? "连续签到 \(model.streak) 天 · 每日签到可得能量体与 Co 积分" : "登录后开始每日签到",
                        done: model.signedToday, busy: model.signing,
                        actionTitle: model.signing ? "签到中…" : (model.signedToday ? "已签到" : "立即签到")) {
                    if !model.loggedIn { model.showLogin = true } else { Task { await model.signNow() } }
                }
                Divider().background(SkyC.line)
                taskRow(icon: "square.and.arrow.up", title: "分享热爱",
                        status: shareDone ? "今日已完成" : "今日未完成",
                        sub: (shareDone && !model.lastShareMessage.isEmpty) ? model.lastShareMessage : "分享一篇社区文章并回传被浏览记录（能量体 +2 / Co 积分 +5）",
                        done: shareDone, busy: model.sharingLove,
                        actionTitle: model.sharingLove ? "分享中…" : (shareDone ? "已分享" : "立即分享")) {
                    if !model.loggedIn { model.showLogin = true } else { Task { await model.shareLoveNow() } }
                }
                Divider().background(SkyC.line)
                taskRow(icon: "text.bubble.fill", title: "随机评论",
                        status: commentDone ? "今日已评论" : "今日未评论",
                        sub: (commentDone && !model.lastCommentMessage.isEmpty) ? model.lastCommentMessage : "在探索首页随机选一篇文章发表评论",
                        done: commentDone, busy: model.commenting,
                        actionTitle: model.commenting ? "评论中…" : (commentDone ? "已评论" : "发表评论")) {
                    if !model.loggedIn { model.showLogin = true } else { Task { await model.commentNow() } }
                }
            }
        }
    }

    private func taskRow(icon: String, title: String, status: String, sub: String, done: Bool, busy: Bool, actionTitle: String, action: @escaping () -> Void) -> some View {
        HStack(alignment: .center, spacing: 10) {
            ZStack {
                Circle().fill(SkyC.blueSoft).frame(width: 38, height: 38)
                Image(systemName: icon).font(.system(size: 15, weight: .semibold)).foregroundColor(SkyC.blue)
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(title).font(.system(size: 14, weight: .heavy)).foregroundColor(SkyC.ink).lineLimit(1)
                    SkyPillText(text: status, color: done ? SkyC.green : SkyC.blue, bg: done ? SkyC.greenBg : SkyC.blueSoft)
                }
                Text(sub).font(.system(size: 10)).foregroundColor(SkyC.sub).lineLimit(3)
            }
            Spacer(minLength: 4)
            SkyChipButton(title: actionTitle, color: done ? SkyC.sub : SkyC.blue, bg: done ? Color(hex: 0xE3EBF3) : SkyC.blueSoft, disabled: busy, action: action)
        }
        .padding(.vertical, 9)
    }

    // ===== 文案预览 =====
    private var poolCard: some View {
        GlassCard(padding: 0, radius: 22) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 7) {
                    Image(systemName: "quote.bubble.fill").font(.system(size: 13, weight: .semibold)).foregroundColor(SkyC.amber)
                    Text(poolPreview.isEmpty ? "暂无评论文案" : poolPreview).font(.system(size: 11)).foregroundColor(SkyC.ink2).lineLimit(2)
                    Spacer(minLength: 4)
                    SkyChipButton(title: "换一句") { poolPreview = poolLines.randomElement() ?? "" }
                }
                .padding(.horizontal, 14).padding(.top, 11)
                HStack(spacing: 6) {
                    Image(systemName: "square.and.pencil").font(.system(size: 12, weight: .semibold)).foregroundColor(SkyC.sub)
                    Text("评论文案池（\(poolLines.count) 条）").font(.system(size: 11, weight: .bold)).foregroundColor(SkyC.ink2)
                    Spacer()
                    SkyChipButton(title: "编辑文案池") {
                        if !model.loggedIn { model.showLogin = true } else { showPoolEditor = true }
                    }
                }
                .padding(.horizontal, 14).padding(.top, 8).padding(.bottom, 11)
            }
        }
    }

    // ===== 签到日历 =====
    private func calendarCard(signed: Set<Int>, missed: [Int], signedCount: Int, missedCount: Int) -> some View {
        let total = firstOffset + daysInMonth
        let rows = (total + 6) / 7
        let missedSet = Set(missed)
        return GlassCard(padding: 15, radius: 28) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(year)年\(month)月签到").font(.system(size: 15, weight: .heavy)).foregroundColor(SkyC.ink)
                        Text("已签 \(signedCount) 天 · 漏签 \(missedCount) 天").font(.system(size: 10.5)).foregroundColor(SkyC.sub)
                    }
                    Spacer()
                    SkyChipButton(title: "补签", color: missed.isEmpty ? SkyC.faint : SkyC.blue, bg: missed.isEmpty ? Color(hex: 0xE3EBF3) : SkyC.blueSoft) {
                        if !model.loggedIn { model.showLogin = true; return }
                        if let d = missed.first {
                            pendingSupplement = String(format: "%04d-%02d-%02d", year, month, d)
                        } else {
                            model.toast("本月没有可补签的漏签日期")
                        }
                    }
                }
                Spacer().frame(height: 11)
                HStack(spacing: 0) {
                    ForEach(["一", "二", "三", "四", "五", "六", "日"], id: \.self) { w in
                        Text(w).font(.system(size: 10.5, weight: .bold)).foregroundColor(SkyC.sub).frame(maxWidth: .infinity)
                    }
                }
                Spacer().frame(height: 6)
                ForEach(0..<rows, id: \.self) { r in
                    HStack(spacing: 0) {
                        ForEach(0..<7, id: \.self) { c in
                            let day = r * 7 + c - firstOffset + 1
                            ZStack {
                                if day >= 1 && day <= daysInMonth {
                                    let isToday = day == todayDay
                                    let isSigned = signed.contains(day)
                                    let isMissed = missedSet.contains(day)
                                    let isFuture = day > todayDay
                                    let bg: Color = isSigned ? SkyC.blueSoft : (isToday ? SkyC.blue : Color.clear)
                                    let fg: Color = (isToday && !isSigned) ? .white : (isSigned ? SkyC.blue : (isMissed ? SkyC.amber : (isFuture ? SkyC.faint : SkyC.sub)))
                                    Text("\(day)")
                                        .font(.system(size: 12, weight: (isToday || isSigned) ? .heavy : .semibold))
                                        .foregroundColor(fg)
                                        .frame(width: 34, height: 34)
                                        .background(bg)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .stroke(isMissed ? SkyC.amber.opacity(0.45) : (isToday ? SkyC.blue : Color.clear), lineWidth: isToday ? 1.5 : 1)
                                        )
                                        .onTapGesture {
                                            if isMissed && model.loggedIn {
                                                pendingSupplement = String(format: "%04d-%02d-%02d", year, month, day)
                                            }
                                        }
                                }
                            }
                            .frame(maxWidth: .infinity).frame(height: 40)
                        }
                    }
                }
                Spacer().frame(height: 8)
                HStack(spacing: 14) {
                    legend(color: SkyC.blueSoft, text: "已签到", border: nil)
                    legend(color: Color.clear, text: "漏签可补", border: SkyC.amber.opacity(0.5))
                    legend(color: SkyC.blue, text: "今日", border: nil)
                }
                if model.signOverviewLoading {
                    HStack(spacing: 6) {
                        ProgressView().scaleEffect(0.55)
                        Text("签到日历同步中…").font(.system(size: 9.5)).foregroundColor(SkyC.sub)
                    }
                    .padding(.top, 8)
                }
            }
        }
    }

    private func legend(color: Color, text: String, border: Color?) -> some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 3)
                .fill(color)
                .frame(width: 10, height: 10)
                .overlay(RoundedRectangle(cornerRadius: 3).stroke(border ?? Color.clear, lineWidth: 1))
            Text(text).font(.system(size: 9.5)).foregroundColor(SkyC.sub)
        }
    }

    // ===== 自动功能 =====
    private var autoCard: some View {
        GlassCard(padding: 14, radius: 28) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    ZStack {
                        Circle().fill(SkyC.blueSoft).frame(width: 40, height: 40)
                        Image(systemName: "bolt.fill").font(.system(size: 16, weight: .semibold)).foregroundColor(SkyC.blue)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("自动功能").font(.system(size: 17, weight: .heavy)).foregroundColor(SkyC.ink)
                        Text("每日定时自动完成签到、分享与评论").font(.system(size: 10.5)).foregroundColor(SkyC.sub)
                    }
                    Spacer()
                }
                Spacer().frame(height: 8)
                autoSwitchRow(icon: "calendar", title: "自动签到", sub: "每天 \(model.autoSignTime) 之后自动完成签到", isOn: Binding(
                    get: { model.autoSign }, set: { model.setAutoSign($0) }
                ))
                autoActionRow(title: "签到时间", sub: "在 \(model.autoSignTime) 之后自动签到", actionTitle: "调整") { showSignTime = true }
                autoSwitchRow(icon: "square.and.arrow.up", title: "自动分享热爱", sub: model.autoShareLove ? "每天 \(model.communityAutoTime) 自动分享一篇社区文章" : "自动分享已关闭", isOn: Binding(
                    get: { model.autoShareLove }, set: { model.setAutoShareLove($0) }
                ))
                autoSwitchRow(icon: "text.bubble.fill", title: "自动发表评论", sub: "每天从文案池随机抽一条评论，最多每天一次", isOn: Binding(
                    get: { model.autoComment }, set: { model.setAutoComment($0) }
                ))
                autoActionRow(title: "社区任务时间", sub: "每天 \(model.communityAutoTime) 自动执行已开启的社区任务", actionTitle: "调整") { showCommunityTime = true }
                autoActionRow(title: "评论文案池", sub: "当前 \(poolLines.count) 条文案，发表评论时随机抽取", actionTitle: "编辑") {
                    if !model.loggedIn { model.showLogin = true } else { showPoolEditor = true }
                }
            }
        }
    }

    private func autoSwitchRow(icon: String, title: String, sub: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle().fill(SkyC.blueSoft).frame(width: 36, height: 36)
                Image(systemName: icon).font(.system(size: 14, weight: .semibold)).foregroundColor(SkyC.blue)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .bold)).foregroundColor(SkyC.ink)
                Text(sub).font(.system(size: 10)).foregroundColor(SkyC.sub).lineLimit(2)
            }
            Spacer(minLength: 4)
            SkyToggle(isOn: isOn)
        }
        .padding(.vertical, 8)
    }

    private func autoActionRow(title: String, sub: String, actionTitle: String, action: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 12, weight: .bold)).foregroundColor(SkyC.ink2)
                Text(sub).font(.system(size: 10)).foregroundColor(SkyC.sub).lineLimit(2)
            }
            Spacer(minLength: 4)
            SkyChipButton(title: actionTitle, action: action)
        }
        .padding(.leading, 46).padding(.top, 2).padding(.bottom, 6)
    }

    // ===== 签到记录 =====
    private var logsCard: some View {
        let records = model.signLog
        return GlassCard(padding: 14, radius: 28) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("签到记录").font(.system(size: 17, weight: .heavy)).foregroundColor(SkyC.ink)
                    Spacer()
                    Text("\(records.count) 条").font(.system(size: 10)).foregroundColor(SkyC.sub)
                }
                Spacer().frame(height: 6)
                if records.isEmpty {
                    Text(model.loggedIn ? "完成首次签到后，这里会展示最近的签到记录。" : "登录后展示签到记录。")
                        .font(.system(size: 11.5)).foregroundColor(SkyC.sub).padding(.vertical, 6)
                } else {
                    ForEach(Array(records.prefix(20).enumerated()), id: \.element.id) { idx, item in
                        if idx > 0 { Divider().background(SkyC.line) }
                        HStack(spacing: 10) {
                            ZStack {
                                Circle().fill(item.ok ? SkyC.blueSoft : SkyC.redBg).frame(width: 34, height: 34)
                                Image(systemName: "calendar").font(.system(size: 14, weight: .semibold)).foregroundColor(item.ok ? SkyC.blue : SkyC.red)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title).font(.system(size: 12.5, weight: .bold)).foregroundColor(SkyC.ink)
                                Text(item.summary).font(.system(size: 10)).foregroundColor(SkyC.sub).lineLimit(2)
                            }
                            Spacer(minLength: 4)
                            Text(item.title.contains("评论") ? "+5 积分" : (item.title.contains("分享") ? "+2 能量体" : (item.title.contains("补签") ? "补签" : "+5 积分")))
                                .font(.system(size: 10, weight: .bold)).foregroundColor(item.ok ? SkyC.blue : SkyC.red).lineLimit(1)
                        }
                        .padding(.vertical, 9)
                    }
                }
            }
        }
    }
}

extension AppModel {
    var cleanToday: String { LynkClient.todayYmd() }
}

// MARK: - 评论文案池编辑
struct SkyPoolEditorView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.presentationMode) var presentationMode
    @State private var draft: String = ""

    var body: some View {
        ZStack {
            SkyBackdrop {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("评论文案池").font(.system(size: 19, weight: .heavy)).foregroundColor(SkyC.ink)
                        Text("每行一条文案，发表评论时随机抽取一条；留空则使用内置 \(LynkClient.defaultCommentPool.count) 条文案。")
                            .font(.system(size: 11.5)).foregroundColor(SkyC.sub).lineSpacing(3)
                        ZStack(alignment: .topLeading) {
                            if draft.isEmpty {
                                Text(LynkClient.defaultCommentPool.joined(separator: "\n"))
                                    .font(.system(size: 12.5, weight: .semibold)).foregroundColor(SkyC.faint.opacity(0.85)).padding(12)
                            }
                            TextEditor(text: $draft)
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundColor(SkyC.ink)
                                .frame(height: 200)
                                .padding(8)
                        }
                        .background(Color(hex: 0xFFFFFF, alpha: 0.75))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color(hex: 0x89A6BF, alpha: 0.27), lineWidth: 1))
                        Text(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "留空 = 使用内置 \(LynkClient.defaultCommentPool.count) 条文案" : "当前 \(draft.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count) 条文案")
                            .font(.system(size: 10)).foregroundColor(SkyC.sub)
                        HStack(spacing: 10) {
                            SkySoftButton(title: "取消") { presentationMode.wrappedValue.dismiss() }
                            SkyPrimaryButton(title: "保存", height: 46) {
                                model.saveCommentPool(draft)
                                presentationMode.wrappedValue.dismiss()
                            }
                        }
                        .padding(.top, 4)
                    }
                    .padding(.horizontal, 18).padding(.top, 24)
                }
            }
        }
        .onAppear { draft = model.commentPool }
    }
}

// MARK: - 时间选择（整点/5 分钟步进）
struct SkyTimePickerSheet: View {
    @Environment(\.presentationMode) var presentationMode
    let title: String
    let desc: String
    let time: String
    let onSave: (String) -> Void
    @State private var minutes: Int = 7 * 60

    var body: some View {
        ZStack {
            SkyBackdrop {
                VStack(alignment: .leading, spacing: 12) {
                    Text(title).font(.system(size: 19, weight: .heavy)).foregroundColor(SkyC.ink)
                    Text(desc).font(.system(size: 11.5)).foregroundColor(SkyC.sub).lineSpacing(3)
                    DatePicker("", selection: Binding(
                        get: {
                            var c = Calendar(identifier: .gregorian)
                            c.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
                            let h = minutes / 60; let m = minutes % 60
                            var comp = c.dateComponents([.year, .month, .day], from: Date())
                            comp.hour = h; comp.minute = m
                            return c.date(from: comp) ?? Date()
                        },
                        set: { d in
                            var c = Calendar(identifier: .gregorian)
                            c.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
                            let comp = c.dateComponents([.hour, .minute], from: d)
                            minutes = (comp.hour ?? 0) * 60 + (comp.minute ?? 0)
                        }
                    ), displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .datePickerStyle(WheelDatePickerStyle())
                        .environment(\.locale, Locale(identifier: "zh_CN"))
                    Text(skyHm(minutes)).font(.system(size: 13, weight: .heavy)).foregroundColor(SkyC.blue)
                    HStack(spacing: 10) {
                        SkySoftButton(title: "取消") { presentationMode.wrappedValue.dismiss() }
                        SkyPrimaryButton(title: "保存", height: 46) {
                            onSave(skyHm(minutes))
                            presentationMode.wrappedValue.dismiss()
                        }
                    }
                    Spacer()
                }
                .padding(.horizontal, 18).padding(.top, 24)
            }
        }
        .onAppear { minutes = skyMinutes(time, 7 * 60 + 30) }
    }
}

// MARK: - 我的（晴空主题）
struct SkyProfileView: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("ui_theme") private var uiTheme = "snow"
    @State private var showLogoutConfirm = false
    @State private var showAccount = false
    @State private var showAbout = false
    @State private var showAppearance = false

    private var displayName: String {
        let n = model.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? "领克车主" : n
    }
    private var themeName: String {
        switch uiTheme {
        case "ink": return "墨夜"
        case "glacier": return "冰川仪表"
        case "sky": return "晴空"
        default: return "雪境"
        }
    }

    var body: some View {
        let v = model.vehicle
        return ScrollView(showsIndicators: false) {
            VStack(spacing: 10) {
                SkyTopTitle(kicker: "ACCOUNT", title: "我的", subtitle: "账号、车辆与偏好设置")
                profileCard(v)
                accountCard
                appearanceCard
                vehicleCard(v)
                linksCard
                Text("冰霜随行 \(AppVersionInfo.display) · SwiftUI\n本应用为车友技术交流作品，非领克官方项目，与领克汽车无关联。")
                    .font(.system(size: 9.5)).foregroundColor(SkyC.sub).lineSpacing(3)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 6)
            }
            .padding(.horizontal, 14)
            .padding(.top, 8)
            .padding(.bottom, 116)
        }
        .alert("退出登录？", isPresented: $showLogoutConfirm) {
            Button("取消", role: .cancel) { }
            Button("退出登录", role: .destructive) { model.logout() }
        } message: {
            Text("退出后回到游客模式，本机登录凭据会被清除；下次使用需要重新登录。")
        }
        .sheet(isPresented: $showAbout) {
            SkyAboutView().environmentObject(model)
        }
        .sheet(isPresented: $showAppearance) {
            AppearanceModeSheet().environmentObject(model)
        }
        .sheet(isPresented: $showAccount) {
            SkyAccountSheet(onLogout: { showAccount = false; showLogoutConfirm = true }).environmentObject(model)
        }
    }

    private func profileCard(_ v: VehicleInfo) -> some View {
        GlassCard(padding: 15, radius: 28) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(LinearGradient(colors: [SkyC.blueLight, SkyC.blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 58, height: 58)
                            .overlay(Circle().stroke(Color(hex: 0xFFFFFF, alpha: 0.8), lineWidth: 2))
                        Text(String(displayName.prefix(1))).font(.system(size: 24, weight: .heavy)).foregroundColor(.white)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 7) {
                            Text(displayName).font(.system(size: 20, weight: .heavy)).foregroundColor(SkyC.ink).lineLimit(1)
                            SkyPillText(text: model.loggedIn ? "已登录" : "未登录", color: model.loggedIn ? SkyC.green : SkyC.sub, bg: model.loggedIn ? SkyC.greenBg : Color(hex: 0xE3EBF3))
                        }
                        Text(model.loggedIn ? SkyFmt.maskPhone(model.phone) + " · 领克账号" : "先逛逛，觉得好用再登录")
                            .font(.system(size: 11.5)).foregroundColor(SkyC.sub)
                    }
                    Spacer()
                    if !model.loggedIn {
                        SkyChipButton(title: "去登录") { model.showLogin = true }
                    }
                }
                if model.loggedIn && !v.vin.isEmpty {
                    Divider().background(SkyC.line).padding(.vertical, 9)
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.shield.fill").font(.system(size: 12)).foregroundColor(SkyC.blue)
                        Text("VIN \(v.vin)").font(.system(size: 10)).foregroundColor(SkyC.sub).lineLimit(1)
                        Spacer()
                        Button {
                            UIPasteboard.general.string = v.vin
                            model.toast("车架号已复制")
                        } label: {
                            Text("复制").font(.system(size: 10, weight: .bold)).foregroundColor(SkyC.blue)
                        }
                        .buttonStyle(PlainButtonStyle())
                    }
                }
            }
        }
        .onTapGesture { showAccount = true } // 点头像卡打开账号弹窗（与安卓 1.1.22 晴空一致）
    }

    private var accountCard: some View {
        GlassCard(padding: 15, radius: 28) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("账号管理").font(.system(size: 16, weight: .heavy)).foregroundColor(SkyC.ink)
                    Spacer()
                    Text(model.loggedIn ? "当前账号" : "未登录").font(.system(size: 11)).foregroundColor(SkyC.sub)
                }
                Spacer().frame(height: 8)
                if model.loggedIn {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(SkyFmt.maskPhone(model.phone)).font(.system(size: 13, weight: .heavy)).foregroundColor(SkyC.ink)
                            Text([model.vehicle.model.isEmpty ? "领克" : model.vehicle.model, model.vehicle.plate].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.system(size: 10.5)).foregroundColor(SkyC.sub)
                        }
                        Spacer()
                        SkyPillText(text: "当前", color: SkyC.green, bg: SkyC.greenBg)
                    }
                    .padding(.vertical, 5)
                } else {
                    Text("登录后会自动保存当前账号，可随时退出或重新登录。").font(.system(size: 11.5)).foregroundColor(SkyC.sub).padding(.vertical, 4)
                }
                Divider().background(SkyC.line).padding(.vertical, 9)
                SkySoftButton(title: "账号与安全", bg: Color(hex: 0xE3EEF8), fg: SkyC.blue, height: 42) {
                    showAccount = true
                }
            }
        }
    }

    private var appearanceCard: some View {
        GlassCard(padding: 0, radius: 26) {
            Button { showAppearance = true } label: {
                HStack(spacing: 11) {
                    ZStack {
                        Circle().fill(SkyC.blueSoft).frame(width: 38, height: 38)
                        Image(systemName: "paintpalette.fill").font(.system(size: 15, weight: .semibold)).foregroundColor(SkyC.blue)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("外观与主题").font(.system(size: 14, weight: .heavy)).foregroundColor(SkyC.ink)
                        Text("当前：\(themeName) · 固定浅色 · 四套主题可选").font(.system(size: 10.5)).foregroundColor(SkyC.sub).lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundColor(SkyC.faint)
                }
                .padding(.horizontal, 15).padding(.vertical, 15)
                .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
        }
    }

    private func vehicleCard(_ v: VehicleInfo) -> some View {
        GlassCard(padding: 15, radius: 28) {
            VStack(alignment: .leading, spacing: 0) {
                Text("车辆信息").font(.system(size: 16, weight: .heavy)).foregroundColor(SkyC.ink).padding(.bottom, 6)
                kvRow("车型", v.model.isEmpty ? "领克 01" : v.model)
                kvRow("车牌", v.plate.isEmpty ? "未绑定车牌" : v.plate)
                kvRow("车架号 VIN", v.vin.isEmpty ? "未同步" : v.vin)
                kvRow("总里程", v.mileage >= 0 ? "\(SkyFmt.count(v.mileage)) km" : "未同步")
                if !v.colorName.isEmpty { kvRow("车身颜色", v.colorName) }
            }
        }
    }

    private func kvRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label).font(.system(size: 12.5)).foregroundColor(SkyC.ink2).frame(width: 76, alignment: .leading)
            Spacer(minLength: 8)
            Text(value).font(.system(size: 12.5, weight: .semibold)).foregroundColor(SkyC.sub).multilineTextAlignment(.trailing).lineLimit(2)
        }
        .padding(.vertical, 6)
    }

    private var linksCard: some View {
        GlassCard(padding: 0, radius: 26) {
            VStack(spacing: 0) {
                linkRow("用户协议") {
                    openURL("https://www.lynkco.com.cn/zh-cn/privacy")
                }
                Divider().background(SkyC.line).padding(.horizontal, 15)
                linkRow("隐私政策") {
                    openURL("https://www.lynkco.com.cn/zh-cn/privacy")
                }
                Divider().background(SkyC.line).padding(.horizontal, 15)
                linkRow("检查更新", trailing: AppVersionInfo.display) {
                    model.toast("当前 iOS \(AppVersionInfo.display) · 更新请下载新版 IPA 覆盖安装")
                }
                Divider().background(SkyC.line).padding(.horizontal, 15)
                linkRow("关于冰霜随行", trailing: AppVersionInfo.display) { showAbout = true }
            }
        }
    }

    private func linkRow(_ title: String, trailing: String? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundColor(SkyC.ink)
                Spacer()
                if let t = trailing { Text(t).font(.system(size: 10.5)).foregroundColor(SkyC.sub) }
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundColor(SkyC.faint)
            }
            .padding(.horizontal, 15).padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }

    private func openURL(_ s: String) {
        if let u = URL(string: s) { UIApplication.shared.open(u) }
    }
}

struct SkyAboutView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.presentationMode) var presentationMode
    var body: some View {
        ZStack {
            SkyBackdrop {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("关于冰霜随行").font(.system(size: 20, weight: .heavy)).foregroundColor(SkyC.ink)
                        Text("版本 \(AppVersionInfo.display) · 晴空主题").font(.system(size: 11.5)).foregroundColor(SkyC.sub)
                        Text("本应用为车友技术交流作品，非领克官方项目，与领克汽车无关联。\n\n车辆远程控制受网络、车辆状态与官方接口影响，请确认车辆停在安全位置后再操作，并自行评估使用风险。\n\n账号凭据与车辆数据只保存在本机，不会上传到第三方服务器；签到、社区评论与分享任务均通过本机登录态直接请求领克官方接口。")
                            .font(.system(size: 11.5)).foregroundColor(SkyC.sub).lineSpacing(5)
                        HStack(spacing: 10) {
                            SkySoftButton(title: "打开用户协议") { if let u = URL(string: "https://www.lynkco.com.cn/zh-cn/privacy") { UIApplication.shared.open(u) } }
                            SkySoftButton(title: "打开隐私政策") { if let u = URL(string: "https://www.lynkco.com.cn/zh-cn/privacy") { UIApplication.shared.open(u) } }
                        }
                        SkyPrimaryButton(title: "知道了", height: 46) { presentationMode.wrappedValue.dismiss() }
                    }
                    .padding(.horizontal, 18).padding(.top, 24)
                }
            }
        }
    }
}

// MARK: - 账号与安全弹窗（与安卓 1.1.22 晴空一致：退出登录移入弹窗，防误触）
struct SkyAccountSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.presentationMode) var presentationMode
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
        ZStack {
            SkyBackdrop {
                ScrollView {
                    VStack(spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("账号与安全").font(.system(size: 19, weight: .heavy)).foregroundColor(SkyC.ink)
                                Text("凭据仅保存在本机，用于向领克云端请求本人车辆数据").font(.system(size: 11)).foregroundColor(SkyC.sub)
                            }
                            Spacer()
                        }
                        GlassCard(padding: 14, radius: 20) {
                            VStack(spacing: 0) {
                                SkyAccountKvRow(label: "账号昵称", value: nickName)
                                Divider().background(SkyC.line)
                                SkyAccountKvRow(label: "登录手机号", value: SkyFmt.maskPhone(model.phone))
                                Divider().background(SkyC.line)
                                SkyAccountKvRow(label: "登录方式", value: "领克账号中心")
                                Divider().background(SkyC.line)
                                SkyAccountKvRow(label: "登录状态", value: model.loggedIn ? "已登录" : "未登录")
                                Divider().background(SkyC.line)
                                SkyAccountKvRow(label: "绑定车辆", value: boundVehicle)
                                Divider().background(SkyC.line)
                                SkyAccountKvRow(label: "VIN", value: model.vehicle.vin.isEmpty ? "未同步" : SkyFmt.maskVin(model.vehicle.vin))
                            }
                        }
                        if model.loggedIn {
                            SkySoftButton(title: "退出登录", bg: SkyC.redBg, fg: SkyC.red, height: 48, fontSize: 13.5) { onLogout() }
                        }
                        SkySoftButton(title: "关闭", bg: Color(hex: 0xE3EEF8), fg: SkyC.blue, height: 46, fontSize: 13) { presentationMode.wrappedValue.dismiss() }
                        Text("点击「退出登录」后还会再弹出确认，防止误触")
                            .font(.system(size: 10)).foregroundColor(SkyC.sub)
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                    .padding(.horizontal, 18).padding(.top, 24)
                }
            }
        }
    }
}

private struct SkyAccountKvRow: View {
    let label: String
    let value: String
    var body: some View {
        HStack(spacing: 6) {
            Text(label).font(.system(size: 12)).foregroundColor(SkyC.sub)
            Spacer()
            Text(value).font(.system(size: 12.5, weight: .bold)).foregroundColor(SkyC.ink).lineLimit(1)
        }
        .padding(.vertical, 10)
    }
}
