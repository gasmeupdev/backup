import Foundation

final class HubSpotBFFClient {
    static let shared = HubSpotBFFClient()
    private init() {}

    // IMPORTANT: set this to your Render URL
    private let baseURL = URL(string: "https://hubspot-bff.onrender.com")!

    struct CreateContactRequest: Codable {
        let email: String
        let firstName: String
        let lastName: String
        let phone: String
    }

    struct CreateContactResponse: Codable {
        let success: Bool
        let contactId: String?
        let message: String?
        let created: Bool?
        let updated: Bool?
    }

    enum BFFError: LocalizedError {
        case badResponse, server(String)
        var errorDescription: String? {
            switch self {
            case .badResponse: return "Unexpected server response."
            case .server(let msg): return msg
            }
        }
    }

    @discardableResult
    func createContact(email: String, firstName: String, lastName: String, phone: String) async throws -> String? {
        var req = URLRequest(url: baseURL.appendingPathComponent("/contacts"))
        req.httpMethod = "POST"
        req.addValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = CreateContactRequest(email: email, firstName: firstName, lastName: lastName, phone: phone)
        req.httpBody = try JSONEncoder().encode(body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            if let res = try? JSONDecoder().decode(CreateContactResponse.self, from: data),
               let msg = res.message {
                throw BFFError.server(msg)
            }
            throw BFFError.badResponse
        }

        if let res = try? JSONDecoder().decode(CreateContactResponse.self, from: data), res.success {
            return res.contactId
        }
        return nil
    }
}
