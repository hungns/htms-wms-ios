import UIKit
import WebKit

/// Nhận việc từ cau-noi.js, sinh-trac.js, che-do.js, noi-ios.js. Tên việc và dạng trả lời giống hệt ManChinh.java để hai app dùng chung các tệp đó.
@MainActor
final class CauNoi {
    private unowned let man: ManChinh
    private let luuTep: LuuTep, khoaMay: KhoaMay
    private let sinhTrac = SinhTrac()
    private var daTuHoi = false     // mỗi lần mở app chỉ tự hỏi Face ID một lần, bấm hủy hoặc vừa đăng xuất thì không hỏi lại

    init(_ man: ManChinh, luuTep: LuuTep, khoaMay: KhoaMay) {
        self.man = man
        self.luuTep = luuTep
        self.khoaMay = khoaMay
    }

    func nhan(_ t: WKScriptMessage) {
        let g = t.frameInfo.securityOrigin
        guard t.frameInfo.isMainFrame, g.protocol == "https", g.host == May.mayChu, let s = t.body as? String,
              let o = (try? JSONSerialization.jsonObject(with: Data(s.utf8))) as? [String: Any], let viec = o["viec"] as? String else { return }
        let id = o["id"] as? Int ?? 0
        switch viec {
        case "in": inTrang(man.web) { [weak man] in man?.chay("dispatchEvent(new Event('afterprint'))") }
        case "in-con": if let c = man.con { inTrang(c) {} }
        case "chia": chia(id, o)
        case "dan": traLoi(id, UIPasteboard.general.string ?? "")
        case "don-do": Task { traLoi(id, String(await DonDep.co())) }
        case "don-xoa": Task { traLoi(id, String(await DonDep.xoa())) }
        case "doc-chu": Task { traLoi(id, await DocAnh.chu(o["noiDung"] as? String ?? "")) }
        case "doc-ma": Task { traLoi(id, await DocAnh.ma(o["noiDung"] as? String ?? "", o["loai"] as? [String] ?? [])) }
        case "mo-quyen": ManChinh.moCaiDat()
        case "mau": man.mau(toi: o["toi"] as? Bool ?? false)
        case "rung": rung((o["mau"] as? [Int]) ?? [])
        case _ where viec.hasPrefix("st-"): vanTay(viec, o)
        case _ where viec.hasPrefix("tep-"): luuTep.nhan(viec, o)
        default: break
        }
    }

    private func traLoi(_ id: Int, _ kq: String?) { man.chay("HtmXong(\(id),\(kq.map(Self.chuoi) ?? "null"))") }

    /// Chuỗi JavaScript an toàn, kể cả khi có dấu nháy hay xuống dòng.
    static func chuoi(_ s: String) -> String { String((DocAnh.json([s]) ?? "[\"\"]").dropFirst().dropLast()) }

    /// Quét sai rung mạnh hai nhịp, cảnh báo rung nhẹ: cùng ý với các mẫu của am-quet.js.
    private func rung(_ mau: [Int]) { UINotificationFeedbackGenerator().notificationOccurred(mau.count > 1 ? .error : .warning) }

    /// Mật khẩu chỉ trả về trang khi cửa sổ chính đang đứng ở WMS.
    private func vanTay(_ viec: String, _ o: [String: Any]) {
        let dn = o["dn"] as? String ?? ""
        switch viec {
        case "st-hoi":
            var t = sinhTrac.tinhTrang()
            t["tu"] = !daTuHoi && !khoaMay.dangKhoa
            daTuHoi = true
            man.chay("HtmSinhTrac.tt(\(DocAnh.json(t)!))")
        case "st-giu": sinhTrac.giu(dn, o["mk"] as? String ?? "")
        case "st-bo": sinhTrac.bo()
        case "st-xoa": sinhTrac.xoa()
        case "st-vao":
            daTuHoi = true
            Task { if let duoc = await sinhTrac.luu(dn) { man.chay("HtmSinhTrac.xong(\(duoc))") } }
        case "st-mo":
            Task {
                if let kq = await sinhTrac.mo() { if May.laWms(man.web.url) { man.chay("HtmSinhTrac.vao(\(kq))") } }
                else { man.chay("HtmSinhTrac.tt(\(DocAnh.json(sinhTrac.tinhTrang())!))") }
            }
        default: break
        }
    }

    private func inTrang(_ w: WKWebView, xong: @escaping () -> Void) {
        let p = UIPrintInteractionController.shared, i = UIPrintInfo(dictionary: nil)
        i.jobName = Chu.banIn
        i.outputType = .general
        p.printInfo = i
        p.printFormatter = w.viewPrintFormatter()
        let het: UIPrintInteractionController.CompletionHandler = { _, _, _ in xong() }
        if UIDevice.current.userInterfaceIdiom == .pad { p.present(from: CGRect(x: w.bounds.midX, y: w.bounds.midY, width: 1, height: 1), in: w, animated: true, completionHandler: het) }
        else { p.present(animated: true, completionHandler: het) }
    }

    /// Bảng chia sẻ: "Nhờ AI của bạn" sang app Claude, ChatGPT, Gemini đã cài; phiếu đăng ký sang Zalo.
    private func chia(_ id: Int, _ o: [String: Any]) {
        var ds: [Any] = []
        if let c = o["chu"] as? String, !c.isEmpty { ds.append(c) }
        do {
            for (i, t) in ((o["tep"] as? [[String: Any]]) ?? []).enumerated() {
                guard let d = Data(base64Encoded: t["noiDung"] as? String ?? "") else { throw CocoaError(.fileReadCorruptFile) }
                // Mỗi file một thư mục con để hai file trùng tên không đè nhau
                let cha = DonDep.tam.appendingPathComponent("\(UUID().uuidString)-\(i)", isDirectory: true), ten = LuuTep.tenSach(t["ten"] as? String ?? "")
                try FileManager.default.createDirectory(at: cha, withIntermediateDirectories: true)
                let u = cha.appendingPathComponent(ten.isEmpty ? "WMS" : ten)
                try d.write(to: u)
                ds.append(u)
            }
        } catch { traLoi(id, nil); return }                    // trang tự báo và chuyển sang chép tay
        let v = UIActivityViewController(activityItems: ds, applicationActivities: nil)
        v.setValue(o["tieuDe"] as? String ?? "", forKey: "subject")
        v.popoverPresentationController?.sourceView = man.view
        v.popoverPresentationController?.sourceRect = CGRect(x: man.view.bounds.midX, y: man.view.bounds.midY, width: 1, height: 1)
        v.completionWithItemsHandler = { [weak self] _, _, _, loi in self?.traLoi(id, loi == nil ? "" : nil) }   // đóng bảng mà không gửi thì coi như xong, giống bản Android
        man.tren.present(v, animated: true)
    }
}
