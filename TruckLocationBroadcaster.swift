import Foundation
import CoreLocation

final class TruckLocationBroadcaster: NSObject, CLLocationManagerDelegate {
    static let shared = TruckLocationBroadcaster()

    private let manager = CLLocationManager()
    private var lastSentAt: Date?
    private let sendInterval: TimeInterval = 5   // seconds between server posts

    // BFF base URL
    private let baseURL = URL(string: "https://hubspot-bff.onrender.com")!

    // Must match TRUCK_LOCATION_SECRET on the Node server
    private let truckSecret = "GMU_TRUCK_SECRET_2025"

    // ✅ Runtime toggle based on who is logged in
    private var isBroadcastingEnabled: Bool = false

    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 10 // meters

        // If you want truck tracking while the driver locks the phone / background:
        manager.allowsBackgroundLocationUpdates = true
        manager.pausesLocationUpdatesAutomatically = true
    }

    // MARK: - Public API

    /// Call this immediately after login success, and also on app launch if you restore a session.
    func configureForLoggedInEmail(_ email: String?) {
        let normalized = (email ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let shouldBroadcast = (normalized == "gasmeupdriver@gmail.com")

        if shouldBroadcast {
            enableBroadcasting()
        } else {
            disableBroadcasting()
        }
    }

    /// Call this on logout.
    func stop() {
        disableBroadcasting()
    }

    // MARK: - Internals

    private func enableBroadcasting() {
        guard !isBroadcastingEnabled else { return }
        isBroadcastingEnabled = true

        // For background updates, Always is best.
        // If you only need foreground tracking, you can switch to requestWhenInUseAuthorization().
        let status = manager.authorizationStatus
        switch status {
        case .notDetermined:
            manager.requestAlwaysAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            manager.startUpdatingLocation()
        case .denied, .restricted:
            print("TruckLocationBroadcaster: Location access denied/restricted.")
        @unknown default:
            break
        }
    }

    private func disableBroadcasting() {
        guard isBroadcastingEnabled else { return }
        isBroadcastingEnabled = false
        manager.stopUpdatingLocation()
        lastSentAt = nil
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard isBroadcastingEnabled else { return }

        switch manager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            manager.startUpdatingLocation()
        case .notDetermined:
            break
        case .denied, .restricted:
            print("TruckLocationBroadcaster: Location denied/restricted after auth change.")
            disableBroadcasting()
        @unknown default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard isBroadcastingEnabled else { return }
        guard let location = locations.last else { return }

        let now = Date()
        if let last = lastSentAt, now.timeIntervalSince(last) < sendInterval {
            return // throttle
        }

        lastSentAt = now
        sendLocationToServer(location)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("TruckLocationBroadcaster location error:", error)
    }

    // MARK: - Networking

    private func sendLocationToServer(_ location: CLLocation) {
        let url = baseURL.appendingPathComponent("/truck/location")

        let payload: [String: Any] = [
            "lat": location.coordinate.latitude,
            "lng": location.coordinate.longitude,
            "heading": location.course >= 0 ? location.course : NSNull(),
            "speed": location.speed >= 0 ? location.speed : NSNull()
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(truckSecret, forHTTPHeaderField: "x-truck-secret")

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [])
        } catch {
            print("TruckLocationBroadcaster JSON error:", error)
            return
        }

        URLSession.shared.dataTask(with: request) { _, response, error in
            if let error = error {
                print("TruckLocationBroadcaster network error:", error)
                return
            }
            if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                print("TruckLocationBroadcaster server status:", http.statusCode)
            }
        }.resume()
    }
}
