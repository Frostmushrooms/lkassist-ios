import Foundation
import CryptoKit
import CommonCrypto
import UIKit
import Security

enum LynkError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self { case .message(let m): return m }
    }
}

enum Store {
    static let d = UserDefaults.standard
    static var centerToken: String { get { d.string(forKey: "center_token") ?? "" } set { d.set(newValue, forKey: "center_token") } }
    static var centerRefresh: String { get { d.string(forKey: "center_refresh") ?? "" } set { d.set(newValue, forKey: "center_refresh") } }
    static var centerExpireAt: Double { get { d.double(forKey: "center_expire_at") } set { d.set(newValue, forKey: "center_expire_at") } }
    static var centerRefreshExpireAt: Double { get { d.double(forKey: "center_refresh_expire_at") } set { d.set(newValue, forKey: "center_refresh_expire_at") } }
    static var gricToken: String { get { d.string(forKey: "gric_token") ?? "" } set { d.set(newValue, forKey: "gric_token") } }
    static var gricRefresh: String { get { d.string(forKey: "gric_refresh") ?? "" } set { d.set(newValue, forKey: "gric_refresh") } }
    static var phone: String { get { d.string(forKey: "phone") ?? "" } set { d.set(newValue, forKey: "phone") } }
    static var vin: String { get { d.string(forKey: "vin") ?? "" } set { d.set(newValue, forKey: "vin") } }
    static var series: String { get { d.string(forKey: "series") ?? "" } set { d.set(newValue, forKey: "series") } }
    static var plate: String { get { d.string(forKey: "plate") ?? "" } set { d.set(newValue, forKey: "plate") } }
    static var model: String { get { d.string(forKey: "model") ?? "我的领克" } set { d.set(newValue, forKey: "model") } }
    static var mileage: Int { get { d.object(forKey: "mileage") as? Int ?? -1 } set { d.set(newValue, forKey: "mileage") } }
    static var fuel: Int { get { d.object(forKey: "fuel") as? Int ?? -1 } set { d.set(newValue, forKey: "fuel") } }
    static var fuelText: String { get { d.string(forKey: "fuel_text") ?? "" } set { d.set(newValue, forKey: "fuel_text") } }
    static var rangeKm: Int { get { d.object(forKey: "range") as? Int ?? -1 } set { d.set(newValue, forKey: "range") } }
    static var lockState: String { get { d.string(forKey: "lock_state") ?? "" } set { d.set(newValue, forKey: "lock_state") } }
    static var updatedAt: Double { get { d.double(forKey: "updated_at") } set { d.set(newValue, forKey: "updated_at") } }
    static var statusJson: String { get { d.string(forKey: "status_json") ?? "" } set { d.set(newValue, forKey: "status_json") } }
    static var parkedSinceMs: Double { get { d.double(forKey: "parked_since") } set { d.set(newValue, forKey: "parked_since") } }
    static var flowText: String { get { d.string(forKey: "flow_text") ?? "" } set { d.set(newValue, forKey: "flow_text") } }
    static var maintOfficialDate: String { get { d.string(forKey: "maint_official_date") ?? "" } set { d.set(newValue, forKey: "maint_official_date") } }
    static var maintOfficialKm: Int { get { d.object(forKey: "maint_official_km") as? Int ?? -1 } set { d.set(newValue, forKey: "maint_official_km") } }
    static var colorName: String { get { d.string(forKey: "car_color") ?? "" } set { d.set(newValue, forKey: "car_color") } }
    static var colorCode: String { get { d.string(forKey: "car_color_code") ?? "" } set { d.set(newValue, forKey: "car_color_code") } }
    static var photoUrl: String { get { d.string(forKey: "car_photo_url") ?? "" } set { d.set(newValue, forKey: "car_photo_url") } }
    static var seriesName: String { get { d.string(forKey: "car_series_name") ?? "" } set { d.set(newValue, forKey: "car_series_name") } }
    static var itemName: String { get { d.string(forKey: "car_item_name") ?? "" } set { d.set(newValue, forKey: "car_item_name") } }
    static var fuelTankOfficial: Double { get { d.double(forKey: "vehicle_fuel_tank") } set { d.set(newValue, forKey: "vehicle_fuel_tank") } }
    static var savedPhone: String { get { d.string(forKey: "saved_phone") ?? "" } set { d.set(newValue, forKey: "saved_phone") } }
    static var autoLogin: Bool { get { d.object(forKey: "login_auto") as? Bool ?? true } set { d.set(newValue, forKey: "login_auto") } }
    static var signedToday: Bool { get { d.bool(forKey: "signed_today") } set { d.set(newValue, forKey: "signed_today") } }
    static var signedDate: String { get { d.string(forKey: "signed_date") ?? "" } set { d.set(newValue, forKey: "signed_date") } }
    static var streak: Int { get { d.integer(forKey: "sign_streak") } set { d.set(newValue, forKey: "sign_streak") } }
    static var total: Int { get { d.integer(forKey: "sign_total") } set { d.set(newValue, forKey: "sign_total") } }
    static var points: Int { get { d.integer(forKey: "sign_points") } set { d.set(newValue, forKey: "sign_points") } }
    static var coCoins: Int { get { d.integer(forKey: "sign_co_coins") } set { d.set(newValue, forKey: "sign_co_coins") } }
    static var autoSign: Bool { get { d.object(forKey: "auto_sign") as? Bool ?? true } set { d.set(newValue, forKey: "auto_sign") } }
    static var autoSignTime: String { get { d.string(forKey: "auto_sign_time") ?? "07:30" } set { d.set(newValue, forKey: "auto_sign_time") } }
    static var autoShare: Bool { get { d.object(forKey: "auto_share") as? Bool ?? true } set { d.set(newValue, forKey: "auto_share") } }
    static var signEnergy: Int { get { d.integer(forKey: "sign_energy") } set { d.set(newValue, forKey: "sign_energy") } }
    static var signEnergyLevel: String { get { d.string(forKey: "sign_energy_level") ?? "" } set { d.set(newValue, forKey: "sign_energy_level") } }
    static var signCardNumber: Int { get { d.integer(forKey: "sign_card_number") } set { d.set(newValue, forKey: "sign_card_number") } }
    static var signCoPoints: Int { get { d.integer(forKey: "sign_co_points") } set { d.set(newValue, forKey: "sign_co_points") } }
    static var signMonthKey: String { get { d.string(forKey: "sign_month_key") ?? "" } set { d.set(newValue, forKey: "sign_month_key") } }
    static var signMonthSigned: String { get { d.string(forKey: "sign_month_signed") ?? "" } set { d.set(newValue, forKey: "sign_month_signed") } }
    static var signLogJson: String { get { d.string(forKey: "sign_log") ?? "[]" } set { d.set(newValue, forKey: "sign_log") } }
    static var autoShareLove: Bool { get { d.object(forKey: "auto_share_love") as? Bool ?? false } set { d.set(newValue, forKey: "auto_share_love") } }
    static var autoComment: Bool { get { d.object(forKey: "auto_comment") as? Bool ?? false } set { d.set(newValue, forKey: "auto_comment") } }
    static var communityAutoTime: String { get { d.string(forKey: "community_auto_time") ?? "09:20" } set { d.set(newValue, forKey: "community_auto_time") } }
    static var commentPool: String { get { d.string(forKey: "comment_pool") ?? "" } set { d.set(newValue, forKey: "comment_pool") } }
    static var lastShareDate: String { get { d.string(forKey: "last_share_date") ?? "" } set { d.set(newValue, forKey: "last_share_date") } }
    static var lastShareMessage: String { get { d.string(forKey: "last_share_message") ?? "" } set { d.set(newValue, forKey: "last_share_message") } }
    static var lastCommentDate: String { get { d.string(forKey: "last_comment_date") ?? "" } set { d.set(newValue, forKey: "last_comment_date") } }
    static var lastCommentMessage: String { get { d.string(forKey: "last_comment_message") ?? "" } set { d.set(newValue, forKey: "last_comment_message") } }
    static var maintLastKm: Int { get { d.object(forKey: "maint_last_km") as? Int ?? -1 } set { d.set(newValue, forKey: "maint_last_km") } }
    static var maintLastDate: String { get { d.string(forKey: "maint_last_date") ?? "" } set { d.set(newValue, forKey: "maint_last_date") } }
    static var maintCycleKm: Int { get { d.object(forKey: "maint_cycle_km") as? Int ?? 10000 } set { d.set(newValue, forKey: "maint_cycle_km") } }
    static var maintCycleMonths: Int { get { d.object(forKey: "maint_cycle_months") as? Int ?? 12 } set { d.set(newValue, forKey: "maint_cycle_months") } }
}

enum KeychainStore {
    static func savePassword(_ value: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "lkassist.password", kSecAttrAccount as String: "default"]
        SecItemDelete(query as CFDictionary)
        if value.isEmpty { return }
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(add as CFDictionary, nil)
    }
    static func loadPassword() -> String {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "lkassist.password", kSecAttrAccount as String: "default", kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
}

enum LynkClient {
    static let GW_BASE = "https://app-services.lynkco.com.cn"
    static let NATIVE_BASE = "https://app-api-gw-toc.lynkco.com"
    static let GRIC = "https://gric-api.geely.com"
    static let GRIC_HF = "https://gric-hf-api.geely.com"
    static let APP_KEY = "203760416"
    static let APP_SECRET = "e1msl9aqd101gfcjpo873hrs5jg752og"
    static let LOGIN_CODE = "SWGeelyCode"
    static let UA = "ALIYUN-ANDROID-UA"
    static let APP_VER = "4.3.1"
    static let APP_BUILD = "403101550"
    static let GRIC_SECRET = "e70024ed24bda3cbd4a6295ed3fac5aa"
    static let GRIC_APP_ID = "GEELYCNCH001M0001"
    static let DEFAULT_APPSECRET = "OTc1NTY3NjUxNDg4RjUzQ0UzMTUxRERDN0I5QzJBNDBGOTZBRkQ5NDJGMDk1RTg3MDNDRDU4NUJDMUEwNjVGRDBCNzRERkMxQUE3RDFCMzI5MjI4NTU4NUM2RURCRDI2"
    static let VEH_AES_KEY = "2cd8bafdd1c4789a"
    static let VEH_AES_IV = "765a61ce8a29a2e1"

    // MARK: - 工具
    static func md5Hex(_ s: String) -> String {
        Insecure.MD5.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined()
    }
    static func md5B64(_ s: String) -> String {
        Data(Insecure.MD5.hash(data: Data(s.utf8))).base64EncodedString()
    }
    static func hmacB64(_ key: String, _ data: String) -> String {
        let code = HMAC<SHA256>.authenticationCode(for: Data(data.utf8), using: SymmetricKey(data: Data(key.utf8)))
        return Data(code).base64EncodedString()
    }
    static func b64(_ data: Data) -> String { data.base64EncodedString() }
    static func aesEncrypt(_ s: String) -> String {
        let key = Data(VEH_AES_KEY.utf8), iv = Data(VEH_AES_IV.utf8), input = Data(s.utf8)
        let outCapacity = input.count + kCCBlockSizeAES128
        var out = Data(count: outCapacity)
        var num: size_t = 0
        let status = out.withUnsafeMutableBytes { outPtr -> CCCryptorStatus in
            key.withUnsafeBytes { keyPtr in
                iv.withUnsafeBytes { ivPtr in
                    input.withUnsafeBytes { dataPtr in
                        CCCrypt(CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES), CCOptions(kCCOptionPKCS7Padding),
                                keyPtr.baseAddress, kCCKeySizeAES128, ivPtr.baseAddress,
                                dataPtr.baseAddress, input.count, outPtr.baseAddress, outCapacity, &num)
                    }
                }
            }
        }
        if status == kCCSuccess { return out.prefix(Int(num)).base64EncodedString() }
        return input.base64EncodedString()
    }
    static func gmtDate() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "GMT")
        f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss 'GMT'"
        return f.string(from: Date())
    }
    static func enc(_ s: String) -> String {
        s.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")) ?? s
    }
    static func sortedQuery(_ q: [String: String]?) -> String {
        guard let q = q else { return "" }
        return q.keys.sorted().map { "\(enc($0))=\(enc(q[$0] ?? ""))" }.joined(separator: "&")
    }
    static func sortedQueryRaw(_ q: [String: String]?) -> String {
        guard let q = q else { return "" }
        return q.keys.sorted().compactMap { k -> String? in
            let v = q[k] ?? ""
            return v.isEmpty ? nil : "\(k)=\(v)"
        }.joined(separator: "&")
    }
    static func fullDeviceId() -> String {
        let vid = UIDevice.current.identifierForVendor?.uuidString ?? "mogu"
        return md5Hex("lkassist:" + vid)
    }
    static func deviceId() -> String {
        return String(fullDeviceId().prefix(16))
    }
    static func deviceHeaders() -> [String: String] {
        ["gl_dev_name": "sdk_gphone64_arm64", "gl_dev_model": "sdk_gphone64_arm64", "gl_dev_brand": "google",
         "gl_dev_platform": "android", "gl_os_version": "15", "gl_app_version": APP_VER, "gl_app_build": APP_BUILD,
         "gl_dev_id": deviceId()]
    }
    static func json(_ s: String) -> [String: Any] {
        guard let d = s.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) else { return [:] }
        return o as? [String: Any] ?? [:]
    }
    static func jsonString(_ obj: Any) -> String {
        guard JSONSerialization.isValidJSONObject(obj), let d = try? JSONSerialization.data(withJSONObject: obj, options: []) else { return "{}" }
        return String(data: d, encoding: .utf8) ?? "{}"
    }
    static func bodyData(_ obj: Any) -> Data {
        (try? JSONSerialization.data(withJSONObject: obj, options: [])) ?? Data("{}".utf8)
    }
    static func str(_ j: [String: Any], _ key: String) -> String {
        if let v = j[key] {
            if let s = v as? String { return s }
            if let n = v as? NSNumber { return n.stringValue }
        }
        return ""
    }
    static func num(_ j: [String: Any], _ key: String) -> Double {
        if let n = j[key] as? NSNumber { return n.doubleValue }
        if let s = j[key] as? String { return Double(s) ?? 0 }
        return 0
    }
    static func findString(_ j: [String: Any], _ key: String) -> String {
        if let v = j[key] {
            if let s = v as? String, !s.isEmpty { return s }
            if let n = v as? NSNumber { return n.stringValue }
        }
        if let data = j["data"] as? [String: Any] {
            if let v = data[key] {
                if let s = v as? String, !s.isEmpty { return s }
                if let n = v as? NSNumber { return n.stringValue }
            }
            if let ctd = data["centerTokenDto"] as? [String: Any], let s = ctd[key] as? String, !s.isEmpty { return s }
        }
        return ""
    }
    static func findNum(_ j: [String: Any], _ key: String) -> Double {
        if let n = j[key] as? NSNumber { return n.doubleValue }
        if let s = j[key] as? String, let d = Double(s) { return d }
        if let data = j["data"] as? [String: Any] {
            if let n = data[key] as? NSNumber { return n.doubleValue }
            if let s = data[key] as? String, let d = Double(s) { return d }
            if let ctd = data["centerTokenDto"] as? [String: Any] {
                if let n = ctd[key] as? NSNumber { return n.doubleValue }
                if let s = ctd[key] as? String, let d = Double(s) { return d }
            }
        }
        return 0
    }
    static func msgOf(_ txt: String, _ j: [String: Any]? = nil) -> String {
        let obj = j ?? json(txt)
        let m = str(obj, "message")
        if !m.isEmpty { return m }
        let m2 = str(obj, "msg")
        if !m2.isEmpty { return m2 }
        let code = str(obj, "code")
        if !code.isEmpty { return "请求失败（\(code)）" }
        return String(txt.prefix(120))
    }

    // MARK: - HTTP
    static func rawHttp(_ method: String, _ url: String, _ headers: [String: String], _ body: String?) async throws -> (Int, String) {
        guard let u = URL(string: url) else { throw LynkError.message("地址无效") }
        var req = URLRequest(url: u)
        req.httpMethod = method
        req.timeoutInterval = 25
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        if let body = body, !body.isEmpty, method != "GET" { req.httpBody = Data(body.utf8) }
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let http = resp as? HTTPURLResponse
            return (http?.statusCode ?? 0, String(data: data, encoding: .utf8) ?? "")
        } catch {
            throw LynkError.message("网络错误：\(error.localizedDescription)")
        }
    }

    static func rawHttpThrow(_ method: String, _ url: String, _ headers: [String: String], _ body: String?) async throws -> String {
        let (code, txt) = try await rawHttp(method, url, headers, body)
        if code < 200 || code >= 300 { throw LynkError.message("HTTP \(code) \(String(txt.prefix(100)))") }
        return txt
    }

    // MARK: - 阿里云网关（登录）
    static func gw(_ method: String, _ path: String, query: [String: String]?, body: String?, loginSign: Bool, extra: [String: String]? = nil) async throws -> String {
        let accept = "application/json; charset=utf-8"
        let contentType = method == "GET" ? "application/x-www-form-urlencoded; charset=utf-8" : "application/json; charset=utf-8"
        var signed: [String: String] = [
            "x-ca-key": APP_KEY,
            "x-ca-nonce": UUID().uuidString,
            "x-ca-timestamp": String(Int64(Date().timeIntervalSince1970 * 1000))
        ]
        if loginSign { signed["x-ca-appcode"] = LOGIN_CODE }
        let date = gmtDate()
        var sb = "\(method.uppercased())\n\(accept)\n"
        sb += (body != nil && !(body ?? "").isEmpty) ? md5B64(body!) : ""
        sb += "\n\(contentType)\n\(date)\n"
        for k in signed.keys.sorted() { sb += "\(k):\(signed[k] ?? "")\n" }
        sb += path
        let qsRaw = sortedQueryRaw(query)
        if !qsRaw.isEmpty { sb += "?\(qsRaw)" }
        let qs = sortedQuery(query)
        var h = signed
        h["x-ca-signature"] = hmacB64(APP_SECRET, sb)
        h["x-ca-signature-headers"] = loginSign ? "x-ca-appcode,x-ca-nonce,x-ca-key,x-ca-timestamp" : "x-ca-nonce,x-ca-timestamp,x-ca-key"
        h["date"] = date
        h["accept"] = accept
        h["content-type"] = contentType
        if let body = body, !body.isEmpty { h["content-md5"] = md5B64(body) }
        h["ca_version"] = "1"
        h["User-Agent"] = UA
        h["appVersionCode"] = APP_VER
        h["appVersionName"] = APP_BUILD
        h["publicPlatform"] = "android"
        for (k, v) in deviceHeaders() { h[k] = v }
        if let extra = extra { for (k, v) in extra { h[k] = v } }
        let url = GW_BASE + path + (qs.isEmpty ? "" : "?\(qs)")
        return try await rawHttpThrow(method, url, h, body)
    }

    static func gwWithCode(_ method: String, _ path: String, query: [String: String]?, extra: [String: String], centerFlow: Bool) async throws -> String {
        let accept = "application/json; charset=utf-8"
        let contentType = "application/x-www-form-urlencoded; charset=utf-8"
        let signed: [String: String] = ["x-ca-key": APP_KEY, "x-ca-nonce": UUID().uuidString, "x-ca-timestamp": String(Int64(Date().timeIntervalSince1970 * 1000))]
        let date = gmtDate()
        var sb = "\(method.uppercased())\n\(accept)\n\n\(contentType)\n\(date)\n"
        for k in signed.keys.sorted() { sb += "\(k):\(signed[k] ?? "")\n" }
        sb += path
        let qsRaw = sortedQueryRaw(query)
        if !qsRaw.isEmpty { sb += "?\(qsRaw)" }
        let qs = sortedQuery(query)
        var h = signed
        h["x-ca-signature"] = hmacB64(APP_SECRET, sb)
        h["x-ca-signature-headers"] = "x-ca-nonce,x-ca-timestamp,x-ca-key"
        h["date"] = date
        h["accept"] = accept
        h["content-type"] = contentType
        if method != "GET" { h["content-md5"] = md5B64("") }
        for (k, v) in extra { h[k] = v }
        h["ca_version"] = "1"
        h["User-Agent"] = UA
        h["appVersionCode"] = centerFlow ? APP_BUILD : APP_VER
        h["appVersionName"] = centerFlow ? APP_VER : APP_BUILD
        for (k, v) in deviceHeaders() { h[k] = v }
        let url = GW_BASE + path + (qs.isEmpty ? "" : "?\(qs)")
        return try await rawHttpThrow(method, url, h, nil)
    }

    // MARK: - 极验 & 登录
    static func userInfo() async throws -> (name: String, avatar: String, mobile: String) {
        let txt = try await gw("GET", "/auth/user/info", query: nil, body: nil, loginSign: false, extra: ["token": Store.centerToken, "appsecret": DEFAULT_APPSECRET])
        let j = json(txt)
        guard let d = j["data"] as? [String: Any] else { throw LynkError.message(msgOf(txt, j)) }
        return (str(d, "displayName"), str(d, "avatarUrl"), str(d, "mobile"))
    }

    static func securityConfig() async throws -> [String: Any] {
        let txt = try await gw("GET", "/auth/v1/security/config", query: ["type": "GEE_TEST_V4"], body: nil, loginSign: true, extra: ["tenantid": "569001643002", "x-refresh-token": "true"])
        let j = json(txt)
        guard let data = j["data"] as? [String: Any], (str(j, "code").lowercased() == "success") else {
            throw LynkError.message("安全配置失败：\(msgOf(txt, j))")
        }
        return data
    }

    static func validateCaptcha(payload: [String: Any]) async throws -> String {
        let body: [String: Any] = [
            "passToken": payload["passToken"] ?? "",
            "lotNumber": payload["lotNumber"] ?? "",
            "genTime": payload["genTime"] ?? "",
            "captchaOutput": payload["captchaOutput"] ?? "",
            "scene": payload["scene"] ?? "mobileLoginSendsms"
        ]
        let txt = try await gw("POST", "/auth/v1/security/geeTestV4/validate", query: nil, body: jsonString(body), loginSign: true, extra: ["tenantid": "569001643002", "x-refresh-token": "true"])
        let j = json(txt)
        let id = ((j["data"] as? [String: Any])?["certifyId"] as? String) ?? ""
        if id.isEmpty { throw LynkError.message("极验校验失败：\(msgOf(txt, j))") }
        return id
    }

    static func sendSms(mobile: String, certifyId: String) async throws {
        let body = ["mobile": mobile, "challenge": certifyId]
        let txt = try await gw("POST", "/auth/login/sliding/sendSms", query: nil, body: jsonString(body), loginSign: false)
        let j = json(txt)
        let code = str(j, "code")
        if !(code.isEmpty || code.lowercased() == "success" || code == "200" || code == "0") { throw LynkError.message(msgOf(txt, j)) }
    }

    static func loginByCode(mobile: String, code: String) async throws {
        let q: [String: String] = ["deviceType": "ANDROID", "appVersion": APP_VER, "hardwareDeviceId": deviceId(), "deviceId": fullDeviceId(), "mobile": mobile, "deviceModel": "sdk_gphone64_arm64", "verificationCode": code]
        let txt = try await gw("POST", "/auth/login/mobileCodeLogin", query: q, body: "{}", loginSign: false, extra: ["certifyid": ""])
        let j = json(txt)
        let token = findString(j, "token")
        if token.isEmpty { throw LynkError.message(msgOf(txt, j)) }
        saveCenter(j: j, token: token, mobile: mobile)
        try await exchangeAndSave(centerToken: token)
    }

    /// 与安卓端完全一致：登录密码使用 AES-128-CBC/PKCS7（key=iv="db2139561c9fe068"）十六进制。
    static func encryptLoginPassword(_ plain: String) -> String {
        let key = Data("db2139561c9fe068".utf8)
        let iv = key
        let input = Data(plain.utf8)
        let outCapacity = input.count + kCCBlockSizeAES128
        var out = Data(count: outCapacity)
        var num: size_t = 0
        let status = out.withUnsafeMutableBytes { outPtr -> CCCryptorStatus in
            key.withUnsafeBytes { keyPtr in
                iv.withUnsafeBytes { ivPtr in
                    input.withUnsafeBytes { dataPtr in
                        CCCrypt(CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES), CCOptions(kCCOptionPKCS7Padding),
                                keyPtr.baseAddress, kCCKeySizeAES128, ivPtr.baseAddress,
                                dataPtr.baseAddress, input.count, outPtr.baseAddress, outCapacity, &num)
                    }
                }
            }
        }
        if status == kCCSuccess {
            return out.prefix(Int(num)).map { String(format: "%02x", $0) }.joined()
        }
        return md5Hex(plain)
    }

    static func loginByPassword(mobile: String, password: String, certifyId: String) async throws {
        let encrypted = encryptLoginPassword(password)
        let candidates = [encrypted]
        var lastMsg = ""
        var lastCode = ""
        for cand in candidates {
            let q: [String: String] = ["deviceType": "ANDROID", "appVersion": APP_VER, "password": cand, "hardwareDeviceId": deviceId(), "deviceId": fullDeviceId(), "challenge": certifyId, "deviceModel": "sdk_gphone64_arm64", "username": mobile]
            let txt = try await gw("POST", "/auth/login/sliding/login", query: q, body: "{}", loginSign: false, extra: ["certifyid": ""])
            let j = json(txt)
            let token = findString(j, "token")
            if !token.isEmpty {
                saveCenter(j: j, token: token, mobile: mobile)
                try await exchangeAndSave(centerToken: token)
                return
            }
            lastCode = str(j, "code")
            lastMsg = msgOf(txt, j)
            let low = (lastCode + " " + lastMsg).lowercased()
            let pwdError = low.contains("passwd") || low.contains("password") || (lastMsg.contains("密码") && !low.contains("certify") && !low.contains("验证码"))
            if !pwdError { break }
        }
        let low = (lastCode + " " + lastMsg).lowercased()
        if low.contains("untrusted") || low.contains("device") { throw LynkError.message("当前设备需要短信验证，请改用验证码登录") }
        if low.contains("certify") || low.contains("captcha") || low.contains("challenge") { throw LynkError.message("需要完成滑块验证后登录") }
        if low.contains("passwd") || low.contains("password") || lastMsg.contains("密码") {
            throw LynkError.message("账号或密码校验未通过（已尝试多种客户端加密口径）。若密码确认无误，请先用验证码登录：\(lastMsg)")
        }
        throw LynkError.message(lastMsg.isEmpty ? "登录失败" : lastMsg)
    }

    static func saveCenter(j: [String: Any], token: String, mobile: String) {
        Store.centerToken = token
        let rt = findString(j, "refreshToken")
        if !rt.isEmpty { Store.centerRefresh = rt }
        let exp = findNum(j, "expireAt")
        if exp > 0 { Store.centerExpireAt = exp }
        let rexp = findNum(j, "refreshExpireAt")
        if rexp > 0 { Store.centerRefreshExpireAt = rexp }
        Store.phone = mobile
    }

    static func exchangeAndSave(centerToken: String) async throws {
        let q = ["scope": "openid", "state": "vehiclenet"]
        var extra = ["appsecret": DEFAULT_APPSECRET, "token": centerToken]
        extra["appVersionCode"] = APP_BUILD
        extra["appVersionName"] = APP_VER
        let txt = try await gwWithCode("GET", "/auth/oauth2/access-code", query: q, extra: extra, centerFlow: true)
        let j = json(txt)
        let accessCode = ((j["data"] as? [String: Any])?["accessCode"] as? String) ?? ""
        if accessCode.isEmpty { throw LynkError.message("换领车辆令牌失败：" + msgOf(txt, j)) }
        let body: [String: Any] = ["authCode": accessCode, "identityType": 1]
        let gricTxt = try await gricHttp(token: "", vin: "", method: "POST", base: GRIC, path: "/ms-midground-user/api/v1.0/user/auth/get/token", query: "", body: jsonString(body))
        let gj = json(gricTxt)
        let gd = gj["data"] as? [String: Any]
        var at = (gd?["access_token"] as? String) ?? (gd?["accessToken"] as? String) ?? (gd?["token"] as? String) ?? ""
        var rt = (gd?["refresh_token"] as? String) ?? (gd?["refreshToken"] as? String) ?? ""
        if at.isEmpty { at = (gj["access_token"] as? String) ?? (gj["accessToken"] as? String) ?? (gj["token"] as? String) ?? "" }
        if rt.isEmpty { rt = (gj["refresh_token"] as? String) ?? (gj["refreshToken"] as? String) ?? "" }
        if at.isEmpty { throw LynkError.message("换领车辆令牌失败：GRIC token 为空") }
        Store.gricToken = at
        if !rt.isEmpty { Store.gricRefresh = rt }
    }

    static func refreshCenter() async -> Bool {
        let rt = Store.centerRefresh
        if rt.isEmpty { return false }
        do {
            let q = ["deviceId": deviceId(), "refreshToken": rt]
            let accept = "application/json; charset=utf-8"
            let contentType = "application/x-www-form-urlencoded; charset=utf-8"
            let signed: [String: String] = ["x-ca-key": APP_KEY, "x-ca-nonce": UUID().uuidString, "x-ca-timestamp": String(Int64(Date().timeIntervalSince1970 * 1000))]
            let date = gmtDate()
            var sb = "GET\n\(accept)\n\n\(contentType)\n\(date)\n"
            for k in signed.keys.sorted() { sb += "\(k):\(signed[k] ?? "")\n" }
            sb += "/auth/login/refresh"
            let qsRaw = sortedQueryRaw(q)
            if !qsRaw.isEmpty { sb += "?\(qsRaw)" }
            var h = signed
            h["x-ca-signature"] = hmacB64(APP_SECRET, sb)
            h["x-ca-signature-headers"] = "x-ca-nonce,x-ca-timestamp,x-ca-key"
            h["date"] = date; h["accept"] = accept; h["content-type"] = contentType
            h["ca_version"] = "1"; h["x-requiretoken"] = "false"; h["oauth"] = "false"
            h["User-Agent"] = UA
            for (k, v) in deviceHeaders() { h[k] = v }
            let qs = sortedQuery(q)
            let txt = try await rawHttpThrow("GET", GW_BASE + "/auth/login/refresh" + (qs.isEmpty ? "" : "?\(qs)"), h, nil)
            let j = json(txt)
            let code = str(j, "code")
            if !(code.isEmpty || code == "200" || code.lowercased() == "success") { return false }
            let data = j["data"] as? [String: Any]
            let dto = data?["centerTokenDto"] as? [String: Any]
            let token = (dto?["token"] as? String) ?? ""
            if token.isEmpty { return false }
            Store.centerToken = token
            if let nrt = dto?["refreshToken"] as? String, !nrt.isEmpty { Store.centerRefresh = nrt }
            if let exp = dto?["expireAt"] as? NSNumber { Store.centerExpireAt = exp.doubleValue }
            if let rexp = dto?["refreshExpireAt"] as? NSNumber { Store.centerRefreshExpireAt = rexp.doubleValue }
            return true
        } catch { return false }
    }

    // MARK: - GRIC
    static func rawToken(_ t: String) -> String {
        var s = t.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.lowercased().hasPrefix("bearer ") { s = String(s.dropFirst(7)) }
        else if s.lowercased().hasPrefix("bearer") && s.count > 6 { s = String(s.dropFirst(6)) }
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func gricHeaders(token: String, vin: String) -> [String: String] {
        var h: [String: String] = [
            "accept-language": "zh_CN",
            "x-api-signature-nonce": UUID().uuidString,
            "x-api-signature-version": "2.1",
            "x-app-id": GRIC_APP_ID,
            "x-app-version": APP_VER,
            "x-device-brand": "oneplus",
            "x-device-id": "lkassist-ios-device-001",
            "x-device-model": "PJZ110",
            "x-device-os-version": "Android 16 (API 36)",
            "x-platform": "Android",
            "x-sales-platform": "LYNKCO",
            "x-tenant-id": "LYNKCO",
            "x-timestamp": String(Int64(Date().timeIntervalSince1970 * 1000)),
            "x-tsp-platform": "1",
            "x-vehicle-brand": "LYNKCO"
        ]
        let raw = rawToken(token)
        if !raw.isEmpty { h["authorization"] = raw }
        if !vin.isEmpty { h["x-vehicle-identifier"] = aesEncrypt(vin) }
        return h
    }

    static func gricSign(_ h: [String: String], method: String, path: String, query: String, body: String) -> String {
        var parts: [String] = []
        if let v = h["accept-language"], !v.isEmpty { parts.append("accept-language:" + v) }
        if let v = h["authorization"], !v.isEmpty { parts.append("authorization:" + v) }
        for k in h.keys.sorted() where k.hasPrefix("x-") && k != "x-signature" {
            if let v = h[k], !v.isEmpty { parts.append("\(k):\(v)") }
        }
        if !body.isEmpty { parts.append(md5B64(body)) }
        if !query.isEmpty { parts.append(query) }
        parts.append(method.uppercased())
        parts.append(path)
        return hmacB64(GRIC_SECRET, parts.joined(separator: "\n"))
    }

    static func gricHttp(token: String, vin: String, method: String, base: String, path: String, query: String, body: String?) async throws -> String {
        var lastErr: Error?
        for attempt in 0..<3 {
            let h = gricHeaders(token: token, vin: vin)
            let sig = gricSign(h, method: method, path: path, query: query, body: body ?? "")
            var req = URLRequest(url: URL(string: base + path + (query.isEmpty ? "" : "?" + query))!)
            req.httpMethod = method
            req.timeoutInterval = 25
            req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
            req.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "accept")
            for (k, v) in h { req.setValue(v, forHTTPHeaderField: k) }
            req.setValue(sig, forHTTPHeaderField: "x-signature")
            if let body = body, !body.isEmpty { req.httpBody = Data(body.utf8) }
            do {
                let (data, resp) = try await URLSession.shared.data(for: req)
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                let txt = String(data: data, encoding: .utf8) ?? ""
                if code == 400 && attempt < 2 {
                    try? await Task.sleep(nanoseconds: attempt == 0 ? 800_000_000 : 1_500_000_000)
                    lastErr = LynkError.message("HTTP 400 " + String(txt.prefix(120)))
                    continue
                }
                if code == 401 { throw LynkError.message("登录凭据已过期，请重新登录") }
                if code < 200 || code >= 300 {
                    let j = json(txt)
                    let m = str(j, "msg").isEmpty ? str(j, "message") : str(j, "msg")
                    throw LynkError.message(m.isEmpty ? "HTTP \(code)" : m)
                }
                return txt
            } catch let e as LynkError {
                if attempt < 2, e.localizedDescription.contains("HTTP 400") { lastErr = e; continue }
                throw e
            } catch {
                lastErr = LynkError.message("网络错误：\(error.localizedDescription)")
                if attempt < 2 { try? await Task.sleep(nanoseconds: 800_000_000); continue }
                throw lastErr!
            }
        }
        throw lastErr ?? LynkError.message("请求失败")
    }

    static func refreshGricToken() async -> Bool {
        let rt = Store.gricRefresh
        if rt.isEmpty { return false }
        do {
            let body = jsonString(["refreshToken": rt])
            let txt = try await gricHttp(token: "", vin: Store.vin, method: "POST", base: GRIC, path: "/ms-midground-user/api/v1.0/user/auth/refresh/token", query: "", body: body)
            let j = json(txt)
            let code = str(j, "code")
            if !(code == "0" || code == "200" || code.lowercased() == "success") { return false }
            let d = (j["data"] as? [String: Any]) ?? j
            let at = (d["accessToken"] as? String) ?? (d["access_token"] as? String) ?? (d["token"] as? String) ?? ""
            if at.isEmpty { return false }
            Store.gricToken = at
            if let nrt = d["refreshToken"] as? String, !nrt.isEmpty { Store.gricRefresh = nrt }
            return true
        } catch { return false }
    }

    static func gricCall(method: String, base: String, path: String, query: String, body: String?, retry: Bool = true) async throws -> String {
        if let exp = Store.d.object(forKey: "gric_access_exp") as? Double, exp > 0, Date().timeIntervalSince1970 * 1000 + 300_000 >= exp {
            _ = await refreshGricToken()
        }
        do {
            return try await gricHttp(token: Store.gricToken, vin: Store.vin, method: method, base: base, path: path, query: query, body: body)
        } catch {
            if retry, error.localizedDescription.contains("登录凭据已过期") || error.localizedDescription.contains("Invalid token") {
                if await refreshGricToken() {
                    return try await gricHttp(token: Store.gricToken, vin: Store.vin, method: method, base: base, path: path, query: query, body: body)
                }
            }
            throw error
        }
    }

    /// 官方能力接口：读取当前 VIN 的油箱容积（V_FUEL_1），不同年款/动力版本以官方数据为准。
    static func syncCapability() async {
        let vin = Store.vin
        if vin.isEmpty { return }
        do {
            let txt = try await gricCall(method: "GET", base: GRIC_HF, path: "/ms-vehicle-capability-set/api/app/v1/vehicle/capability/available", query: "vin=\(vin)", body: nil)
            let j = json(txt)
            if let data = j["data"] as? [String: Any], let raw = data["V_FUEL_1"], !(raw is NSNull) {
                if let v = Double("\(raw)"), v > 10 && v < 200 {
                    Store.fuelTankOfficial = v
                }
            }
        } catch { }
    }

    // MARK: - 车辆与状态
    static func syncVehicles() async throws -> Bool {
        if Store.gricToken.isEmpty { throw LynkError.message("未登录") }
        let txt = try await gricCall(method: "GET", base: GRIC, path: "/ms-vehicle-core/api/v1.0/vehicle/favorite-vehicles", query: "", body: nil)
        let j = json(txt)
        guard let arr = (j["data"] as? [[String: Any]]) ?? (j["rows"] as? [[String: Any]]), !arr.isEmpty else {
            throw LynkError.message("账号下没有车辆")
        }
        var pick = arr[0]
        for o in arr {
            let flag = o["defaultCarFlag"]
            if (flag as? Bool) == true || (flag as? NSNumber)?.intValue == 1 || (flag as? String) == "1" || (flag as? String) == "true" { pick = o; break }
        }
        let vin = (pick["vin"] as? String) ?? ""
        if vin.isEmpty { throw LynkError.message("车辆列表缺少 vin") }
        Store.vin = vin
        Store.series = (pick["seriesCode"] as? String) ?? ""
        Store.plate = (pick["plateNo"] as? String) ?? ""
        let seriesName = (pick["seriesName"] as? String) ?? ""
        let itemName = (pick["itemName"] as? String) ?? ""
        Store.seriesName = seriesName
        Store.itemName = itemName
        var model = (pick["modelName"] as? String) ?? ""
        if !seriesName.isEmpty && seriesName != "0" { model = seriesName.hasPrefix("领克") ? seriesName : "领克 " + seriesName }
        else if !itemName.isEmpty { model = itemName.hasPrefix("领克") ? itemName : "领克 " + itemName }
        if !model.isEmpty { Store.model = model }
        let colorName = (pick["colorName"] as? String) ?? (pick["carColor"] as? String) ?? (pick["exteriorColor"] as? String) ?? (pick["color"] as? String) ?? ""
        let colorCode = (pick["colorCode"] as? String) ?? (pick["lynkcoColorCode"] as? String) ?? (pick["carColorCode"] as? String) ?? ""
        var photo = (pick["vehiclePhotoSmall"] as? String) ?? (pick["vehiclePhotoBig"] as? String) ?? (pick["vehiclePhoto"] as? String) ?? (pick["carPhotoSmall"] as? String) ?? (pick["skuImg"] as? String) ?? (pick["carPhoto"] as? String) ?? ""
        if photo.hasPrefix("//") { photo = "https:" + photo }
        Store.colorName = colorName
        Store.colorCode = colorCode
        Store.photoUrl = photo
        return true
    }

    static func syncStatus() async throws {
        let txt = try await gricCall(method: "GET", base: GRIC_HF, path: "/ms-vehicle-status/api/v2.0/vehicle/status/latest", query: "latest=&target=new", body: nil)
        let j = json(txt)
        guard let data = j["data"] as? [String: Any] else { throw LynkError.message("状态数据为空") }
        Store.statusJson = jsonString(data)
        let running = data["runningStatus"] as? [String: Any]
        let basic = data["basic"] as? [String: Any]
        let oldVs = data["vehicleStatus"] as? [String: Any]
        let oldBasic = oldVs?["basicVehicleStatus"] as? [String: Any]
        let safety = data["drivingSafetyStatus"] as? [String: Any]
        let maint = data["additionalMaintenanceStatus"] as? [String: Any]
        var odometer = -1
        if let n = maint?["odometer"] as? NSNumber { odometer = n.intValue }
        if let s = maint?["odometer"] as? String, let v = Int(s) { odometer = v }
        if odometer < 0, let n = oldBasic?["odometer"] as? NSNumber { odometer = n.intValue }
        if odometer >= 0 { Store.mileage = odometer }
        let fuelTxt = (running?["fuelLevel"] as? String) ?? ((running?["fuelLevel"] as? NSNumber)?.stringValue ?? "")
        if !fuelTxt.isEmpty {
            Store.fuelText = fuelTxt
            let fi = Int(Double(fuelTxt) ?? -1)
            if fi >= 0 { Store.fuel = fi }
        } else if let n = oldBasic?["fuelLevel"] as? NSNumber {
            Store.fuel = n.intValue; Store.fuelText = n.stringValue
        }
        var range = -1
        if let n = basic?["distanceToEmpty"] as? NSNumber { range = n.intValue }
        else if let s = basic?["distanceToEmpty"] as? String { let v = Int(Double(s) ?? -1); if v >= 0 { range = v } }
        if range < 0, let n = oldBasic?["distanceToEmpty"] as? NSNumber { range = n.intValue }
        if range >= 0 { Store.rangeKm = range }
        var lock = ""
        func normLock(_ raw: String) -> String {
            let s = raw.lowercased().trimmingCharacters(in: .whitespaces)
            if s == "1" || s == "true" || s == "locked" || s == "lock" || s == "已锁车" || s == "已锁" || s == "锁车" || s == "已锁定" { return "locked" }
            if s == "0" || s == "false" || s == "unlocked" || s == "unlock" || s == "未锁车" || s == "未锁" || s == "已解锁" || s == "解锁" { return "unlocked" }
            return ""
        }
        // 真实车况：四门锁状态在 drivingSafetyStatus.doorLockStatus*（"1"=已锁，"0"=未锁）
        let doorLockKeys = ["doorLockStatusDriver", "doorLockStatusPassenger", "doorLockStatusDriverRear", "doorLockStatusPassengerRear"]
        var lockedCount = 0, unlockedCount = 0
        for k in doorLockKeys {
            guard let raw = safety?[k] as? String else { continue }
            let n = normLock(raw)
            if n == "locked" { lockedCount += 1 } else if n == "unlocked" { unlockedCount += 1 }
        }
        if unlockedCount > 0 { lock = "unlocked" } else if lockedCount > 0 { lock = "locked" }
        if lock.isEmpty {
            for k in ["centralLockingStatus", "vehicleLockStatus", "lockState", "lockStatus", "doorLockStatus"] {
                if let raw = safety?[k] as? String, !normLock(raw).isEmpty { lock = normLock(raw); break }
            }
        }
        if lock.isEmpty, let raw = oldBasic?["lockState"] as? String { lock = normLock(raw) }
        if lock.isEmpty {
            for k in ["vehicleLockStatus", "lockState", "centralLockingStatus", "lockStatus"] {
                if let raw = data[k] as? String, !normLock(raw).isEmpty { lock = normLock(raw); break }
            }
        }
        if !lock.isEmpty { Store.lockState = lock }
        let up = findNum(data, "updateTime")
        Store.updatedAt = up > 0 ? (up < 100_000_000_000 ? up : up) : Date().timeIntervalSince1970 * 1000
    }

    static func syncFlow() async {
        do {
            let txt = try await gricCall(method: "GET", base: GRIC_HF, path: "/ms-mno-service/api/v1.0/vehicle-mno/flow/query", query: "", body: nil)
            let j = json(txt)
            let code = str(j, "code")
            if !(code.isEmpty || code == "0" || code == "200" || code.lowercased() == "success") { return }
            let node: Any = j["data"] ?? j
            if let text = extractFlow(node) { Store.flowText = text }
        } catch { }
    }

    static func extractFlow(_ node: Any, depth: Int = 0) -> String? {
        if depth > 8 { return nil }
        if let o = node as? [String: Any] {
            var used = ""
            var unit = ""
            for (k, v) in o {
                let lk = k.lowercased().replacingOccurrences(of: "_", with: "")
                let s = (v as? String) ?? (v as? NSNumber)?.stringValue ?? ""
                if s.isEmpty { continue }
                if ["flowused", "usedflow", "monthflow", "flowusedstring", "flowdisplaytext", "flowdisplaynumtext"].contains(lk), used.isEmpty { used = s }
                if ["unit", "flowunit", "flowusedunit"].contains(lk) { unit = s }
            }
            if !used.isEmpty {
                if used.lowercased().range(of: "(gb|mb|kb|tb)", options: .regularExpression) != nil { return used }
                return used + (unit.isEmpty ? "" : " " + unit)
            }
            for (_, v) in o { if let r = extractFlow(v, depth: depth + 1) { return r } }
        } else if let a = node as? [Any] {
            for v in a { if let r = extractFlow(v, depth: depth + 1) { return r } }
        }
        return nil
    }

    // MARK: - 车控
    struct ControlResult { let ok: Bool; let msg: String; let sessionId: String }

    static func control(serviceId: String, command: String, params: [[String: String]], durationSec: Int = 0) async -> ControlResult {
        if Store.gricToken.isEmpty { return ControlResult(ok: false, msg: "请先登录", sessionId: "") }
        if Store.vin.isEmpty { return ControlResult(ok: false, msg: "还没同步到车辆", sessionId: "") }
        do {
            var setting: [String: Any] = ["serviceParameters": params]
            if durationSec > 0 { setting["operationScheduling"] = ["duration": durationSec] }
            let body: [String: Any] = ["command": command, "serviceId": serviceId, "setting": setting]
            let txt = try await gricCall(method: "POST", base: GRIC_HF, path: "/ms-remote-control/api/v1.0/remoteControl/control", query: "", body: jsonString(body))
            let j = json(txt)
            let code = str(j, "code")
            let msg = str(j, "message").isEmpty ? str(j, "msg") : str(j, "message")
            if code == "0" || code == "1000" {
                let sid = ((j["data"] as? [String: Any])?["sessionId"] as? String) ?? ""
                return ControlResult(ok: true, msg: sid.isEmpty ? "指令已受理" : "指令已受理，等待车辆执行", sessionId: sid)
            }
            return ControlResult(ok: false, msg: msg.isEmpty ? "指令失败（\(code)）" : msg, sessionId: "")
        } catch {
            return ControlResult(ok: false, msg: error.localizedDescription, sessionId: "")
        }
    }

    static func execute(_ action: CommandAction) async -> ControlResult {
        var params: [[String: String]] = []
        if let p = action.param { params = [["key": p.0, "value": p.1]] }
        var r = await control(serviceId: action.serviceId, command: action.command, params: params, durationSec: action.durationSec)
        if !r.ok && action == .engineStart {
            // 原厂远程启动优先 RES 空 command/空参数；被拒时再尝试 engStrtType=1
            let retry = await control(serviceId: "RES", command: "", params: [["key": "engStrtType", "value": "1"]], durationSec: 0)
            if retry.ok { r = retry }
        }
        return r
    }

    static func queryControlResult(sessionId: String) async throws -> [String: Any] {
        let q = "sessionId=" + enc(sessionId)
        let txt = try await gricCall(method: "GET", base: GRIC_HF, path: "/ms-remote-control/api/v1.0/remoteControl/queryProcessResult", query: q, body: nil)
        return json(txt)
    }

    // MARK: - 签到 / 积分
    static func centerBearer() -> String {
        let t = Store.centerToken
        if t.lowercased().hasPrefix("bearer") { return t }
        return "bearer" + t
    }

    static func nativeGw(method: String, path: String, body: String?, jsonContentType: Bool = false) async throws -> String {
        let accept = "application/json; charset=utf-8"
        let contentType = method == "GET" ? "application/x-www-form-urlencoded; charset=utf-8" : (jsonContentType ? "application/json; charset=utf-8" : "application/json; charset=utf-8")
        let signed: [String: String] = ["x-ca-key": APP_KEY, "x-ca-nonce": UUID().uuidString, "x-ca-timestamp": String(Int64(Date().timeIntervalSince1970 * 1000))]
        let date = gmtDate()
        var sb = "\(method.uppercased())\n\(accept)\n"
        sb += (body != nil && !(body ?? "").isEmpty) ? md5B64(body!) : ""
        sb += "\n\(contentType)\n\(date)\n"
        for k in signed.keys.sorted() { sb += "\(k):\(signed[k] ?? "")\n" }
        sb += path
        var h = signed
        h["x-ca-signature"] = hmacB64(APP_SECRET, sb)
        h["x-ca-signature-headers"] = "x-ca-nonce,x-ca-key,x-ca-timestamp"
        h["date"] = date; h["accept"] = accept; h["content-type"] = contentType
        if let body = body, !body.isEmpty { h["content-md5"] = md5B64(body) }
        h["ca_version"] = "1"
        let tok = Store.centerToken
        if !tok.isEmpty { h["token"] = tok.lowercased().hasPrefix("bearer") ? tok : "bearer" + tok }
        h["x-requiretoken"] = "false"
        h["User-Agent"] = UA
        for (k, v) in deviceHeaders() { h[k] = v }
        h["gl_dev_id"] = deviceId()
        return try await rawHttpThrow(method, NATIVE_BASE + path, h, body)
    }

    static func isCenterAuthError(_ j: [String: Any]) -> Bool {
        let code = str(j, "code")
        let msg = (str(j, "message").isEmpty ? str(j, "msg") : str(j, "message")).lowercased()
        return code == "401" || msg.contains("oauthaccesstoken") || (msg.contains("token") && (msg.contains("not.exist") || msg.contains("invalid") || msg.contains("expired")))
    }

    static func signInfo() async throws -> [String: Any] {
        if Store.centerToken.isEmpty { throw LynkError.message("请先登录") }
        if Store.centerExpireAt > 0 && Date().timeIntervalSince1970 * 1000 + 300_000 >= Store.centerExpireAt {
            _ = await refreshCenter()
        }
        var txt = try await nativeGw(method: "GET", path: "/up/api/v1/user/sign/day/info", body: nil)
        var j = json(txt)
        if isCenterAuthError(j) {
            if await refreshCenter() { txt = try await nativeGw(method: "GET", path: "/up/api/v1/user/sign/day/info", body: nil); j = json(txt) }
            else { throw LynkError.message("登录态已失效，请重新登录") }
        }
        let code = str(j, "code")
        let msg = str(j, "message").isEmpty ? str(j, "msg") : str(j, "message")
        if !code.isEmpty && !(code == "200" || code == "0" || code.lowercased() == "success") {
            throw LynkError.message(msg.isEmpty ? "签到信息获取失败（\(code)）" : msg)
        }
        guard let data = j["data"] as? [String: Any] else { throw LynkError.message("签到信息为空，请稍后重试") }
        let status = (data["signStatus"] as? NSNumber)?.intValue ?? -1
        var signed = status == 1
        if status < 0 {
            signed = (data["isSign"] as? Bool) ?? (data["signed"] as? Bool) ?? (data["todaySign"] as? Bool) ?? false
        }
        Store.signedToday = signed
        if signed {
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
            Store.signedDate = f.string(from: Date())
            markSignedToday()
        }
        if let n = data["continueDays"] as? NSNumber { Store.streak = n.intValue }
        else if let n = (data["continuousDays"] as? NSNumber) ?? (data["continueSignDays"] as? NSNumber) { Store.streak = n.intValue }
        // 部分账号接口不返回累计天数（或返回 0）：保留本地累计值，并至少不少于连续天数
        let totalKeys = ["totalSignDays", "signTotal", "totalDays", "signDays", "totalSignCount", "signCount", "accumulateDays"]
        let serverTotal = totalKeys.compactMap { data[$0] as? NSNumber }.map { $0.intValue }.max() ?? 0
        if serverTotal > 0 { Store.total = serverTotal }
        else if Store.total <= 0 && Store.streak > 0 { Store.total = Store.streak }
        if let n = (data["points"] as? NSNumber) ?? (data["totalPoints"] as? NSNumber) { Store.points = n.intValue }
        do {
            let rTxt = try await nativeGw(method: "GET", path: "/up/api/v1/userReward/getContinueDaysAndSignCard", body: nil)
            let rj = json(rTxt)
            let rc = str(rj, "code")
            if rc.isEmpty || rc == "200" || rc == "0" || rc.lowercased() == "success" {
                if let rd = rj["data"] as? [String: Any], let days = rd["continueDays"] as? NSNumber { Store.streak = days.intValue }
            }
        } catch { }
        return j
    }

    static func signDo() async -> (Bool, String) {
        if Store.centerToken.isEmpty { return (false, "请先登录") }
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        if Store.signedToday && Store.signedDate == f.string(from: Date()) { return (true, "今天已经签过啦") }
        do {
            var txt = try await nativeGw(method: "POST", path: "/up/api/v1/user/sign/upgrade", body: "{}")
            var j = json(txt)
            if isCenterAuthError(j) {
                if await refreshCenter() { txt = try await nativeGw(method: "POST", path: "/up/api/v1/user/sign/upgrade", body: "{}"); j = json(txt) }
                else { return (false, "登录态已失效，请重新登录") }
            }
            let code = str(j, "code")
            let msg = str(j, "message")
            let ok = code == "200" || code == "0" || code.lowercased() == "success" || msg.contains("成功")
            if !ok { return (false, msg.isEmpty ? "签到失败" : msg) }
            Store.signedToday = true
            Store.signedDate = f.string(from: Date())
            Store.streak += 1
            Store.total = max(Store.total + 1, Store.streak)
            markSignedToday()
            appendSignLog("每日签到", "签到成功 · 连续 \(Store.streak) 天", true)
            _ = try? await signInfo()
            return (true, "签到成功")
        } catch {
            return (false, error.localizedDescription)
        }
    }

    // MARK: - 晴空：签到概览 / 补签 / 社区任务（随机评论 · 分享热爱 · 文案池）
    static func todayYmd() -> String {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        return f.string(from: Date())
    }

    static let defaultCommentPool: [String] = [
        "拍得真不错，领克的颜值和质感一直很能打。",
        "细节体验写得很真实，感谢车友分享！",
        "分享很用心，给领克车主点赞！",
        "实用分享已收藏，祝一路平安顺畅！",
        "领克设计质感在线，日常出行好伙伴！",
        "写得太到位了，看完很有共鸣。"
    ]

    static func commentPoolLines() -> [String] {
        let raw = Store.commentPool
        let lines = raw.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return lines.isEmpty ? defaultCommentPool : lines
    }

    static func randomCommentContent() -> String {
        let lines = commentPoolLines()
        return lines.randomElement() ?? defaultCommentPool[0]
    }

    static func appendSignLog(_ title: String, _ summary: String, _ ok: Bool) {
        var arr: [[String: Any]] = []
        if let d = Store.signLogJson.data(using: .utf8), let j = try? JSONSerialization.jsonObject(with: d) as? [[String: Any]] {
            arr = j
        }
        arr.insert(["title": title, "summary": summary, "ok": ok, "time": Date().timeIntervalSince1970 * 1000], at: 0)
        if arr.count > 40 { arr = Array(arr.prefix(40)) }
        if let d = try? JSONSerialization.data(withJSONObject: arr), let str = String(data: d, encoding: .utf8) {
            Store.signLogJson = str
        }
    }

    static func markSignedToday() {
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        let ymd = f.string(from: Date())
        let mk = String(ymd.prefix(7))
        if Store.signMonthKey != mk {
            Store.signMonthKey = mk
            Store.signMonthSigned = ymd
        } else {
            var set = Set(Store.signMonthSigned.split(separator: ",").map(String.init))
            set.insert(ymd)
            Store.signMonthSigned = set.sorted().joined(separator: ",")
        }
    }

    static func nativeOk(_ j: [String: Any]) -> Bool {
        let c = str(j, "code").lowercased()
        return c == "200" || c == "0" || c == "success"
    }

    static func nativeMessage(_ j: [String: Any]) -> String {
        let m = str(j, "message")
        return m.isEmpty ? str(j, "msg") : m
    }

    static func optInt(_ v: Any?, _ fallback: Int = -1) -> Int {
        if let n = v as? NSNumber { return n.intValue }
        if let s = v as? String, let i = Int(s.trimmingCharacters(in: .whitespaces)) { return i }
        return fallback
    }

    /// 探索/社区接口使用的 App 原生签名请求（H5 Origin 头，JSON Content-Type）。
    static func gatewaySigned(_ method: String, _ path: String, query: [String: String] = [:], body: String? = nil, extraHeaders: [String: String] = [:]) async throws -> String {
        let accept = "application/json; charset=utf-8"
        let contentType = "application/json; charset=utf-8"
        let signed: [String: String] = ["x-ca-key": APP_KEY, "x-ca-nonce": UUID().uuidString, "x-ca-timestamp": String(Int64(Date().timeIntervalSince1970 * 1000))]
        let date = gmtDate()
        let bodyMd5 = (body != nil && !(body ?? "").isEmpty) ? md5B64(body!) : ""
        var sb = "\(method.uppercased())\n\(accept)\n\(bodyMd5)\n\(contentType)\n\(date)\n"
        for k in signed.keys.sorted() { sb += "\(k):\(signed[k] ?? "")\n" }
        sb += path
        let rawQ = query.keys.sorted().map { "\($0)=\(query[$0] ?? "")" }.joined(separator: "&")
        if !rawQ.isEmpty { sb += "?" + rawQ }
        var h = signed
        h["x-ca-signature"] = hmacB64(APP_SECRET, sb)
        h["x-ca-signature-headers"] = "x-ca-nonce,x-ca-key,x-ca-timestamp"
        h["date"] = date; h["accept"] = accept; h["content-type"] = contentType
        if !bodyMd5.isEmpty { h["content-md5"] = bodyMd5 }
        h["token"] = centerBearer()
        h["ca_version"] = "1"; h["x-requiretoken"] = "false"; h["User-Agent"] = UA
        for (k, v) in deviceHeaders() { h[k] = v }
        h["Origin"] = "https://h5.lynkco.cn"; h["Referer"] = "https://h5.lynkco.cn/"
        for (k, v) in extraHeaders { h[k] = v }
        let qs = query.keys.sorted().map { "\($0)=\(enc(query[$0] ?? ""))" }.joined(separator: "&")
        return try await rawHttpThrow(method, NATIVE_BASE + path + (qs.isEmpty ? "" : "?\(qs)"), h, body)
    }

    static func getShareCodeSigned(_ path: String, extraHeaders: [String: String]) async throws -> String {
        let accept = "application/json; charset=utf-8"
        let contentType = "application/x-www-form-urlencoded; charset=utf-8"
        let signed: [String: String] = ["x-ca-key": APP_KEY, "x-ca-nonce": UUID().uuidString, "x-ca-timestamp": String(Int64(Date().timeIntervalSince1970 * 1000))]
        let date = gmtDate()
        var sb = "GET\n\(accept)\n\n\(contentType)\n\(date)\n"
        for k in signed.keys.sorted() { sb += "\(k):\(signed[k] ?? "")\n" }
        sb += path
        var h = signed
        h["x-ca-signature"] = hmacB64(APP_SECRET, sb)
        h["x-ca-signature-headers"] = "x-ca-nonce,x-ca-key,x-ca-timestamp"
        h["date"] = date; h["accept"] = accept; h["content-type"] = contentType
        let tok = centerBearer()
        h["token"] = tok; h["svcsid"] = tok; h["ca_version"] = "1"
        h["appversion"] = "4.3.1"; h["appVersionCode"] = "4.3.1"; h["appVersionName"] = "4.3.1"; h["publicPlatform"] = "ios"
        h["User-Agent"] = UA
        for (k, v) in deviceHeaders() { h[k] = v }
        for (k, v) in extraHeaders { h[k] = v }
        return try await rawHttpThrow("GET", NATIVE_BASE + path, h, nil)
    }

    static func collectSigned(_ node: Any?, _ out: inout Set<String>) {
        if let o = node as? [String: Any] {
            let date = (o["date"] as? String) ?? ""
            let st = optInt(o["signStatus"] ?? o["sign_status"], -1)
            if !date.isEmpty && st == 1 { out.insert(date) }
            for (k, v) in o {
                if let child = v as? [String: Any] {
                    let cs = optInt(child["signStatus"] ?? child["sign_status"], -1)
                    if cs == 1 && k.count == 10 && k.contains("-") { out.insert(k) }
                    else { collectSigned(v, &out) }
                } else if v is [Any] {
                    collectSigned(v, &out)
                }
            }
        } else if let arr = node as? [Any] {
            for it in arr { collectSigned(it, &out) }
        }
    }

    static func fetchSignedDays(_ year: Int, _ month: Int) async -> Set<String> {
        var out = Set<String>()
        let maxDay = Calendar(identifier: .gregorian).range(of: .day, in: .month, for: { var c = DateComponents(); c.year = year; c.month = month; c.day = 1; return Calendar.current.date(from: c) ?? Date() }())?.count ?? 31
        let start = String(format: "%04d-%02d-01", year, month)
        let end = String(format: "%04d-%02d-%02d", year, month, maxDay)
        guard let bodyData = try? JSONSerialization.data(withJSONObject: ["startDate": start, "endDate": end]),
              let body = String(data: bodyData, encoding: .utf8) else { return out }
        do {
            var txt = try await nativeGw(method: "POST", path: "/up/api/v1/user/sign/sign/info", body: body)
            var j = json(txt)
            if isCenterAuthError(j), await refreshCenter() {
                txt = try await nativeGw(method: "POST", path: "/up/api/v1/user/sign/sign/info", body: body)
                j = json(txt)
            }
            if nativeOk(j) { collectSigned(j["data"], &out) }
        } catch { }
        return out
    }

    /// 读取签到总览：Co 积分 / 能量体与等级 / 补签卡 / 当月签到日历。
    static func signOverview(year: Int, month: Int) async -> (okSet: Bool, error: String?) {
        if Store.centerToken.isEmpty { return (false, "请先登录") }
        if Store.centerExpireAt > 0 && Date().timeIntervalSince1970 * 1000 + 300_000 >= Store.centerExpireAt { _ = await refreshCenter() }
        var errors: [String] = []
        // Co 积分
        do {
            let txt = try await nativeGw(method: "GET", path: "/app/energy/myEnergy", body: nil)
            let j = json(txt)
            if nativeOk(j), let d = j["data"] as? [String: Any] {
                let pt = optInt(d["point"] ?? d["pointBalance"] ?? d["availablePoints"], -1)
                if pt >= 0 { Store.coCoins = pt; Store.points = pt; Store.signCoPoints = pt }
            } else { let m = nativeMessage(j); errors.append("Co 积分：" + (m.isEmpty ? "查询失败" : m)) }
        } catch { errors.append("Co 积分：\(error.localizedDescription)") }
        // 能量体 / 等级
        do {
            let txt = try await nativeGw(method: "GET", path: "/app/energy/my/growth", body: nil)
            let j = json(txt)
            if nativeOk(j), let d = j["data"] as? [String: Any] {
                let lvl = d["accountLevelVo"] as? [String: Any]
                let g = optInt(lvl?["growth"] ?? d["growth"], -1)
                let nm = (lvl?["name"] as? String) ?? ""
                if g >= 0 { Store.signEnergy = g }
                if !nm.isEmpty { Store.signEnergyLevel = nm }
            } else { let m = nativeMessage(j); errors.append("能量体：" + (m.isEmpty ? "查询失败" : m)) }
        } catch { errors.append("能量体：\(error.localizedDescription)") }
        // 补签卡 + 连续天数
        do {
            let txt = try await nativeGw(method: "GET", path: "/up/api/v1/userReward/getContinueDaysAndSignCard", body: nil)
            let j = json(txt)
            if nativeOk(j), let d = j["data"] as? [String: Any] {
                let cd = optInt(d["continueDays"], -1)
                let card = optInt(d["signCardNumber"], -1)
                if cd >= 0 { Store.streak = cd }
                if card >= 0 { Store.signCardNumber = card }
            } else { let m = nativeMessage(j); errors.append("补签卡：" + (m.isEmpty ? "查询失败" : m)) }
        } catch { errors.append("补签卡：\(error.localizedDescription)") }
        // 当月签到日历
        let signed = await fetchSignedDays(year, month)
        let key = String(format: "%04d-%02d", year, month)
        Store.signMonthKey = key
        Store.signMonthSigned = signed.sorted().joined(separator: ",")
        return (true, errors.isEmpty ? nil : errors.joined(separator: "；"))
    }

    /// 使用补签卡补签指定日期（yyyy-MM-dd）。
    static func supplementSign(_ dateStr: String) async -> (Bool, String) {
        if Store.centerToken.isEmpty { return (false, "请先登录") }
        let parts = dateStr.split(separator: "-").map(String.init)
        guard parts.count == 3, let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else { return (false, "补签日期格式不正确") }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        var comp = DateComponents(); comp.year = y; comp.month = m; comp.day = d
        guard let dt = cal.date(from: comp) else { return (false, "补签日期格式不正确") }
        let ms = Int64(dt.timeIntervalSince1970 * 1000)
        do {
            if Store.centerExpireAt > 0 && Date().timeIntervalSince1970 * 1000 + 300_000 >= Store.centerExpireAt { _ = await refreshCenter() }
            let body = "{\"date\":\(ms)}"
            var txt = try await nativeGw(method: "POST", path: "/up/api/v1/user/sign/supplementSign", body: body)
            var j = json(txt)
            if isCenterAuthError(j) {
                if await refreshCenter() {
                    txt = try await nativeGw(method: "POST", path: "/up/api/v1/user/sign/supplementSign", body: body)
                    j = json(txt)
                } else { return (false, "登录态已失效，请重新登录") }
            }
            let msg = nativeMessage(j)
            let ok = nativeOk(j) || msg.contains("成功") || msg.contains("已补签") || msg.contains("已签")
            if !ok { return (false, msg.isEmpty ? "补签失败" : msg) }
            let ymd = dateStr.trimmingCharacters(in: .whitespaces)
            if Store.signMonthKey == String(ymd.prefix(7)) {
                var set = Set(Store.signMonthSigned.split(separator: ",").map(String.init))
                set.insert(ymd)
                Store.signMonthSigned = set.sorted().joined(separator: ",")
            }
            appendSignLog("补签", "补签成功：\(ymd)", true)
            return (true, "补签成功：\(ymd)")
        } catch {
            return (false, "补签失败：\(error.localizedDescription)")
        }
    }

    static func communityArticles() async throws -> [[String: String]] {
        var out: [[String: String]] = []
        var lastErr = ""
        for pageNo in 1...2 {
            let txt = try await gatewaySigned("GET", "/app/explore/home-page/v3/list", query: ["pageNum": String(pageNo), "pageSize": "20"])
            let j = json(txt)
            if isCenterAuthError(j) { return out }
            if !nativeOk(j) {
                let m = nativeMessage(j)
                lastErr = m.isEmpty ? "列表失败（\(str(j, "code"))）" : m
                continue
            }
            let data = j["data"] as? [String: Any]
            let qr = data?["queryResult"] as? [String: Any]
            let items = (qr?["items"] as? [[String: Any]]) ?? []
            for it in items {
                let id = String(describing: it["id"] ?? "").trimmingCharacters(in: .whitespaces)
                if id.isEmpty || id == "null" { continue }
                out.append([
                    "id": id,
                    "title": (it["title"] as? String) ?? "",
                    "authorId": (it["authorId"] as? String) ?? "",
                    "coverImage": (it["coverImage"] as? String) ?? ""
                ])
            }
            if !out.isEmpty { break }
        }
        if out.isEmpty { throw LynkError.message(lastErr.isEmpty ? "未能获取探索文章列表" : lastErr) }
        return out
    }

    /// 随机发表一条评论：抽文章 → 读详情 → POST /app/explore/home-page/comment/create。
    static func commentDo(content: String? = nil) async -> (Bool, String) {
        if Store.centerToken.isEmpty { return (false, "请先登录") }
        if Store.centerExpireAt > 0 && Date().timeIntervalSince1970 * 1000 + 300_000 >= Store.centerExpireAt { _ = await refreshCenter() }
        let text: String = {
            let t = (content ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? randomCommentContent() : t
        }()
        for attempt in 0..<2 {
            do {
                let arts = try await communityArticles()
                guard let art = arts.randomElement(), let id = art["id"], !id.isEmpty else { return (false, "未能获取探索文章列表") }
                var title = art["title"] ?? ""
                var authorId = art["authorId"] ?? ""
                var cover = art["coverImage"] ?? ""
                if let txt = try? await gatewaySigned("GET", "/app/explore/home-page/article/content/\(id)", query: ["typeCode": "content"]) {
                    let cj = json(txt)
                    let outer = cj["data"] as? [String: Any]
                    let detail = outer?["data"] as? [String: Any]
                    if let dt = detail {
                        let a = (dt["authorId"] as? String) ?? ""
                        if !a.isEmpty { authorId = a }
                        let vc = (dt["videoCover"] as? String) ?? ""
                        let cu = (dt["coverUrl"] as? String) ?? ""
                        if !vc.isEmpty { cover = vc } else if !cu.isEmpty { cover = cu }
                        let t = (dt["title"] as? String) ?? ""
                        if !t.isEmpty { title = t }
                    }
                }
                let baseContent = text.count > 50 ? String(text.prefix(50)) : text
                let bodyObj: [String: Any] = [
                    "content": text,
                    "insideMessage": [
                        "accountId": authorId,
                        "param": [
                            "contentType": "文章",
                            "contentTitle": baseContent,
                            "baseContent": cover,
                            "baseType": 1
                        ] as [String: Any]
                    ] as [String: Any],
                    "insideMessageJumpUrl": "pages/exploration/article/index.js?pageCode=LYNKCO_APP_1019&id=\(id)"
                ]
                let bodyData = try JSONSerialization.data(withJSONObject: bodyObj)
                let body = String(data: bodyData, encoding: .utf8) ?? "{}"
                let txt = try await gatewaySigned("POST", "/app/explore/home-page/comment/create", query: [
                    "displayParentId": "0", "isPublishLocation": "false", "logicalParentId": "0",
                    "relaCode": id, "relaTypeCode": "content", "pageType": "2", "additionalRelaCode": "undefined"
                ], body: body)
                let j = json(txt)
                if isCenterAuthError(j) {
                    if attempt == 0 {
                        if await refreshCenter() { continue }
                    }
                    return (false, "登录态已失效，请重新登录")
                }
                let msg = nativeMessage(j)
                let ok = nativeOk(j) || msg.contains("成功")
                let shortTitle = title.count > 24 ? String(title.prefix(24)) : title
                let label = shortTitle.isEmpty ? "文章 \(id)" : "《\(shortTitle)》"
                let snippet = text.count > 18 ? String(text.prefix(18)) + "…" : text
                if ok {
                    let shown = "已在" + label + " 发表评论：" + snippet
                    Store.lastCommentDate = todayYmd()
                    Store.lastCommentMessage = shown
                    appendSignLog("随机评论", shown, true)
                    return (true, shown)
                }
                let err = msg.isEmpty ? "评论失败（\(str(j, "code"))）" : msg
                return (false, err)
            } catch {
                if attempt == 1 { return (false, "评论失败：\(error.localizedDescription)") }
            }
        }
        return (false, "评论失败，请稍后重试")
    }

    /// 分享热爱：随机文章 → 分享码 → reporting?type=99 → 浏览上报 → shareReporting。
    static func shareLoveDo() async -> (Bool, String) {
        if Store.centerToken.isEmpty { return (false, "请先登录") }
        if Store.centerExpireAt > 0 && Date().timeIntervalSince1970 * 1000 + 300_000 >= Store.centerExpireAt { _ = await refreshCenter() }
        do {
            var arts = try await communityArticles()
            if arts.isEmpty {
                if await refreshCenter() { arts = try await communityArticles() }
                if arts.isEmpty { return (false, "未能获取探索文章列表") }
            }
            guard let art = arts.randomElement(), let id = art["id"], !id.isEmpty else { return (false, "未能获取探索文章列表") }
            let title = art["title"] ?? ""
            let route = enc("lynkco://wx/?routeUrl=/pages/exploration/article/index.js?id=" + id)
            let shareUrl = "https://h5.lynkco.cn/app-h5/dist/web/pages/exploration/article/index.html?id=\(id)&isShare=\(route)"
            let riskObj: [String: Any] = ["openTimeStamp": Int64(Date().timeIntervalSince1970 * 1000), "shareContentType": 1, "shareContentURL": shareUrl]
            let riskData = (try? JSONSerialization.data(withJSONObject: riskObj)) ?? Data()
            let riskJson = String(data: riskData, encoding: .utf8) ?? "{}"
            let headers: [String: String] = [
                "use_security": "true", "risk_type": "1", "appVersion": "4.3.1",
                "risk_request_info": riskJson, "sweet_security_info": "", "os": "17"
            ]
            var shareCode = ""
            if let txt = try? await getShareCodeSigned("/app/v1/task/getShareCode", extraHeaders: headers) {
                var cj = json(txt)
                if isCenterAuthError(cj), await refreshCenter() {
                    if let t2 = try? await getShareCodeSigned("/app/v1/task/getShareCode", extraHeaders: headers) { cj = json(t2) }
                }
                if nativeOk(cj) {
                    if let s = cj["data"] as? String { shareCode = s }
                    else if let d = cj["data"] as? [String: Any] {
                        let a = (d["shareCode"] as? String) ?? ""
                        let b = (d["code"] as? String) ?? ""
                        shareCode = a.isEmpty ? b : a
                    }
                }
            }
            let reportObj: [String: Any] = [
                "businessNo": id,
                "eventData": ["firstClassification": "文章", "secondClassification": ""]
            ]
            let bodyData = try JSONSerialization.data(withJSONObject: reportObj)
            let reportBody = String(data: bodyData, encoding: .utf8) ?? "{}"
            var repOk = false
            var repMsg = ""
            if let txt = try? await gatewaySigned("POST", "/app/v1/task/reporting", query: ["type": "99"], body: reportBody) {
                let rep = json(txt)
                repOk = nativeOk(rep)
                repMsg = nativeMessage(rep)
            }
            _ = try? await gatewaySigned("POST", "/app/explore/home-page/article/countingservice/add", query: ["itemId": id, "types": "ShareCount"], body: "{}")
            var shareOk = true
            var shareMsg = ""
            if !shareCode.isEmpty, let txt = try? await gatewaySigned("POST", "/app/v1/task/shareReporting", query: ["shareCode": shareCode], body: reportBody) {
                let sr = json(txt)
                shareOk = nativeOk(sr) || str(sr, "code") == "200" || nativeMessage(sr).contains("成功")
                shareMsg = nativeMessage(sr)
            } else if shareCode.isEmpty { shareOk = false }
            let shortTitle = title.count > 24 ? String(title.prefix(24)) : title
            let label = shortTitle.isEmpty ? "文章 \(id)" : "《\(shortTitle)》"
            if repOk && shareOk {
                let shown = "已分享" + label + " 并完成浏览上报"
                Store.lastShareDate = todayYmd()
                Store.lastShareMessage = shown
                appendSignLog("分享热爱", shown, true)
                return (true, shown)
            }
            let err: String
            if !repOk { err = "分享未完成：" + (repMsg.isEmpty ? "上报失败" : repMsg) }
            else if shareCode.isEmpty { err = "分享未完成：未获取到分享码" }
            else { err = "分享未完成：" + (shareMsg.isEmpty ? "浏览上报失败" : shareMsg) }
            Store.lastShareDate = todayYmd()
            Store.lastShareMessage = err
            appendSignLog("分享热爱", err, false)
            return (false, err)
        } catch {
            return (false, "分享失败：\(error.localizedDescription)")
        }
    }

    static func refreshEnergy() async {
        do {
            let txt = try await nativeGw(method: "GET", path: "/app/energy/myEnergy", body: nil)
            let j = json(txt)
            if isCenterAuthError(j) {
                if await refreshCenter() {
                    let t2 = try await nativeGw(method: "GET", path: "/app/energy/myEnergy", body: nil)
                    let j2 = json(t2)
                    if let p = (j2["data"] as? [String: Any])?["point"] as? NSNumber { Store.coCoins = p.intValue }
                }
                return
            }
            if let p = (j["data"] as? [String: Any])?["point"] as? NSNumber { Store.coCoins = p.intValue }
        } catch { }
    }
}
