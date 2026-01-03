import SwiftUI
import StripePaymentSheet
import Combine
import SafariServices

struct SubscribePaymentView: View {
    var onSuccess: () -> Void = {}
    @EnvironmentObject var checkout: GMUCheckoutStore
    @StateObject private var vm = SubscribePaymentViewModel()

    @State private var hasAgreedToTerms = false
    @State private var activeLegalDestination: LegalDestination?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {

                // Header
                VStack(alignment: .leading, spacing: 6) {
                    Text("Monthly Subscription")
                        .font(.title.bold())

                    Text("$25 / month • Subscriber Pricing & Priority Service")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                // What you get card
                VStack(alignment: .leading, spacing: 8) {
                    Text("What’s included")
                        .font(.headline)

                    VStack(alignment: .leading, spacing: 4) {
                        Label("$25 monthly with no service fee", systemImage: "checkmark.circle")
                        Label("Access to subscriber-only refill pricing", systemImage: "checkmark.circle")
                        Label("Priority scheduling within our active service area", systemImage: "checkmark.circle")
                        Label("Manage your subscription from the Account & Payment tab", systemImage: "checkmark.circle")
                        
                    }
                    .font(.subheadline)
                }
                .padding()
                .background(Color(.systemBackground))
                .cornerRadius(16)
                .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 4)

                // Legal consent box
                VStack(alignment: .leading, spacing: 12) {
                    Text("Before you continue")
                        .font(.headline)

                    Text("By checking the box below and completing payment, you confirm that you have read and agree to:")
                        .font(.footnote)
                        .foregroundColor(.secondary)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .top, spacing: 8) {
                            Text("•")
                            Button {
                                openLegal(urlString: "https://www.gasmeuppgh.com/ts.html")
                            } label: {
                                Text("Terms and Conditions")
                                    .underline()
                            }
                            .font(.footnote)
                            .foregroundColor(.blue)
                            .buttonStyle(.plain)
                        }

                        HStack(alignment: .top, spacing: 8) {
                            Text("•")
                            Button {
                                openLegal(urlString: "https://www.gasmeuppgh.com/privpol.htm;")
                            } label: {
                                Text("Privacy Policy")
                                    .underline()
                            }
                            .font(.footnote)
                            .foregroundColor(.blue)
                            .buttonStyle(.plain)
                        }
                    }

                    Toggle(isOn: $hasAgreedToTerms) {
                        Text("I have read and agree to the Terms and Conditions and Privacy Policy.")
                            .font(.footnote)
                    }
                    .tint(.blue)
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(16)

                // Stripe + payment note
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "lock.shield")
                            .foregroundColor(.green)
                        Text("Secure payment powered by Stripe")
                            .font(.subheadline.weight(.semibold))
                    }

                    Text("Stripe is our secure payment processing partner. Your card details are encrypted and processed directly by Stripe and are never stored on Gas Me Up servers.")
                        .font(.caption)
                        .foregroundColor(.secondary)

                    Text("By tapping “Subsribe Now”, you authorize Gas Me Up to charge your selected payment method for a recurring subscription of $25 every month until you cancel. You can cancel anytime from the Account & Payment section of the app or by contacting support.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                // Status / errors from Stripe flow
                if let status = vm.statusMessage {
                    Text(status)
                        .font(.footnote)
                        .foregroundColor(status.contains("Success") ? .green : .red)
                        .multilineTextAlignment(.leading)
                        .padding(.top, 4)
                }

                // Payment button
                VStack(alignment: .center, spacing: 8) {
                    if vm.isLoading {
                        ProgressView("Preparing secure checkout…")
                    } else {
                        Button {
                            vm.presentPaymentSheet()
                        } label: {
                            Text("Subscribe Now")
                                .frame(maxWidth: .infinity)
                                .padding()
                                .font(.headline)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!vm.isReady || !hasAgreedToTerms)
                    }

                    if !hasAgreedToTerms {
                        Text("Please review and agree to the Terms and Conditions and Privacy Policy to continue.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.top, 4)

                Spacer(minLength: 0)
            }
            .padding()
        }
        .task {
            // Pull real email + name from your existing checkout store
            let email = checkout.draft.contact.email ?? ""
            let first = checkout.draft.contact.firstName ?? ""
            let last  = checkout.draft.contact.lastName  ?? ""
            let fullName = [first, last].joined(separator: " ").trimmingCharacters(in: .whitespaces)

            await vm.preparePaymentSheet(email: email, name: fullName.isEmpty ? nil : fullName)
        }
        .sheet(item: $activeLegalDestination) { destination in
            LegalWebView(url: destination.url)
        }
        
        .onAppear {
            // 🔗 Wire View success → ViewModel success
            vm.onSuccess = {
                onSuccess()
            }
        }

    }

    // MARK: - Helpers

    private func openLegal(urlString: String) {
        guard let url = URL(string: urlString) else { return }
        activeLegalDestination = LegalDestination(url: url)
    }
}

// MARK: - ViewModel (unchanged behavior)

@MainActor
final class SubscribePaymentViewModel: ObservableObject {
    @Published var isLoading = false
    @Published var isReady = false
    @Published var statusMessage: String?
    var onSuccess: () -> Void = {}

    private var cachedEmail: String?

    private var paymentSheet: PaymentSheet?
    private var paymentIntentClientSecret: String?

    // Point to your Render BFF:
    private let baseURL = URL(string: "https://hubspot-bff.onrender.com")!

    // A) prepare: get publishable key (optional) + init payload (customer, ephemeral key, PI secret)
    func preparePaymentSheet(email: String, name: String?) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        self.cachedEmail = email

        do {
            // Fetch publishable key
            let pub = try await getJSON(StripePubKeyResponse.self, path: "/stripe/publishable-key")
            StripeAPI.defaultPublishableKey = pub.publishableKey

            // Create (or fetch) customer with REAL email/name, create ephemeral key, create PaymentIntent
            let body = InitPaymentRequest(email: email, name: name ?? "")
            let initRes = try await postJSON(
                InitPaymentResponse.self,
                path: "/stripe/init-subscription-payment",
                body: body
            )

            self.paymentIntentClientSecret = initRes.paymentIntentClientSecret

            // Configure PaymentSheet
            var config = PaymentSheet.Configuration()
            config.merchantDisplayName = "Gas Me Up"
            config.customer = .init(
                id: initRes.customerId,
                ephemeralKeySecret: initRes.ephemeralKeySecret
            )

            self.paymentSheet = PaymentSheet(
                paymentIntentClientSecret: initRes.paymentIntentClientSecret,
                configuration: config
            )
            self.isReady = true
        } catch {
            self.statusMessage = "Setup failed: \(error.localizedDescription)"
            self.isReady = false
        }
    }

    // B) present: show the secure sheet (Stripe handles card UI + 3DS)
    func presentPaymentSheet() {
        guard let paymentSheet,
              let root = topViewController() else {
            self.statusMessage = "PaymentSheet not ready."
            return
        }
        paymentSheet.present(from: root) { [weak self] result in
            guard let self = self else { return }

            switch result {
            case .completed:
                Task { @MainActor in
                    self.statusMessage = "Finalizing your subscription…"
                }

                Task {
                    do {
                        try await self.confirmSubscriptionSucceededWithServer()
                        await MainActor.run {
                            self.statusMessage = "Success! 🎉"
                            self.onSuccess() // ✅ closes the sheet via GMUDashboardView
                        }
                    } catch {
                        await MainActor.run {
                            self.statusMessage = "Payment succeeded, but we couldn’t finalize your subscription. Pull down to refresh or try again."
                        }
                    }
                }


                case .canceled:
                    print("Subscription canceled by user")

                case .failed(let error):
                    print("Subscription failed:", error.localizedDescription)
                }
        }
    }

    // Find a presenter VC for PaymentSheet (SwiftUI compatible)
    private func topViewController(
        base: UIViewController? = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow })?.rootViewController
    ) -> UIViewController? {
        if let nav = base as? UINavigationController { return topViewController(base: nav.visibleViewController) }
        if let tab = base as? UITabBarController { return topViewController(base: tab.selectedViewController) }
        if let presented = base?.presentedViewController { return topViewController(base: presented) }
        return base
    }
    
    private func confirmSubscriptionSucceededWithServer() async throws {
        guard let secret = self.paymentIntentClientSecret else {
            throw NSError(domain: "App", code: 0, userInfo: [NSLocalizedDescriptionKey: "Missing payment intent secret"])
        }

        // You already have baseURL in this ViewModel
        var req = URLRequest(url: baseURL.appendingPathComponent("/stripe/confirm-subscription-success"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

        // Use the real email from your checkout store? (pass it into VM or store it when preparing)
        // Easiest: store email on preparePaymentSheet:
        guard let email = self.cachedEmail else {
            throw NSError(domain: "App", code: 0, userInfo: [NSLocalizedDescriptionKey: "Missing email"])
        }

        let body: [String: String] = [
            "email": email,
            "paymentIntentClientSecret": secret
        ]
        req.httpBody = try JSONEncoder().encode(body)

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard (200..<300).contains(http.statusCode) else {
            let raw = String(data: data, encoding: .utf8) ?? ""
            throw NSError(domain: "BFF", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: raw])
        }
    }


    // Small JSON helpers
    private func getJSON<T: Decodable>(_ type: T.Type, path: String) async throws -> T {
        var req = URLRequest(url: baseURL.appendingPathComponent(path))
        req.httpMethod = "GET"
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func postJSON<T: Decodable, B: Encodable>(
        _ type: T.Type,
        path: String,
        body: B
    ) async throws -> T {
        var req = URLRequest(url: baseURL.appendingPathComponent(path))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(body)
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let raw = String(data: data, encoding: .utf8) ?? ""
            throw NSError(
                domain: "BFF",
                code: (resp as? HTTPURLResponse)?.statusCode ?? 500,
                userInfo: [NSLocalizedDescriptionKey: raw]
            )
        }
        return try JSONDecoder().decode(T.self, from: data)
    }
}

// DTOs that match your BFF responses
struct StripePubKeyResponse: Decodable { let publishableKey: String }

struct InitPaymentRequest: Encodable {
    let email: String
    let name: String
}

struct InitPaymentResponse: Decodable {
    let email: String
    let customerId: String
    let ephemeralKeySecret: String
    let paymentIntentClientSecret: String
}

// MARK: - Legal helpers

struct LegalDestination: Identifiable {
    let id = UUID()
    let url: URL
}

struct LegalWebView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {
        // no-op
    }
}
