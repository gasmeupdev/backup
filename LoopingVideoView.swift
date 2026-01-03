import SwiftUI
import AVFoundation

final class LoopingPlayerView: UIView {
    private let playerLayer = AVPlayerLayer()
    private var playerLooper: AVPlayerLooper?
    private var queuePlayer: AVQueuePlayer?

    init(videoName: String, videoType: String = "mp4",videoGravity: AVLayerVideoGravity = .resizeAspect) {
        super.init(frame: .zero)

        guard let url = Bundle.main.url(forResource: videoName, withExtension: videoType) else {
            return
        }

        let asset = AVAsset(url: url)
        let item = AVPlayerItem(asset: asset)

        let queuePlayer = AVQueuePlayer()
        queuePlayer.isMuted = true

        let looper = AVPlayerLooper(player: queuePlayer, templateItem: item)

        self.queuePlayer = queuePlayer
        self.playerLooper = looper

        playerLayer.player = queuePlayer
        playerLayer.videoGravity = videoGravity
        layer.addSublayer(playerLayer)

        queuePlayer.play()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer.frame = bounds
    }

    func stop() {
        queuePlayer?.pause()
        queuePlayer?.removeAllItems()
        queuePlayer = nil
        playerLooper = nil
    }
}

struct LoopingVideoView: UIViewRepresentable {
    let videoName: String
    let videoType: String
    let videoGravity: AVLayerVideoGravity

    init(videoName: String, videoType: String = "mp4", videoGravity: AVLayerVideoGravity = .resizeAspect) {
        self.videoName = videoName
        self.videoType = videoType
        self.videoGravity = videoGravity
    }

    func makeUIView(context: Context) -> LoopingPlayerView {
        LoopingPlayerView(videoName: videoName, videoType: videoType, videoGravity: videoGravity)
    }

    func updateUIView(_ uiView: LoopingPlayerView, context: Context) {}

    static func dismantleUIView(_ uiView: LoopingPlayerView, coordinator: ()) {
        uiView.stop()
    }
}
