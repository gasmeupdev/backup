import SwiftUI

struct RootView: View {
    @StateObject private var authManager = AuthManager()
    @State private var showVideoLoading = true

    var body: some View {
        ZStack {
            // Your existing routing (unchanged logic)
            Group {
                if authManager.isLoggedIn {
                    // after login
                    AfterLoginView()
                        .environmentObject(authManager)
                } else {
                    // before login
                    ChooseRefillView()
                        .environmentObject(authManager)
                }
            }

            // MP4 loading overlay on top
            // MP4 loading overlay on top
            if showVideoLoading {
                LoadingOverlayView()
                    .transition(.opacity)
                    .zIndex(999)
                    .allowsHitTesting(true)   // ⬅️ blocks ALL interaction behind it
            }

        }
        .onAppear {
            // Option B: in-app loading screen (dismiss after a short moment)
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                withAnimation(.easeOut(duration: 0.25)) {
                    showVideoLoading = false
                }
            }
        }
    }
}
