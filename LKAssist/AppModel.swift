import SwiftUI
import Combine
import WidgetKit

@MainActor
struct SkyLogItem: Identifiable {
    let id = UUID()
    let title: String
    let summary: String
    let ok: Bool
    let timeMs: Double
}

final class AppModel: ObservableObject {
    @Published var selectedTab: Int = 0
    @Published var showLogin: Bool = false
    @Published var loggedIn: Bool = false
    @Published var phone: String = ""
    @Published var displayName: String = Store.displayName
    @Published var avatarUrl: String = Store.avatarUrl
    @Published var vehicle: VehicleInfo = AppModel.demoVehicleInfo()
    @Published var extras: VehicleExtras = VehicleExtras()
    @Published var parkedSinceMs: Double = Store.parkedSinceMs
    @Published var flowText: String = ""
    @Published var syncing: Bool = false
    @Published var syncError: String?
    @Published var authError: String?
    @Published var authLoading: Bool = false
    @Published var savedPhone: String = ""
    @Published var savedPassword: String = ""
    @Published var autoLogin: Bool = true
    @Published var disclaimerOk: Bool = Store.disclaimerOk
    @Published var fuelRecords: [FuelRecord] = []
    @Published var showFuelLog: Bool = false
    @Published var fuelStartForm: Bool = false
    @Published var pendingWidgetAction: CommandAction? = nil
    @Published var commandInProgress: CommandAction? = nil
    // 全部控制面板（车窗 RWS / 空调 RCE），对齐安卓 1.1.25
    @Published var showAllControls: Bool = false
    @Published var comfortPending: RemoteComfort? = nil
    @Published var comfortError: String? = nil
    @Published var comfortTemp: Int = 22
    private var comfortTempSeeded: Bool = false

    // 签到
    @Published var signedToday: Bool = false
    @Published var streak: Int = 0
    @Published var signTotal: Int = 0
    @Published var points: Int = 0
    @Published var coCoins: Int = 0
    @Published var signing: Bool = false
    @Published var autoSign: Bool = true
    @Published var autoSignTime: String = "07:30"
    @Published var autoShare: Bool = true
    @Published var signEnergy: Int = 0
    @Published var signEnergyLevel: String = ""
    @Published var signCardNumber: Int = 0
    @Published var signCoPoints: Int = 0
    @Published var signMonthKey: String = ""
    @Published var signMonthSigned: Set<String> = []
    @Published var signOverviewLoading: Bool = false
    @Published var signOverviewError: String? = nil
    @Published var supplementing: Bool = false
    @Published var autoShareLove: Bool = false
    @Published var autoComment: Bool = false
    @Published var communityAutoTime: String = "09:20"
    @Published var commentPool: String = ""
    @Published var lastShareDate: String = ""
    @Published var lastShareMessage: String = ""
    @Published var lastCommentDate: String = ""
    @Published var lastCommentMessage: String = ""
    @Published var sharingLove: Bool = false
    @Published var commenting: Bool = false
    @Published var signLog: [SkyLogItem] = []

    @Published var toastText: String?
    @Published var toastError: Bool = false
    @Published var lastControlTitle: String = ""
    @Published var lastControlResult: String = ""

    private var toastTask: Task<Void, Never>?
    private var autoRefreshTask: Task<Void, Never>?

    init() {
        savedPhone = Store.savedPhone
        savedPassword = KeychainStore.loadPassword()
        autoLogin = Store.autoLogin
        phone = Store.phone
        loggedIn = !Store.centerToken.isEmpty || !Store.gricToken.isEmpty
        flowText = Store.flowText
        signedToday = Store.signedToday
        streak = Store.streak
        signTotal = max(Store.total, Store.streak)
        points = Store.points
        coCoins = Store.coCoins
        fuelRecords = loggedIn ? FuelLogStore.load() : []
        autoSign = Store.autoSign
        autoSignTime = Store.autoSignTime
        autoShare = Store.autoShare
        signEnergy = Store.signEnergy
        signEnergyLevel = Store.signEnergyLevel
        signCardNumber = Store.signCardNumber
        signCoPoints = Store.signCoPoints
        autoShareLove = Store.autoShareLove
        autoComment = Store.autoComment
        communityAutoTime = Store.communityAutoTime
        commentPool = Store.commentPool
        lastShareDate = Store.lastShareDate
        lastShareMessage = Store.lastShareMessage
        lastCommentDate = Store.lastCommentDate
        lastCommentMessage = Store.lastCommentMessage
        reloadMonthSigned()
        reloadSignLog()
        loadVehicleFromStore()
        if loggedIn {
            Task { await refreshCloud(loud: false, full: true) }
            startAutoRefresh()
        } else {
            if autoLogin, !savedPhone.isEmpty, !savedPassword.isEmpty {
                Task { await autoLoginAttempt() }
            }
            // 游客示例数据
            vehicle = AppModel.demoVehicleInfo()
            extras = VehicleExtras.parse(vehicle.statusJson)
            flowText = "2.1 GB"
            refreshWidgetSnapshot()
        }
    }

    static func demoVehicleInfo() -> VehicleInfo {
        let now = Date().timeIntervalSince1970 * 1000
        let root: [String: Any] = [
            "additionalMaintenanceStatus": [
                "distanceToService": "3650", "daysToService": "1600", "voltage": "12.6",
                "tyrePreWarningDriver": "0", "tyrePreWarningPassenger": "0", "tyrePreWarningDriverRear": "0", "tyrePreWarningPassengerRear": "0",
                "tyreTempDriver": "32", "tyreTempPassenger": "31", "tyreTempDriverRear": "32", "tyreTempPassengerRear": "31",
                "tyreTempWarningDriver": "0", "tyreTempWarningPassenger": "0", "tyreTempWarningDriverRear": "0", "tyreTempWarningPassengerRear": "0",
                "engineOilLevelStatus": "normal", "brakeFluidLevelStatus": "normal", "engineCoolantLevelStatus": "normal", "engineOilPressureWarning": "0"
            ],
            "runningStatus": ["fuelLevel": "32.5", "engineCoolantTemperature": "87", "aveFuelConsumption": "8.6", "avgSpeed": "28", "tripMeter1": "1284", "tripMeter2": "3268"],
            "climateStatus": ["preClimateActive": "false", "winPosDriver": "0", "winPosPassenger": "0", "winPosDriverRear": "0", "winPosPassengerRear": "0", "sunroofOpenStatus": "1", "interiorTemp": "22", "exteriorTemp": "18"],
            "drivingSafetyStatus": ["trunkOpenStatus": "0", "doorOpenStatusDriver": "0", "doorOpenStatusPassenger": "0", "doorOpenStatusDriverRear": "0", "doorOpenStatusPassengerRear": "0", "engineHoodOpenStatus": "0"],
            "basic": ["position": ["latitude": 31325800, "longitude": 120721400, "posCanBeTrusted": true, "address": "苏州市工业园区 · 星湖街 328 号"], "distanceToEmpty": "420", "speed": "0", "parkTime": now - 5 * 3600 * 1000],
            "fuelLevelPct": "68",
            "updateTime": now
        ]
        let json = (try? JSONSerialization.data(withJSONObject: root)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        return VehicleInfo(model: "领克 01", plate: "苏A·8K666", vin: "LBV0000000000000", mileage: 28650, fuel: 32, fuelText: "32.5", rangeKm: 420, lockRaw: "locked", updatedAt: 0, statusJson: json, colorName: "极昼白", colorCode: "WHITE", photoUrl: "")
    }

    func loadVehicleFromStore() {
        var v = VehicleInfo()
        v.model = Store.model.replacingOccurrences(of: "领克 领克", with: "领克").replacingOccurrences(of: "领克领克", with: "领克")
        v.plate = Store.plate
        v.vin = Store.vin
        v.mileage = Store.mileage
        v.fuel = Store.fuel
        v.fuelText = Store.fuelText
        v.rangeKm = Store.rangeKm
        v.lockRaw = Store.lockState
        v.updatedAt = Store.updatedAt
        v.statusJson = Store.statusJson
        v.colorName = Store.colorName
        v.colorCode = Store.colorCode
        v.photoUrl = Store.photoUrl
        v.seriesName = Store.seriesName
        v.itemName = Store.itemName
        vehicle = v
        extras = VehicleExtras.parse(v.statusJson)
        flowText = Store.flowText
        syncParkedSince()
        refreshWidgetSnapshot()
    }

    /// 维护本账号的“开始停放”时间：云端 parkTime 缺失时用于在首页/状态页继续显示停放时长。
    private func syncParkedSince() {
        let parked = vehicle.locked == true && !extras.engineRunning
        if !parked {
            if Store.parkedSinceMs != 0 || parkedSinceMs != 0 {
                Store.parkedSinceMs = 0
                parkedSinceMs = 0
            }
            return
        }
        let cloud = extras.parkStartMs ?? 0
        let prev = Store.parkedSinceMs
        let since: Double
        if cloud > 0 { since = cloud }
        else if prev > 0 { since = prev }
        else { since = Date().timeIntervalSince1970 * 1000 }
        if since != prev { Store.parkedSinceMs = since }
        if parkedSinceMs != since { parkedSinceMs = since }
    }

    /// 停放时长：云端 parkTime → 最近一次行程结束时间 → 本地首次观察到停放的时间，依次兜底。
    var parkedDurationText: String? {
        if let d = extras.parkDuration, !d.isEmpty { return d }
        if vehicle.locked == false || extras.engineRunning { return nil }
        let nowMs = Date().timeIntervalSince1970 * 1000
        let tripEnd = min(TripEndCache.latestEndMs, nowMs)
        let start = tripEnd > 0 ? tripEnd : parkedSinceMs
        if start > 0 && start < nowMs { return formatParkDuration(nowMs - start) }
        return nil
    }

    func toast(_ text: String, error: Bool = false) {
        toastText = text
        toastError = error
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            if !Task.isCancelled {
                await MainActor.run { self?.toastText = nil }
            }
        }
    }

    private func startAutoRefresh() {
        autoRefreshTask?.cancel()
        autoRefreshTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 10_000_000_000)
                if Task.isCancelled { break }
                guard let self = self else { break }
                let logged = await MainActor.run { self.loggedIn }
                if logged { await self.refreshCloud(loud: false, full: false) }
            }
        }
    }

    // MARK: - 登录
    func autoLoginAttempt() async {
        let p = savedPhone, pwd = savedPassword
        if p.isEmpty || pwd.isEmpty { return }
        do {
            try await LynkClient.loginByPassword(mobile: p, password: pwd, certifyId: "")
            finishLogin(auto: true)
        } catch {
            // 静默失败：保留预填账号密码，等用户手动登录完成滑块验证
        }
    }

    func loginWithPassword(phone: String, password: String, certifyId: String, remember: Bool) async {
        authLoading = true
        authError = nil
        do {
            try await LynkClient.loginByPassword(mobile: phone, password: password, certifyId: certifyId)
            Store.savedPhone = remember ? phone : ""
            Store.autoLogin = remember
            KeychainStore.savePassword(remember ? password : "")
            savedPhone = Store.savedPhone
            savedPassword = remember ? password : ""
            autoLogin = remember
            finishLogin(auto: false)
        } catch {
            authError = error.localizedDescription
        }
        authLoading = false
    }

    func loginWithCode(phone: String, code: String, certifyId: String) async {
        authLoading = true
        authError = nil
        do {
            // 验证码登录：certifyId 仅用于发短信；登录接口 certifyid 固定空
            try await LynkClient.loginByCode(mobile: phone, code: code)
            finishLogin(auto: false)
        } catch {
            authError = error.localizedDescription
        }
        authLoading = false
    }

    private func finishLogin(auto: Bool) {
        loggedIn = true
        phone = Store.phone
        fuelRecords = FuelLogStore.load()
        displayName = Store.displayName
        avatarUrl = Store.avatarUrl
        showLogin = false
        authError = nil
        toast(auto ? "已自动登录" : "登录成功")
        refreshWidgetSnapshot()
        WidgetCenter.shared.reloadAllTimelines()
        startAutoRefresh()
        Task {
            await loadUserInfo()
            await refreshCloud(loud: true, full: true)
        }
    }

    func logout() {
        Store.centerToken = ""
        Store.centerRefresh = ""
        Store.gricToken = ""
        Store.gricRefresh = ""
        Store.vin = ""
        Store.statusJson = ""
        Store.gricRefresh = ""
        Store.savedPhone = ""
        Store.autoLogin = false
        Store.sinDeleteAll()
        Store.parkedSinceMs = 0
        parkedSinceMs = 0
        KeychainStore.savePassword("")
        savedPhone = ""
        savedPassword = ""
        autoLogin = false
        loggedIn = false
        phone = ""
        signedToday = false
        streak = 0; signTotal = 0; points = 0; coCoins = 0
        autoRefreshTask?.cancel()
        vehicle = AppModel.demoVehicleInfo()
        extras = VehicleExtras.parse(vehicle.statusJson)
        flowText = "2.1 GB"
        fuelRecords = []
        Store.fuelLogJson = "[]"
        Store.displayName = ""
        Store.avatarUrl = ""
        displayName = ""
        avatarUrl = ""
        showFuelLog = false
        fuelStartForm = false
        refreshWidgetSnapshot()
        WidgetCenter.shared.reloadAllTimelines()
        toast("已退出登录，当前为游客体验")
    }

    // MARK: - 桌面小组件深链
    func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == "suixing" else { return }
        let full = (url.host ?? "") + url.path
        if full.contains("fuel") {
            openFuelLog(startForm: false)
            return
        }
        if full.contains("service") {
            selectedTab = 3
            return
        }
        selectedTab = 0
        if full.contains("toggle_lock") {
            pendingWidgetAction = vehicle.locked == false ? .lock : .unlock
        } else if full.contains("start") {
            pendingWidgetAction = extras.engineRunning ? .engineStop : .engineStart
        } else if full.contains("horn") {
            pendingWidgetAction = .horn
        } else if full.contains("light") {
            pendingWidgetAction = .light
        }
    }

    // MARK: - 免责声明 / 油耗记录
    func acceptDisclaimer() {
        Store.disclaimerOk = true
        disclaimerOk = true
    }

    var fuelStats: FuelStats {
        FuelLogEngine.compute(fuelRecords)
    }

    func openFuelLog(startForm: Bool = false) {
        fuelStartForm = startForm
        showFuelLog = true
    }

    func closeFuelLog() {
        showFuelLog = false
        fuelStartForm = false
    }

    func saveFuelRecord(_ record: FuelRecord) {
        var next = fuelRecords.filter { $0.id != record.id }
        next.append(record)
        next.sort { a, b in
            if a.odometer != b.odometer { return a.odometer > b.odometer }
            return a.timeMs > b.timeMs
        }
        FuelLogStore.save(next)
        fuelRecords = next
        refreshWidgetSnapshot()
        toast("油耗记录已保存")
    }

    func deleteFuelRecord(_ id: String) {
        let next = fuelRecords.filter { $0.id != id }
        FuelLogStore.save(next)
        fuelRecords = next
        refreshWidgetSnapshot()
        toast("已删除油耗记录")
    }

    // MARK: - 刷新
    func refreshCloud(loud: Bool = false, full: Bool = true) async {
        if !loggedIn { if loud { showLogin = true }; return }
        if syncing { return }
        syncing = true
        if loud { syncError = nil }
        do {
            if full || Store.vin.isEmpty {
                _ = try await LynkClient.syncVehicles()
            }
            try await LynkClient.syncStatus()
            await LynkClient.syncFlow()
            if full || Store.fuelTankOfficial <= 0 { await LynkClient.syncCapability() }
            loadVehicleFromStore()
            refreshWidgetSnapshot()
            syncError = nil
            if loud { toast("已同步车辆状态") }
            await loadUserInfo()
            await loadSignInfo(silent: !loud)
            await maybeAutoSign()
        } catch {
            syncError = error.localizedDescription
            if loud { toast(error.localizedDescription, error: true) }
        }
        syncing = false
    }

    func loadUserInfo() async {
        if !loggedIn { return }
        do {
            let info = try await LynkClient.userInfo()
            if !info.name.isEmpty { Store.displayName = info.name; displayName = info.name }
            if !info.avatar.isEmpty { Store.avatarUrl = info.avatar; avatarUrl = info.avatar }
            if !info.mobile.isEmpty { phone = info.mobile }
        } catch { }
    }

    func loadSignInfo(silent: Bool) async {
        if !loggedIn { return }
        do {
            _ = try await LynkClient.signInfo()
            await LynkClient.refreshEnergy()
            signedToday = Store.signedToday
            streak = Store.streak
            signTotal = max(Store.total, Store.streak)
            points = Store.points
            coCoins = Store.coCoins
            reloadMonthSigned()
            reloadSignLog()
            await loadSignOverview()
        } catch {
            if !silent { toast(error.localizedDescription, error: true) }
        }
    }

    func maybeAutoSign() async {
        if autoSign && !signedToday && !signing {
            let f = DateFormatter(); f.dateFormat = "HH:mm"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
            if f.string(from: Date()) >= autoSignTime { await signNow() }
        }
        await runCommunityAutoIfDue()
    }

    // MARK: - 车控
    func runControl(_ action: CommandAction) async {
        if !loggedIn { showLogin = true; return }
        if let busy = commandInProgress {
            toast("正在执行\(busy.title)指令，请稍候")
            return
        }
        if Store.vin.isEmpty { toast("还没有同步到车辆", error: true); return }
        commandInProgress = action
        toast("正在发送\(action.title)指令…")
        let res = await LynkClient.execute(action)
        commandInProgress = nil
        lastControlTitle = action.title
        if res.ok {
            lastControlResult = res.msg
            if action == .lock { Store.lockState = "locked"; loadVehicleFromStore() }
            else if action == .unlock { Store.lockState = "unlocked"; loadVehicleFromStore() }
            toast("\(action.title)指令已发送，等待车辆执行")
            // 车控后云端状态有延迟：立即刷新小组件快照并安排 5s/15s 回读刷新（对齐安卓 1.1.26）
            refreshWidgetSnapshot()
            WidgetCenter.shared.reloadAllTimelines()
            schedulePostControlSync()
            if !res.sessionId.isEmpty {
                Task { [weak self] in
                    // 与安卓 1.1.21 一致：车辆端回执可能 30 秒后才落定（如 3015 响应超时），
                    // 轮询窗口拉长到约 32 秒；回执附上云端 description，不再只报裸状态码。
                    var gotReceipt = false
                    var queryError = ""
                    var status = ""
                    var desc = ""
                    let waits: [UInt64] = [800, 1100, 1500, 2000, 2600, 3500, 5000, 7000, 9000]
                    for w in waits {
                        try? await Task.sleep(nanoseconds: w * 1_000_000)
                        do {
                            let q = try await LynkClient.queryControlResult(sessionId: res.sessionId)
                            gotReceipt = true
                            let d = q["data"] as? [String: Any]
                            status = (d?["status"] as? String) ?? ""
                            let m = ((d?["message"] as? String).flatMap { $0.isEmpty ? nil : $0 }) ?? ((d?["msg"] as? String) ?? "")
                            desc = (d?["description"] as? String) ?? ""
                            if !m.isEmpty { queryError = m }
                            if !status.isEmpty && status != "0" { break }
                        } catch {
                            queryError = error.localizedDescription
                            break
                        }
                    }
                    var summary = "\(action.title)已受理"
                    if !status.isEmpty { summary += " · 云端状态 \(status)" }
                    if !desc.isEmpty { summary += " · \(desc)" }
                    if !queryError.isEmpty { summary += " · \(queryError)" }
                    else if !gotReceipt { summary += " · 暂未查到执行回执" }
                    await MainActor.run { self?.lastControlResult = summary }
                    let st = status.trimmingCharacters(in: .whitespaces)
                    if !st.isEmpty && st != "0" && desc.contains("响应超时") {
                        toast("\(action.title)：云端已下发指令，车辆端没有应答（超时）。官方 App 此刻也可能同样失败，多为车端网络临时问题，请稍后再试")
                    } else if !st.isEmpty && st != "0" {
                        var t = "\(action.title)云端回执：状态 \(st)"
                        if !desc.isEmpty { t += " · \(desc)" }
                        if !queryError.isEmpty && queryError != st && queryError != desc { t += " · \(queryError)" }
                        toast(t, error: st == "2" || st.uppercased().contains("FAIL"))
                    } else if !queryError.isEmpty {
                        toast("\(action.title)回执查询失败：\(queryError)", error: true)
                    } else {
                        toast("\(action.title)已下发，暂未查到执行回执，请稍后刷新车况")
                    }
                }
            }
            let waits: [UInt64] = [1500, 3000, 5500]
            for w in waits {
                try? await Task.sleep(nanoseconds: w * 1_000_000)
                if loggedIn { await refreshCloud(loud: false, full: false) }
            }
        } else {
            lastControlResult = res.msg
            toast("\(action.title)失败：\(res.msg)", error: true)
        }
    }

    // MARK: - 全部控制（车窗 RWS / 空调 RCE，对齐安卓 1.1.25）

    /// 打开「全部控制」面板；温度初值取云端目标温度（无则 22℃），之后保留用户选择（与安卓一致）。
    func openAllControls() {
        if !comfortTempSeeded {
            comfortTemp = min(max(extras.acTargetTemp ?? 22, 17), 32)
            comfortTempSeeded = true
        }
        showAllControls = true
    }

    /// 远程舒适指令（车窗 RWS / 空调 RCE）：独立于主车控 CommandAction 流程，温度动态指定。
    /// 不做回执轮询（与安卓一致）：下发结果即最终结果，车窗/空调状态随车况回读自动回显。
    func executeComfort(_ comfort: RemoteComfort) {
        if !loggedIn { showLogin = true; return }
        if comfortPending != nil { return }
        if commandInProgress != nil { toast("上一条指令执行中，请稍候"); return }
        if Store.vin.isEmpty { toast("还没有同步到车辆", error: true); return }
        comfortPending = comfort
        comfortError = nil
        Task {
            let res = await LynkClient.control(serviceId: comfort.serviceId, command: comfort.command, params: comfort.params, durationSec: 0)
            if !res.ok {
                comfortPending = nil
                comfortError = res.msg
                toast("\(comfort.title)失败：\(res.msg)", error: true)
                return
            }
            comfortPending = nil
            refreshWidgetSnapshot()
            WidgetCenter.shared.reloadAllTimelines()
            toast("\(comfort.title)指令已发送，等待车辆执行")
            lastControlTitle = comfort.title
            lastControlResult = "指令已下发"
            // 车控后云端状态有延迟：后台回读几次（1.5s/3s/5.5s，与安卓一致），
            // 小组件另按 5s/15s 回读刷新（对齐安卓 1.1.26）
            schedulePostControlSync()
            Task {
                for w: UInt64 in [1500, 3000, 5500] {
                    try? await Task.sleep(nanoseconds: w * 1_000_000)
                    if loggedIn { await refreshCloud(loud: false, full: false) }
                }
            }
        }
    }

    /// 车控指令下发后 5s/15s 各回读一次车况并刷新小组件（对齐安卓 1.1.26 schedulePostControlSync）。
    func schedulePostControlSync() {
        Task {
            for w: UInt64 in [5_000_000_000, 15_000_000_000] {
                try? await Task.sleep(nanoseconds: w)
                if !loggedIn { return }
                await refreshCloud(loud: false, full: false)
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
    }

    // MARK: - 签到
    func signNow() async {
        if !loggedIn { showLogin = true; return }
        if signing { return }
        signing = true
        let (ok, msg) = await LynkClient.signDo()
        signing = false
        if ok {
            toast(msg)
            signedToday = Store.signedToday
            streak = Store.streak
            signTotal = max(Store.total, Store.streak)
            await LynkClient.refreshEnergy()
            points = Store.points
            coCoins = Store.coCoins
            signedToday = Store.signedToday
            reloadMonthSigned()
            reloadSignLog()
            await loadSignOverview()
        } else {
            toast(msg, error: true)
        }
    }

    // MARK: - 晴空：签到概览 / 补签 / 社区任务
    private func reloadMonthSigned() {
        signMonthKey = Store.signMonthKey
        signMonthSigned = Set(Store.signMonthSigned.split(separator: ",").map(String.init))
    }

    private func reloadSignLog() {
        if let d = Store.signLogJson.data(using: .utf8), let arr = try? JSONSerialization.jsonObject(with: d) as? [[String: Any]] {
            signLog = arr.map { SkyLogItem(title: ($0["title"] as? String) ?? "", summary: ($0["summary"] as? String) ?? "", ok: ($0["ok"] as? Bool) ?? true, timeMs: ($0["time"] as? Double) ?? 0) }
        } else {
            signLog = []
        }
    }

    func loadSignOverview() async {
        if !loggedIn { return }
        signOverviewLoading = true
        let cal = Calendar(identifier: .gregorian)
        let now = Date()
        let y = cal.component(.year, from: now)
        let m = cal.component(.month, from: now)
        let res = await LynkClient.signOverview(year: y, month: m)
        signOverviewLoading = false
        signOverviewError = res.error
        streak = Store.streak
        coCoins = Store.coCoins
        points = Store.points
        signCoPoints = Store.signCoPoints
        signEnergy = Store.signEnergy
        signEnergyLevel = Store.signEnergyLevel
        signCardNumber = Store.signCardNumber
        reloadMonthSigned()
    }

    func supplementSign(_ dateStr: String) async {
        if !loggedIn { showLogin = true; return }
        if supplementing { return }
        supplementing = true
        let (ok, msg) = await LynkClient.supplementSign(dateStr)
        supplementing = false
        toast(msg, error: !ok)
        if ok {
            _ = try? await LynkClient.signInfo()
            await loadSignOverview()
            reloadSignLog()
        }
    }

    func commentNow() async {
        if !loggedIn { showLogin = true; return }
        if commenting { return }
        if Store.lastCommentDate == LynkClient.todayYmd() { toast("今日已评论，明天再来"); return }
        commenting = true
        let (ok, msg) = await LynkClient.commentDo()
        commenting = false
        lastCommentDate = Store.lastCommentDate
        lastCommentMessage = Store.lastCommentMessage
        reloadSignLog()
        toast(msg, error: !ok)
        if ok { await loadSignOverview() }
    }

    func shareLoveNow() async {
        if !loggedIn { showLogin = true; return }
        if sharingLove { return }
        if Store.lastShareDate == LynkClient.todayYmd() { toast("今日已分享，明天再来"); return }
        sharingLove = true
        let (ok, msg) = await LynkClient.shareLoveDo()
        sharingLove = false
        lastShareDate = Store.lastShareDate
        lastShareMessage = Store.lastShareMessage
        reloadSignLog()
        toast(msg, error: !ok)
        if ok { await loadSignOverview() }
    }

    func setAutoComment(_ on: Bool) {
        autoComment = on
        Store.autoComment = on
        toast(on ? "已开启自动发表评论" : "已关闭自动发表评论")
    }

    func setAutoShareLove(_ on: Bool) {
        autoShareLove = on
        Store.autoShareLove = on
        toast(on ? "已开启自动分享热爱" : "已关闭自动分享热爱")
    }

    func setCommunityAutoTime(_ time: String) {
        communityAutoTime = time
        Store.communityAutoTime = time
        toast("自动社区任务时间已设为每天 \(time)")
    }

    func saveCommentPool(_ text: String) {
        commentPool = text
        Store.commentPool = text
        let n = LynkClient.commentPoolLines().count
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { toast("已恢复内置评论文案（\(n) 条）") }
        else { toast("已保存评论文案（\(n) 条）") }
    }

    private var communityCatchDay: String = ""

    func runCommunityAutoIfDue() async {
        if !loggedIn || Store.centerToken.isEmpty { return }
        let f = DateFormatter(); f.dateFormat = "HH:mm"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        let hm = f.string(from: Date())
        let day = LynkClient.todayYmd()
        if hm < communityAutoTime || communityCatchDay == day { return }
        let needComment = autoComment && Store.lastCommentDate != day
        let needShare = autoShareLove && Store.lastShareDate != day
        if !needComment && !needShare { return }
        communityCatchDay = day
        if needComment { _ = await LynkClient.commentDo() }
        if needShare { _ = await LynkClient.shareLoveDo() }
        lastCommentDate = Store.lastCommentDate
        lastCommentMessage = Store.lastCommentMessage
        lastShareDate = Store.lastShareDate
        lastShareMessage = Store.lastShareMessage
        reloadSignLog()
        await loadSignOverview()
    }

    func setAutoSign(_ on: Bool) {
        autoSign = on
        Store.autoSign = on
    }
    func setAutoShare(_ on: Bool) {
        autoShare = on
        Store.autoShare = on
    }
    func setAutoSignTime(_ time: String) {
        autoSignTime = time
        Store.autoSignTime = time
    }
}

extension Store {
    static func sinDeleteAll() {
        ["signed_today", "signed_date", "sign_streak", "sign_total", "sign_points", "sign_co_coins"].forEach { d.removeObject(forKey: $0) }
    }
}
