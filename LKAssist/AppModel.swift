import SwiftUI
import Combine

@MainActor
final class AppModel: ObservableObject {
    @Published var selectedTab: Int = 0
    @Published var showLogin: Bool = false
    @Published var loggedIn: Bool = false
    @Published var phone: String = ""
    @Published var displayName: String = Store.displayName
    @Published var avatarUrl: String = Store.avatarUrl
    @Published var vehicle: VehicleInfo = AppModel.demoVehicleInfo()
    @Published var extras: VehicleExtras = VehicleExtras()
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
        signTotal = Store.total
        points = Store.points
        coCoins = Store.coCoins
        fuelRecords = loggedIn ? FuelLogStore.load() : []
        autoSign = Store.autoSign
        autoSignTime = Store.autoSignTime
        autoShare = Store.autoShare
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
        refreshWidgetSnapshot()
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
            signTotal = Store.total
            points = Store.points
            coCoins = Store.coCoins
        } catch {
            if !silent { toast(error.localizedDescription, error: true) }
        }
    }

    func maybeAutoSign() async {
        if !autoSign || signedToday || signing { return }
        let f = DateFormatter(); f.dateFormat = "HH:mm"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        let now = f.string(from: Date())
        if now < autoSignTime { return }
        await signNow()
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
            if !res.sessionId.isEmpty {
                Task { [weak self] in
                    var delays: [UInt64] = [800, 1100, 1500, 2000, 2600, 3500]
                    for (i, d) in delays.enumerated() {
                        try? await Task.sleep(nanoseconds: d * 1_000_000)
                        if let q = try? await LynkClient.queryControlResult(sessionId: res.sessionId) {
                            let status = ((q["data"] as? [String: Any])?["status"] as? String) ?? ""
                            if !status.isEmpty {
                                await MainActor.run { self?.lastControlResult = "云端状态 \(status)" }
                                if i >= 1 { break }
                            }
                        }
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
            signTotal = Store.total
            await LynkClient.refreshEnergy()
            points = Store.points
            coCoins = Store.coCoins
        } else {
            toast(msg, error: true)
        }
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
