import UIKit

@main
final class UngDung: UIResponder, UIApplicationDelegate {
    func application(_ app: UIApplication, didFinishLaunchingWithOptions o: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        DonDep.dinhKy()
        return true
    }
}

final class CuaSo: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ s: UIScene, willConnectTo p: UISceneSession, options o: UIScene.ConnectionOptions) {
        guard let s = s as? UIWindowScene else { return }
        let w = UIWindow(windowScene: s)
        w.rootViewController = ManChinh()
        w.makeKeyAndVisible()
        window = w
    }
}

enum May {
    static let mayChu = Bundle.main.object(forInfoDictionaryKey: "MayChu") as? String ?? ""
    static let trang = URL(string: "https://\(mayChu)/")!
    static let ban = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""

    static func laWms(_ u: URL?) -> Bool {
        guard let u else { return false }
        return u.scheme == "https" && u.host?.lowercased() == mayChu && (u.port ?? 443) == 443
    }
}

extension UIColor {
    static let navy = UIColor(named: "Navy")!
    static let nen = UIColor.white
    static let nenToi = UIColor(red: 0x0D / 255, green: 0x13 / 255, blue: 0x1E / 255, alpha: 1)
}
