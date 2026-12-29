import SwiftUI
import UIKit

enum DataExport {
    static func buildText() -> String {
        var root: [String: Any] = [:]
        root["app"] = "冰霜随行"
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        f.timeZone = TimeZone(identifier: "Asia/Shanghai")
        root["exportedAt"] = f.string(from: Date())
        root["note"] = "本文件包含本机手动填写的保养计划、手动保养履历与油耗记录，不含账号密码"
        root["maintenancePlan"] = [
            "lastKm": Store.maintLastKm,
            "lastDate": Store.maintLastDate,
            "cycleKm": Store.maintCycleKm,
            "cycleMonths": Store.maintCycleMonths
        ]
        root["manualMaintenanceRecords"] = MaintenanceLocal.exportArray()
        if let d = Store.fuelLogJson.data(using: .utf8),
           let arr = try? JSONSerialization.jsonObject(with: d) as? [[String: Any]] {
            root["fuelRecords"] = arr
        } else {
            root["fuelRecords"] = []
        }
        if let data = try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys]),
           let s = String(data: data, encoding: .utf8) { return s }
        return "{}"
    }
}

struct ActivitySheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
