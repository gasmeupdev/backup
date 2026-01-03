import SwiftUI

/// This is the screen that shows AFTER Firebase login.
/// It just wraps your existing dashboard (`GMUDashboardView`)
/// which lives in `SubscriberHome.swift`.
struct AfterLoginView: View {
    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var checkout: GMUCheckoutStore

    var body: some View {
        NavigationStack {
            // 👇 this comes from your existing file `SubscriberHome.swift`
            GMUDashboardView()
                .environmentObject(checkout)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Log out") {
                            authManager.signOut()
                        }
                    }
                }
        }
    }
}

#Preview {
    AfterLoginView()
        .environmentObject(AuthManager())
        .environmentObject(GMUCheckoutStore())
}
