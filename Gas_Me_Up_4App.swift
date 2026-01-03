import SwiftUI
import Firebase
import StripePaymentSheet // Uses StripeAPI / STPAPIClient via Stripe SDKs
import FirebaseAuth


@main
struct GasMeUpApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject var authManager = AuthManager()
    @StateObject var checkoutStore = GMUCheckoutStore()
    @StateObject var themeManager = ThemeManager()   // 👈 NEW
    @StateObject var locationManager = LocationManager()    // 👈 NEW

    init() {
        // 1) Existing Firebase config
        FirebaseApp.configure()

        // ✅ NEW: no build flags, use the logged-in Firebase user (if any)
        let email = Auth.auth().currentUser?.email
        TruckLocationBroadcaster.shared.configureForLoggedInEmail(email)


        // 2) Configure Stripe publishable key on app launch without capturing `self`
        Task {
            await GasMeUpApp.configureStripePublishableKey()
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(authManager)
                .environmentObject(checkoutStore)
                .environmentObject(themeManager)
                .environmentObject(locationManager)   // 👈 ADD THIS
                .onAppear {
                                    let email = Auth.auth().currentUser?.email
                                    TruckLocationBroadcaster.shared.configureForLoggedInEmail(email)
                                }
            // 👈 inject
                //.preferredColorScheme(
                //    themeManager.isDarkMode ? .dark : .light        // 👈 NO DOLLAR SIGN HERE
               // )
        }
    }

    // MARK: - Static Stripe configuration (avoids capturing `self`)

    /// Update to your BFF base URL
    private static let bffBaseURL = URL(string: "https://hubspot-bff.onrender.com")!

    /// Dev-only fallback publishable key (safe to remove once your BFF endpoint is reliable)
    private static let fallbackTestPublishableKey = "pk_test_REPLACE_ME_TEMP"

    /// Fetches the publishable key from your BFF and configures Stripe on device.
    static func configureStripePublishableKey() async {
        struct PubKeyResponse: Decodable { let publishableKey: String }

        do {
            var req = URLRequest(url: bffBaseURL.appendingPathComponent("/stripe/publishable-key"))
            req.httpMethod = "GET"
            let (data, resp) = try await URLSession.shared.data(for: req)

            if let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) {
                let parsed = try JSONDecoder().decode(PubKeyResponse.self, from: data)
                StripeAPI.defaultPublishableKey = parsed.publishableKey
                STPAPIClient.shared.publishableKey = parsed.publishableKey
                print("[Stripe] Publishable key configured from BFF.")
            } else {
                StripeAPI.defaultPublishableKey = fallbackTestPublishableKey
                STPAPIClient.shared.publishableKey = fallbackTestPublishableKey
                print("[Stripe] WARN: Non-200 publishable-key response. Using fallback.")
            }
        } catch {
            StripeAPI.defaultPublishableKey = fallbackTestPublishableKey
            STPAPIClient.shared.publishableKey = fallbackTestPublishableKey
            print("[Stripe] ERROR: Failed to fetch publishable key (\(error.localizedDescription)). Using fallback.")
        }
    }
}
