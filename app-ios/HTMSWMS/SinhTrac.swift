import Foundation
import LocalAuthentication
import Security

/// Đăng nhập bằng Face ID, Touch ID sau lần nhập mật khẩu đầu.
/// Tên và mật khẩu nằm trong Keychain, chỉ máy này đọc được, chỉ mở sau khi iPhone nhận đúng mặt hoặc vân tay, và tự hỏng khi máy đổi mặt, đổi vân tay.
/// App không nhận hình mặt hay vân tay. Mỗi máy giữ một tài khoản, là người bật sau cùng.
@MainActor
final class SinhTrac {
    private static let cho: TimeInterval = 5 * 60
    private let so = UserDefaults.standard
    private var choDn: String?, choMk: String?, choLuc = Date.distantPast   // vừa gõ ở màn đăng nhập, chờ máy chủ nhận đúng mới lưu; chỉ nằm trong bộ nhớ
    private var dangHoi = false

    private static let truyVan: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: "dang-nhap", kSecAttrAccount: "wms"]

    init() {
        // Keychain còn lại sau khi gỡ app. Cài lại thì bỏ bản cũ, để đúng câu "gỡ app là xóa"
        if !so.bool(forKey: "daCai") { xoa(); so.set(true, forKey: "daCai") }
    }

    var co: Bool { LAContext().canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) }
    var dn: String { co ? so.string(forKey: "stDn") ?? "" : "" }

    func tinhTrang() -> [String: Any] { ["co": co, "dn": dn] }

    func giu(_ dn: String, _ mk: String) { choDn = dn; choMk = mk; choLuc = Date() }
    func bo() { choDn = nil; choMk = nil }

    func xoa() {
        bo()
        so.removeObject(forKey: "stDn")
        SecItemDelete(Self.truyVan as CFDictionary)
    }

    /// Máy chủ đã nhận đúng mật khẩu của dn: hỏi mặt hoặc vân tay một lần rồi lưu. Trả nil khi không có gì để lưu, false khi người dùng hủy.
    func luu(_ dn: String) async -> Bool? {
        guard let mk = choMk, dn == choDn, Date().timeIntervalSince(choLuc) < Self.cho, co else { bo(); return nil }
        bo()
        guard (try? await LAContext().evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: Chu.stBat)) == true,
              let khoa = SecAccessControlCreateWithFlags(nil, kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, .biometryCurrentSet, nil),
              let d = try? JSONSerialization.data(withJSONObject: ["dn": dn, "mk": mk]) else { return false }
        SecItemDelete(Self.truyVan as CFDictionary)
        var o = Self.truyVan
        o[kSecValueData] = d
        o[kSecAttrAccessControl] = khoa
        guard SecItemAdd(o as CFDictionary, nil) == errSecSuccess else { xoa(); return false }
        so.set(dn, forKey: "stDn")
        return true
    }

    /// Trả tên và mật khẩu đã lưu (dạng JSON) sau khi nhận đúng mặt hoặc vân tay; nil khi hủy hoặc bản lưu đã hỏng.
    func mo() async -> String? {
        if dangHoi { return nil }
        dangHoi = true
        defer { dangHoi = false }
        let c = LAContext()
        c.localizedReason = Chu.stVao
        c.localizedFallbackTitle = Chu.stHuy
        var o = Self.truyVan
        o[kSecReturnData] = true
        o[kSecUseAuthenticationContext] = c
        let hoi = o as CFDictionary
        // Keychain đứng chờ người dùng nhìn máy: không để luồng giao diện đứng theo
        let (ma, d): (OSStatus, Data?) = await Task.detached {
            var kq: CFTypeRef?
            let ma = SecItemCopyMatching(hoi, &kq)
            return (ma, kq as? Data)
        }.value
        if ma == errSecItemNotFound { xoa() }   // máy vừa đổi mặt, đổi vân tay hoặc bỏ mật mã
        guard ma == errSecSuccess, let d else { return nil }
        return String(data: d, encoding: .utf8)
    }
}
