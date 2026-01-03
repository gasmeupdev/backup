import SwiftUI

struct DraftTestView: View {
    @EnvironmentObject var checkout: GMUCheckoutStore

    var body: some View {
        List {
            Section("Contact") {
                Text(checkout.draft.contact.firstName)
                Text(checkout.draft.contact.lastName)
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
                Text("Start: \(checkout.draft.appointment.startDate?.formatted() ?? "-")")
                Text("End: \(checkout.draft.appointment.endDate?.formatted() ?? "-")")
            }
        }
        .navigationTitle("Draft Debug")
    }
}

#Preview {
    NavigationStack {
        DraftTestView()
            .environmentObject(GMUCheckoutStore())
    }
}
