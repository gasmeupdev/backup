import SwiftUI
import AVKit

struct VideoSplashView: View {
    @State private var player = AVPlayer()
    @State private var isFinished = false
    
    var body: some View {
        ZStack {
            if !isFinished {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
                    .onAppear {
                        // Load your MP4 (name it "loading.mp4" or update below)
                        if let url = Bundle.main.url(forResource: "loading", withExtension: "mp4") {
                            player.replaceCurrentItem(with: AVPlayerItem(url: url))
                            player.play()
                        }

                        // Length of your animation before switching screens
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                            withAnimation {
                                isFinished = true
                            }
                        }
                    }
                    .disabled(true)

            } else {
                ChooseRefillView()
                    .environmentObject(AuthManager())
                    .environmentObject(GMUCheckoutStore())
            }

        }
    }
}
