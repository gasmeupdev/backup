import Foundation
import SwiftUI
import Combine   // <- this fixes the ObservableObject complaint

// MARK: - Data Models (GMU-prefixed to avoid name collisions)

struct GMUContactInfo: Codable {
    var firstName: String = ""
    var lastName: String = ""
    var email: String = ""
    var phone: String = ""
}

struct GMUAppointmentInfo: Codable {
    var startDate: Date? = nil
    var endDate: Date? = nil
    var location: String = ""
}

struct GMUCarInfo: Codable {
    var make: String = ""
    var model: String = ""
    var year: Int? = nil
    var color: String = ""
    var licensePlate: String = ""
}

struct GMUGasInfo: Codable {
    var grade: String = ""
}

struct GMULocationInfo: Codable {
    var address1: String = ""
    var address2: String = ""
    var city: String = ""
    var state: String = ""
    var postalCode: String = ""
}

struct GMUCheckoutDraft: Codable {
    var isSubscriber: Bool = false
    var contact: GMUContactInfo = GMUContactInfo()
    var appointment: GMUAppointmentInfo = GMUAppointmentInfo()
    var car: GMUCarInfo = GMUCarInfo()
    var gas: GMUGasInfo = GMUGasInfo()
    var location: GMULocationInfo = GMULocationInfo()
}

// MARK: - Store

@MainActor
final class GMUCheckoutStore: ObservableObject {
    @Published var draft: GMUCheckoutDraft {
        didSet { persist() }
    }

    private let storageKey = "gasmeup.checkout.draft"

    init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(GMUCheckoutDraft.self, from: data) {
            self.draft = decoded
        } else {
            self.draft = GMUCheckoutDraft()
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(draft) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    func clearDraft() {
        self.draft = GMUCheckoutDraft()
        UserDefaults.standard.removeObject(forKey: storageKey)
    }
}
