import UIKit
import Vision

/// Đọc chữ và mã vạch trên ảnh ngay trong máy bằng bộ đọc của iOS. Ảnh đọc xong là bỏ, không lưu, không gửi đi đâu, không gọi Google.
enum DocAnh {
    private static let toiDa = 12 * 1024 * 1024
    static let loaiMa: [(String, VNBarcodeSymbology)] = [
        ("qr_code", .qr), ("code_128", .code128), ("code_39", .code39), ("code_93", .code93), ("ean_13", .ean13), ("ean_8", .ean8),
        ("itf", .itf14), ("itf", .i2of5), ("data_matrix", .dataMatrix), ("pdf417", .pdf417), ("aztec", .aztec), ("upc_e", .upce),
    ]

    private static func chay(_ b64: String, _ viec: VNImageBasedRequest) async -> Bool {
        guard b64.utf8.count <= toiDa, let d = Data(base64Encoded: b64) else { return false }
        return await Task.detached(priority: .userInitiated) { (try? VNImageRequestHandler(data: d).perform([viec])) != nil }.value
    }

    /// Cùng dạng với máy chủ: từng dòng chữ, kèm độ tin từ 0 đến 1. nil thì trang tự nhờ máy chủ đọc.
    static func chu(_ b64: String) async -> String? {
        let v = VNRecognizeTextRequest()
        v.recognitionLevel = .accurate
        v.usesLanguageCorrection = false        // số cont, biển số không phải từ có nghĩa: không để máy sửa thành từ khác
        v.recognitionLanguages = ["vi-VN", "en-US"]
        guard await chay(b64, v) else { return nil }
        let ds = (v.results ?? []).compactMap { $0.topCandidates(1).first }.map { ["chu": $0.string, "tin": (Double($0.confidence) * 100).rounded() / 100] as [String: Any] }
        return json(ds)
    }

    /// Vị trí mã tính theo phần của ảnh, từ 0 đến 1, gốc ở góc trên bên trái.
    static func ma(_ b64: String, _ loai: [String]) async -> String? {
        let v = VNDetectBarcodesRequest()
        let co = (try? v.supportedSymbologies()) ?? []
        v.symbologies = loaiMa.filter { loai.contains($0.0) && co.contains($0.1) }.map(\.1)
        guard await chay(b64, v) else { return nil }
        let ds = (v.results ?? []).compactMap { r -> [String: Any]? in
            guard let ma = r.payloadStringValue else { return nil }
            let k = r.boundingBox
            return ["ma": ma, "loai": loaiMa.first { $0.1 == r.symbology }?.0 ?? "", "x": k.minX, "y": 1 - k.maxY, "w": k.width, "h": k.height]
        }
        return json(ds)
    }

    static func json(_ o: Any) -> String? {
        (try? JSONSerialization.data(withJSONObject: o)).flatMap { String(data: $0, encoding: .utf8) }
    }
}
