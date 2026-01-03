import SwiftUI

struct CreateAccountDetailsView: View {
    @EnvironmentObject var checkout: GMUCheckoutStore
    @EnvironmentObject var authManager: AuthManager

    let prefilledEmail: String
    let prefilledPhone: String
    let prefilledFullName: String

    @State private var fullName: String = ""
    @State private var email: String = ""
    @State private var phone: String = ""
    @State private var newPassword: String = ""
    @State private var confirmPassword: String = ""   // ✅ NEW

    @State private var isSaving = false
    @State private var errorText: String?
    @State private var goNext = false

    private let gmuBlue = Color(red: 56/255, green: 182/255, blue: 255/255)

    var body: some View {
        ZStack {
            // ✅ Dark background
            gmuCharcoalBackground
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Text("Create Your Account")
                    .font(.title.bold())
                    .foregroundColor(gmuBlue)
                    .padding(.top, 20)

                Text("Once your account is created, you can begin your first refill.")
                    .font(.subheadline)
                    .foregroundColor(gmuTextSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 6)

                // ✅ Dark-mode input card
                VStack(spacing: 12) {
                    TextField(
                        "",
                        text: $fullName,
                        prompt: Text("Full Name").foregroundColor(gmuTextSecondary)
                    )
                    .foregroundColor(gmuTextPrimary)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .padding(12)
                    .background(gmuSubCardBackground)
                    .cornerRadius(12)

                    TextField(
                        "",
                        text: $email,
                        prompt: Text("Email").foregroundColor(gmuTextSecondary)
                    )
                    .foregroundColor(gmuTextPrimary)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(12)
                    .background(gmuSubCardBackground)
                    .cornerRadius(12)

                    TextField(
                        "",
                        text: $phone,
                        prompt: Text("Phone").foregroundColor(gmuTextSecondary)
                    )
                    .foregroundColor(gmuTextPrimary)
                    .keyboardType(.phonePad)
                    .padding(12)
                    .background(gmuSubCardBackground)
                    .cornerRadius(12)

                    SecureField(
                        "",
                        text: $newPassword,
                        prompt: Text("Password").foregroundColor(gmuTextSecondary)
                    )
                    .foregroundColor(gmuTextPrimary)
                    .padding(12)
                    .background(gmuSubCardBackground)
                    .cornerRadius(12)

                    // ✅ NEW: confirm password field
                    SecureField(
                        "",
                        text: $confirmPassword,
                        prompt: Text("Confirm Password").foregroundColor(gmuTextSecondary)
                    )
                    .foregroundColor(gmuTextPrimary)
                    .padding(12)
                    .background(gmuSubCardBackground)
                    .cornerRadius(12)
                }
                .padding(16)
                .background(gmuCardBackground)
                .cornerRadius(18)
                .shadow(color: gmuStrokeSubtle, radius: 10, x: 0, y: 4)

                if let errorText = errorText {
                    Text(errorText)
                        .foregroundColor(.red)
                        .font(.caption)
                        .multilineTextAlignment(.center)
                        .padding(.top, 2)
                }

                Button {
                    Task { await saveAndContinue() }
                } label: {
                    HStack {
                        if isSaving { ProgressView().padding(.trailing, 6) }
                        Text(isSaving ? "Creating..." : "Create & Confirm Account")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(gmuBlue)
                    .foregroundColor(.white)
                    .cornerRadius(14)
                }
                .disabled(isSaving)

                Spacer()
            }
            .padding(.horizontal, 20)
        }
        .onAppear {
            fullName = prefilledFullName
            email = prefilledEmail
            phone = prefilledPhone
        }
        .background(
            NavigationLink(
                destination: DateAndTimeSelect().environmentObject(checkout),
                isActive: $goNext
            ) { EmptyView() }
            .hidden()
        )
    }

    private func saveAndContinue() async {
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedName = fullName.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty,
              !trimmedEmail.isEmpty,
              !newPassword.isEmpty,
              !confirmPassword.isEmpty else {
            errorText = "Please enter your full name, email, and password."
            return
        }

        guard newPassword == confirmPassword else {
            errorText = "Passwords do not match."
            return
        }

        isSaving = true
        errorText = nil

        // Split name
        let parts = trimmedName.split(separator: " ", maxSplits: 1)
        let firstName = parts.first.map(String.init) ?? ""
        let lastName  = parts.count > 1 ? String(parts[1]) : ""

        // 1) Create/Upsert contact in HubSpot via your BFF
        do {
            _ = try await HubSpotBFFClient.shared.createContact(
                email: trimmedEmail,
                firstName: firstName,
                lastName: lastName,
                phone: phone
            )
        } catch {
            isSaving = false
            errorText = "Couldn’t create your HubSpot contact: \(error.localizedDescription)"
            return
        }

        // 2) Create Firebase user account
        do {
            try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
                authManager.signUp(email: trimmedEmail, password: newPassword) { err in
                    if let err = err { cont.resume(throwing: err) }
                    else { cont.resume() }
                }
            }
        } catch {
            isSaving = false
            errorText = "Contact created, but login failed: \(error.localizedDescription)"
            return
        }

        // 3) Persist to draft and move forward (same route as normal login)
        checkout.draft.contact.firstName = firstName
        checkout.draft.contact.lastName  = lastName
        checkout.draft.contact.email     = trimmedEmail
        checkout.draft.contact.phone     = phone
        checkout.draft.isSubscriber      = true

        isSaving = false
        goNext = true
    }
}
