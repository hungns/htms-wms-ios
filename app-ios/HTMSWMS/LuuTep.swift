import QuickLook
import UIKit
import UniformTypeIdentifiers

/// Ghi file trang gửi sang (từng phần base64) vào thư mục của app trong app Tệp, xong thì mời mở.
@MainActor
final class LuuTep: NSObject, QLPreviewControllerDataSource {
    private struct Dang { let ten: String, noi: URL, ra: FileHandle }

    private unowned let man: UIViewController
    private var dang: [Int: Dang] = [:]
    private var xem: URL?

    init(_ man: UIViewController) { self.man = man }

    func nhan(_ viec: String, _ o: [String: Any]) {
        guard let id = o["id"] as? Int else { return }
        let ten = dang[id]?.ten ?? (o["ten"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "file"
        do {
            switch viec {
            case "tep-mo": dang[id] = try mo(o["ten"] as? String ?? "", o["kieu"] as? String ?? "")
            case "tep-phan":
                guard let t = dang[id] else { return }
                guard let d = Data(base64Encoded: o["noiDung"] as? String ?? "") else { throw CocoaError(.fileWriteUnknown) }
                try t.ra.write(contentsOf: d)
            case "tep-xong":
                guard let t = dang.removeValue(forKey: id) else { return }
                try t.ra.close()
                xong(t.noi)
            default: throw CocoaError(.fileWriteUnknown)
            }
        } catch {
            if let t = dang.removeValue(forKey: id) { try? t.ra.close(); try? FileManager.default.removeItem(at: t.noi) }
            man.bao(Chu.luuHong(ten))
        }
    }

    nonisolated static func tenSach(_ ten: String) -> String {
        ten.components(separatedBy: CharacterSet(charactersIn: "\\/:*?\"<>|").union(.controlCharacters)).joined(separator: "-").trimmingCharacters(in: CharacterSet(charactersIn: ". "))
    }

    /// Chỗ ghi trong thư mục của app; trùng tên thì thêm (2), (3) chứ không đè file cũ.
    static func cho(_ ten: String, _ kieu: String) -> URL {
        var t = tenSach(ten)
        if t.isEmpty {
            let d = DateFormatter()
            d.locale = Locale(identifier: "en_US_POSIX")
            d.dateFormat = "yyyyMMdd-HHmmss"
            let duoi = UTType(mimeType: String(kieu.prefix { $0 != ";" }))?.preferredFilenameExtension
            t = "WMS-" + d.string(from: Date()) + (duoi.map { "." + $0 } ?? "")
        }
        let f = FileManager.default, thuMuc = f.urls(for: .documentDirectory, in: .userDomainMask)[0], goc = t as NSString
        var u = thuMuc.appendingPathComponent(t), n = 2
        while f.fileExists(atPath: u.path) {
            u = thuMuc.appendingPathComponent(goc.deletingPathExtension + " (\(n))" + (goc.pathExtension.isEmpty ? "" : "." + goc.pathExtension))
            n += 1
        }
        return u
    }

    private func mo(_ ten: String, _ kieu: String) throws -> Dang {
        let u = Self.cho(ten, kieu)
        guard FileManager.default.createFile(atPath: u.path, contents: nil) else { throw CocoaError(.fileWriteUnknown) }
        return Dang(ten: u.lastPathComponent, noi: u, ra: try FileHandle(forWritingTo: u))
    }

    func xong(_ u: URL) {
        man.bao(Chu.daLuu(u.lastPathComponent), nut: Chu.mo) { [weak self] in
            guard let self else { return }
            self.xem = u
            let q = QLPreviewController()
            q.dataSource = self
            self.man.tren.present(q, animated: true)
        }
    }

    func numberOfPreviewItems(in c: QLPreviewController) -> Int { xem == nil ? 0 : 1 }
    func previewController(_ c: QLPreviewController, previewItemAt i: Int) -> QLPreviewItem { xem! as NSURL }
}

extension UIViewController {
    /// Màn đang nằm trên cùng, để hộp mới không bị bỏ qua khi đã có hộp khác mở.
    var tren: UIViewController {
        var v: UIViewController = self
        while let p = v.presentedViewController, !p.isBeingDismissed { v = p }
        return v
    }

    func bao(_ chu: String, tieuDe: String? = nil, nut: String? = nil, dong: String? = Chu.dong, lam: (() -> Void)? = nil) {
        let a = UIAlertController(title: tieuDe, message: chu, preferredStyle: .alert)
        if let dong { a.addAction(UIAlertAction(title: dong, style: .cancel)) }
        if let nut {
            let n = UIAlertAction(title: nut, style: .default) { _ in lam?() }
            a.addAction(n)
            a.preferredAction = n
        }
        tren.present(a, animated: true)
    }
}
