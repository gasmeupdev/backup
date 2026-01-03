import SwiftUI
import AVFoundation

struct LoadingOverlayView: View {
    var body: some View {
        ZStack {
            // Solid blocker
            Color.black
                .ignoresSafeArea()

            // Video — no crop, no distortion
            LoopingVideoView(
                videoName: "gasmeuploading3",
                videoGravity: .resizeAspect   // ⬅️ ZOOMED OUT
            )
            .ignoresSafeArea()

            // Subtle polish overlay
            Color.black.opacity(0.15)
                .ignoresSafeArea()
        }
        .zIndex(999)
    }
}
