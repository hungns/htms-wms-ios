import CoreImage
import WebKit
import XCTest
@testable import HTMSWMS

/// Kiểm phần nối trang với iPhone trên một trang giả, không đăng nhập WMS. Chạy trong app đang mở trên máy giả lập.
@MainActor
final class KiemThu: XCTestCase {
    private func man() async throws -> ManChinh {
        let m = ManChinh()
        let s = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene), w = UIWindow(windowScene: s)
        w.rootViewController = m
        w.makeKeyAndVisible()
        addTeardownBlock { @MainActor in w.isHidden = true }
        m.web.stopLoading()
        m.web.loadHTMLString("<html data-theme='toi'><meta name='viewport' content='width=device-width, initial-scale=1'><body>thử</body></html>", baseURL: May.trang)
        for _ in 0..<100 {
            if (try? await m.web.evaluateJavaScript("document.readyState === 'complete' && document.body.textContent === 'thử' && !!window.HtmTai")) as? Bool == true { return m }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        XCTFail("Trang giả chưa mở được")
        throw CancellationError()
    }

    private func js(_ m: ManChinh, _ s: String) async throws -> Any? { try await m.web.callAsyncJavaScript(s, contentWorld: .page) }

    func testCauNoi() async throws {
        let m = try await man()
        let co = try await js(m, "return !!(window.HtmTai && HtmDocChu && HtmDon && HtmQuyen && HtmSinhTrac && HtmApp.ios && !window.HtmDay)") as? Bool
        XCTAssertEqual(co, true, "Đủ hàm nối, chưa có phần nhận tin")
        let nang = try await js(m, "return await HtmDon.co()") as? Double
        XCTAssertGreaterThan(nang ?? -1, 0)
        let ua = try await js(m, "return navigator.userAgent") as? String ?? ""
        XCTAssertTrue(ua.contains("HTMSWMS/\(May.ban)") && (ua.contains("iPhone") || ua.contains("iPad")), ua)
        let st = try await js(m, "const o = await HtmSinhTrac.hoi(); return typeof o.co === 'boolean' && typeof o.tu === 'boolean'") as? Bool
        XCTAssertEqual(st, true)
        XCTAssertTrue(UserDefaults.standard.bool(forKey: "toi"), "che-do.js báo giao diện Tối")
        let cam = try await js(m, "return !!(navigator.mediaDevices && navigator.mediaDevices.getUserMedia)") as? Bool
        XCTAssertEqual(cam, true, "Trang xin được camera")
    }

    func testDocMaVaChu() async throws {
        let m = try await man()
        let qr = try XCTUnwrap(CIFilter(name: "CIQRCodeGenerator", parameters: ["inputMessage": Data("PS-000123".utf8)])?.outputImage?.transformed(by: .init(scaleX: 10, y: 10)))
        let vach = try XCTUnwrap(CIFilter(name: "CICode128BarcodeGenerator", parameters: ["inputMessage": Data("KE-A-01-02".utf8)])?.outputImage?.transformed(by: .init(scaleX: 4, y: 6)))
        for (anh, ma, loai) in [(qr, "PS-000123", "qr_code"), (vach, "KE-A-01-02", "code_128")] {
            let r = try XCTUnwrap(CIContext().createCGImage(anh, from: anh.extent))
            let nen = UIGraphicsImageRenderer(size: .init(width: r.width + 200, height: r.height + 200)).image { c in
                UIColor.white.setFill(); c.fill(.init(x: 0, y: 0, width: 2000, height: 2000)); UIImage(cgImage: r).draw(at: .init(x: 100, y: 100))
            }
            let b = try XCTUnwrap(nen.pngData()).base64EncodedString()
            let kq = try await m.web.callAsyncJavaScript("""
            const a = new Image(); a.src = 'data:image/png;base64,' + b; await a.decode();
            const ds = await new BarcodeDetector({ formats: [loai] }).detect(a); return ds.length === 1 ? [ds[0].rawValue, ds[0].format, ds[0].boundingBox.x > 0].join() : 'số mã: ' + ds.length;
            """, arguments: ["b": b, "loai": loai], contentWorld: .page) as? String
            #if targetEnvironment(simulator)
            if kq == "số mã: 0" { print("Máy giả lập này không chạy bộ đọc mã cho \(loai)"); continue }
            #endif
            XCTAssertEqual(kq, "\(ma),\(loai),true")
        }
        let chu = UIGraphicsImageRenderer(size: .init(width: 900, height: 200)).image { c in
            UIColor.white.setFill(); c.fill(.init(x: 0, y: 0, width: 900, height: 200))
            ("MSKU 1234565" as NSString).draw(at: .init(x: 40, y: 50), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 80), .foregroundColor: UIColor.black])
        }
        let kq = try await m.web.callAsyncJavaScript("return (await HtmDocChu(b)).map(x => x.chu).join(' ')", arguments: ["b": try XCTUnwrap(chu.jpegData(compressionQuality: 0.9)).base64EncodedString()], contentWorld: .page) as? String
        XCTAssertTrue((kq ?? "").contains("1234565"), kq ?? "không đọc được")
    }

    func testLuuTep() async throws {
        let m = try await man(), ten = "Tồn kho \(UUID().uuidString).csv"
        _ = try await m.web.callAsyncJavaScript("await HtmTai(URL.createObjectURL(new Blob(['a,b\\n1,2'], { type: 'text/csv' })), ten)", arguments: ["ten": ten], contentWorld: .page)
        let u = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(ten)
        for _ in 0..<30 where m.presentedViewController == nil { try await Task.sleep(nanoseconds: 100_000_000) }
        XCTAssertEqual(try String(contentsOf: u, encoding: .utf8), "a,b\n1,2")
        XCTAssertNotEqual(LuuTep.cho(ten, "").lastPathComponent, ten, "Trùng tên thì không đè")
        XCTAssertTrue(m.presentedViewController is UIAlertController)
        try? FileManager.default.removeItem(at: u)
    }

    func testChuanBi() {
        XCTAssertEqual(LuuTep.tenSach("a/b:c?.pdf"), "a-b-c-.pdf")
        XCTAssertEqual(LuuTep.tenSach("../../x"), "-..-x")
        XCTAssertTrue(KhoaMay.quaHan(roi: 1000, gio: 1000 + 10 * 3600 + 1))
        XCTAssertFalse(KhoaMay.quaHan(roi: 1000, gio: 1000 + 10 * 3600 - 1))
        XCTAssertTrue(KhoaMay.quaHan(roi: 1000, gio: 900), "Giờ máy bị lùi")
        XCTAssertFalse(KhoaMay.quaHan(roi: 0, gio: 9e9))
        XCTAssertTrue(May.laWms(URL(string: "https://\(May.mayChu)/a#b")))
        for x in ["http://\(May.mayChu)/", "https://\(May.mayChu).evil.vn/", "https://\(May.mayChu):8443/"] { XCTAssertFalse(May.laWms(URL(string: x)), x) }
        XCTAssertEqual(CauNoi.chuoi("a\"b\n"), "\"a\\\"b\\n\"")
        for k in ["NSCameraUsageDescription", "NSFaceIDUsageDescription", "NSPhotoLibraryAddUsageDescription"] { XCTAssertNotNil(Bundle.main.object(forInfoDictionaryKey: k), k) }
    }
}
