import WebKit

/// Dọn dữ liệu tạm trên máy: bỏ file chia sẻ để quá một ngày; người dùng bấm Xóa bớt thì bỏ cả bản tạm của trang web.
/// Không đụng tới đăng nhập, Face ID, cài đặt, ảnh đang chờ gửi và file người dùng đã tải về.
enum DonDep {
    static let tam = FileManager.default.temporaryDirectory.appendingPathComponent("chia-se", isDirectory: true)
    private static let webTam: Set<String> = [WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache]

    static func dinhKy() { Task.detached { don(cuHon: 24 * 3600) } }

    static func co() async -> Int {
        await Task.detached {
            let f = FileManager.default
            return [f.temporaryDirectory, f.urls(for: .cachesDirectory, in: .userDomainMask)[0]].reduce(0) { $0 + nang($1) }
        }.value
    }

    /// Giữ lại file mới trong một giờ vì có thể đang gửi dở.
    @MainActor static func xoa() async -> Int {
        don(cuHon: 3600)
        await WKWebsiteDataStore.default().removeData(ofTypes: webTam, modifiedSince: .distantPast)
        return await co()
    }

    private static func don(cuHon: TimeInterval) {
        let f = FileManager.default, moc = Date().addingTimeInterval(-cuHon)
        for u in (try? f.contentsOfDirectory(at: tam, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] {
            if let n = try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate, n < moc { try? f.removeItem(at: u) }
        }
    }

    private static func nang(_ u: URL) -> Int {
        guard let e = FileManager.default.enumerator(at: u, includingPropertiesForKeys: [.totalFileAllocatedSizeKey]) else { return 0 }
        var n = 0
        for case let x as URL in e { n += (try? x.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize ?? 0 }
        return n
    }
}
