import SwiftUI

struct ContentView: View {
    @EnvironmentObject var checkout: GMUCheckoutStore

    var body: some View {
        VStack(spacing: 20) {
            Text("Gas Me Up")
                .font(.largeTitle.bold())
                .foregroundColor(Color(red: 56/255, green: 182/255, blue: 255/255))

            Text("Current email in draft:")
                .font(.subheadline)
                .foregroundColor(.secondary)

            Text(checkout.draft.contact.email.isEmpty ? "(none yet)" : checkout.draft.contact.email)
                .font(.headline)

            NavigationLink {
                ChooseRefillView()
            } label: {
                Text("Start Booking")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color(red: 56/255, green: 182/255, blue: 255/255))
                    .foregroundColor(.white)
                    .cornerRadius(14)
            }
            .padding(.horizontal, 24)

            Spacer()
        }
        .padding()
    }
}

#Preview {
    ContentView()
        .environmentObject(GMUCheckoutStore())
}
