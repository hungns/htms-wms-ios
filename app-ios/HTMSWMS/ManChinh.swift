import AVFoundation
import UIKit
import WebKit

/// Màn duy nhất của app: mở trang WMS ở May.trang, cùng cách với ManChinh.java. Mọi màn, phép tính tồn, phí, quyền vẫn ở máy chủ,
/// nên WMS lên bản mới thì app có ngay. App chỉ lo phần của máy: camera, Face ID, lưu file, in, chia sẻ, báo lỗi mạng.
final class ManChinh: UIViewController {
    private(set) var web: WKWebView!
    private(set) var con: WKWebView?        // cửa sổ trang mở thêm (xem ảnh, hướng dẫn)
    private var khungCon: UIViewController?
    private let khungLoi = Khung(), khungKhoa = Khung()
    private let khoaMay = KhoaMay()
    private var dangHoiKhoa = false, choThoat = false
    private var cauNoi: CauNoi!
    private lazy var luuTep = LuuTep(self)
    private var noiTai: [ObjectIdentifier: URL] = [:]

    override func viewDidLoad() {
        super.viewDidLoad()
        cauNoi = CauNoi(self, luuTep: luuTep, khoaMay: khoaMay)
        dungWeb()
        mau(toi: UserDefaults.standard.bool(forKey: "toi"))
        khungLoi.dat(Chu.matMangTieuDe, "", [(Chu.thuLai, { [weak self] in self?.taiLai() })])
        khungKhoa.dat(Chu.khoaTieuDe, Chu.khoaNoiDung, [(Chu.khoaMo, { [weak self] in self?.hoiKhoa() }), (Chu.khoaDangNhapLai, { [weak self] in self?.thoatPhien() })])
        for k in [khungLoi, khungKhoa] { gan(k, kin: true) }
        let n = NotificationCenter.default
        n.addObserver(self, selector: #selector(roi), name: UIScene.willDeactivateNotification, object: nil)
        n.addObserver(self, selector: #selector(ve), name: UIScene.didActivateNotification, object: nil)
        web.load(URLRequest(url: May.trang))
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    /// kin: phủ cả vùng tai thỏ, thanh dưới. Không kín: trang WMS chỉ nằm trong vùng an toàn.
    private func gan(_ v: UIView, kin: Bool = false) {
        v.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(v)
        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            v.topAnchor.constraint(equalTo: kin ? view.topAnchor : g.topAnchor),
            v.bottomAnchor.constraint(equalTo: kin ? view.bottomAnchor : g.bottomAnchor),
            v.leadingAnchor.constraint(equalTo: kin ? view.leadingAnchor : g.leadingAnchor),
            v.trailingAnchor.constraint(equalTo: kin ? view.trailingAnchor : g.trailingAnchor),
        ])
    }

    /// Màu nền sau trang theo giao diện Sáng, Tối của WMS (che-do.js báo), để mở app không nháy trắng.
    func mau(toi: Bool) {
        UserDefaults.standard.set(toi, forKey: "toi")
        view.backgroundColor = toi ? .nenToi : .navy
        web.backgroundColor = toi ? .nenToi : .nen
        web.underPageBackgroundColor = web.backgroundColor
    }

    func chay(_ js: String) { web.evaluateJavaScript(js, completionHandler: nil) }

    // MARK: Trang WMS

    private func dungWeb() {
        let c = WKWebViewConfiguration()
        c.allowsInlineMediaPlayback = true                    // hình camera nằm trong khung quét, không bung cả màn
        c.mediaTypesRequiringUserActionForPlayback = []       // tiếng báo quét đúng, sai
        c.preferences.javaScriptCanOpenWindowsAutomatically = true
        c.defaultWebpagePreferences.preferredContentMode = .mobile
        c.applicationNameForUserAgent = "Mobile/15E148 HTMSWMS/\(May.ban)" + (KhoaMay.mayCoKhoa ? " KhoaMay/1" : "")
        c.userContentController.add(YeuBot(cauNoi), name: "htm")
        for t in ["noi-ios", "cau-noi", "cham-quet", "sinh-trac", "che-do"] {
            guard let u = Bundle.main.url(forResource: t, withExtension: "js"), let s = try? String(contentsOf: u, encoding: .utf8) else { fatalError("Thiếu \(t).js") }
            // Chỉ chạy ở đúng WMS: trang lỗi, trang khác không có cầu nối
            c.userContentController.addUserScript(WKUserScript(source: "if (location.protocol === 'https:' && location.host === '\(May.mayChu)') {\n\(s)\n}", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        web = WKWebView(frame: .zero, configuration: c)
        web.isOpaque = false
        web.allowsBackForwardNavigationGestures = true        // vuốt từ mép trái để quay lại
        web.navigationDelegate = self
        web.uiDelegate = self
        #if DEBUG
        if #available(iOS 16.4, *) { web.isInspectable = true }
        #endif
        gan(web)
    }

    private func taiLai() {
        if web.url == nil { web.load(URLRequest(url: May.trang)) } else { web.reload() }
    }

    private func hienLoi(_ s: String) {
        khungLoi.cau.text = s
        khungLoi.isHidden = false
        if !khungKhoa.isHidden { view.bringSubviewToFront(khungKhoa) }
    }

    // MARK: Để quá 10 giờ: hỏi Face ID hoặc mật mã của máy (KhoaMay)

    @objc private func roi() { if !dangHoiKhoa { khoaMay.roi() } }

    @objc private func ve() {
        guard !dangHoiKhoa else { return }
        Task {
            guard await khoaMay.canHoi(web.configuration.websiteDataStore.httpCookieStore), khungKhoa.isHidden else { return }
            dongCon()
            if presentedViewController != nil { dismiss(animated: false) }
            khungKhoa.isHidden = false
            view.bringSubviewToFront(khungKhoa)
            web.accessibilityElementsHidden = true
            hoiKhoa()
        }
    }

    private func hoiKhoa() {
        guard KhoaMay.mayCoKhoa else { thoatPhien(); return }   // người dùng đã bỏ mật mã: không còn gì để hỏi, đăng nhập lại
        guard !dangHoiKhoa else { return }
        dangHoiKhoa = true
        Task {
            let duoc = await khoaMay.hoi()
            dangHoiKhoa = false
            if duoc { moKhoa() }                                // bấm hủy: khung khóa vẫn che, còn nút Mở khóa
        }
    }

    private func moKhoa() {
        khoaMay.mo()
        khungKhoa.isHidden = true
        web.accessibilityElementsHidden = false
    }

    private func thoatPhien() {
        Task {
            await web.configuration.websiteDataStore.removeData(ofTypes: [WKWebsiteDataTypeCookies], modifiedSince: .distantPast)
            choThoat = true                                     // giữ khung che tới khi trang đăng nhập hiện, không lộ màn của phiên cũ
            web.load(URLRequest(url: May.trang))
        }
    }

    // MARK: Cửa sổ con

    private func moCon(_ c: WKWebViewConfiguration) -> WKWebView {
        dongCon()
        c.userContentController = WKUserContentController()     // cửa sổ con không có cầu nối
        let w = WKWebView(frame: .zero, configuration: c), v = UIViewController()
        w.navigationDelegate = self
        w.uiDelegate = self
        v.view = w
        v.navigationItem.rightBarButtonItem = UIBarButtonItem(title: Chu.dong, primaryAction: UIAction(title: Chu.dong) { [weak self] _ in self?.dongCon() })
        let n = UINavigationController(rootViewController: v)
        n.presentationController?.delegate = self               // kéo xuống để đóng
        con = w
        khungCon = n
        tren.present(n, animated: true)
        return w
    }

    func dongCon() {
        guard let k = khungCon else { return }
        con = nil
        khungCon = nil
        k.presentingViewController?.dismiss(animated: true)
    }
}

extension ManChinh: UIAdaptivePresentationControllerDelegate {
    func presentationControllerDidDismiss(_ p: UIPresentationController) { con = nil; khungCon = nil }
}

extension ManChinh: WKNavigationDelegate {
    /// Đường dẫn ra ngoài WMS (trang luật, số điện thoại, email) mở bằng ứng dụng khác, không mở trong app.
    func webView(_ v: WKWebView, decidePolicyFor a: WKNavigationAction) async -> WKNavigationActionPolicy {
        let u = a.request.url, s = u?.scheme ?? ""
        if a.shouldPerformDownload { return .download }
        if May.laWms(u) || s == "about" || (s == "blob" && u?.absoluteString.hasPrefix("blob:https://\(May.mayChu)/") == true) { return .allow }
        if a.targetFrame?.isMainFrame != false, ["https", "http", "tel", "mailto"].contains(s), let u {
            await UIApplication.shared.open(u)
            if v == con, v.url == nil { dongCon() }
        }
        return .cancel
    }

    func webView(_ v: WKWebView, decidePolicyFor r: WKNavigationResponse) async -> WKNavigationResponsePolicy {
        if v == web, r.isForMainFrame, let t = r.response as? HTTPURLResponse, t.statusCode >= 500 { hienLoi(Chu.mayChuLoi(t.statusCode)); return .cancel }
        return r.canShowMIMEType ? .allow : .download
    }

    func webView(_ v: WKWebView, didFinish n: WKNavigation!) {
        guard v == web else { return }
        khungLoi.isHidden = true
        if choThoat { choThoat = false; moKhoa() }
    }

    func webView(_ v: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { loi(v, e as NSError) }
    func webView(_ v: WKWebView, didFail n: WKNavigation!, withError e: Error) { loi(v, e as NSError) }

    private func loi(_ v: WKWebView, _ e: NSError) {
        // Tự hủy vì đang tải trang khác, hoặc trang chuyển thành file tải về: không phải mất mạng
        guard v == web, e.domain == NSURLErrorDomain, e.code != NSURLErrorCancelled else { return }
        let chungChi = (NSURLErrorClientCertificateRequired...NSURLErrorSecureConnectionFailed).contains(e.code)
        hienLoi(chungChi ? Chu.chungChi : Chu.matMang)
    }

    /// iPhone thiếu bộ nhớ tắt phần hiển thị web: tải lại, không để màn trắng.
    func webViewWebContentProcessDidTerminate(_ v: WKWebView) {
        if v == web { taiLai() } else { dongCon() }
    }

    func webView(_ v: WKWebView, navigationAction a: WKNavigationAction, didBecome d: WKDownload) { d.delegate = self }
    func webView(_ v: WKWebView, navigationResponse r: WKNavigationResponse, didBecome d: WKDownload) {
        d.delegate = self
        if v == con { dongCon() }                               // file sang màn xem, không để lại cửa sổ trắng
    }
}

extension ManChinh: WKDownloadDelegate {
    func download(_ d: WKDownload, decideDestinationUsing r: URLResponse, suggestedFilename ten: String) async -> URL? {
        let u = LuuTep.cho(ten, r.mimeType ?? "")
        noiTai[ObjectIdentifier(d)] = u
        return u
    }

    func downloadDidFinish(_ d: WKDownload) {
        if let u = noiTai.removeValue(forKey: ObjectIdentifier(d)) { luuTep.xong(u) }
    }

    func download(_ d: WKDownload, didFailWithError e: Error, resumeData: Data?) {
        let u = noiTai.removeValue(forKey: ObjectIdentifier(d))
        if let u { try? FileManager.default.removeItem(at: u) }
        bao(Chu.luuHong(u?.lastPathComponent ?? "file"))
    }
}

extension ManChinh: WKUIDelegate {
    func webView(_ v: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? {
        moCon(c)
    }

    func webViewDidClose(_ v: WKWebView) { if v == con { dongCon() } }

    func webView(_ v: WKWebView, runJavaScriptAlertPanelWithMessage s: String, initiatedByFrame f: WKFrameInfo) async {
        _ = await hoiTrang(s, nut: [Chu.dong])
    }

    func webView(_ v: WKWebView, runJavaScriptConfirmPanelWithMessage s: String, initiatedByFrame f: WKFrameInfo) async -> Bool {
        await hoiTrang(s, nut: ["Hủy", "Đồng ý"]) == 1
    }

    private func hoiTrang(_ s: String, nut: [String]) async -> Int {
        await withCheckedContinuation { xong in
            let a = UIAlertController(title: nil, message: s, preferredStyle: .alert)
            for (i, n) in nut.enumerated() { a.addAction(UIAlertAction(title: n, style: .default) { _ in xong.resume(returning: i) }) }
            tren.present(a, animated: true)
        }
    }

    /// Trang xin camera để quét mã: chỉ cho đúng WMS, chỉ camera. Lần đầu app nói camera dùng làm gì rồi iPhone mới hỏi.
    /// Apple yêu cầu màn giải thích chỉ có một nút dẫn tới hộp hỏi quyền, nên không có nút Để sau như bản Android.
    func webView(_ v: WKWebView, requestMediaCapturePermissionFor o: WKSecurityOrigin, initiatedByFrame f: WKFrameInfo, type t: WKMediaCaptureType, decisionHandler tra: @escaping @MainActor (WKPermissionDecision) -> Void) {
        guard v == web, t == .camera, o.protocol == "https", o.host == May.mayChu else { tra(.deny); return }
        Task { tra(await hoiCamera()) }
    }

    private func hoiCamera() async -> WKPermissionDecision {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return .grant
        case .notDetermined:
            await withCheckedContinuation { xong in
                let a = UIAlertController(title: Chu.cameraTieuDe, message: Chu.cameraNoiDung, preferredStyle: .alert)
                a.addAction(UIAlertAction(title: Chu.tiepTuc, style: .default) { _ in xong.resume() })
                tren.present(a, animated: true)
            }
            return await AVCaptureDevice.requestAccess(for: .video) ? .grant : .deny
        default:
            bao(Chu.canCamera, nut: Chu.moCaiDat) { Self.moCaiDat() }
            return .deny
        }
    }

    static func moCaiDat() { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }
}

/// Khung che kín trang WMS: tiêu đề, một câu, các nút xếp dọc.
final class Khung: UIView {
    let cau = UILabel()

    func dat(_ tieuDe: String, _ chu: String, _ nut: [(String, () -> Void)]) {
        backgroundColor = .navy
        isHidden = true
        accessibilityViewIsModal = true
        let t = UILabel()
        t.text = tieuDe
        t.font = .preferredFont(forTextStyle: .title2)
        cau.text = chu
        cau.font = .preferredFont(forTextStyle: .body)
        for l in [t, cau] {
            l.textColor = .white
            l.numberOfLines = 0
            l.textAlignment = .center
            l.adjustsFontForContentSizeCategory = true
        }
        let ds = nut.map { ten, lam -> UIButton in
            var c = UIButton.Configuration.filled()
            c.title = ten
            c.baseBackgroundColor = .white
            c.baseForegroundColor = .navy
            c.contentInsets = .init(top: 14, leading: 24, bottom: 14, trailing: 24)
            return UIButton(configuration: c, primaryAction: UIAction { _ in lam() })
        }
        let k = UIStackView(arrangedSubviews: [t, cau] + ds)
        k.axis = .vertical
        k.alignment = .center
        k.spacing = 16
        k.translatesAutoresizingMaskIntoConstraints = false
        addSubview(k)
        NSLayoutConstraint.activate([
            k.centerYAnchor.constraint(equalTo: centerYAnchor),
            k.centerXAnchor.constraint(equalTo: centerXAnchor),
            k.widthAnchor.constraint(lessThanOrEqualToConstant: 480),
            k.leadingAnchor.constraint(greaterThanOrEqualTo: safeAreaLayoutGuide.leadingAnchor, constant: 32),
        ])
    }
}

/// WKUserContentController giữ chặt nơi nhận tin; bọc lại để màn chính đóng được.
final class YeuBot: NSObject, WKScriptMessageHandler {
    private weak var nhan: CauNoi?
    init(_ n: CauNoi) { nhan = n }
    func userContentController(_ c: WKUserContentController, didReceive t: WKScriptMessage) { nhan?.nhan(t) }
}
