import Foundation
import StripePaymentSheet

enum StripeConfig {
    static func setPublishableKey(_ key: String) {
        STPAPIClient.shared.publishableKey = key
        StripeAPI.defaultPublishableKey = key
    }
}
