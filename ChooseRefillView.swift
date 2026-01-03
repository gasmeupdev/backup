import SwiftUI
import FirebaseAuth

// NOTE:
// This view needs BOTH of these provided by a parent somewhere in the app:
//    .environmentObject(authManager)
//    .environmentObject(checkout)
struct ChooseRefillView: View {
    @EnvironmentObject var checkout: GMUCheckoutStore
    @EnvironmentObject var authManager: AuthManager

    @State private var isSubscriber = false
    @State private var fullName = ""
    @State private var email = ""
    @State private var phone = ""
    @State private var password = ""         // used for LOGIN only
    @State private var loginError: String?
    @State private var goToDateTime = false

    // Route into the “Sign me up” details step
    @State private var goToCreateDetails = false

    // Forgot password UI
    @State private var isSendingReset: Bool = false
    @State private var showResetAlert: Bool = false
    @State private var resetAlertTitle: String = ""
    @State private var resetAlertMessage: String = ""

    var body: some View {
        NavigationStack {
            ZStack {
                // ✅ Dark charcoal background like SubscriberHome
                gmuCharcoalBackground.ignoresSafeArea()

                VStack(spacing: 18) {
                    Spacer(minLength: 10)

                    Image("gasmeuplogo1")          // ← exact asset name
                        .resizable()
                        .scaledToFit()
                        .frame(height: 150)     // adjust if needed (64–80 works best)
                        .padding(.bottom, 4)

                    // Header (clean + GMU style)
                    VStack(spacing: 8) {
                        Text("Welcome")
                            .font(.largeTitle.bold())
                            .foregroundColor(gmuBlue)

                        Text("Log in to manage your refills.")
                            .font(.callout)
                            .foregroundColor(gmuTextSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 10)
                    }
                    .padding(.top, 24)

                    // Main login card
                    VStack(spacing: 14) {
                        subscriberFields
                    }
                    .padding(18)
                    .background(gmuCardBackground)
                    .cornerRadius(18)
                    .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)
                    .padding(.horizontal, 20)

                    Spacer()
                }
            }
            .onAppear {
                // preload from draft
                isSubscriber = true
                checkout.draft.isSubscriber = true

                email = checkout.draft.contact.email
                phone = checkout.draft.contact.phone
                let existingName = "\(checkout.draft.contact.firstName) \(checkout.draft.contact.lastName)"
                    .trimmingCharacters(in: .whitespaces)
                if !existingName.isEmpty { fullName = existingName }
            }
            .background(
                Group {
                    // Existing navigation to your next step (subscriber "home")
                    NavigationLink(
                        destination: DateAndTimeSelect().environmentObject(checkout),
                        isActive: $goToDateTime
                    ) { EmptyView() }
                    .hidden()

                    // Navigate to signup details capture page
                    NavigationLink(
                        destination: CreateAccountDetailsView(
                            prefilledEmail: email.trimmingCharacters(in: .whitespacesAndNewlines),
                            prefilledPhone: phone,
                            prefilledFullName: fullName
                        )
                        .environmentObject(checkout)
                        .environmentObject(authManager),
                        isActive: $goToCreateDetails
                    ) { EmptyView() }
                    .hidden()
                }
            )
            .alert(resetAlertTitle, isPresented: $showResetAlert) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(resetAlertMessage)
            }
        }
    }

    // MARK: - SUBSCRIBER
    private var subscriberFields: some View {
        VStack(spacing: 14) {

            // ✅ Dark input fields with light text
            VStack(spacing: 12) {
                TextField(
                    "",
                    text: $email,
                    prompt: Text("Email").foregroundColor(gmuTextSecondary)
                )
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .foregroundColor(gmuTextPrimary)
                .padding(12)
                .background(gmuSubCardBackground)
                .cornerRadius(12)

                SecureField(
                    "",
                    text: $password,
                    prompt: Text("Password").foregroundColor(gmuTextSecondary)
                )
                .foregroundColor(gmuTextPrimary)
                .padding(12)
                .background(gmuSubCardBackground)
                .cornerRadius(12)
            }

            // ✅ Forgot password link (clean + reliable)
            HStack {
                Spacer()
                Button {
                    sendPasswordReset()
                } label: {
                    HStack(spacing: 6) {
                        if isSendingReset {
                            ProgressView()
                                .scaleEffect(0.85)
                        }
                        Text(isSendingReset ? "Sending..." : "Forgot password?")
                            .font(.footnote.bold())
                    }
                }
                .foregroundColor(gmuBlue)
                .disabled(isSendingReset)
            }
            .padding(.top, 2)

            if let loginError = loginError {
                Text(loginError)
                    .foregroundColor(.red)
                    .font(.caption)
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)
            }

            // LOGIN button (unchanged behavior)
            Button {
                let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmedEmail.isEmpty, !password.isEmpty else {
                    loginError = "Enter email and password"
                    return
                }

                authManager.signIn(email: trimmedEmail, password: password) { err in
                    if let err = err as NSError? {
                        let code = err.code
                        print("🔥 sign in failed with code \(code)")
                        DispatchQueue.main.async {
                            self.loginError = mapFirebaseError(code: code, message: err.localizedDescription)
                        }
                        return
                    }
                    DispatchQueue.main.async {
                        checkout.draft.contact.email = trimmedEmail
                        checkout.draft.contact.phone = phone
                        checkout.draft.isSubscriber = true
                        loginError = nil
                        goToDateTime = true
                    }
                }
            } label: {
                Text("Log In")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(gmuBlue)
                    .foregroundColor(.white)
                    .cornerRadius(14)
            }

            // ✅ SIGNUP button (same behavior, very visible)
            Button {
                // Preload values so the next screen starts filled
                checkout.draft.contact.email = email.trimmingCharacters(in: .whitespacesAndNewlines)
                checkout.draft.contact.phone = phone
                checkout.draft.isSubscriber = true
                loginError = nil
                goToCreateDetails = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "person.badge.plus")
                    Text("Sign me up")
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding()
                .foregroundColor(gmuBlue)
                .background(Color.clear)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(gmuBlue, lineWidth: 2)
                )
                .cornerRadius(14)
            }
            .accessibilityLabel("Sign me up")
        }
    }

    // MARK: - Forgot password action
    private func sendPasswordReset() {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedEmail.isEmpty else {
            resetAlertTitle = "Enter your email"
            resetAlertMessage = "Type your email above, then tap “Forgot password?” and we’ll send a reset link."
            showResetAlert = true
            return
        }

        loginError = nil
        isSendingReset = true

        Auth.auth().sendPasswordReset(withEmail: trimmedEmail) { error in
            DispatchQueue.main.async {
                self.isSendingReset = false

                if let error = error as NSError? {
                    self.resetAlertTitle = "Couldn’t send link"
                    self.resetAlertMessage = self.mapPasswordResetError(code: error.code, message: error.localizedDescription)
                    self.showResetAlert = true
                    return
                }

                self.resetAlertTitle = "Reset link sent"
                self.resetAlertMessage = "Check \(trimmedEmail) for an email from Gas Me Up to reset your password."
                self.showResetAlert = true
            }
        }
    }

    private func mapPasswordResetError(code: Int, message: String) -> String {
        // Common Firebase Auth error codes (iOS)
        if code == 17011 { // user-not-found
            return "No account found with that email. If you’re new, tap “Sign me up.” (code 17011)"
        } else if code == 17008 { // invalid-email
            return "That email doesn’t look right. Use something like user@example.com (code 17008)"
        } else if code == 17020 { // network-error
            return "Network error. Check your connection and try again. (code 17020)"
        } else {
            return "\(message) (code \(code))"
        }
    }

    // MARK: - ERROR MAPPER (unchanged)
    private func mapFirebaseError(code: Int, message: String) -> String {
        if code == 17004 {
            return "That account couldn’t be signed in. If this is your first time, tap “Sign me up”. (code 17004)"
        } else if code == 17011 {
            return "No account found with that email. Try “Sign me up.” (code 17011)"
        } else if code == 17008 {
            return "That email doesn’t look right. Use something like user@example.com (code 17008)"
        } else if code == 17009 {
            return "Wrong password. Try again. (code 17009)"
        } else if code == 17057 {
            return "Email/password sign-in isn’t enabled in Firebase. Turn it on in the console. (code 17057)"
        } else {
            return "\(message) (code \(code))"
        }
    }
}
