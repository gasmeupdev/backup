import Foundation
import MapKit
import Combine

final class TruckMapViewModel: ObservableObject {
    @Published var truckCoordinate: CLLocationCoordinate2D?
    @Published var lastUpdated: Date?
    @Published var errorMessage: String?

    private let baseURL = URL(string: "https://hubspot-bff.onrender.com")!

    func fetchLatestLocation() {
        let url = baseURL.appendingPathComponent("/truck/location")

        URLSession.shared.dataTask(with: url) { data, response, error in
            DispatchQueue.main.async {
                if let error = error {
                    self.errorMessage = error.localizedDescription
                    return
                }

                guard let http = response as? HTTPURLResponse else {
                    self.errorMessage = "Invalid server response"
                    return
                }

                guard http.statusCode == 200, let data = data else {
                    if http.statusCode == 404 {
                        self.errorMessage = "Truck location not available"
                    } else {
                        self.errorMessage = "Server error: \(http.statusCode)"
                    }
                    return
                }

                do {
                    if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let lat = json["lat"] as? CLLocationDegrees,
                       let lng = json["lng"] as? CLLocationDegrees {

                        self.truckCoordinate = CLLocationCoordinate2D(latitude: lat, longitude: lng)
                        self.errorMessage = nil

                        if let updatedAtStr = json["updatedAt"] as? String,
                           let date = ISO8601DateFormatter().date(from: updatedAtStr) {
                            self.lastUpdated = date
                        } else {
                            self.lastUpdated = Date()
                        }
                    } else {
                        self.errorMessage = "Bad data format"
                    }
                } catch {
                    self.errorMessage = "Parse error: \(error.localizedDescription)"
                }
            }
        }.resume()
    }
}
