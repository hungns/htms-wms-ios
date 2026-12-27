/// Chữ người dùng nhìn thấy. Câu nào hai app đều có thì giữ giống bản Android (chu.xml), chỉ đổi tên chỗ bấm theo iPhone.
enum Chu {
    static let matMangTieuDe = "Chưa kết nối được máy chủ kho"
    static let matMang = "Kiểm tra wifi hoặc 4G rồi bấm Thử lại. Phần đang gõ dở chưa bấm Lưu thì phải gõ lại."
    static func mayChuLoi(_ ma: Int) -> String { "Máy chủ đang trả lỗi \(ma). Chờ 1 đến 3 phút rồi bấm Thử lại." }
    static let chungChi = "Kết nối không an toàn nên app đã dừng. Kiểm tra ngày giờ của máy, đổi mạng rồi bấm Thử lại."
    static let thuLai = "Thử lại"
    static let dong = "Đóng"
    static let mo = "Mở"
    static let moCaiDat = "Mở Cài đặt"
    static let tiepTuc = "Tiếp tục"
    static let cameraTieuDe = "Dùng camera để quét và chụp"
    static let cameraNoiDung = "HTMS WMS dùng camera để quét mã trên hàng, phiếu, căn cước và chụp ảnh hàng, chứng từ, biển số xe.\n\nCamera chỉ mở khi bạn bấm Quét hoặc Chụp ảnh. Ảnh bạn gửi được lưu trong hồ sơ lô trên máy chủ WMS.\n\nBấm Tiếp tục, máy sẽ hỏi quyền. Đổi lại lúc nào cũng được trong Cài đặt."
    static let canCamera = "Chưa có quyền camera nên chưa quét mã được. Bạn vẫn gõ mã hoặc chọn ảnh có sẵn. Muốn dùng camera: mở Cài đặt, bật Camera."
    static func daLuu(_ ten: String) -> String { "Đã lưu \(ten). Tìm lại trong app Tệp, thư mục HTMS WMS." }
    static func luuHong(_ ten: String) -> String { "Chưa lưu được \(ten). Kiểm tra bộ nhớ máy còn trống không rồi tải lại." }
    static let banIn = "HTMS WMS - Bản in"
    static let khoaTieuDe = "Mở khóa HTMS WMS"
    static let khoaNoiDung = "App đã để quá 10 giờ. Dùng Face ID, Touch ID hoặc mật mã của máy để làm tiếp."
    static let khoaMo = "Mở khóa"
    static let khoaDangNhapLai = "Đăng nhập tài khoản khác"
    static let stBat = "Bật đăng nhập HTMS WMS không cần gõ mật khẩu"
    static let stVao = "Vào HTMS WMS"
    static let stHuy = "Dùng mật khẩu"
}
