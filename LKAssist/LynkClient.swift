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
        }
        if let n = data["continueDays"] as? NSNumber { Store.streak = n.intValue }
        else if let n = data["continuousDays"] as? NSNumber { Store.streak = n.intValue }
        if let n = data["totalSignDays"] as? NSNumber { Store.total = n.intValue }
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
            Store.total += 1
            _ = try? await signInfo()
            return (true, "签到成功")
        } catch {
            return (false, error.localizedDescription)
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
