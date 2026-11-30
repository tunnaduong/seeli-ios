import SwiftUI
import AVFoundation

/// Plays a Live Photo's video (an AVPlayerLayer that fills its frame).
struct LiveVideoLayer: UIViewRepresentable {
    let player: AVPlayer

    final class PlayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }

    func makeUIView(context: Context) -> PlayerView {
        let v = PlayerView()
        v.playerLayer.player = player
        v.playerLayer.videoGravity = .resizeAspectFill
        v.isUserInteractionEnabled = false
        return v
    }

    func updateUIView(_ uiView: PlayerView, context: Context) { uiView.playerLayer.player = player }
}

/// Press and hold to play a Live Photo's video over the still, like the Photos app.
/// Without a video this is just the still.
struct LivePhotoView: View {
    var image: UIImage
    var video: URL?
    var fill = true

    @State private var player: AVPlayer?

    var body: some View {
        ZStack {
            Image(uiImage: image).resizable().aspectRatio(contentMode: fill ? .fill : .fit)
            if let player {
                LiveVideoLayer(player: player).transition(.opacity)
            }
        }
        .overlay(alignment: .topLeading) {
            if video != nil, player == nil { LiveBadge().padding(10) }
        }
        .onLongPressGesture(minimumDuration: 0.2, maximumDistance: 30, perform: {}, onPressingChanged: { pressing in
            pressing ? play() : stop()
        })
        .onDisappear { stop() }
        .accessibilityHint(video != nil ? t("live.hint") : "")
    }

    private func play() {
        guard let video, player == nil else { return }
        let p = AVPlayer(url: video)
        withAnimation(.easeOut(duration: 0.15)) { player = p }
        p.play()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func stop() {
        player?.pause()
        withAnimation(.easeIn(duration: 0.2)) { player = nil }
    }
}

/// The small "LIVE" mark on a Live Photo.
struct LiveBadge: View {
    var body: some View {
        Label("LIVE", systemImage: "livephoto")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(.black.opacity(0.35)))
            .allowsHitTesting(false)
    }
}

/// Full-screen viewer: hold the LIVE button to play the video over the photo.
struct LiveHoldButton: View {
    var video: URL
    @State private var player: AVPlayer?

    var body: some View {
        ZStack {
            if let player {
                LiveVideoLayer(player: player).ignoresSafeArea().transition(.opacity)
            }
            VStack {
                Spacer()
                Label(t("live.hold"), systemImage: "livephoto")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(.black.opacity(player == nil ? 0.45 : 0.2)))
                    .onLongPressGesture(minimumDuration: 0.1, maximumDistance: 60, perform: {}, onPressingChanged: { pressing in
                        if pressing, player == nil {
                            let p = AVPlayer(url: video)
                            withAnimation(.easeOut(duration: 0.15)) { player = p }
                            p.play()
                        } else if !pressing {
                            player?.pause()
                            withAnimation { player = nil }
                        }
                    })
                    .padding(.bottom, 110)
            }
        }
        .onDisappear { player?.pause(); player = nil }
    }
}
