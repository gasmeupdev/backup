import SwiftUI

struct ReviewAndSubmitView: View {
    @EnvironmentObject var checkout: GMUCheckoutStore
    @State private var isSubmitting = false
    @State private var alert: (title: String, message: String)?

    var body: some View {
        List {
            Section("Contact") {
                Text("\(checkout.draft.contact.firstName) \(checkout.draft.contact.lastName)")
                Text(checkout.draft.contact.email)
                Text(checkout.draft.contact.phone)
            }

            Section("Car") {
                Text(checkout.draft.car.make)
                Text(checkout.draft.car.model)
                Text(checkout.draft.car.year?.description ?? "")
                Text(checkout.draft.car.color)
                Text(checkout.draft.car.licensePlate)
            }

            Section("Location") {
                Text(checkout.draft.location.address1)
                if !checkout.draft.location.address2.isEmpty {
                    Text(checkout.draft.location.address2)
                }
                Text("\(checkout.draft.location.city), \(checkout.draft.location.state) \(checkout.draft.location.postalCode)")
            }

            Section("Appointment") {
                Text("Start: \(checkout.draft.appointment.startDate?.formatted(date: .abbreviated, time: .shortened) ?? "-")")
                Text("End: \(checkout.draft.appointment.endDate?.formatted(date: .omitted, time: .shortened) ?? "-")")
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                Task { await submit() }
            } label: {
                if isSubmitting {
                    ProgressView().frame(maxWidth: .infinity)
                } else {
                    Text("Send to HubSpot")
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(isSubmitting)
            .padding()
        }
        .navigationTitle("Review & Submit")
        .alert(alert?.title ?? "", isPresented: .constant(alert != nil)) {
            Button("OK") { alert = nil }
        } message: {
            Text(alert?.message ?? "")
        }
    }

    private func submit() async {
        guard !isSubmitting else { return }
        isSubmitting = true
        defer { isSubmitting = false }

        do {
            let result = try await NetworkClient.shared.submitCheckout(draft: checkout.draft)
            checkout.clearDraft()
            alert = (
                "Success",
                """
                Contact: \(result.contactId ?? "-")
                Task: \(result.taskId ?? "-")
                """
            )
        } catch {
            alert = ("Error", error.localizedDescription)
        }
    }
}
