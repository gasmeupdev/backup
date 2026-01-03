import SwiftUI
import SafariServices
import StripePaymentSheet
import UIKit
import MapKit        // for CLLocationCoordinate2D
import CoreLocation // for CLGeocoder
import Combine
import UserNotifications



// Existing vehicles endpoints:
private let vehiclesGetURL = "https://hubspot-bff.onrender.com/vehicles"
private let vehiclesSyncURL = "https://hubspot-bff.onrender.com/vehicles/sync"
private let refillBookURL = "https://hubspot-bff.onrender.com/refills/book"
private let refillsHistoryURL = "https://hubspot-bff.onrender.com/refills/history"
private let refillUpdateURL = "https://hubspot-bff.onrender.com/refills/update"
// NEW: contact upsert endpoint (create/update basic contact info + job title)
private let contactUpsertURL = "https://hubspot-bff.onrender.com/contacts"

// NEW: contact status endpoint (read-only)
private let contactStatusURL = "https://hubspot-bff.onrender.com/contacts/status"
// Stripe billing portal endpoint
private let stripePortalURL = "https://hubspot-bff.onrender.com/stripe/create-portal-session"
// NEW: refill payment init endpoint (non-subscriber $15)
private let refillPaymentInitURL = "https://hubspot-bff.onrender.com/stripe/init-refill-payment"
private let gasPricesURL = "https://hubspot-bff.onrender.com/gas-prices"

//let Color.white = Color(red: 20/255, green: 20/255, blue: 22/255)

// Global GMU color palette for dark theme
let gmuBlue = Color(red: 56/255, green: 182/255, blue: 255/255)

let gmuCharcoalBackground = Color(red: 15/255, green: 15/255, blue: 17/255)   // main screen bg
let gmuCardBackground     = Color(red: 28/255, green: 28/255, blue: 32/255)   // panels/cards
let gmuNavBarBackground   = Color.black

let gmuTextPrimary   = Color.white
let gmuTextSecondary = Color(red: 190/255, green: 190/255, blue: 195/255)
let gmuStrokeSubtle  = Color.black.opacity(0.5)
let gmuSubCardBackground  = Color(red: 34/255, green: 34/255, blue: 40/255)   // lighter inner card
extension Notification.Name {
    static let refillDidUpdate = Notification.Name("refillDidUpdate")
}



struct GMUDashboardView: View {
    @EnvironmentObject var checkout: GMUCheckoutStore
    @State private var selectedTab: DashboardTab = .schedule

    @State private var subStatus: SubscriberStatus = .loading
    @State private var showSubscribeSheet: Bool = false

    @State private var gasPrices: GasPricesResponse? = nil
    @State private var showSubSuccessBanner: Bool = false
    @State private var didTriggerPostLoginPermissions = false
    @StateObject private var postLoginLocationHelper = LocationPermissionHelper()
    @State private var showPushOffToast: Bool = false

    @AppStorage("isLoggedIn") private var isLoggedIn: Bool = false
    @State private var didShowPushToastThisLogin: Bool = false
    @AppStorage("didJustLogin") private var didJustLogin: Bool = false

    
    var body: some View {
        ZStack {
            gmuCharcoalBackground.ignoresSafeArea()   // ⬅️ dark background

            //Color.white.ignoresSafeArea()

            VStack(spacing: 18) {

                // Subscriber badge + optional Become Subscriber button
                HStack(spacing: 10) {
                    SubscriberBadge(status: subStatus)

                    Spacer()

                    if subStatus == .nonSubscriber {
                        Button {
                            showSubscribeSheet = true
                        } label: {
                            Text("Become Subscriber")
                                .font(.caption.bold())
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(gmuBlue)
                                .foregroundColor(.white)
                                .clipShape(Capsule())
                                .accessibilityLabel(Text("Become a subscriber"))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 12)

                // Header
                VStack(alignment: .leading, spacing: 4) {
                    Text("Gas Me Up")
                        .font(.caption)
                        .foregroundColor(gmuTextSecondary)

                    Text(welcomeTitle)
                        .font(.largeTitle.bold())
                        .foregroundColor(gmuBlue)

                    Text("What would you like to do today?")
                        .font(.callout)
                        .foregroundColor(gmuTextSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
                
                



          // Spacer(minLength: 0)

                // Bottom TabView (system tab bar)
                TabView(selection: $selectedTab) {

                    // HOME / SCHEDULE tab
                    ScheduleRefillPanel(prices: gasPrices)
                        .tag(DashboardTab.schedule)
                        .tabItem {
                            Image(systemName: DashboardTab.schedule.icon)
                            Text(DashboardTab.schedule.title)
                        }

                    // REFILLS HISTORY tab
                    PastRefillsPanel()
                        .tag(DashboardTab.history)
                        .tabItem {
                            Image(systemName: DashboardTab.history.icon)
                            Text(DashboardTab.history.title)
                        }

                    // VEHICLES tab
                    VehiclesPanel()
                        .tag(DashboardTab.vehicles)
                        .tabItem {
                            Image(systemName: DashboardTab.vehicles.icon)
                            Text(DashboardTab.vehicles.title)
                        }

                    // ACCOUNT tab
                    AccountPanel()
                        .tag(DashboardTab.account)
                        .tabItem {
                            Image(systemName: DashboardTab.account.icon)
                            Text(DashboardTab.account.title)
                        }
                }
                .tint(gmuBlue)
                .background(gmuCharcoalBackground.edgesIgnoringSafeArea(.all))

            }
            .padding(.horizontal, 20)
            
            // ✅ Push Off Toast (overlay)
            if showPushOffToast {
                VStack {
                    Spacer()

                    HStack(spacing: 12) {
                        Image(systemName: "bell.slash.fill")
                            .foregroundColor(.yellow)
                            .font(.system(size: 20))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Push notifications are off")
                                .font(.subheadline.bold())
                                .foregroundColor(.white)

                            Text("Turn them on in Account → Notifications & Location.")
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.85))
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer()

                        Button {
                            selectedTab = .account
                            withAnimation(.easeInOut(duration: 0.2)) {
                                showPushOffToast = false
                            }
                        } label: {
                            Text("Account")
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(gmuBlue.opacity(0.28))
                                .foregroundColor(.white)
                                .clipShape(Capsule())
                        }
                    }
                    .padding(.vertical, 14)
                    .padding(.horizontal, 16)
                    .background(Color.black.opacity(0.9))
                    .cornerRadius(16)
                    .padding(.bottom, 34)
                    .shadow(radius: 10)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(999)
            }

            if showSubSuccessBanner {
                VStack {
                    Spacer()

                    HStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(.green)
                            .font(.system(size: 22))

                        Text("Congrats! You're now a subscriber. Visit the Account Page to manage your subscription.")
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                            .multilineTextAlignment(.leading)
                    }
                    .padding(.vertical, 14)
                    .padding(.horizontal, 16)
                    .background(Color.black.opacity(0.9))
                    .cornerRadius(16)
                    .padding(.bottom, 34)
                    .shadow(radius: 10)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(999)
            }

        }
        .onAppear {
            fetchSubscriberStatus()
            fetchGasPrices()
            
            UITabBar.appearance().unselectedItemTintColor = UIColor.white   // gmuTextPrimary

            UITabBar.appearance().backgroundColor = UIColor(
                red: 15/255,
                green: 15/255,
                blue: 17/255,
                alpha: 1.0
            )
            
            if didJustLogin {
                    didJustLogin = false

                    requestPostLoginPermissionsIfNeeded()

                    // show reminder only if they previously denied
                    showPushOffToastIfNeeded()
                }
            
        }
        
        .onChange(of: isLoggedIn) { newValue in
            if newValue == false {
                // user logged out → allow showing again next login
                didShowPushToastThisLogin = false
                return
            }

            // user just logged in → show once
            guard didShowPushToastThisLogin == false else { return }
            didShowPushToastThisLogin = true

            showPushOffToastIfNeeded()
        }

        
        
        .background(gmuCharcoalBackground)   // ✅ this view’s own background
        .sheet(isPresented: $showSubscribeSheet) {
            SubscribePaymentView(onSuccess: {
                // 1) Close sheet
                showSubscribeSheet = false
                
                // 2) Refresh subscription badge
                fetchSubscriberStatus()
                
                // 3) Show success popup banner
                withAnimation {
                    showSubSuccessBanner = true
                }
                
                // 4) Auto-hide banner after 2 seconds
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                    withAnimation {
                        showSubSuccessBanner = false
                    }
                }
                
                // 5) Return user to Home tab
                selectedTab = .schedule
            })
            // SUCCESS POPUP

            
            
            
        }

    }

    // MARK: - Helpers

    private var gmuBlue: Color {
        Color(red: 56/255, green: 182/255, blue: 255/255)
    }

    private var welcomeTitle: String {
        let first = checkout.draft.contact.firstName
        let last = checkout.draft.contact.lastName
        let name = [first, last].joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)

        return name.isEmpty ? "Welcome Back" : "Hi, \(name)"
    }

    // Read job title via BFF and decide badge
    private func fetchSubscriberStatus() {
        let email = checkout.draft.contact.email ?? ""
        guard !email.isEmpty else {
            subStatus = .nonSubscriber
            return
        }

        guard var comps = URLComponents(string: contactStatusURL) else {
            subStatus = .nonSubscriber
            return
        }

        comps.queryItems = [URLQueryItem(name: "email", value: email)]

        guard let url = comps.url else {
            subStatus = .nonSubscriber
            return
        }

        subStatus = .loading

        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let status = try? JSONDecoder().decode(ContactStatusResponse.self, from: data) {
                    let jt = status.jobTitle?.trimmingCharacters(in: .whitespacesAndNewlines)

                    await MainActor.run {
                        if jt == "1" {
                            subStatus = .subscriber
                        } else {
                            // covers "0" and nil/empty
                            subStatus = .nonSubscriber
                        }
                    }
                } else {
                    await MainActor.run {
                        subStatus = .nonSubscriber
                    }
                }
            } catch {
                await MainActor.run {
                    subStatus = .nonSubscriber
                }
            }
        }
    }

    private func fetchGasPrices() {
        guard let url = URL(string: gasPricesURL) else {
            return
        }

        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let decoded = try? JSONDecoder().decode(GasPricesResponse.self, from: data) {
                    await MainActor.run {
                        self.gasPrices = decoded
                    }
                }
            } catch {
                // If it fails, we just leave prices as nil and keep the UI clean
                print("Failed to fetch gas prices:", error.localizedDescription)
            }
        }
    }
    
    
    
    
    private func showPushOffToastIfNeeded() {
        let email = (checkout.draft.contact.email ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !email.isEmpty else { return } // only after real login

        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                guard settings.authorizationStatus == .denied else { return }

                // Show toast
                withAnimation(.easeInOut(duration: 0.25)) {
                    showPushOffToast = true
                }

                // Auto-hide after 3.2 seconds
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        showPushOffToast = false
                    }
                }
            }
        }
    }


    
    
    private func requestPostLoginPermissionsIfNeeded() {
        // Prevent repeated calls if onAppear fires multiple times
        guard !didTriggerPostLoginPermissions else { return }
        didTriggerPostLoginPermissions = true

        // Only do this after a real login (you have an email)
        let email = (checkout.draft.contact.email ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !email.isEmpty else { return }

        let baseKey = "gmu.didRequestPerms.\(email.lowercased())"
        // We'll set this ONLY after we actually trigger prompts (below)

        // 1) PUSH — check status first
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            if settings.authorizationStatus == .notDetermined {

                // Wait for the dashboard UI to fully appear before triggering the system prompt
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {

                    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in
                        DispatchQueue.main.async {
                            UIApplication.shared.registerForRemoteNotifications()
                        }
                    }

                    // ✅ Mark as done AFTER we actually request
                    UserDefaults.standard.set(true, forKey: baseKey + ".push")
                }
            } else {
                // Already decided; mark push as done so we don't keep checking
                UserDefaults.standard.set(true, forKey: baseKey + ".push")
            }
        }

        // 2) LOCATION — only request if not determined
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            let status: CLAuthorizationStatus
            if #available(iOS 14.0, *) {
                status = CLLocationManager().authorizationStatus
            } else {
                status = CLLocationManager.authorizationStatus()
            }

            if status == .notDetermined {
                postLoginLocationHelper.request()
            }

            // ✅ Mark location as done after we attempt/check
            UserDefaults.standard.set(true, forKey: baseKey + ".location")
        }
    }


}



// MARK: - Subscriber badge bits

private enum SubscriberStatus: Equatable {
    case subscriber
    case nonSubscriber
    case loading
}

private struct ContactStatusResponse: Codable {
    let email: String?
    let firstName: String?
    let lastName: String?
    let phone: String?
    let jobTitle: String?
}

 struct GasPricesResponse: Codable {
    let regular: String?
    let mid: String?
    let premium: String?
}

private struct GasPricesCard: View {
    let prices: GasPricesResponse?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Today’s Gas Prices")
                    .font(.subheadline.bold())
                    .foregroundColor(gmuBlue)

                Spacer()
                Text("Per gallon")
                    .font(.caption)
                    .foregroundColor(gmuBlue)
            }

            VStack(spacing: 8) {
                row(label: "Regular", value: prices?.regular)
                Divider()
                row(label: "Midgrade", value: prices?.mid)
                Divider()
                row(label: "Premium", value: prices?.premium)
            }
        }
        .padding()
        .background(gmuSubCardBackground)
        .cornerRadius(16)
        .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)
    }

    @ViewBuilder
    private func row(label: String, value: String?) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundColor(gmuTextSecondary)

            Spacer()
            Text(formatted(value: value))
                .font(.subheadline.monospacedDigit())
                .foregroundColor(gmuTextSecondary)

        }
    }

    private func formatted(value: String?) -> String {
        guard let raw = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            return "—"
        }
        // If the description already includes a $, just show it
        if raw.hasPrefix("$") {
            return raw
        }
        return "$" + raw
    }
}


private struct SubscriberBadge: View {
    let status: SubscriberStatus

    private var gmuBlue: Color { Color(red: 56/255, green: 182/255, blue: 255/255) }

    var body: some View {
        let text: String
        let icon: String
        let fg: Color
        let bg: Color

        switch status {
        case .subscriber:
            text = "Subscriber"
            icon = "checkmark.seal.fill"
            fg = Color.green
            bg = Color.green.opacity(0.12)
        case .nonSubscriber:
            text = "Guest"
            icon = "xmark.seal.fill"
            fg = Color.yellow
            bg = Color.yellow.opacity(0.12)
        case .loading:
            text = "Checking…"
            icon = "hourglass"
            fg = gmuBlue
            bg = gmuBlue.opacity(0.12)
        }

        return HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
            Text(text)
                .font(.caption.bold())
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .foregroundColor(fg)
        .background(bg)
        .clipShape(Capsule())
        .accessibilityLabel(Text("Subscription status: \(text)"))
    }
}

// MARK: - Tabs

enum DashboardTab: String, CaseIterable, Hashable {
    case schedule
    case history
    case vehicles
    case account

    var title: String {
        switch self {
        case .schedule: return "Home"
        case .history: return "Refills"
        case .vehicles: return "Vehicles"
        case .account: return "Account"
        }
    }

    var icon: String {
        switch self {
        case .schedule: return "house.fill"
        case .history: return "clock.arrow.circlepath"
        case .vehicles: return "car.fill"
        case .account: return "person.crop.circle"
        }
    }
}

// Simple wrapper around MKLocalSearchCompleter so we can show suggestions
private final class LocationSearchService: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {

    struct Suggestion: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
    }

    @Published var suggestions: [Suggestion] = []

    private let completer: MKLocalSearchCompleter

    override init() {
        self.completer = MKLocalSearchCompleter()
        super.init()
        self.completer.delegate = self
        // You can constrain to Pittsburgh area later if you want
        // completer.region = MKCoordinateRegion(...)
    }

    func update(query: String) {
        // Clear when empty
        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            suggestions = []
            completer.queryFragment = ""
        } else {
            completer.queryFragment = query
        }
    }

    func clear() {
        suggestions = []
        completer.queryFragment = ""
    }

    // MARK: - MKLocalSearchCompleterDelegate

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        DispatchQueue.main.async {
            self.suggestions = completer.results.map {
                Suggestion(title: $0.title, subtitle: $0.subtitle)
            }
        }
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        DispatchQueue.main.async {
            self.suggestions = []
        }
    }
}


//////////////////////////////////////////////////////
// 1) SCHEDULE A REFILL + NEW REFILL FLOW (UPDATED)
//////////////////////////////////////////////////////
struct ScheduleRefillPanel: View {
    @EnvironmentObject var checkout: GMUCheckoutStore
    @EnvironmentObject var locationManager: LocationManager   // 👈 NEW

    private let gmuBlue = Color(red: 56/255, green: 182/255, blue: 255/255)

    // Gas prices passed in from GMUDashboardView
    let prices: GasPricesResponse?

    @State private var serviceLocation: String = ""
    @State private var showRefillFlow: Bool = false

    @StateObject private var locationSearch = LocationSearchService()
    @FocusState private var isLocationFieldFocused: Bool

    @State private var isVerifyingAddress: Bool = false
    @State private var validationMessage: String? = nil
    
    // MARK: - Service Area ZIP Codes (Pittsburgh)
    private let allowedServiceZips: Set<String> = [
        "15120",
        "15201","15202","15203","15204","15205","15206","15207","15208",
        "15210","15211","15212","15213","15214","15215","15216","15217",
        "15218","15219","15220","15221","15222","15224","15226","15227",
        "15230","15232","15233","15234","15236","15238","15240","15250",
        "15251","15252","15253","15254","15255","15257","15258","15259",
        "15260","15261","15262","15264","15265","15267","15272","15274",
        "15276","15278","15279","15281","15282","15283","15289","15290",
        "15295","15229","15237","15202", "15217"
    ]


    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 16) {

                    VStack(alignment: .leading, spacing: 14) {
                        Text("Schedule a Refill")
                            .font(.title3.bold())
                            .foregroundColor(gmuBlue)
                    }

                    // MAIN CARD (everything except the button)
                    VStack(alignment: .leading, spacing: 14) {

                        // Service location field
                        HStack(spacing: 10) {
                            Image(systemName: "mappin.and.ellipse")
                                .foregroundColor(gmuBlue)

                            TextField(
                                "",
                                text: $serviceLocation,
                                prompt: Text("Enter your vehicle's location...")
                                    .foregroundColor(gmuTextSecondary)
                            )
                            .foregroundColor(gmuTextPrimary)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .focused($isLocationFieldFocused)
                            .onChange(of: serviceLocation) { newValue in
                                validationMessage = nil
                                locationSearch.update(query: newValue)
                            }
                        }
                        .id("SERVICE_LOCATION_FIELD") // 👈 anchor for scrolling
                        .padding(12)
                        .background(Color.gray.opacity(0.08))
                        .cornerRadius(14)

                        Button {
                            useCurrentLocation()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "location.circle.fill")
                                Text("Use Current Location")
                            }
                            .font(.footnote.bold())
                        }
                        .padding(.top, 4)
                        .foregroundColor(gmuBlue)

                        // Autocomplete suggestions
                        if isLocationFieldFocused && !locationSearch.suggestions.isEmpty {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(locationSearch.suggestions) { suggestion in
                                    Button {
                                        applySuggestion(suggestion)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(suggestion.title)
                                                .font(.subheadline)
                                            if !suggestion.subtitle.isEmpty {
                                                Text(suggestion.subtitle)
                                                    .font(.caption)
                                                    .foregroundColor(gmuTextSecondary)
                                            }
                                        }
                                        .padding(.vertical, 8)
                                        .padding(.horizontal, 10)
                                    }
                                    .buttonStyle(.plain)

                                    if suggestion.id != locationSearch.suggestions.last?.id {
                                        Divider()
                                    }
                                }
                            }
                            .padding()
                            .background(gmuCardBackground)
                            .cornerRadius(16)
                            .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)
                            .padding(.bottom, 16)
                        }

                        // Address validation state
                        if isVerifyingAddress {
                            HStack(spacing: 8) {
                                ProgressView()
                                Text("Checking address…")
                                    .font(.caption)
                                    .foregroundColor(gmuTextSecondary)
                            }
                        } else if let validationMessage = validationMessage {
                            Text(validationMessage)
                                .font(.caption)
                                .foregroundColor(.red)
                        }

                        // GAS PRICE TABLE
                        if let prices = prices {
                            GasPricesCard(prices: prices)
                                .padding(.top, 8)
                        }
                    }
                    .padding()
                    .background(gmuCardBackground)
                    .cornerRadius(16)
                    .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)

                    // Bottom space so the button doesn't overlap scroll content
                    Spacer(minLength: 14)
                }
                .padding(.bottom, 110) // leaves room for the pinned button
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: isLocationFieldFocused) { focused in
                if focused {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                        withAnimation(.easeOut(duration: 0.2)) {
                            proxy.scrollTo("SERVICE_LOCATION_FIELD", anchor: .top)
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    validateAddressAndStart()
                } label: {
                    Text("Start New Refill")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(gmuBlue)
                        .foregroundColor(Color.white)
                        .cornerRadius(14)
                }
                .padding(.horizontal)
                .padding(.bottom, 12)
                .disabled(isVerifyingAddress)
                .background(gmuCharcoalBackground.opacity(0.98))
            }
            .background(gmuCharcoalBackground)
            .sheet(isPresented: $showRefillFlow) {
                NewRefillFlowView(serviceLocation: serviceLocation)
                    .environmentObject(checkout)
            }
        }
    }


    // MARK: - Helpers

    private func applySuggestion(_ suggestion: LocationSearchService.Suggestion) {
        let combined = suggestion.subtitle.isEmpty
            ? suggestion.title
            : "\(suggestion.title), \(suggestion.subtitle)"

        serviceLocation = combined
        locationSearch.clear()
        isLocationFieldFocused = false
        validationMessage = nil
    }
    
    
    private func isZipSupported(_ zip: String?) -> Bool {
        guard let zip = zip?.trimmingCharacters(in: .whitespacesAndNewlines),
              !zip.isEmpty else {
            return false
        }
        return allowedServiceZips.contains(zip)
    }

    
    private func useCurrentLocation() {
        // Reset UI
        validationMessage = nil
        isVerifyingAddress = true
        validationMessage = "Getting your current location…"

        // Start the location flow (ask permission if needed + start updates)
        locationManager.start()

        // Wait a bit for CoreLocation to deliver an update, then geocode
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
            // If denied or restricted, bail with a clear message
            if self.locationManager.authorizationStatus == .denied ||
                self.locationManager.authorizationStatus == .restricted {
                self.isVerifyingAddress = false
                self.validationMessage = "Location is disabled for this app. Enable it in Settings to use your current location."
                return
            }

            // If still nothing after 3 seconds, give up gracefully
            guard let loc = self.locationManager.lastLocation else {
                self.isVerifyingAddress = false
                self.validationMessage = "We couldn’t get your location. Try again or type your address manually."
                return
            }

            let geocoder = CLGeocoder()
            geocoder.reverseGeocodeLocation(loc) { placemarks, error in
                DispatchQueue.main.async {
                    self.isVerifyingAddress = false

                    if let error = error {
                        self.validationMessage = "Couldn’t read your address: \(error.localizedDescription)"
                        return
                    }

                    guard let placemark = placemarks?.first else {
                        self.validationMessage = "We couldn’t determine your address."
                        return
                    }

                    let line1 = [placemark.subThoroughfare, placemark.thoroughfare]
                        .compactMap { $0 }
                        .joined(separator: " ")

                    let cityState = [placemark.locality, placemark.administrativeArea]
                        .compactMap { $0 }
                        .joined(separator: ", ")

                    let postal = placemark.postalCode ?? ""
                    
                    // ZIP CODE SERVICE AREA CHECK
                    guard isZipSupported(postal) else {
                        self.validationMessage =
                            "Our service isn’t available in your area. Please select a different address."
                        return
                    }


                    var formatted = ""
                    if !line1.isEmpty { formatted += line1 }
                    if !cityState.isEmpty {
                        formatted += formatted.isEmpty ? cityState : ", \(cityState)"
                    }
                    if !postal.isEmpty {
                        formatted += formatted.isEmpty ? postal : " \(postal)"
                    }

                    if formatted.isEmpty {
                        self.validationMessage = "We couldn’t build a usable address from your location."
                    } else {
                        self.serviceLocation = formatted
                        self.validationMessage = nil
                    }
                }
            }
        }
    }




    private func validateAddressAndStart() {
        let trimmed = serviceLocation.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmed.isEmpty else {
            validationMessage = "Please enter a full address."
            return
        }

        isVerifyingAddress = true
        validationMessage = nil

        let geocoder = CLGeocoder()
        geocoder.geocodeAddressString(trimmed) { placemarks, error in
            DispatchQueue.main.async {
                self.isVerifyingAddress = false

                if let error = error {
                    self.validationMessage = "We couldn’t verify this address: \(error.localizedDescription)"
                    return
                }

                guard let placemark = placemarks?.first,
                      placemark.location != nil else {
                    self.validationMessage = "We couldn’t find this address. Try including city and state."
                    return
                }

                let line1 = [placemark.subThoroughfare, placemark.thoroughfare]
                    .compactMap { $0 }
                    .joined(separator: " ")

                let cityState = [placemark.locality, placemark.administrativeArea]
                    .compactMap { $0 }
                    .joined(separator: ", ")

                let postal = placemark.postalCode ?? ""
                
                // ZIP CODE SERVICE AREA CHECK
                guard isZipSupported(postal) else {
                    self.validationMessage =
                        "Our service isn’t available in your area. Please select a different address."
                    return
                }


                var formatted = ""
                if !line1.isEmpty { formatted += line1 }
                if !cityState.isEmpty {
                    formatted += formatted.isEmpty ? cityState : ", \(cityState)"
                }
                if !postal.isEmpty {
                    formatted += formatted.isEmpty ? postal : " \(postal)"
                }

                self.serviceLocation = formatted.isEmpty ? trimmed : formatted
                self.showRefillFlow = true
            }
        }
    }
}



private enum RefillBookingStep {
    case selectVehicle
    case pickDateTime
    case review
}

struct NewRefillFlowView: View {
    @EnvironmentObject var checkout: GMUCheckoutStore
    @Environment(\.dismiss) private var dismiss

    let serviceLocation: String

    private let gmuBlue = Color(red: 56/255, green: 182/255, blue: 255/255)

    @State private var step: RefillBookingStep = .selectVehicle

    @State private var vehicles: [Vehicle] = []
    @State private var isLoadingVehicles: Bool = false
    @State private var loadErrorMessage: String? = nil

    @State private var selectedVehicle: Vehicle? = nil
    @State private var scheduledAt: Date = Date()
    @State private var selectedDate: Date = Date()
    @State private var selectedTime: Date = Calendar.current.date(bySettingHour: 17, minute: 0, second: 0, of: Date()) ?? Date()
    @State private var timeOptions: [Date] = []

    @State private var isBooking: Bool = false
    @State private var bookingError: String? = nil

    // NEW: subscriber flag (from job title)
    @State private var isSubscriber: Bool = true

    // NEW: Stripe PaymentSheet state for $15 refill payment
    @State private var paymentSheet: PaymentSheet?
    @State private var isPaymentSheetReady: Bool = false

    var body: some View {
        NavigationStack {
            ZStack {
                // Full-screen dark background like the rest of the app
                gmuCharcoalBackground
                    .ignoresSafeArea()

                VStack(alignment: .leading, spacing: 16) {
                    // Step content
                    switch step {
                    case .selectVehicle:
                        selectVehicleView
                    case .pickDateTime:
                        pickDateTimeView
                    case .review:
                        reviewView
                    }

                    Spacer()

                    // Errors
                    if let loadErrorMessage = loadErrorMessage {
                        Text(loadErrorMessage)
                            .font(.footnote)
                            .foregroundColor(.red)
                    } else if let bookingError = bookingError {
                        Text(bookingError)
                            .font(.footnote)
                            .foregroundColor(.red)
                    }

                    // Bottom buttons
                    // Bottom buttons
                    HStack {
                        if step == .selectVehicle {
                            Button("Cancel") {
                                dismiss()
                            }
                            .foregroundColor(.red)
                            .font(.footnote)
                        } else {
                            Button("Back") {
                                goBack()
                            }
                        }

                        Spacer()

                        Button(primaryButtonTitle) {
                            if step == .review {
                                if isSubscriber {
                                    Task { await bookRefill() }
                                } else {
                                    payAndConfirmForNonSubscriber()
                                }
                            } else {
                                goForward()
                            }
                        }
                        .disabled(isNextDisabled)
                    }
                    .padding(.top, 8)


                    // Cancel link only on first step
                 
                }
                .padding()
            }
            .navigationTitle("New Refill")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                await loadVehicles()
                await loadSubscriberFlagForRefill()
            }
            .onAppear {
                selectedDate = Date()
                updateTimeOptions(for: selectedDate)
                updateScheduledFromSelections()
            }
        }
    }


    private var isNextDisabled: Bool {
        switch step {
        case .selectVehicle:
            return selectedVehicle == nil || isLoadingVehicles || isBooking
        case .pickDateTime:
            return isBooking
        case .review:
            return isBooking
        }
    }

    private var primaryButtonTitle: String {
        switch step {
        case .selectVehicle:
            return "Next"
        case .pickDateTime:
            return "Next"
        case .review:
            if isBooking {
                return isSubscriber ? "Booking…" : "Processing…"
            } else {
                return isSubscriber ? "Book" : "Pay & Confirm"
            }
        }
    }

    private func goBack() {
        switch step {
        case .selectVehicle:
            break
        case .pickDateTime:
            step = .selectVehicle
        case .review:
            step = .pickDateTime
        }
    }

    private func goForward() {
        switch step {
        case .selectVehicle:
            guard selectedVehicle != nil else { return }
            step = .pickDateTime
        case .pickDateTime:
            step = .review
        case .review:
            break
        }
    }

    // MARK: - Step views

    @ViewBuilder
    private var selectVehicleView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Select Vehicle")
                .font(.title3.bold())
                .foregroundColor(gmuBlue)

            Text("Choose which vehicle this refill is for.")
                .font(.callout)
                .foregroundColor(gmuTextSecondary)

            if isLoadingVehicles {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Loading vehicles from HubSpot…")
                        .font(.caption)
                        .foregroundColor(gmuTextSecondary)
                }
                .padding(.top, 8)
            } else if vehicles.isEmpty {
                VStack(spacing: 12) {
                       Text("You don’t have any vehicles yet.")
                           .font(.footnote)
                           .foregroundColor(gmuTextSecondary)

                       Button {
                           dismiss()
                       } label: {
                           Text("Add a vehicle")
                               .font(.subheadline.bold())
                               .foregroundColor(gmuBlue)
                       }
                       .accessibilityLabel("Add a vehicle")
                   }
                   .padding(.top, 8)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(vehicles) { vehicle in
                            Button {
                                selectedVehicle = vehicle
                            } label: {
                                HStack(spacing: 12) {

                                    // Small vehicle icon like the Vehicles tab
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 12)
                                            .fill(gmuSubCardBackground)
                                            .frame(width: 40, height: 40)

                                        Image(systemName: "car.fill")
                                            .font(.system(size: 20, weight: .semibold))
                                            .foregroundColor(gmuTextSecondary)
                                    }

                                    // Vehicle text
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(vehicle.name)
                                            .font(.subheadline)
                                            .foregroundColor(gmuTextSecondary)  // grey like other thumbnails

                                        Text("Plate: \(vehicle.plate) • Color: \(vehicle.color)")
                                            .font(.caption)
                                            .foregroundColor(gmuTextSecondary)
                                    }

                                    Spacer()

                                    if selectedVehicle?.id == vehicle.id {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundColor(gmuBlue)
                                    } else {
                                        Image(systemName: "circle")
                                            .foregroundColor(gmuTextSecondary.opacity(0.4))
                                    }
                                }
                                .padding()
                                .background(gmuCardBackground)
                                .cornerRadius(16)
                                .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    @ViewBuilder
    private var pickDateTimeView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Pick Date & Time")
                .font(.title3.bold())
                .foregroundColor(gmuBlue)

            Text("Choose when you want your refill.")
                .font(.callout)
                .foregroundColor(gmuTextSecondary)

            // Card holding calendar + time chips
            VStack(alignment: .leading, spacing: 12) {

                // Date picker (date only) – dark style
                DatePicker("Choose a Date",
                           selection: $selectedDate,
                           displayedComponents: [.date])
                    .datePickerStyle(.graphical)
                    .tint(gmuBlue)
                    .environment(\.colorScheme, .dark)
                    .onChange(of: selectedDate) { newDate in
                        updateTimeOptions(for: newDate)
                        updateScheduledFromSelections()
                    }

                // Time window bubbles (1-hour increments)
                // Time window bubbles (1-hour increments)
                // Time window bubbles (1-hour increments)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Select a Time Window")
                        .font(.headline)
                        .foregroundColor(gmuTextPrimary)

                    Menu {
                        ForEach(timeOptions, id: \.self) { time in
                            Button {
                                selectedTime = time
                                updateScheduledFromSelections()
                            } label: {
                                Text(timeLabel(for: time))
                            }
                        }
                    } label: {
                        HStack {
                            Text(timeLabel(for: selectedTime))
                                .foregroundColor(gmuTextPrimary)

                            Spacer()

                            Image(systemName: "chevron.down")
                                .font(.caption)
                                .foregroundColor(gmuTextSecondary)
                        }
                        .padding(12)
                        .background(gmuSubCardBackground)
                        .cornerRadius(12)
                    }
                    .padding(.top, 4)
                }
                
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "info.circle")
                        .foregroundColor(gmuTextSecondary)
                        .padding(.top, 1)

                    Text("Your driver will arrive within this window. As your refill gets closer, you'll receive an estimated time of arrival.")
                        .font(.footnote)
                        .foregroundColor(gmuTextSecondary)
                }
                .padding(.top, 4)

            }
            .padding()
            .background(gmuCardBackground)
            .cornerRadius(16)
            .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)
        }
    }


    // Helper for formatted date string
    private var scheduledAtFormatted: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: scheduledAt)
    }

    // MARK: - Date/Time helpers for 1-hour windows

    private func updateTimeOptions(for date: Date) {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: date)
        // Weekends: 7am–12am, Weekdays: 5pm–12am
        let startHour = (weekday == 1 || weekday == 7) ? 7 : 17
        let endHour = 24

        timeOptions = (startHour..<endHour).compactMap {
            calendar.date(bySettingHour: $0, minute: 0, second: 0, of: date)
        }

        if let first = timeOptions.first {
            selectedTime = first
        }
    }

    private func timeLabel(for date: Date) -> String {
        let calendar = Calendar.current
        guard let endDate = calendar.date(byAdding: .hour, value: 1, to: date) else {
            // Fallback to old label if something goes wrong
            let formatter = DateFormatter()
            formatter.dateFormat = "h a"
            return formatter.string(from: date)
        }

        let formatter = DateFormatter()

        // Start: just the hour (e.g., "5")
        formatter.dateFormat = "h"
        let startHour = formatter.string(from: date)

        // End: hour + AM/PM (e.g., "6 PM")
        formatter.dateFormat = "h a"
        let endLabel = formatter.string(from: endDate)

        // Result: "5–6 PM"
        return "\(startHour)–\(endLabel)"
    }


    private func combine(date: Date, time: Date) -> Date {
        let cal = Calendar.current
        let dateComponents = cal.dateComponents([.year, .month, .day], from: date)
        let timeComponents = cal.dateComponents([.hour, .minute], from: time)
        return cal.date(from: DateComponents(
            year: dateComponents.year,
            month: dateComponents.month,
            day: dateComponents.day,
            hour: timeComponents.hour,
            minute: timeComponents.minute
        )) ?? date
    }

    private func updateScheduledFromSelections() {
        scheduledAt = combine(date: selectedDate, time: selectedTime)
    }

    @ViewBuilder
    private var reviewView: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Title + subtitle
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(gmuBlue.opacity(0.16))
                        .frame(width: 34, height: 34)

                    Image(systemName: "checkmark.seal.fill")
                        .foregroundColor(gmuBlue)
                        .font(.system(size: 16, weight: .semibold))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Review & Confirm")
                        .font(.title3.bold())
                        .foregroundColor(gmuBlue)

                    Text("Double-check everything looks right.")
                        .font(.callout)
                        .foregroundColor(gmuTextSecondary)
                }
            }

            // Main "receipt" card
            VStack(alignment: .leading, spacing: 12) {

                // VEHICLE
                if let selectedVehicle = selectedVehicle {
                    ReviewSection(
                        icon: "car.fill",
                        title: "Vehicle",
                        topLine: selectedVehicle.name,
                        bottomLine: "Plate \(selectedVehicle.plate) • \(selectedVehicle.color)"
                    )
                }

                Divider().opacity(0.45)

                // LOCATION
                ReviewSection(
                    icon: "mappin.and.ellipse",
                    title: "Location",
                    topLine: serviceLocation,
                    bottomLine: "We’ll fuel the vehicle at this address."
                )

                Divider().opacity(0.45)

                // WHEN
                ReviewSection(
                    icon: "clock.fill",
                    title: "When",
                    topLine: scheduledAtFormatted,
                    bottomLine: "Driver arrives within this window."
                )

                Divider().opacity(0.45)

                // TOTAL / PRICING (display-only; does not affect logic)
                HStack(alignment: .top) {
                    HStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(gmuSubCardBackground)
                                .frame(width: 34, height: 34)

                            Image(systemName: "creditcard.fill")
                                .foregroundColor(gmuTextSecondary)
                                .font(.system(size: 14, weight: .semibold))
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Total")
                                .font(.caption)
                                .foregroundColor(gmuTextSecondary)

                            Text(isSubscriber ? "Included" : "$15.00")
                                .font(.headline)
                                .foregroundColor(gmuTextPrimary)

                            Text(isSubscriber
                                 ? "Covered by your subscription."
                                 : "Charged immediately when you confirm.")
                                .font(.caption)
                                .foregroundColor(gmuTextSecondary)
                        }
                    }

                    Spacer()
                }

            }
            .padding()
            .background(gmuCardBackground)
            .cornerRadius(18)
            .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)

            // "What happens next?" mini card (trust builder)
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .foregroundColor(gmuBlue)
                    Text("What happens next")
                        .font(.subheadline.bold())
                        .foregroundColor(gmuTextPrimary)
                }

                VStack(alignment: .leading, spacing: 6) {
                    NextStepRow(text: "We assign a driver and prepare your refill.")
                    NextStepRow(text: "You’ll receive an ETA as it gets closer.")
                    NextStepRow(text: "Please ensure your gas cap is left ajar.")
                    NextStepRow(text: "Fueling is contactless — no action needed.")
                    NextStepRow(text: "You'll be charged for the price of the fuel once complete.")
                }
            }
            .padding()
            .background(gmuSubCardBackground)
            .cornerRadius(16)
            .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)

            // Small reassurance text (display-only)
            Text("You can go back and adjust details before confirming.")
                .font(.footnote)
                .foregroundColor(gmuTextSecondary)
                .padding(.top, 2)
        }
    }

    /// A clean section block (icon + title + two lines)
    private func ReviewSection(icon: String, title: String, topLine: String, bottomLine: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(gmuSubCardBackground)
                    .frame(width: 34, height: 34)

                Image(systemName: icon)
                    .foregroundColor(gmuTextSecondary)
                    .font(.system(size: 14, weight: .semibold))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.caption)
                    .foregroundColor(gmuTextSecondary)

                Text(topLine)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(gmuTextPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(bottomLine)
                    .font(.caption)
                    .foregroundColor(gmuTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
    }

    /// Bullet row with a subtle check icon
    private struct NextStepRow: View {
        let text: String

        var body: some View {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                    .font(.system(size: 14, weight: .semibold))
                    .padding(.top, 1)

                Text(text)
                    .font(.footnote)
                    .foregroundColor(gmuTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)
            }
        }
    }



    // MARK: - Data loading & booking

    private func loadVehicles() async {
        let email = (checkout.draft.contact.email as String?) ?? ""
        guard !email.isEmpty else {
            await MainActor.run {
                self.loadErrorMessage = "No email on file for this account."
            }
            return
        }

        guard var comps = URLComponents(string: vehiclesGetURL) else {
            await MainActor.run {
                self.loadErrorMessage = "Bad vehicles endpoint."
            }
            return
        }
        comps.queryItems = [URLQueryItem(name: "email", value: email)]
        guard let url = comps.url else {
            await MainActor.run {
                self.loadErrorMessage = "Bad vehicles URL."
            }
            return
        }

        await MainActor.run {
            isLoadingVehicles = true
            loadErrorMessage = nil
            bookingError = nil
        }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let env = try? JSONDecoder().decode(HubspotVehiclesEnvelope.self, from: data),
               let list = env.vehicles {
                let mapped = mapHubspotVehiclesForRefill(list)
                await MainActor.run {
                    self.vehicles = mapped
                    self.isLoadingVehicles = false
                }
                return
            }

            if let list = try? JSONDecoder().decode([HubspotVehicle].self, from: data) {
                let mapped = mapHubspotVehiclesForRefill(list)
                await MainActor.run {
                    self.vehicles = mapped
                    self.isLoadingVehicles = false
                }
                return
            }

            let raw = String(data: data, encoding: .utf8) ?? "<non-utf8 response>"
            await MainActor.run {
                self.loadErrorMessage = "Unexpected response format.\n\(raw)"
                self.isLoadingVehicles = false
            }
        } catch {
            await MainActor.run {
                self.loadErrorMessage = error.localizedDescription
                self.isLoadingVehicles = false
            }
        }
    }

    private func mapHubspotVehiclesForRefill(_ list: [HubspotVehicle]) -> [Vehicle] {
        list.map { hv in
            let builtTitle = [hv.year, hv.make, hv.model]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: " ")

            let name = (hv.name?.isEmpty == false)
                ? hv.name!
                : (builtTitle.isEmpty ? "Vehicle" : builtTitle)

            return Vehicle(
                name: name,
                make: hv.make ?? "",
                model: hv.model ?? "",
                year: hv.year ?? "",
                plate: hv.plate ?? "—",
                color: hv.color ?? "—",
                gasType: hv.gasType ?? "Regular"
            )
        }
    }


    // NEW: load subscriber flag inside this flow as well
    private func loadSubscriberFlagForRefill() async {
        let email = (checkout.draft.contact.email as String?) ?? ""
        guard !email.isEmpty else {
            await MainActor.run { self.isSubscriber = false }
            return
        }
        guard var comps = URLComponents(string: contactStatusURL) else {
            await MainActor.run { self.isSubscriber = false }
            return
        }
        comps.queryItems = [URLQueryItem(name: "email", value: email)]
        guard let url = comps.url else {
            await MainActor.run { self.isSubscriber = false }
            return
        }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let status = try? JSONDecoder().decode(ContactStatusResponse.self, from: data) {
                let jt = status.jobTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
                await MainActor.run {
                    self.isSubscriber = (jt == "1")
                }
            } else {
                await MainActor.run { self.isSubscriber = false }
            }
        } catch {
            await MainActor.run { self.isSubscriber = false }
        }
    }

    // Existing booking logic (unchanged) – used after payment for non-subscribers,
    // and directly for subscribers.
    private func bookRefill() async {
        if isBooking { return }

        let email = (checkout.draft.contact.email as String?) ?? ""
        guard !email.isEmpty else {
            await MainActor.run {
                self.bookingError = "No email on file for this account."
            }
            return
        }

        guard let selectedVehicle = selectedVehicle else {
            await MainActor.run {
                self.bookingError = "Please select a vehicle."
            }
            return
        }

        guard let url = URL(string: refillBookURL) else {
            await MainActor.run {
                self.bookingError = "Bad booking endpoint."
            }
            return
        }

        struct VehiclePayload: Codable {
            let name: String
            let plate: String
            let color: String
        }

        struct BookingPayload: Codable {
            let email: String
            let serviceLocation: String
            let scheduledAt: String
            let vehicle: VehiclePayload
        }

        let isoFormatter = ISO8601DateFormatter()
        let scheduledString = isoFormatter.string(from: scheduledAt)

        let payload = BookingPayload(
            email: email,
            serviceLocation: serviceLocation,
            scheduledAt: scheduledString,
            vehicle: VehiclePayload(
                name: selectedVehicle.name,
                plate: selectedVehicle.plate,
                color: selectedVehicle.color
            )
        )

        await MainActor.run {
            isBooking = true
            bookingError = nil
        }

        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.addValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(payload)

            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                await MainActor.run {
                    self.bookingError = "No response from server."
                    self.isBooking = false
                }
                return
            }

            if (200..<300).contains(http.statusCode) {
                await MainActor.run {
                    self.isBooking = false
                    dismiss()
                }
            } else {
                let body = String(data: data, encoding: .utf8) ?? ""
                await MainActor.run {
                    self.bookingError = "Booking failed (\(http.statusCode)). \(body)"
                    self.isBooking = false
                }
            }
        } catch {
            await MainActor.run {
                self.bookingError = error.localizedDescription
                self.isBooking = false
            }
        }
    }

    // MARK: - New payment flow for non-subscribers

    private func payAndConfirmForNonSubscriber() {
        let email = (checkout.draft.contact.email as String?) ?? ""
        guard !email.isEmpty else {
            bookingError = "No email on file for this account."
            return
        }

        let first = checkout.draft.contact.firstName ?? ""
        let last = checkout.draft.contact.lastName ?? ""
        let fullName = [first, last].joined(separator: " ").trimmingCharacters(in: .whitespaces)

        Task {
            await MainActor.run {
                bookingError = nil
            }

            do {
                try await prepareRefillPaymentSheet(
                    email: email,
                    name: fullName.isEmpty ? nil : fullName
                )

                await MainActor.run {
                    guard let sheet = paymentSheet,
                          let rootVC = topViewController() else {
                        self.bookingError = "Payment system not ready."
                        self.isBooking = false
                        return
                    }

                    sheet.present(from: rootVC) { result in
                        switch result {
                        case .completed:
                            // After successful payment, create the HubSpot task (existing logic).
                            Task { await self.bookRefill() }
                        case .canceled:
                            Task { @MainActor in
                                self.bookingError = "Payment canceled."
                                self.isBooking = false
                            }
                        case .failed(let error):
                            Task { @MainActor in
                                self.bookingError = "Payment failed: \(error.localizedDescription)"
                                self.isBooking = false
                            }
                        }
                    }
                }
            } catch {
                await MainActor.run {
                    self.bookingError = error.localizedDescription
                    self.isBooking = false
                }
            }
        }
    }

    // Prepare a Stripe PaymentSheet for the $15 refill flow
    private func prepareRefillPaymentSheet(email: String, name: String?) async throws {
        if isPaymentSheetReady { return }

        guard let baseURL = URL(string: "https://hubspot-bff.onrender.com") else {
            throw URLError(.badURL)
        }

        // 1) Fetch publishable key
        let pubURL = baseURL.appendingPathComponent("/stripe/publishable-key")
        let (pubData, pubResp) = try await URLSession.shared.data(from: pubURL)
        guard let pubHTTP = pubResp as? HTTPURLResponse,
              (200..<300).contains(pubHTTP.statusCode) else {
            throw URLError(.badServerResponse)
        }

        let pub = try JSONDecoder().decode(StripePubKeyResponse.self, from: pubData)
        StripeAPI.defaultPublishableKey = pub.publishableKey

        // 2) Init refill payment ($15)
        struct RefillInitBody: Encodable {
            let email: String
            let name: String
            let amountCents: Int
        }

        var req = URLRequest(url: baseURL.appendingPathComponent("/stripe/init-refill-payment"))
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = RefillInitBody(
            email: email,
            name: name ?? "",
            amountCents: 1500
        )
        req.httpBody = try JSONEncoder().encode(body)

        let (initData, initResp) = try await URLSession.shared.data(for: req)
        guard let initHTTP = initResp as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        guard (200..<300).contains(initHTTP.statusCode) else {
            let raw = String(data: initData, encoding: .utf8) ?? ""
            throw NSError(domain: "BFF", code: initHTTP.statusCode,
                          userInfo: [NSLocalizedDescriptionKey: raw])
        }

        let initRes = try JSONDecoder().decode(InitPaymentResponse.self, from: initData)

        await MainActor.run {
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
            self.isPaymentSheetReady = true
        }
    }

    // Find a presenter VC for PaymentSheet (SwiftUI compatible)
    private func topViewController(
        base: UIViewController? = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow })?.rootViewController
    ) -> UIViewController? {
        if let nav = base as? UINavigationController {
            return topViewController(base: nav.visibleViewController)
        }
        if let tab = base as? UITabBarController {
            return topViewController(base: tab.selectedViewController)
        }
        if let presented = base?.presentedViewController {
            return topViewController(base: presented)
        }
        return base
    }
}

//////////////////////////////////////////////////////
// 2) PAST REFILLS (updated to use HubSpot tasks)
//////////////////////////////////////////////////////

struct RefillTask: Identifiable, Codable {
    let id: String
    let subject: String
    let statusCode: Int
    let statusLabel: String
    let timestamp: String?
    let details: String?   // NEW: full refill info (HubSpot task body)
}


private struct RefillsHistoryEnvelope: Codable {
    let refills: [RefillTask]
}

// MARK: - Refills Tab (clean “Activity” style)

struct PastRefillsPanel: View {
    @EnvironmentObject var checkout: GMUCheckoutStore

    private let gmuBlue = Color(red: 56/255, green: 182/255, blue: 255/255)

    @State private var isLoading: Bool = false
    @State private var errorMessage: String? = nil
    @State private var refills: [RefillTask] = []

    var body: some View {
        VStack(spacing: 16) {

            // MAIN ACTIVITY CARD
            VStack(alignment: .leading, spacing: 16) {

                // Header
           //     Text("Current and Past Activity")
            //        .font(.title2.bold())
            //        .foregroundColor(gmuBlue)

                Text("Your recent refills and bookings.")
                    .font(.callout.bold())
                    .foregroundColor(gmuBlue)

                if isLoading {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Loading refills from HubSpot…")
                            .font(.caption)
                            .foregroundColor(gmuTextSecondary)
                    }
                } else if let errorMessage = errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundColor(.red)
                }

                ScrollView {
                    LazyVStack(spacing: 14) {
                        if refills.isEmpty && !isLoading && errorMessage == nil {
                            Text("No refills found yet. Your scheduled and past refills will show up here.")
                                .font(.caption)
                                .foregroundColor(gmuTextSecondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 4)
                        } else {
                            ForEach(refills) { refill in
                                NavigationLink {
                                    RefillDetailView(refill: refill)
                                } label: {
                                    RefillHistoryRow(refill: refill)
                                }
                            }
                        }
                    }
                    .padding(.top, 4)
                }
            }
            .padding(16)
            .background(gmuCardBackground)                     // dark panel
            .cornerRadius(22)
            .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)

            // pushes content up, same trick as ScheduleRefillPanel
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.top, 16)
        .background(gmuCharcoalBackground)                     // ⬅️ fills entire tab, kills white edges
        .task {
            await loadRefills()
        }
        
        .onReceive(NotificationCenter.default.publisher(for: .refillDidUpdate)) { _ in
            Task {
                await loadRefills()
            }
        }

    
        
    }


    // unchanged loading logic, just moved below for clarity
    private func loadRefills() async {
        let email = checkout.draft.contact.email ?? ""
        guard !email.isEmpty else {
            await MainActor.run {
                self.errorMessage = "No email on file for this account."
            }
            return
        }

        guard var comps = URLComponents(string: refillsHistoryURL) else {
            await MainActor.run {
                self.errorMessage = "Bad refills history endpoint."
            }
            return
        }
        comps.queryItems = [URLQueryItem(name: "email", value: email)]
        guard let url = comps.url else {
            await MainActor.run {
                self.errorMessage = "Bad refills history URL."
            }
            return
        }

        await MainActor.run {
            isLoading = true
            errorMessage = nil
        }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let envelope = try? JSONDecoder().decode(RefillsHistoryEnvelope.self, from: data) {
                await MainActor.run {
                    self.refills = envelope.refills
                    self.isLoading = false
                }
            } else if let list = try? JSONDecoder().decode([RefillTask].self, from: data) {
                await MainActor.run {
                    self.refills = list
                    self.isLoading = false
                }
            } else {
                let raw = String(data: data, encoding: .utf8) ?? "<non-utf8 response>"
                await MainActor.run {
                    self.errorMessage = "Unexpected response format.\n\(raw)"
                    self.isLoading = false
                }
            }
        } catch {
            await MainActor.run {
                self.errorMessage = error.localizedDescription
                self.isLoading = false
            }
        }
    }
}

// One row in the Activity list, styled like Uber

// MARK: - One Uber-style activity row with car + date thumbnail

// MARK: - One Uber-style activity row (car name + date + time)

struct RefillHistoryRow: View {
    let refill: RefillTask

    private let iconSize: CGFloat = 56

    // MARK: - Date / time pieces

    private var dateComponents: (date: String, time: String) {
        guard let ts = refill.timestamp, !ts.isEmpty else {
            return ("Date not set", "")
        }

        let iso = ISO8601DateFormatter()
        guard let date = iso.date(from: ts) else {
            return (ts, "")
        }

        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "MMM d"       // Jun 11
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "h:mm a"      // 7:00 AM

        return (dateFormatter.string(from: date),
                timeFormatter.string(from: date))
    }

    // MARK: - Car name from details (used as main title)

    /// Looks for a line like "Vehicle: Gordy" in the details body
    private var vehicleNameFromDetails: String {
        guard let body = refill.details, !body.isEmpty else {
            return "Vehicle"
        }

        let lines = body.split(separator: "\n", omittingEmptySubsequences: false)
        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.hasPrefix("Vehicle:") {
                let value = line
                    .replacingOccurrences(of: "Vehicle:", with: "")
                    .trimmingCharacters(in: .whitespaces)
                if !value.isEmpty {
                    return value
                }
            }
        }

        return "Vehicle"
    }

    // MARK: - Status pill (“In Progress”, “Canceled”, etc.)

    private var statusPillTitle: String {
        switch refill.statusCode {
        case 1:  return "Rebook"      // completed
        case 2:  return "Canceled"    // canceled
        default: return "In Progress" // in-progress / not started
        }
    }

    private var statusPillBackground: Color {
        switch refill.statusCode {
        case 1: // completed
            return Color.green.opacity(0.18)
        case 2: // canceled
            return Color.red.opacity(0.18)
        default: // in progress
            return Color.yellow.opacity(0.18)
        }
    }


    private var statusPillForeground: Color {
        switch refill.statusCode {
        case 1:
            return Color.green
        case 2:
            return Color.red
        default:
            return Color.orange
        }
    }


    // MARK: - Body

    var body: some View {
        HStack(spacing: 14) {

            // Left square icon like Uber
            ZStack {
                RoundedRectangle(cornerRadius: 18)
                    .fill(Color(.systemGray5))
                    .frame(width: iconSize, height: iconSize)

                Image(systemName: "car.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(.primary)
            }

            // Center text block
            // Center text block
            VStack(alignment: .leading, spacing: 4) {
                // Row 1 – date (top)
                Text(dateComponents.date)
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                // Row 2 – time (middle)
                if !dateComponents.time.isEmpty {
                    Text(dateComponents.time)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }

                // Row 3 – vehicle name (bottom, gray like date/time)
                Text(vehicleNameFromDetails)
                    .font(.subheadline)          // same size family as date
                    .foregroundColor(.secondary) // gray like date/time
                    .lineLimit(1)
            }


            Spacer()

            // Right pill (Reserve/Rebook-style)
            Text(statusPillTitle)
                .font(.subheadline.bold())
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(statusPillBackground)
                .foregroundColor(statusPillForeground)
                .clipShape(Capsule())
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(Color(.secondarySystemBackground))
        )
    }
}


import SwiftUI
import CoreLocation

struct RefillDetailView: View {
    @EnvironmentObject var checkout: GMUCheckoutStore
    @Environment(\.dismiss) private var dismiss

    private let gmuBlue = Color(red: 56/255, green: 182/255, blue: 255/255)
    private let refillUpdateURL = "https://hubspot-bff.onrender.com/refills/update"
    private let vehiclesURL = "https://hubspot-bff.onrender.com/vehicles"

    let refill: RefillTask
    
    // Basic fields
    @State private var subject: String
    @State private var details: String
    @State private var isEditing: Bool = false
    @State private var isSaving: Bool = false
    @State private var saveError: String? = nil
    
    // Map state
    @State private var destinationCoordinate: CLLocationCoordinate2D? = nil
    @State private var isGeocodingDestination: Bool = false
    @State private var geocodeError: String? = nil
    
    // Cancel state
    @State private var isCancelling: Bool = false
    @State private var cancelError: String? = nil
    @State private var showCancelConfirm: Bool = false
    
    // Vehicles
    @State private var vehiclesForEdit: [Vehicle] = []
    @State private var isLoadingVehiclesForEdit: Bool = false
    @State private var vehiclesLoadError: String? = nil
    @State private var selectedVehicleForEdit: Vehicle? = nil
    @State private var parsedVehicleNameFromDetails: String? = nil
    
    // Structured edit fields
    @State private var editServiceLocation: String = ""
    
    @State private var editDate: Date
    @State private var editSelectedTime: Date
    @State private var editTimeOptions: [Date] = []
    @State private var editNotes: String = ""
    
    @State private var didInitFromDetails: Bool = false
    @FocusState private var isEditLocationFieldFocused: Bool

    // Address validation for the edit form
    @State private var locationValidationMessage: String? = nil
    @StateObject private var editLocationSearch = LocationSearchService()
    
    init(refill: RefillTask) {
        self.refill = refill
        _subject = State(initialValue: refill.subject)
        _details = State(initialValue: refill.details ?? "")
        
        let initialDate = RefillDetailView.parseTimestamp(refill.timestamp)
        _editDate = State(initialValue: initialDate)
        _editSelectedTime = State(initialValue: initialDate)
        _editTimeOptions = State(initialValue: [])
    }
    
    // Only allow editing when refill is "in progress"
    private var canEdit: Bool {
        return refill.statusCode == 0
    }
    
    private var formattedHeaderDate: String {
        guard let ts = refill.timestamp, !ts.isEmpty else {
            return "Date not set"
        }
        let iso = ISO8601DateFormatter()
        if let date = iso.date(from: ts) {
            let df = DateFormatter()
            df.dateStyle = .medium
            df.timeStyle = .short
            return df.string(from: date)
        }
        return ts
    }
    
    private var statusColor: Color {
        switch refill.statusCode {
        case 1:
            return .green
        case 2:
            return .red
        default:
            return .orange
        }
    }
    
    // Combined date & time from edit fields
    private var editScheduledAt: Date {
        let cal = Calendar.current
        let dateComponents = cal.dateComponents([.year, .month, .day], from: editDate)
        let timeComponents = cal.dateComponents([.hour, .minute], from: editSelectedTime)
        return cal.date(from: DateComponents(
            year: dateComponents.year,
            month: dateComponents.month,
            day: dateComponents.day,
            hour: timeComponents.hour,
            minute: timeComponents.minute
        )) ?? editDate
    }
    
    private var formattedEditWhen: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: editScheduledAt)
    }
    
    // MARK: - Body
    

    var body: some View {
        ZStack {
            // Dark GMU background behind everything
            gmuCharcoalBackground
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {

                    // DRIVER TRACKING CARD (only when in progress)
                    if refill.statusCode == 0 {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Driver Tracking")
                                .font(.headline)
                                .foregroundColor(gmuBlue)
                            
                            TruckMapView(destinationCoordinate: destinationCoordinate)
                                .frame(maxWidth: .infinity)
                                .frame(height: 460)   // ⬅️ BIG visual win
                                .clipShape(RoundedRectangle(cornerRadius: 20))


                            if isGeocodingDestination {
                                Text("Locating service address on map…")
                                    .font(.caption)
                                    .foregroundColor(gmuTextSecondary)
                            } else if let geocodeError = geocodeError {
                                Text(geocodeError)
                                    .font(.caption)
                                    .foregroundColor(.red)
                            }
                        }
                        .padding(12)
                        .background(gmuCardBackground)
                        .cornerRadius(20)
                        .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)
                    }

                    // MAIN DETAILS CARD
                    VStack(alignment: .leading, spacing: 16) {

                        // Refill status + date/time
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Refill Status")
                                .font(.caption)
                                .foregroundColor(gmuTextSecondary)

                            Text(refill.statusLabel.uppercased())
                                .font(.caption.bold())
                                .foregroundColor(statusColor)


                            Text(formattedHeaderDate)
                                .font(.subheadline)
                                .foregroundColor(gmuTextSecondary)
                        }

                        Divider()

                        // Title / subject
                        // Title / subject (READ-ONLY)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Title")
                                .font(.caption)
                                .foregroundColor(gmuTextSecondary)

                            Text(subject.isEmpty ? "Refill" : subject)
                                .font(.body)
                                .foregroundColor(gmuTextPrimary)
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(gmuSubCardBackground)
                                .cornerRadius(10)
                        }

                        // Structured fields (no "Details" label)
                        VStack(alignment: .leading, spacing: 12) {
                            if isEditing {
                                editForm
                            } else {
                                readOnlyDetails
                            }
                        }

                        // Errors
                        if let vehiclesLoadError {
                            Text(vehiclesLoadError)
                                .font(.footnote)
                                .foregroundColor(.red)
                        }

                        if let locationValidationMessage {
                            Text(locationValidationMessage)
                                .font(.footnote)
                                .foregroundColor(.red)
                        }

                        if let saveError {
                            Text(saveError)
                                .font(.footnote)
                                .foregroundColor(.red)
                        }

                        if let cancelError {
                            Text(cancelError)
                                .font(.footnote)
                                .foregroundColor(.red)
                        }

                        // Edit / Save controls
                        if canEdit {
                            HStack {
                                Spacer()

                                if isEditing {
                                    // Save changes
                                    Button {
                                        Task {
                                            await saveChanges()
                                        }
                                    } label: {
                                        if isSaving {
                                            ProgressView()
                                        } else {
                                            Text("Save Changes")
                                        }
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .disabled(isSaving || isCancelling)

                                    // Cancel edit (revert fields)
                                    Button("Back") {
                                        subject = refill.subject
                                        details = refill.details ?? ""
                                        resetEditFieldsFromCurrentData()
                                        isEditing = false
                                        saveError = nil
                                        cancelError = nil
                                        locationValidationMessage = nil
                                    }
                                    .buttonStyle(.bordered)
                                    .disabled(isSaving || isCancelling)

                                    // Cancel refill – ONLY visible while editing
                                    Button {
                                        showCancelConfirm = true
                                    } label: {
                                        if isCancelling {
                                            ProgressView()
                                        } else {
                                            Text("Cancel Refill")
                                        }
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(.red)
                                    .disabled(isSaving || isCancelling)

                                } else {
                                    Button("Edit Refill") {
                                        // Clear old errors so they don't instantly show
                                        vehiclesLoadError = nil
                                        locationValidationMessage = nil
                                        saveError = nil
                                        cancelError = nil

                                        // Re-hydrate fields (keeps original address now)
                                        resetEditFieldsFromCurrentData()

                                        // Ensure dropdown has vehicles
                                        if vehiclesForEdit.isEmpty && !isLoadingVehiclesForEdit {
                                            loadVehiclesForEdit()
                                        } else {
                                            preselectVehicleIfPossible()
                                        }

                                        // Enter edit mode
                                        isEditing = true
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .disabled(isCancelling || isSaving)

                                }
                            }
                            .padding(.top, 8)
                        } else {
                            Text("This refill can no longer be edited.")
                                .font(.footnote)
                                .foregroundColor(gmuTextSecondary)
                        }
                    }
                    .padding()
                    .background(gmuCardBackground)
                    .cornerRadius(16)
                    .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
            }
        }
        .navigationTitle("Refill Details")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !didInitFromDetails {
                didInitFromDetails = true
                initializeFromDetailsIfNeeded()
            }
            geocodeDestinationForMap()
        }
        .alert("Cancel Refill?", isPresented: $showCancelConfirm) {
            Button("Keep Going", role: .cancel) { }
            Button("Confirm Cancel", role: .destructive) {
                Task {
                    await cancelRefill()
                }
            }
        } message: {
            Text("Are you sure you want to cancel this refill?")
        }
    }

    
    // MARK: - Read-only details (no Date & Time row at bottom)
    
    // MARK: - Read-only details (no Date & Time row at bottom)

    @ViewBuilder
    private var readOnlyDetails: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Vehicle
            VStack(alignment: .leading, spacing: 4) {
                Text("Vehicle")
                    .font(.caption)
                    .foregroundColor(gmuTextSecondary)

                Text(selectedVehicleForEdit?.name ?? parsedVehicleNameFromDetails ?? "Not set")
                    .font(.body)
                    .foregroundColor(gmuTextPrimary)
                    .multilineTextAlignment(.leading)
            }

            // Service location – now same style as Title/Vehicle
            VStack(alignment: .leading, spacing: 4) {
                Text("Service Location")
                    .font(.caption)
                    .foregroundColor(gmuTextSecondary)

                Text(editServiceLocation.isEmpty ? "Not set" : editServiceLocation)
                    .font(.body)
                    .foregroundColor(gmuTextPrimary)
                    .multilineTextAlignment(.leading)
            }

            // Date & time row still omitted (already in header)

            // Optional notes (only show if present)
            let trimmedNotes = editNotes.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedNotes.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Notes")
                        .font(.caption)
                        .foregroundColor(gmuTextSecondary)
                    Text(trimmedNotes)
                        .font(.body)
                        .foregroundColor(gmuTextPrimary)
                }
            }
        }
    }

    // MARK: - Edit form UI (notes hidden, time slots in vertical grid)
    
    @ViewBuilder
    private var editForm: some View {
        VStack(alignment: .leading, spacing: 14) {

            // Vehicle selector
            VStack(alignment: .leading, spacing: 4) {
                Text("Vehicle")
                    .font(.caption)
                    .foregroundColor(gmuTextSecondary)

                if isLoadingVehiclesForEdit {
                    HStack(spacing: 6) {
                        ProgressView()
                        Text("Loading vehicles…")
                            .font(.footnote)
                            .foregroundColor(gmuTextSecondary)
                    }
                } else if vehiclesForEdit.isEmpty {
                    Text("No vehicles found. Add vehicles on the Vehicles tab.")
                        .font(.footnote)
                        .foregroundColor(gmuTextSecondary)
                } else {
                    Menu {
                        ForEach(vehiclesForEdit) { v in
                            Button {
                                selectedVehicleForEdit = v
                            } label: {
                                Text(v.name)
                            }
                        }
                        
                        
                        
                        
                        
                        
                    } label: {
                        HStack {
                            Text(selectedVehicleForEdit?.name ?? "Select vehicle")
                                .foregroundColor(
                                    selectedVehicleForEdit == nil ? gmuTextSecondary : gmuTextPrimary
                                )
                            Spacer()
                            Image(systemName: "chevron.down")
                                .font(.caption)
                                .foregroundColor(gmuTextSecondary)
                        }
                        .padding(10)
                        .background(gmuSubCardBackground)
                        .cornerRadius(10)
                    }
                }
            }

            // Service location (validated address) – edit-mode version
            VStack(alignment: .leading, spacing: 4) {
                Text("Service Location")
                    .font(.caption)
                    .foregroundColor(gmuTextSecondary)

                HStack(spacing: 10) {
                    Image(systemName: "mappin.and.ellipse")
                        .foregroundColor(gmuBlue)

                    TextField(
                        "",
                        text: $editServiceLocation,
                        prompt: Text("Start typing an address…")
                            .foregroundColor(gmuTextSecondary)
                    )
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .foregroundColor(gmuTextPrimary)
                    .focused($isEditLocationFieldFocused)
                    .onChange(of: editServiceLocation) { newValue in
                        locationValidationMessage = nil
                        editLocationSearch.update(query: newValue)
                    }

                    Spacer(minLength: 0)

                    // Affordance: tells user “this is editable / searchable”
                    Image(systemName: "magnifyingglass")
                        .font(.caption)
                        .foregroundColor(gmuTextSecondary)
                }
                .padding(12)
                .background(gmuSubCardBackground)
                .cornerRadius(14)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(gmuStrokeSubtle, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: 14))

                
                // ✅ Autocomplete suggestions (tap to fill the field)
                if isEditLocationFieldFocused && !editLocationSearch.suggestions.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(editLocationSearch.suggestions) { suggestion in
                            Button {
                                applyEditSuggestion(suggestion)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(suggestion.title)
                                        .font(.subheadline)

                                    if !suggestion.subtitle.isEmpty {
                                        Text(suggestion.subtitle)
                                            .font(.caption)
                                            .foregroundColor(gmuTextSecondary)
                                    }
                                }
                                .padding(.vertical, 8)
                                .padding(.horizontal, 10)
                            }
                            .buttonStyle(.plain)

                            if suggestion.id != editLocationSearch.suggestions.last?.id {
                                Divider()
                            }
                        }
                    }
                    .padding()
                    .background(gmuCardBackground)
                    .cornerRadius(16)
                    .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)
                    .padding(.bottom, 220)
                }

                
                
                // EDIT MODE address suggestions dropdown
                if isEditLocationFieldFocused && !editLocationSearch.suggestions.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(editLocationSearch.suggestions) { suggestion in
                            Button {
                                let combined = suggestion.subtitle.isEmpty
                                    ? suggestion.title
                                    : "\(suggestion.title), \(suggestion.subtitle)"

                                editServiceLocation = combined
                                editLocationSearch.clear()
                                isEditLocationFieldFocused = false
                                locationValidationMessage = nil
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(suggestion.title)
                                        .font(.subheadline)
                                    if !suggestion.subtitle.isEmpty {
                                        Text(suggestion.subtitle)
                                            .font(.caption)
                                            .foregroundColor(gmuTextSecondary)
                                    }
                                }
                                .padding(.vertical, 8)
                                .padding(.horizontal, 10)
                            }
                            .buttonStyle(.plain)

                            if suggestion.id != editLocationSearch.suggestions.last?.id {
                                Divider()
                            }
                        }
                    }
                    .padding()
                    .background(gmuCardBackground)
                    .cornerRadius(16)
                    .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)
                }

                //.padding(12)
              //  .background(gmuSubCardBackground)
                //.cornerRadius(14)
            }

            // Date & Time – graphical date plus vertical grid of times
            VStack(alignment: .leading, spacing: 8) {
                Text("Date & Time")
                    .font(.caption)
                    .foregroundColor(gmuTextSecondary)

                HStack(spacing: 10) {
                    Image(systemName: "calendar")
                        .foregroundColor(gmuBlue)

                    DatePicker("", selection: $editDate, displayedComponents: [.date])
                        .datePickerStyle(.compact)
                        .labelsHidden()
                        .tint(gmuBlue)
                        .environment(\.colorScheme, .dark)
                        .onChange(of: editDate) { newDate in
                            updateEditTimeOptions(for: newDate)
                        }

                    Spacer()

                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundColor(gmuTextSecondary)
                }
                .padding(12)
                .background(gmuSubCardBackground)
                .cornerRadius(14)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(gmuStrokeSubtle, lineWidth: 1)
                )

                // ✅ SAFE Time selector (replaces the Menu block)
                // Time Window
                if editTimeOptions.isEmpty {
                    Text("No time windows available")
                        .foregroundColor(.secondary)
                } else {
                    Menu {
                        ForEach(editTimeOptions.indices, id: \.self) { idx in
                            let time = editTimeOptions[idx]
                            Button {
                                editSelectedTime = time
                            } label: {
                                Text(displayEditTime(time))
                            }
                        }
                    } label: {
                        HStack {
                               Image(systemName: "clock")
                                   .foregroundColor(gmuBlue)

                               Text(displayEditTime(editSelectedTime))
                                   .foregroundColor(gmuTextPrimary)

                               Spacer()

                               Image(systemName: "chevron.down")
                                   .font(.caption)
                                   .foregroundColor(gmuTextSecondary)
                           }
                           .padding(12)
                           .background(gmuSubCardBackground)
                           .cornerRadius(14)
                           .overlay(
                               RoundedRectangle(cornerRadius: 14)
                                   .stroke(gmuStrokeSubtle, lineWidth: 1)
                           )                    }
                    .onAppear { ensureValidEditSelectedTime() }
                    .onChange(of: editTimeOptions) { _ in ensureValidEditSelectedTime() }
                }



            }

            // Notes editor intentionally hidden in edit mode (read-only only)
        }
    }

    
    // MARK: - Init helpers
    
    private func initializeFromDetailsIfNeeded() {
        updateEditTimeOptions(for: editDate)
        parseDetailsIntoFields()
        loadVehiclesForEdit()
        geocodeDestinationForMap()
    }
    
    private func applyEditSuggestion(_ suggestion: LocationSearchService.Suggestion) {
        let combined = suggestion.subtitle.isEmpty
            ? suggestion.title
            : "\(suggestion.title), \(suggestion.subtitle)"

        editServiceLocation = combined
        editLocationSearch.clear()
        isEditLocationFieldFocused = false
        locationValidationMessage = nil

        // Optional: update map/normalize address after selecting
        destinationCoordinate = nil
        geocodeDestinationForMap()
    }

    
    
    private func displayEditTime(_ date: Date) -> String {
        let df = DateFormatter()
        df.dateFormat = "h a" // "5 PM"
        let start = df.string(from: date)

        // If your "time windows" are 1 hour blocks, add 1 hour:
        let endDate = Calendar.current.date(byAdding: .hour, value: 1, to: date) ?? date
        let end = df.string(from: endDate)

        // "5PM-6PM" (no spaces)
        return start.replacingOccurrences(of: " ", with: "") + "-" + end.replacingOccurrences(of: " ", with: "")
    }

    private func ensureValidEditSelectedTime() {
        guard !editTimeOptions.isEmpty else { return }
        if !editTimeOptions.contains(editSelectedTime) {
            editSelectedTime = editTimeOptions[0]
        }
    }

    
    private func parseDetailsIntoFields() {
        guard !details.isEmpty else { return }
        
        let lines = details.split(separator: "\n", omittingEmptySubsequences: false)
        
        var parsedLocation: String?
        var parsedWhenString: String?
        var parsedVehicleName: String?
        var notesLines: [String] = []
        var inNotesSection = false
        
        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if inNotesSection {
                notesLines.append(String(rawLine))
                continue
            }
            
            if line.hasPrefix("Vehicle:") {
                parsedVehicleName = line
                    .replacingOccurrences(of: "Vehicle:", with: "")
                    .trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("Location:") {
                parsedLocation = line
                    .replacingOccurrences(of: "Location:", with: "")
                    .trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("When:") {
                parsedWhenString = line
                    .replacingOccurrences(of: "When:", with: "")
                    .trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("Notes:") {
                inNotesSection = true
            }
        }
        
        if let loc = parsedLocation, !loc.isEmpty {
            editServiceLocation = loc
        }
        
        if let whenStr = parsedWhenString, !whenStr.isEmpty {
            let df = DateFormatter()
            df.dateStyle = .medium
            df.timeStyle = .short
            if let parsedDate = df.date(from: whenStr) {
                editDate = parsedDate
                updateEditTimeOptions(for: parsedDate)
                if let closest = closestTimeOption(to: parsedDate) {
                    editSelectedTime = closest
                }
            }
        }
        
        let notesJoined = notesLines
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        editNotes = notesJoined
        
        parsedVehicleNameFromDetails = parsedVehicleName
    }
    
    private func resetEditFieldsFromCurrentData() {
        // ✅ DO NOT blank editServiceLocation — we want to keep the existing address visible
        editNotes = ""

        editDate = RefillDetailView.parseTimestamp(refill.timestamp)
        updateEditTimeOptions(for: editDate)

        if let first = editTimeOptions.first {
            editSelectedTime = first
        }

        // reset vehicle parse, then re-parse from current details text
        parsedVehicleNameFromDetails = nil

        // ✅ This should populate editServiceLocation + notes + parsedVehicleNameFromDetails
        parseDetailsIntoFields()

        // ✅ Fallback: if parsing didn’t find a location, keep whatever is already in `details`
        if editServiceLocation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            editServiceLocation = details.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // ✅ Clear “red errors” when entering edit mode
        locationValidationMessage = nil
        vehiclesLoadError = nil
        saveError = nil
        cancelError = nil
    }


    
    // MARK: - Time helpers
    
    private func updateEditTimeOptions(for date: Date) {
        let calendar = Calendar.current
        let weekday = calendar.component(.weekday, from: date)
        // Weekends: 7am–12am, Weekdays: 5pm–12am
        let startHour = (weekday == 1 || weekday == 7) ? 7 : 17
        let endHour = 24
        
        editTimeOptions = (startHour..<endHour).compactMap {
            calendar.date(bySettingHour: $0, minute: 0, second: 0, of: date)
        }
        
        if editSelectedTime < editTimeOptions.first ?? date || editSelectedTime > editTimeOptions.last ?? date {
            if let first = editTimeOptions.first {
                editSelectedTime = first
            }
        }
    }
    
    private func editTimeLabel(for date: Date) -> String {
        let calendar = Calendar.current
        guard let endDate = calendar.date(byAdding: .hour, value: 1, to: date) else {
            return ""
        }

        let formatter = DateFormatter()
        formatter.dateFormat = "h a"

        let start = formatter.string(from: date)
            .replacingOccurrences(of: " ", with: "")
        let end = formatter.string(from: endDate)
            .replacingOccurrences(of: " ", with: "")

        return "\(start)-\(end)"
    }

    
    private func closestTimeOption(to date: Date) -> Date? {
        guard !editTimeOptions.isEmpty else { return nil }
        return editTimeOptions.min(by: { abs($0.timeIntervalSince(date)) < abs($1.timeIntervalSince(date)) })
    }
    
    // MARK: - Vehicles
    
    private func loadVehiclesForEdit() {
        let email = checkout.draft.contact.email ?? ""
        guard !email.isEmpty else {
            vehiclesLoadError = "No email on file for this account."
            return
        }
        guard let url = URL(string: vehiclesURL) else {
            vehiclesLoadError = "Bad vehicles URL."
            return
        }

        isLoadingVehiclesForEdit = true
        vehiclesLoadError = nil

        Task {
            do {
                var comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
                comps?.queryItems = [URLQueryItem(name: "email", value: email)]

                guard let finalURL = comps?.url else {
                    await MainActor.run {
                        self.isLoadingVehiclesForEdit = false
                        self.vehiclesLoadError = "Bad vehicles URL."
                    }
                    return
                }

                let (data, resp) = try await URLSession.shared.data(from: finalURL)

                // ✅ Check HTTP status and show response body (super helpful)
                if let http = resp as? HTTPURLResponse, http.statusCode >= 400 {
                    let raw = String(data: data, encoding: .utf8) ?? ""
                    await MainActor.run {
                        self.isLoadingVehiclesForEdit = false
                        self.vehiclesLoadError = "Vehicles fetch failed (\(http.statusCode)). \(raw)"
                    }
                    return
                }

                // ✅ Try BOTH formats: envelope { vehicles: [...] } OR plain [...]
                if let env = try? JSONDecoder().decode(HubspotVehiclesEnvelope.self, from: data),
                   let list = env.vehicles {
                    let mapped = mapHubspotVehiclesForEdit(list)
                    await MainActor.run {
                        self.vehiclesForEdit = mapped
                        self.isLoadingVehiclesForEdit = false
                        self.preselectVehicleIfPossible()
                    }
                    return
                }

                if let list = try? JSONDecoder().decode([HubspotVehicle].self, from: data) {
                    let mapped = mapHubspotVehiclesForEdit(list)
                    await MainActor.run {
                        self.vehiclesForEdit = mapped
                        self.isLoadingVehiclesForEdit = false
                        self.preselectVehicleIfPossible()
                    }
                    return
                }

                // ✅ Show raw response so you know what's coming back
                let raw = String(data: data, encoding: .utf8) ?? "<non-utf8 response>"
                await MainActor.run {
                    self.isLoadingVehiclesForEdit = false
                    self.vehiclesLoadError = "Unexpected response format.\n\(raw)"
                }
            } catch {
                await MainActor.run {
                    self.isLoadingVehiclesForEdit = false
                    self.vehiclesLoadError = error.localizedDescription
                }
            }
        }
    }

    private func mapHubspotVehiclesForEdit(_ list: [HubspotVehicle]) -> [Vehicle] {
        list.compactMap { hv in
            let name = (hv.name?.isEmpty == false)
                ? hv.name!
                : (hv.make ?? "Vehicle")
            
            return Vehicle(
                name: name,
                make: hv.make ?? "",
                model: hv.model ?? "",
                year: hv.year ?? "",
                plate: hv.plate ?? "—",
                color: hv.color ?? "—",
                gasType: hv.gasType ?? "Regular"
            )
        }
    }
    
    private func preselectVehicleIfPossible() {
        guard let parsedName = parsedVehicleNameFromDetails,
              !parsedName.isEmpty,
              !vehiclesForEdit.isEmpty else { return }
        
        if let match = vehiclesForEdit.first(where: { $0.name == parsedName }) {
            selectedVehicleForEdit = match
        }
    }
    
    // MARK: - Map / geocoding
    
    private func geocodeDestinationForMap() {
        // If the field is empty, fall back to whatever is in the task body.
        let trimmedField = editServiceLocation.trimmingCharacters(in: .whitespacesAndNewlines)
        let source = !trimmedField.isEmpty
            ? trimmedField
            : details.trimmingCharacters(in: .whitespacesAndNewlines)
        
        guard !source.isEmpty else { return }
        guard destinationCoordinate == nil else { return }
        
        isGeocodingDestination = true
        geocodeError = nil
        
        Task {
            do {
                let (normalized, coord) = try await validateAndNormalizeAddress(source)
                await MainActor.run {
                    self.isGeocodingDestination = false
                    self.editServiceLocation = normalized
                    self.destinationCoordinate = coord ?? self.destinationCoordinate
                    self.geocodeError = nil
                }
            } catch {
                await MainActor.run {
                    self.isGeocodingDestination = false
                    self.geocodeError = "Could not locate service address: \(error.localizedDescription)"
                }
            }
        }
    }
    
    private func validateAndNormalizeAddress(_ raw: String) async throws -> (String, CLLocationCoordinate2D?) {
        try await withCheckedThrowingContinuation { continuation in
            let geocoder = CLGeocoder()
            geocoder.geocodeAddressString(raw) { placemarks, error in
                if let error = error {
                    continuation.resume(throwing: error)
                    return
                }
                
                guard let first = placemarks?.first else {
                    let err = NSError(
                        domain: "GMUAddress",
                        code: 1,
                        userInfo: [NSLocalizedDescriptionKey: "We couldn’t find this address. Try including city and state."]
                    )
                    continuation.resume(throwing: err)
                    return
                }
                
                let line1 = [first.subThoroughfare, first.thoroughfare]
                    .compactMap { $0 }
                    .joined(separator: " ")
                
                let line2 = [first.locality, first.administrativeArea, first.postalCode]
                    .compactMap { $0 }
                    .joined(separator: ", ")
                
                let formatted = [line1, line2]
                    .filter { !$0.isEmpty }
                    .joined(separator: ", ")
                
                continuation.resume(
                    returning: (
                        formatted.isEmpty ? raw : formatted,
                        first.location?.coordinate
                    )
                )
            }
        }
    }
    
    // MARK: - Build body payload
    
    private func buildUpdatedDetailsBody() -> String {
        var lines: [String] = []
        
        if let v = selectedVehicleForEdit {
            lines.append("Vehicle: \(v.name)")
            if !v.plate.isEmpty { lines.append("Plate: \(v.plate)") }
            if !v.color.isEmpty { lines.append("Color: \(v.color)") }
        }
        
        let trimmedLocation = editServiceLocation.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedLocation.isEmpty {
            lines.append("Location: \(trimmedLocation)")
        }
        
        lines.append("When: \(formattedEditWhen)")
        
        let trimmedNotes = editNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedNotes.isEmpty {
            lines.append("")
            lines.append("Notes:")
            lines.append(trimmedNotes)
        }
        
        // This string COMPLETELY replaces the old task body in HubSpot
        return lines.joined(separator: "\n")
    }
    
    // MARK: - Cancel
    
    private func cancelRefill() async {
        guard let url = URL(string: refillUpdateURL) else {
            await MainActor.run {
                cancelError = "Bad update URL."
            }
            return
        }
        
        await MainActor.run {
            isCancelling = true
            cancelError = nil
            saveError = nil
        }
        
        struct CancelPayload: Encodable {
            let taskId: String
            let subject: String
            let cancel: Bool
        }
        
        let finalSubject = "(2) " + (subject.isEmpty ? "Refill" : subject)
        
        let payload = CancelPayload(
            taskId: refill.id,
            subject: finalSubject,
            cancel: true
        )
        
        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(payload)
            
            let (_, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse,
               !(200...299).contains(http.statusCode) {
                throw NSError(
                    domain: "BFF",
                    code: http.statusCode,
                    userInfo: [NSLocalizedDescriptionKey: "Server returned \(http.statusCode)"]
                )
            }
            
            await MainActor.run {
                isCancelling = false
                isEditing = false

                // ✅ 1) tell the refills list to refresh
                NotificationCenter.default.post(name: .refillDidUpdate, object: nil)

                // ✅ 2) close this detail screen so user sees the refreshed list
                dismiss()
            }

        } catch {
            await MainActor.run {
                isCancelling = false
                cancelError = error.localizedDescription
            }
        }
    }
    
    // MARK: - Save changes (with address validation first)
    
    private func saveChanges() async {
        guard let url = URL(string: refillUpdateURL) else {
            await MainActor.run {
                saveError = "Bad update URL."
            }
            return
        }
        
        await MainActor.run {
            isSaving = true
            saveError = nil
            locationValidationMessage = nil
        }
        
        // 1) Validate address via Apple Maps
        let trimmedLocation = editServiceLocation.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedLocation.isEmpty {
            await MainActor.run {
                isSaving = false
                locationValidationMessage = "Please enter a full street address."
                saveError = nil
            }
            return
        }
        
        do {
            let (normalizedAddress, coord) = try await validateAndNormalizeAddress(trimmedLocation)
            await MainActor.run {
                self.editServiceLocation = normalizedAddress
                self.destinationCoordinate = coord ?? self.destinationCoordinate
                self.locationValidationMessage = nil
            }
        } catch {
            await MainActor.run {
                isSaving = false
                locationValidationMessage = "We couldn’t verify this address: \(error.localizedDescription)"
                saveError = nil
            }
            return
        }
        
        // 2) Build new body (replaces old task notes entirely)
        let newBody = buildUpdatedDetailsBody()
        
        struct Payload: Encodable {
            let taskId: String
            let subject: String
            let body: String
        }
        
        let payload = Payload(
            taskId: refill.id,
            subject: subject,
            body: newBody
        )
        
        // 3) Send to BFF
        do {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(payload)
            
            let (_, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse,
               !(200...299).contains(http.statusCode) {
                throw NSError(
                    domain: "BFF",
                    code: http.statusCode,
                    userInfo: [NSLocalizedDescriptionKey: "Server returned \(http.statusCode)"]
                )
            }
            
            await MainActor.run {
                self.details = newBody
                self.isSaving = false
                self.isEditing = false
            }
        } catch {
            await MainActor.run {
                self.saveError = error.localizedDescription
                self.isSaving = false
            }
        }
    }
    
    // MARK: - Timestamp helper
    
    private static func parseTimestamp(_ ts: String?) -> Date {
        guard let ts = ts, !ts.isEmpty else { return Date() }
        let iso = ISO8601DateFormatter()
        return iso.date(from: ts) ?? Date()
    }
}




//////////////////////////////////////////////////////
// 3) VEHICLES (backup version)
//////////////////////////////////////////////////////
// MARK: - Vehicles models

struct Vehicle: Identifiable, Codable {
    let id: UUID
    var name: String
    var make: String
    var model: String
    var year: String
    var plate: String          // last 3 digits of plate
    var color: String
    var gasType: String        // Regular / Mid / Premium

    init(
        id: UUID = UUID(),
        name: String,
        make: String = "",
        model: String = "",
        year: String = "",
        plate: String,
        color: String,
        gasType: String = "Regular"
    ) {
        self.id = id
        self.name = name
        self.make = make
        self.model = model
        self.year = year
        self.plate = plate
        self.color = color
        self.gasType = gasType
    }
}

// HubSpot read models
private struct HubspotVehiclesEnvelope: Codable {
    let vehicles: [HubspotVehicle]?
}

private struct HubspotVehicle: Codable, Identifiable {
    let id: String?
    let make: String?
    let model: String?
    let year: String?
    let color: String?
    let plate: String?
    let name: String?
    let gasType: String?    // NEW – may be missing in older data
}

// Sync request – now includes gasType as well
private struct VehiclesSyncRequest: Codable {
    let email: String
    let vehicles: [VehiclesSyncVehicle]
}

private struct VehiclesSyncVehicle: Codable {
    let name: String
    let make: String
    let model: String
    let year: String
    let plate: String          // last 3 digits value from the UI
    let color: String
    let gasType: String        // Regular / Mid / Premium
}


struct VehiclesPanel: View {
    @EnvironmentObject var checkout: GMUCheckoutStore
    private let maxVehiclesAllowed = 3
    private var isAtVehicleLimit: Bool {
        vehicles.count >= maxVehiclesAllowed
    }

    private let gmuBlue = Color(red: 56/255, green: 182/255, blue: 255/255)

    // Always editing by default
    @State private var isEditing = true
    @State private var vehicles: [Vehicle] = []

    @State private var vehicleToEdit: Vehicle? = nil

    @State private var isLoading = false
    @State private var isSaving = false
    @State private var errorMessage: String? = nil
    @State private var saveMessage: String? = nil

    // 👇 change these if your Render URL is different
    private let vehiclesGetURL = "https://hubspot-bff.onrender.com/vehicles"
    private let vehiclesSyncURL = "https://hubspot-bff.onrender.com/vehicles/sync"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Your Vehicles")
                        .font(.title3.bold())
                        .foregroundColor(gmuBlue)

                    // (Removed Edit / Done editing button – always editing now)
                }
                Spacer()
            }

            Text("Add, update, or remove vehicles tied to your account.")
                .font(.callout)
                .foregroundColor(gmuTextSecondary)

            if isLoading {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Loading vehicles from HubSpot…")
                        .font(.caption)
                        .foregroundColor(gmuTextSecondary)
                }
            } else if let errorMessage {
                Text("Error: \(errorMessage)")
                    .font(.caption)
                    .foregroundColor(.red)
            } else if let saveMessage, !isSaving {
                Text(saveMessage)
                    .font(.caption)
                    .foregroundColor(.green)
            }

            VStack(spacing: 10) {
                ForEach(vehicles) { vehicle in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 12) {
                            // Small vehicle icon
                            Image(systemName: "car.fill")
                                .font(.system(size: 18))
                                .foregroundColor(gmuBlue)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(vehicle.name)
                                    .font(.subheadline.bold())
                                    .foregroundColor(gmuTextSecondary)   // 👈 make name grey

                                Text("Plate: \(vehicle.plate) • Color: \(vehicle.color)")
                                    .font(.caption)
                                    .foregroundColor(gmuTextSecondary)
                            }

                            Spacer()

                            if !isEditing {
                                Image(systemName: "chevron.right")
                                    .foregroundColor(.gray.opacity(0.5))
                            }
                        }

                        if isEditing {
                            HStack(spacing: 10) {
                                Button {
                                    // Edit existing vehicle
                                    vehicleToEdit = vehicle
                                } label: {
                                    Text("Update")
                                        .font(.caption.bold())
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(gmuBlue.opacity(0.15))
                                        .foregroundColor(gmuBlue)
                                        .cornerRadius(8)
                                }
                                Button {
                                    // Remove vehicle
                                    withAnimation {
                                        vehicles.removeAll { $0.id == vehicle.id }
                                    }
                                } label: {
                                    Text("Remove")
                                        .font(.caption.bold())
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Color.red.opacity(0.08))
                                        .foregroundColor(.red)
                                        .cornerRadius(8)
                                }
                                Spacer()
                            }
                        }
                    }
                    .padding(.vertical, 6)

                    if vehicle.id != vehicles.last?.id {
                        Divider().padding(.leading, 0)
                    }
                }
            }
            .padding()
            .background(gmuCardBackground)
            .cornerRadius(16)
            .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)

    

            // ADD VEHICLE – now opens the intake form immediately
            if isEditing {
                Button {
                    guard !isAtVehicleLimit else { return }

                    vehicleToEdit = Vehicle(
                        name: "",
                        make: "",
                        model: "",
                        year: "",
                        plate: "",
                        color: "",
                        gasType: "Regular"
                    )
                } label: {
                    Label(
                        isAtVehicleLimit ? "Max Vehciles Reached (3)" : "Add Vehicle",
                        systemImage: isAtVehicleLimit ? "lock.fill" : "plus.circle.fill"
                    )
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(isAtVehicleLimit ? Color.gray.opacity(0.35) : gmuBlue)
                    .foregroundColor(.white)
                    .cornerRadius(14)
                }
                .disabled(isAtVehicleLimit)

                
                if isAtVehicleLimit {
                    Text("You can add up to 3 vehicles on your account.")
                        .font(.caption)
                        .foregroundColor(gmuTextSecondary)
                        .padding(.top, 4)
                }

            }

            // SAVE button – always available while editing
            if isEditing {
                Button {
                    Task { await saveVehiclesToHubspot() }
                } label: {
                    HStack {
                        if isSaving { ProgressView() }
                        Text(isSaving ? "Saving…" : "Save")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(gmuBlue.opacity(0.15))
                    .foregroundColor(gmuBlue)
                    .cornerRadius(14)
                }
                .padding(.top, 4)
                .disabled(isSaving)
            }
        }
        .frame(maxHeight: .infinity, alignment: .top)  // ⬅️ fill the tab vertically
        .background(gmuCharcoalBackground)   // ✅ this view’s own background
        .sheet(item: $vehicleToEdit) { vehicle in
            VehicleEditView(
                vehicle: vehicle,
                onConfirm: { updated in
                    // If this vehicle already exists, update it; otherwise append.
                    if let idx = vehicles.firstIndex(where: { $0.id == updated.id }) {
                        vehicles[idx] = updated
                    } else {
                        vehicles.append(updated)
                    }
                    vehicleToEdit = nil
                }
            )
        }
        .onAppear {
            if vehicles.isEmpty {
                loadVehiclesFromHubspot()
            }
        }
    }

    // MARK: Load from BFF
    private func loadVehiclesFromHubspot() {
        let email = checkout.draft.contact.email ?? ""
        guard !email.isEmpty else {
            self.errorMessage = "No email on file for this account."
            return
        }
        guard var comps = URLComponents(string: vehiclesGetURL) else {
            self.errorMessage = "Bad vehicles endpoint."
            return
        }
        comps.queryItems = [URLQueryItem(name: "email", value: email)]
        guard let url = comps.url else {
            self.errorMessage = "Bad vehicles URL."
            return
        }

        isLoading = true
        errorMessage = nil
        saveMessage = nil

        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let env = try? JSONDecoder().decode(HubspotVehiclesEnvelope.self, from: data),
                   let list = env.vehicles {
                    await MainActor.run {
                        self.vehicles = mapHubspotVehicles(list)
                        self.isLoading = false
                    }
                    return
                }
                if let list = try? JSONDecoder().decode([HubspotVehicle].self, from: data) {
                    await MainActor.run {
                        self.vehicles = mapHubspotVehicles(list)
                        self.isLoading = false
                    }
                    return
                }
                let raw = String(data: data, encoding: .utf8) ?? "<non-utf8 response>"
                await MainActor.run {
                    self.errorMessage = "Unexpected response format.\n\(raw)"
                    self.isLoading = false
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.isLoading = false
                }
            }
        }
    }

    // MARK: Save (sync) to BFF
    private func saveVehiclesToHubspot() async {
        let email = checkout.draft.contact.email ?? ""
        guard !email.isEmpty else {
            self.errorMessage = "No email on file for this account."
            return
        }
        guard let url = URL(string: vehiclesSyncURL) else {
            self.errorMessage = "Bad sync endpoint."
            return
        }

        isSaving = true
        errorMessage = nil
        saveMessage = nil

        // Build request payload
        let payload = VehiclesSyncRequest(
            email: email,
            vehicles: vehicles.map { v in
                VehiclesSyncVehicle(
                    name: v.name,
                    make: v.make,
                    model: v.model,
                    year: v.year,
                    plate: v.plate,   // last 3 digits from the form
                    color: v.color,
                    gasType: v.gasType
                )
            }
        )

        do {
            var req = URLRequest(url: url)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONEncoder().encode(payload)

            let (data, resp) = try await URLSession.shared.data(for: req)
            if let http = resp as? HTTPURLResponse, http.statusCode >= 400 {
                let raw = String(data: data, encoding: .utf8) ?? ""
                throw NSError(domain: "VehiclesSync", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: raw])
            }

            // success — show a brief green "Saved" message and refresh list
            await MainActor.run {
                self.saveMessage = "Saved"
            }
            // Clear the message after 2 seconds
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                self.saveMessage = nil
            }

            loadVehiclesFromHubspot()
        } catch {
            await MainActor.run {
                self.errorMessage = "Save failed: \(error.localizedDescription)"
            }
        }

        await MainActor.run { self.isSaving = false }
    }

    // MARK: - Map HubSpot -> local vehicles
    private func mapHubspotVehicles(_ list: [HubspotVehicle]) -> [Vehicle] {
        list.map { hv in
            // Prefer explicit name if present; otherwise build from year/make/model
            let builtTitle = [hv.year, hv.make, hv.model]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: " ")

            let name = (hv.name?.isEmpty == false)
                ? hv.name!
                : (builtTitle.isEmpty ? "Vehicle" : builtTitle)

            return Vehicle(
                name: name,
                make: hv.make ?? "",
                model: hv.model ?? "",
                year: hv.year ?? "",
                plate: hv.plate ?? "—",
                color: hv.color ?? "—",
                gasType: hv.gasType ?? "Regular"
            )
        }
    }
}


struct VehicleEditView: View {
    @Environment(\.dismiss) private var dismiss
    @State var vehicle: Vehicle
    var onConfirm: (Vehicle) -> Void

    // Simple validation: all fields must be non-empty
    private var isFormValid: Bool {
        !vehicle.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !vehicle.make.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !vehicle.model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !vehicle.year.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !vehicle.color.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !vehicle.plate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !vehicle.gasType.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Auto-set the vehicle.name from make + last 3 plate digits
    private func updateVehicleNameFromInputs() {
        let make = vehicle.make.trimmingCharacters(in: .whitespacesAndNewlines)
        let plateRaw = vehicle.plate.trimmingCharacters(in: .whitespacesAndNewlines)
        let last3 = String(plateRaw.suffix(3))

        if make.isEmpty && last3.isEmpty {
            vehicle.name = ""
        } else if !make.isEmpty && !last3.isEmpty {
            vehicle.name = "\(make) \(last3)"
        } else if !make.isEmpty {
            vehicle.name = make
        } else {
            vehicle.name = last3
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                // ✅ dark background behind the form
                gmuCharcoalBackground.ignoresSafeArea()

                Form {
                    Section("Vehicle Info") {

                        TextField("Make", text: $vehicle.make)
                            .onChange(of: vehicle.make) { _ in
                                updateVehicleNameFromInputs()
                            }

                        TextField("Model", text: $vehicle.model)

                        TextField("Year", text: $vehicle.year)
                            .keyboardType(.numberPad)

                        TextField("Color", text: $vehicle.color)

                        TextField("License Plate #", text: $vehicle.plate)
                            .onChange(of: vehicle.plate) { _ in
                                updateVehicleNameFromInputs()
                            }

                        // ✅ MOVED: Vehicle Name is now at the bottom of the fields (but above Fuel Type)
                        // ✅ Greyed out + read-only
                        TextField("", text: $vehicle.name)
                            .disabled(true)
                            .foregroundColor(gmuTextSecondary)
                            .opacity(0.9)
                    }
                    .listRowBackground(gmuCardBackground)

                    Section("Fuel Type") {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Choose your fuel type")
                                .font(.caption)
                                .foregroundColor(gmuTextSecondary)

                            HStack(spacing: 8) {
                                // Regular – selectable
                                Button {
                                    vehicle.gasType = "Regular"
                                } label: {
                                    Text("Regular")
                                        .font(.subheadline.bold())
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(
                                            vehicle.gasType == "Regular"
                                            ? gmuBlue.opacity(0.20)
                                            : Color.gray.opacity(0.15)
                                        )
                                        .foregroundColor(gmuTextPrimary)
                                        .cornerRadius(10)
                                }

                                // Mid – greyed, Coming soon
                                VStack(spacing: 2) {
                                    Text("Mid").font(.subheadline.bold())
                                    Text("Coming soon").font(.caption2)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.gray.opacity(0.08))
                                .foregroundColor(gmuTextSecondary)
                                .cornerRadius(10)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                                )
                                .allowsHitTesting(false)

                                // Premium – greyed, Coming soon
                                VStack(spacing: 2) {
                                    Text("Premium").font(.subheadline.bold())
                                    Text("Coming soon").font(.caption2)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(Color.gray.opacity(0.08))
                                .foregroundColor(gmuTextSecondary)
                                .cornerRadius(10)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10)
                                        .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                                )
                                .allowsHitTesting(false)
                            }
                        }
                    }
                    .listRowBackground(gmuCardBackground)
                }
                // ✅ removes the default bright Form background
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Update Vehicle")
            .navigationBarTitleDisplayMode(.inline)
            // ✅ force dark appearance like your other pages
            .environment(\.colorScheme, .dark)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(gmuBlue)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Confirm") {
                        onConfirm(vehicle)
                        dismiss()
                    }
                    .disabled(!isFormValid)
                    .foregroundColor(gmuBlue)
                }
            }
        }
    }
}



//////////////////////////////////////////////////////
// 4) ACCOUNT & PAYMENT (backup version)
//////////////////////////////////////////////////////

// ////////////////////////////////////////////////////
// 4) ACCOUNT & PAYMENT – GENERAL INFO (DARK THEME)
// ////////////////////////////////////////////////////

struct GeneralInfoView: View {
    @EnvironmentObject var checkout: GMUCheckoutStore
    @Environment(\.dismiss) private var dismiss

    private let gmuBlue = Color(red: 56/255, green: 182/255, blue: 255/255)

    @State private var firstName: String = ""
    @State private var lastName: String = ""
    @State private var email: String = ""
    @State private var phone: String = ""
    @State private var jobTitle: String = ""

    @State private var isLoading: Bool = false
    @State private var saveMessage: String? = nil
    @State private var saveError: String? = nil

    @State private var didPrimeFromCheckout: Bool = false

    @State private var showDeleteConfirm: Bool = false
    @State private var showCancelConfirm: Bool = false

    // Subscriber = jobTitle == "1"
    private var isSubscriber: Bool {
        jobTitle == "1"
    }

    // Gold for non-subscriber badge
    private var goldColor: Color {
        Color(red: 212/255, green: 175/255, blue: 55/255)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("General")
                .font(.title3.bold())
                .foregroundColor(gmuBlue)

            Text("View and update your contact details.")
                .font(.callout)
                .foregroundColor(gmuTextSecondary)

            // MAIN CARD
            VStack(spacing: 12) {
                // First name
                VStack(alignment: .leading, spacing: 4) {
                    Text("First Name")
                        .font(.caption)
                        .foregroundColor(gmuTextSecondary)
                    TextField("First Name", text: $firstName)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .padding(10)
                        .background(gmuSubCardBackground)      // 🔥 dark field bg
                        .cornerRadius(10)
                        .foregroundColor(gmuTextPrimary) // FIX text color
                           .tint(gmuBlue)
                }

                // Last name
                VStack(alignment: .leading, spacing: 4) {
                    Text("Last Name")
                        .font(.caption)
                        .foregroundColor(gmuTextSecondary)
                    TextField("Last Name", text: $lastName)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .padding(10)
                        .background(gmuSubCardBackground)
                        .cornerRadius(10)
                        .foregroundColor(gmuTextPrimary) // FIX text color
                           .tint(gmuBlue)
                }

                // Email
                VStack(alignment: .leading, spacing: 4) {
                    
                    Text("Email")
                        .font(.caption)
                        .foregroundColor(gmuTextSecondary)
                    TextField("Email", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(10)
                        .background(gmuSubCardBackground)
                        .cornerRadius(10)
                        .foregroundColor(gmuTextPrimary) // FIX text color
                           .tint(gmuBlue)
                }

                // Phone
                VStack(alignment: .leading, spacing: 4) {
                    Text("Phone")
                        .font(.caption)
                        .foregroundColor(gmuTextSecondary)
                    TextField("Phone", text: $phone)
                        .keyboardType(.phonePad)
                        .padding(10)
                        .background(gmuSubCardBackground)
                        .cornerRadius(10)
                        .foregroundColor(gmuTextPrimary) // FIX text color
                           .tint(gmuBlue)
                }

                // ✅ Subscriber status (read-only)
                VStack(alignment: .leading, spacing: 4) {
                    Text(" ")
                        .font(.caption)
                        .foregroundColor(gmuTextSecondary)

                    Text(isSubscriber ? "Subscriber" : "Non-subscriber")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(isSubscriber ? .green : goldColor)
                        .padding(.vertical, 6)
                        .padding(.horizontal, 10)
                        .background(
                            (isSubscriber ? Color.green.opacity(0.08) : goldColor.opacity(0.08))
                                .cornerRadius(10)
                        )
                }
            }
            .padding()
            .background(gmuCardBackground)          // 🔥 dark card
            .cornerRadius(16)
            .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)

            // Saving state
            if isLoading {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Saving…")
                        .font(.caption)
                        .foregroundColor(gmuTextSecondary)
                }
            } else if let saveMessage = saveMessage {
                Text(saveMessage)
                    .font(.caption)
                    .foregroundColor(.green)
            } else if let saveError = saveError {
                Text(saveError)
                    .font(.caption)
                    .foregroundColor(.red)
            }

            Spacer()

            // ✅ Smaller Delete / Cancel buttons
            VStack(spacing: 8) {
                Button {
                    showDeleteConfirm = true
                } label: {
                    Text("Delete Account")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(Color.red.opacity(0.08))
                        .foregroundColor(.red)
                        .cornerRadius(12)
                }

                Button {
                    showCancelConfirm = true
                } label: {
                    Text("Cancel Subscription")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(isSubscriber ? gmuBlue.opacity(0.12) : Color.gray.opacity(0.1))
                        .foregroundColor(isSubscriber ? gmuBlue : Color.gray.opacity(0.8))
                        .cornerRadius(12)
                }
                .disabled(!isSubscriber)  // 🔒 only clickable if Subscriber
            }

        }
        .padding()
        .background(gmuCharcoalBackground.ignoresSafeArea())   // 🔥 full-screen dark bg
        .navigationTitle("General")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(isLoading ? "Saving…" : "Save") {
                    Task { await saveContact(jobTitleOverride: nil) }
                }
                .disabled(isLoading)
            }
        }
        .onAppear {
            primeFromCheckoutIfNeeded()
            fetchContactFromHubspot()
        }
        .alert("Delete Account?", isPresented: $showDeleteConfirm) {
            Button("Delete", role: .destructive) {
                Task { await saveContact(jobTitleOverride: "D") }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to delete your account? This will mark your account as deleted in our system.")
        }
        .alert("Cancel Subscription?", isPresented: $showCancelConfirm) {
            Button("Cancel Subscription", role: .destructive) {
                Task { await saveContact(jobTitleOverride: "c") }
            }
            Button("Keep Subscription", role: .cancel) {}
        } message: {
            Text("Are you sure you want to cancel your subscription? You can always resubscribe later.")
        }
    }

    // MARK: - Helpers

    private func primeFromCheckoutIfNeeded() {
        guard !didPrimeFromCheckout else { return }
        didPrimeFromCheckout = true

        let co = checkout.draft.contact
        firstName = co.firstName ?? ""
        lastName = co.lastName ?? ""
        email = co.email ?? ""
        phone = co.phone ?? ""
    }

    private func fetchContactFromHubspot() {
        let baseEmail = (checkout.draft.contact.email as String?) ?? ""
        let effectiveEmail = email.isEmpty ? baseEmail : email

        guard !effectiveEmail.isEmpty else { return }
        guard var comps = URLComponents(string: contactStatusURL) else { return }
        comps.queryItems = [URLQueryItem(name: "email", value: effectiveEmail)]
        guard let url = comps.url else { return }

        Task {
            do {
                let (data, _) = try await URLSession.shared.data(from: url)
                if let status = try? JSONDecoder().decode(ContactStatusResponse.self, from: data) {
                    await MainActor.run {
                        self.email = status.email ?? effectiveEmail
                        self.firstName = status.firstName ?? self.firstName
                        self.lastName = status.lastName ?? self.lastName
                        self.phone = status.phone ?? self.phone
                        self.jobTitle = status.jobTitle ?? self.jobTitle
                    }
                }
            } catch {
                print("GeneralInfoView fetch error:", error.localizedDescription)
            }
        }
    }

    private func saveContact(jobTitleOverride: String?) async {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedEmail.isEmpty else {
            await MainActor.run {
                self.saveError = "Email is required."
                self.saveMessage = nil
            }
            return
        }

        guard let url = URL(string: contactUpsertURL) else {
            await MainActor.run {
                self.saveError = "Bad contact endpoint."
                self.saveMessage = nil
            }
            return
        }

        struct ContactUpsertBody: Encodable {
            let email: String
            let firstName: String
            let lastName: String
            let phone: String
            let jobTitle: String
        }

        let jt = jobTitleOverride ?? jobTitle

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body = ContactUpsertBody(
            email: trimmedEmail,
            firstName: firstName,
            lastName: lastName,
            phone: phone,
            jobTitle: jt
        )

        do {
            let encoded = try JSONEncoder().encode(body)
            request.httpBody = encoded

            await MainActor.run {
                isLoading = true
                saveError = nil
                saveMessage = nil
            }

            let (_, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                await MainActor.run {
                    self.saveError = "Save failed with status \(http.statusCode)."
                    self.saveMessage = nil
                    self.isLoading = false
                }
                return
            }

            await MainActor.run {
                self.isLoading = false
                self.saveMessage = "Saved!"
                self.saveError = nil

                // Update checkout draft contact as well
                checkout.draft.contact.firstName = firstName
                checkout.draft.contact.lastName = lastName
                checkout.draft.contact.email = trimmedEmail
                checkout.draft.contact.phone = phone
            }

        } catch {
            await MainActor.run {
                self.isLoading = false
                self.saveError = error.localizedDescription
                self.saveMessage = nil
            }
        }
    }
}




struct AccountPanel: View {
    @EnvironmentObject var checkout: GMUCheckoutStore
    @AppStorage("isLoggedIn") private var isLoggedIn: Bool = false   // ✅ keeps your login flag

    private let gmuBlue = Color(red: 56/255, green: 182/255, blue: 255/255)

    @State private var isShowingPortal = false
    @State private var portalURL: URL? = nil

    // 🌙 Simple visual-only dark mode toggle (local state, just for looks)
//    @State private var isDarkModePreview: Bool = true

    var body: some View {
        ZStack {
            // Full-screen dark background so no white bars can show
            gmuCharcoalBackground
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 16) {

                // Header + Dark mode toggle
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Account & Payment")
                            .font(.title3.bold())
                            .foregroundColor(gmuBlue)

                        Text("Manage your general info, saved payment method, and subscription.")
                            .font(.callout)
                            .foregroundColor(gmuTextSecondary)
                    }

                    Spacer()

                }

                // Main card with rows
                VStack(spacing: 12) {

                    // ✅ Contact Info → General + Navigation
                    NavigationLink {
                        GeneralInfoView()
                            .environmentObject(checkout)
                    } label: {
                        AccountSettingRow(
                            title: "General",
                            subtitle: "Name, email, phone",
                            icon: "person.crop.circle"
                        )
                    }

                    // ✅ Payment methods → Stripe portal
                    Button {
                        Task {
                            await openBillingPortal()
                        }
                    } label: {
                        AccountSettingRow(
                            title: "Payment Methods",
                            subtitle: "Manage cards & billing",
                            icon: "creditcard.fill"
                        )
                    }

                    // ✅ Terms & Conditions
                    NavigationLink {
                        SafariView(url: URL(string: "https://www.gasmeuppgh.com/ts.html")!)
                    } label: {
                        AccountSettingRow(
                            title: "Terms & Conditions",
                            subtitle: "How we handle your bookings and service.",
                            icon: "doc.text"
                        )
                    }

                    // ✅ Privacy Policy
                    NavigationLink {
                        SafariView(url: URL(string: "https://www.gasmeuppgh.com/privpol.html")!)
                    } label: {
                        AccountSettingRow(
                            title: "Privacy Policy",
                            subtitle: "How we store and protect your data.",
                            icon: "lock.shield.fill"
                        )
                    }
                    
                    NavigationLink {
                        SafariView(url: URL(string: "https://www.gasmeuppgh.com/fueladem.html")!)
                    } label: {
                        AccountSettingRow(
                            title: "Fuel Safety Addendum",
                            subtitle: "How fuel is handled, delivered, stored.",
                            icon: "fuelpump.fill"
                        )
                    }

                    NavigationLink {
                        NotificationsSettingsView()
                            .environmentObject(checkout)
                    } label: {                    AccountSettingRow(
                        title: "Notifications & Location",
                        subtitle: "Refill reminders",
                        icon: "bell.badge.fill"
                    )}
                    
                    
                    

                    
                    
                    
                    
                    // ✅ Log Out button at bottom, now actually logs out
                    
                }
                .padding()
                .background(gmuCardBackground)              // dark card
                .cornerRadius(16)
                .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)
            }
            .padding(.horizontal, 0)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .sheet(isPresented: $isShowingPortal) {
            if let url = portalURL {
                SafariView(url: url)
            }
        }
        
        
        
        
        
        
    }

    // MARK: - Actions

    private func handleLogoutTapped() {
        isLoggedIn = false   // ✅ flips the app back to your login/root view
    }

    private func openBillingPortal() async {
        let email = checkout.draft.contact.email ?? ""
        guard !email.isEmpty else {
            print("Billing portal: missing email on checkout contact")
            return
        }
        guard let url = URL(string: stripePortalURL) else {
            print("Billing portal: bad endpoint URL")
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: String] = ["email": email]
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
        } catch {
            print("Billing portal: failed to encode body - \(error.localizedDescription)")
            return
        }

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, http.statusCode >= 400 {
                let raw = String(data: data, encoding: .utf8) ?? ""
                print("Billing portal HTTP error \(http.statusCode): \(raw)")
                return
            }

            if let json = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
               let urlString = json["url"] as? String,
               let portalURL = URL(string: urlString) {
                await MainActor.run {
                    self.portalURL = portalURL
                    self.isShowingPortal = true
                }
            } else {
                print("Billing portal: unexpected response format")
            }
        } catch {
            print("Billing portal error:", error.localizedDescription)
        }
    }
}





struct AccountSettingRow: View {
    let title: String
    let subtitle: String
    let icon: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundColor(gmuBlue)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.bold())
                    .foregroundColor(gmuTextPrimary)      // ⬅️ white text

                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(gmuTextSecondary)    // ⬅️ light grey
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(gmuTextSecondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .contentShape(Rectangle()) // nice large tap target, no background bars
    }
}

struct NotificationsSettingsView: View {
    @EnvironmentObject var checkout: GMUCheckoutStore

    // Stored UI preference (not OS truth) — same as your current page
    @AppStorage("gmu_notifications_enabled") private var notificationsEnabled: Bool = false

    // Push status
    @State private var authStatusText: String = "Unknown"
    @State private var lastActionMessage: String? = nil
    @State private var showOpenSettingsAlert: Bool = false

    // Location helper (keeps CLLocationManager alive + updates status)
    @StateObject private var locationHelper = LocationPermissionHelper()

    private var isAuthorizedPush: Bool {
        let v = authStatusText.lowercased()
        return v.contains("authorized") || v.contains("provisional") || v.contains("ephemeral")
    }

    private var pushStatusPill: some View {
        Text(authStatusText)
            .font(.caption.bold())
            .foregroundColor(isAuthorizedPush ? .green : gmuTextPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background((isAuthorizedPush ? Color.green.opacity(0.14) : Color.white.opacity(0.08)))
            .clipShape(Capsule())
    }

    private var locationStatusPill: some View {
        let good = locationHelper.isLocationAllowed
        return Text(locationHelper.statusText)
            .font(.caption.bold())
            .foregroundColor(good ? .green : gmuTextPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background((good ? Color.green.opacity(0.14) : Color.white.opacity(0.08)))
            .clipShape(Capsule())
    }

    var body: some View {
        ZStack {
            gmuCharcoalBackground.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {

                    // Header
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Notifications & Location")
                            .font(.title3.bold())
                            .foregroundColor(gmuBlue)

                        Text("Enable these to get refill updates and make scheduling faster.")
                            .font(.callout)
                            .foregroundColor(gmuTextSecondary)
                    }

                    // Quick note (single clean card)
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            Image(systemName: "info.circle.fill")
                                .foregroundColor(gmuBlue)

                            Text("Why we ask")
                                .font(.headline)
                                .foregroundColor(gmuTextPrimary)

                            Spacer()
                        }

                        Text("Push notifications keep you updated on your refill status and ETA. Location services help auto-fill your service address and support accurate routing. You can change both anytime in iOS Settings.")
                            .font(.footnote)
                            .foregroundColor(gmuTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding()
                    .background(gmuCardBackground)
                    .cornerRadius(16)
                    .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)

                    // Buttons card
                    VStack(alignment: .leading, spacing: 12) {

                        // Push row
                        HStack(spacing: 10) {
                            Image(systemName: "bell.badge.fill")
                                .foregroundColor(gmuBlue)

                            Text("Push Notifications")
                                .font(.headline)
                                .foregroundColor(gmuTextPrimary)

                            Spacer()
                            pushStatusPill
                        }

                        Button {
                            requestNotificationsPermission()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "checkmark.circle.fill")
                                Text("Allow Push Notifications")
                            }
                            .font(.footnote.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(gmuSubCardBackground)
                            .foregroundColor(gmuTextPrimary)
                            .cornerRadius(14)
                        }

                        Divider().opacity(0.6)

                        // Location row
                        HStack(spacing: 10) {
                            Image(systemName: "location.fill")
                                .foregroundColor(gmuBlue)

                            Text("Location Services")
                                .font(.headline)
                                .foregroundColor(gmuTextPrimary)

                            Spacer()
                            locationStatusPill
                        }

                        Button {
                            locationHelper.request()
                            lastActionMessage = "Requested location permission."
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "location.circle.fill")
                                Text("Allow Location Services")
                            }
                            .font(.footnote.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(gmuSubCardBackground)
                            .foregroundColor(gmuTextPrimary)
                            .cornerRadius(14)
                        }

                        Divider().opacity(0.6)

                        // Settings shortcut
                        Button {
                            openSystemSettings()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "gearshape.fill")
                                Text("Open iOS Settings")
                            }
                            .font(.footnote.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(gmuBlue)
                            .foregroundColor(.white)
                            .cornerRadius(14)
                        }

                        if let msg = lastActionMessage {
                            Text(msg)
                                .font(.footnote)
                                .foregroundColor(gmuTextSecondary)
                                .padding(.top, 2)
                        }
                    }
                    .padding()
                    .background(gmuCardBackground)
                    .cornerRadius(16)
                    .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)

                    Spacer(minLength: 0)
                }
                .padding()
            }
        }
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            Task { await refreshAuthStatus() }
            locationHelper.refresh()
        }
        .alert("Turn off notifications in iOS Settings", isPresented: $showOpenSettingsAlert) {
            Button("Open Settings") { openSystemSettings() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Apple doesn’t allow apps to disable push notifications directly. You can turn them off in iOS Settings > Notifications > Gas Me Up.")
        }
    }

    // MARK: - Push Permission / Status

    private func requestNotificationsPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, err in
            DispatchQueue.main.async {
                if let err = err {
                    self.lastActionMessage = "Permission error: \(err.localizedDescription)"
                } else {
                    self.notificationsEnabled = granted
                    self.lastActionMessage = granted ? "Push notifications enabled ✅" : "Push notifications not allowed."
                }
            }

            // Register with APNs (needed for real push)
            DispatchQueue.main.async {
                UIApplication.shared.registerForRemoteNotifications()
            }

            Task { await refreshAuthStatus() }
        }
    }

    private func refreshAuthStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        await MainActor.run {
            switch settings.authorizationStatus {
            case .notDetermined: authStatusText = "Not determined"
            case .denied:        authStatusText = "Denied"
            case .authorized:    authStatusText = "Authorized"
            case .provisional:   authStatusText = "Provisional"
            case .ephemeral:     authStatusText = "Ephemeral"
            @unknown default:    authStatusText = "Unknown"
            }
        }
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}


// MARK: - Location Permission Helper (self-contained for this page)

private final class LocationPermissionHelper: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var statusText: String = "Unknown"

    private let manager = CLLocationManager()

    var isLocationAllowed: Bool {
        let s = currentStatus()
        return s == .authorizedAlways || s == .authorizedWhenInUse
    }

    override init() {
        super.init()
        manager.delegate = self
        refresh()
    }

    func request() {
        manager.requestWhenInUseAuthorization()
        refresh()
    }

    func refresh() {
        let s = currentStatus()
        DispatchQueue.main.async {
            self.statusText = self.label(for: s)
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        refresh()
    }

    private func currentStatus() -> CLAuthorizationStatus {
        if #available(iOS 14.0, *) {
            return manager.authorizationStatus
        } else {
            return CLLocationManager.authorizationStatus()
        }
    }

    private func label(for status: CLAuthorizationStatus) -> String {
        switch status {
        case .notDetermined:      return "Not determined"
        case .restricted:        return "Restricted"
        case .denied:            return "Denied"
        case .authorizedAlways:  return "Always"
        case .authorizedWhenInUse: return "When in use"
        @unknown default:        return "Unknown"
        }
    }
}



struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {
        // no-op
    }
}

#Preview {
    GMUDashboardView()
        .environmentObject(GMUCheckoutStore())
        .environmentObject(AuthManager())
                .environmentObject(ThemeManager())
                .environmentObject(LocationManager())   // 👈 ADD
}
