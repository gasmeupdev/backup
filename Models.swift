
import Foundation

public struct ContactInfo: Codable {
    public var firstName: String = ""
    public var lastName: String  = ""
    public var email: String     = ""
    public var phone: String     = ""
}

public struct AppointmentInfo: Codable {
    public var startDate: Date? = nil
    public var endDate: Date?   = nil
    public var location: String = "Customer vehicle"
}

public struct CheckoutDraft: Codable {
    public var contact     = ContactInfo()
    public var appointment = AppointmentInfo()
}
