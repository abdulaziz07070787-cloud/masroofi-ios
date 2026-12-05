import SwiftUI
import GoogleMobileAds

/// إعلانات Google (AdMob). الإعلان ما يشوف أي شي من صرفك: نطلب إعلانات غير مخصّصة (npa=1) وبدون تتبّع.
enum Ads {
    static var bannerUnit: String {
        Bundle.main.object(forInfoDictionaryKey: "MasroofiBannerUnit") as? String ?? "ca-app-pub-3940256099942544/2435281174"
    }

    static func start() {
        MobileAds.shared.start(completionHandler: nil)
    }

    static func request() -> Request {
        let r = Request()
        let extras = Extras()
        extras.additionalParameters = ["npa": "1"]
        r.register(extras)
        return r
    }
}

/// شريط إعلان تحت الشاشة.
struct AdBanner: View {
    var body: some View {
        BannerContainer()
            .frame(height: 50)
            .frame(maxWidth: .infinity)
            .background(Theme.bg)
            .accessibilityLabel("إعلان")
    }
}

private struct BannerContainer: UIViewRepresentable {
    func makeUIView(context: Context) -> BannerView {
        let v = BannerView(adSize: AdSizeBanner)
        v.adUnitID = Ads.bannerUnit
        v.rootViewController = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }.first
        v.load(Ads.request())
        return v
    }

    func updateUIView(_ uiView: BannerView, context: Context) {}
}
