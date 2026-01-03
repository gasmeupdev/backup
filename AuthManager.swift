import Foundation
import Combine
import FirebaseAuth
import SwiftUI


class AuthManager: ObservableObject {
    @Published var isLoggedIn: Bool = false
    @Published var currentUserId: String? = nil
    @AppStorage("didJustLogin") private var didJustLogin: Bool = false


    init() {
        // listen to auth changes
        Auth.auth().addStateDidChangeListener { [weak self] auth, user in
            if let user = user {
                self?.isLoggedIn = true
                self?.currentUserId = user.uid
            } else {
                self?.isLoggedIn = false
                self?.currentUserId = nil
            }
        }
    }

    // MARK: - SIGN IN
    func signIn(email: String, password: String, completion: ((Error?) -> Void)? = nil) {
        Auth.auth().signIn(withEmail: email, password: password) { [weak self] result, error in
            if let error = error as NSError? {
                // print full for debugging
                print("🔥 FIREBASE SIGN-IN ERROR")
                print("code: \(error.code)")
                print("domain: \(error.domain)")
                print("userInfo: \(error.userInfo)")
                completion?(error)
                return
            }

            self?.isLoggedIn = true
            self?.currentUserId = result?.user.uid
            self?.didJustLogin = true   // ✅ STEP C

            if let loggedInEmail = result?.user.email {
                self?.registerSavedPushTokenIfAvailable(forEmail: loggedInEmail)
                TruckLocationBroadcaster.shared.configureForLoggedInEmail(loggedInEmail)

            }
            
            
            Auth.auth().addStateDidChangeListener { [weak self] auth, user in
                if let user = user {
                    self?.isLoggedIn = true
                    self?.currentUserId = user.uid

                    if let email = user.email {
                        self?.registerSavedPushTokenIfAvailable(forEmail: email)
                        
                        TruckLocationBroadcaster.shared.configureForLoggedInEmail(email)

                    }
                } else {
                    self?.isLoggedIn = false
                    self?.currentUserId = nil
                }
            }


            completion?(nil)
        }
    }

    // MARK: - SIGN UP (create user)
    func signUp(email: String, password: String, completion: ((Error?) -> Void)? = nil) {
        Auth.auth().createUser(withEmail: email, password: password) { [weak self] result, error in
            if let error = error as NSError? {
                print("🔥 FIREBASE SIGN-UP ERROR")
                print("code: \(error.code)")
                print("domain: \(error.domain)")
                print("userInfo: \(error.userInfo)")
                completion?(error)
                return
            }

            self?.isLoggedIn = true
            self?.currentUserId = result?.user.uid
            self?.didJustLogin = true   // ✅ STEP C
            if let loggedInEmail = result?.user.email {
                self?.registerSavedPushTokenIfAvailable(forEmail: loggedInEmail)
                TruckLocationBroadcaster.shared.configureForLoggedInEmail(loggedInEmail)

                
            }

            
            completion?(nil)
        }
    }

    // MARK: - TOKEN
    func fetchIdToken(completion: @escaping (String?) -> Void) {
        guard let user = Auth.auth().currentUser else {
            completion(nil)
            return
        }

        user.getIDToken { token, error in
            if let error = error {
                print("Error getting token: \(error.localizedDescription)")
                completion(nil)
                return
            }

            completion(token)
        }
    }

    // MARK: - SIGN OUT
    func signOut() {
        do {
            try Auth.auth().signOut()
            self.isLoggedIn = false
            self.currentUserId = nil
            self.didJustLogin = false   // 👈 ADD THIS


            // ✅ ADD THIS
            TruckLocationBroadcaster.shared.stop()
        } catch {
            print("Error signing out: \(error.localizedDescription)")
        }
    }

    
    
    
    
    // MARK: - PUSH TOKEN REGISTRATION AFTER LOGIN
    private func registerSavedPushTokenIfAvailable(forEmail email: String) {
        let normalizedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        guard let token = UserDefaults.standard.string(forKey: "gmu_fcm_token"),
              !token.isEmpty else {
            print("ℹ️ No saved FCM token in UserDefaults yet")
            return
        }

        // Prevent re-registering the same token repeatedly on every auth change
        let lastKey = "gmu_last_registered_token_for_\(normalizedEmail)"
        let lastRegistered = UserDefaults.standard.string(forKey: lastKey)

        if lastRegistered == token {
            print("ℹ️ Token already registered for \(normalizedEmail)")
            return
        }

        guard let url = URL(string: "https://hubspot-bff.onrender.com/push/register") else {
            print("🔴 Invalid push/register URL")
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: String] = [
            "email": normalizedEmail,
            "token": token
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        } catch {
            print("🔴 Failed to encode push/register payload:", error)
            return
        }

        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("🔴 push/register failed:", error.localizedDescription)
                return
            }

            if let http = response as? HTTPURLResponse {
                print("✅ push/register status:", http.statusCode)
                if (200...299).contains(http.statusCode) {
                    UserDefaults.standard.set(token, forKey: lastKey)
                }
            }

            if let data = data, let body = String(data: data, encoding: .utf8), !body.isEmpty {
                print("✅ push/register response:", body)
            }
        }.resume()
    }
    // end new code

}
