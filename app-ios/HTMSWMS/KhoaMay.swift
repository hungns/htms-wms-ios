import LocalAuthentication
import WebKit

/// App để quá 10 giờ thì hỏi Face ID, Touch ID hoặc mật mã của máy trước khi hiện WMS, như bản Android.
/// Máy không đặt mật mã thì app không gửi dấu KhoaMay/1, phiên hết hạn sau 10 giờ như trên web.
@MainActor
final class KhoaMay {
    private static let nghi: TimeInterval = 10 * 3600
    private let so = UserDefaults.standard
    private(set) var dangKhoa = false

    static var mayCoKhoa: Bool { LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil) }

    /// Ghi giờ rời app. Đang khóa thì giữ giờ cũ, để tắt app rồi mở lại vẫn bị hỏi.
    func roi() {
        if !dangKhoa { so.set(Date().timeIntervalSince1970, forKey: "roi") }
    }

    /// Đã rời app quá 10 giờ, hoặc giờ máy bị lùi.
    static func quaHan(roi: TimeInterval, gio: TimeInterval) -> Bool {
        roi > 0 && (gio - roi > nghi || gio < roi)
    }

    func canHoi(_ kho: WKHTTPCookieStore) async -> Bool {
        if dangKhoa { return true }
        guard Self.quaHan(roi: so.double(forKey: "roi"), gio: Date().timeIntervalSince1970) else { return false }
        dangKhoa = await kho.allCookies().contains { $0.name.hasPrefix("wms_ph_") }
        return dangKhoa
    }

    func hoi() async -> Bool {
        (try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: Chu.khoaTieuDe)) ?? false
    }

    func mo() {
        dangKhoa = false
        roi()
    }
}
