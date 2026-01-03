import UIKit
import UserNotifications
import FirebaseCore
import FirebaseMessaging
import FirebaseAuth


final class AppDelegate: NSObject,
                        UIApplicationDelegate,
                        UNUserNotificationCenterDelegate,
                        MessagingDelegate {

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {

        // If you already call FirebaseApp.configure() elsewhere, remove one of them.
        //FirebaseApp.configure()

        UNUserNotificationCenter.current().delegate = self
        Messaging.messaging().delegate = self

        return true
    }

    // Call this from your UI (Settings button) so it feels user-driven.
    func requestPushPermissionAndRegister() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error = error {
                print("🔴 Notification auth error:", error)
                return
            }
            print("🔔 Notification permission granted:", granted)

            guard granted else { return }
            DispatchQueue.main.async {
                UIApplication.shared.registerForRemoteNotifications()
            }
        }
    }
    

    

    
    
    
    
    

    // APNs token -> required for FCM on iOS
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Messaging.messaging().apnsToken = deviceToken
        print("✅ APNs device token received (\(deviceToken.count) bytes)")
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("🔴 APNs registration failed:", error)
    }

    // FCM token
    // FCM token
    func messaging(_ messaging: Messaging,
                   didReceiveRegistrationToken fcmToken: String?) {

        guard let fcmToken, !fcmToken.isEmpty else { return }
        print("✅ FCM token:", fcmToken)
        UserDefaults.standard.set(fcmToken, forKey: "gmu_fcm_token")

        // Ensure user is logged in and has an email
        guard let email = Auth.auth().currentUser?.email?.trimmingCharacters(in: .whitespacesAndNewlines),
              !email.isEmpty else {
            print("⚠️ No logged-in user email; skipping token registration")
            return
        }

        // Send token to backend
        let url = URL(string: "https://hubspot-bff.onrender.com/push/register")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        // ✅ IMPORTANT: backend expects "token" (not "fcmToken")
        let payload: [String: String] = [
            "email": email.lowercased(),
            "token": fcmToken
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        } catch {
            print("🔴 Failed to encode token payload:", error)
            return
        }

        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("🔴 Failed to register FCM token:", error)
                return
            }

            if let http = response as? HTTPURLResponse {
                print("✅ /push/register status:", http.statusCode)
            }

            if let data = data, let body = String(data: data, encoding: .utf8), !body.isEmpty {
                print("✅ /push/register response:", body)
            } else {
                print("✅ FCM token registered with server (no body)")
            }
        }.resume()
    }


    // Show push while app is in foreground
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .badge])
    }
    
    private func registerPushTokenToServer(email: String, token: String) {
        let url = URL(string: "https://hubspot-bff.onrender.com/push/register")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: String] = [
            "email": email,
            "token": token
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        } catch {
            print("🔴 Failed to encode token payload:", error)
            return
        }

        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("🔴 Failed to register FCM token:", error)
                return
            }

            if let http = response as? HTTPURLResponse {
                print("✅ /push/register status:", http.statusCode)
            }

            if let data = data, let body = String(data: data, encoding: .utf8), !body.isEmpty {
                print("✅ /push/register response:", body)
            }
        }.resume()
    }

}
