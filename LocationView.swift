import SwiftUI

struct LocationView: View {
    @EnvironmentObject var checkout: GMUCheckoutStore

    @State private var address1 = ""
    @State private var address2 = ""
    @State private var city = ""
    @State private var state = ""
    @State private var postalCode = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text("Location Details")
                    .font(.largeTitle.bold())
                    .foregroundColor(Color(red: 56/255, green: 182/255, blue: 255/255))
                    .padding(.top, 24)

                field("Street Address", text: $address1)
                field("Apt/Suite (optional)", text: $address2)
                field("City", text: $city)
                field("State", text: $state)
                field("ZIP", text: $postalCode)

                NavigationLink {
                    DateAndTimeSelect()
                        .environmentObject(checkout)
                } label: {
                    Text("Continue")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color(red: 56/255, green: 182/255, blue: 255/255))
                        .foregroundColor(.white)
                        .cornerRadius(14)
                }
                .simultaneousGesture(TapGesture().onEnded {
                    checkout.draft.location.address1 = address1
                    checkout.draft.location.address2 = address2
                    checkout.draft.location.city = city
                    checkout.draft.location.state = state
                    checkout.draft.location.postalCode = postalCode
                    checkout.draft.appointment.location = "\(address1), \(city), \(state) \(postalCode)"
                })
            }
            .padding()
        }
        .onAppear {
            address1 = checkout.draft.location.address1
            address2 = checkout.draft.location.address2
            city = checkout.draft.location.city
            state = checkout.draft.location.state
            postalCode = checkout.draft.location.postalCode
        }
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            TextField(title, text: text)
                .padding(10)
                .background(Color(.systemGray6))
                .cornerRadius(10)
        }
    }
}
