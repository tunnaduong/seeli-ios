import SwiftUI
import AVFoundation
import UIKit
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

/// Full-screen Live Photo: zoomable still, and the video plays by itself once it opens
/// (like Photos and TikTok), then settles back on the still. Tap LIVE to play it again.
struct FullscreenPhoto: View {
    var image: UIImage
    var video: URL?

    @State private var player: AVPlayer?

    var body: some View {
        ZStack {
            ZoomableMedia(image: image, player: player)
            if video != nil {
                VStack {
                    Spacer()
                    Button {
                        if let video { play(video) }
                    } label: {
                        Label("LIVE", systemImage: "livephoto")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Capsule().fill(.black.opacity(0.35)))
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 110)
                }
            }
        }
        .onAppear { if let video { play(video) } }
        .onChange(of: video) { _, new in if let new, player == nil { play(new) } }
        .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.didPlayToEndTimeNotification)) { note in
            // Played to the end: go back to the still.
            if let item = note.object as? AVPlayerItem, item == player?.currentItem {
                withAnimation(.easeIn(duration: 0.2)) { player = nil }
            }
        }
        .onDisappear { player?.pause(); player = nil }
    }

    private func play(_ url: URL) {
        player?.pause()
        let p = AVPlayer(url: url)
        withAnimation(.easeOut(duration: 0.15)) { player = p }
        p.play()
    }
}

/// Full-screen Live Photo for a photo you own (outside Let's Connect), with a close button.
struct FullscreenPhotoCover: View {
    var image: UIImage
    var video: URL?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            FullscreenPhoto(image: image, video: video).ignoresSafeArea()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(.white.opacity(0.15)))
            }
            .accessibilityLabel(t("common.close"))
            .padding(20)
        }
        .statusBarHidden()
    }
}

/// A photo you can zoom and pan with pinch and drag (one or two fingers), double-tap to zoom.
/// An optional video is laid over the photo and moves and zooms with it.
/// Built on UIScrollView, so panning while zoomed works the same as in Photos.
struct ZoomableMedia: UIViewRepresentable {
    var image: UIImage
    var player: AVPlayer?

    func makeUIView(context: Context) -> ZoomView {
        let view = ZoomView()
        view.imageView.image = image
        view.player = player
        return view
    }

    func updateUIView(_ view: ZoomView, context: Context) {
        if view.imageView.image !== image { view.imageView.image = image }
        view.player = player
    }
}

final class ZoomView: UIScrollView, UIScrollViewDelegate {
    let imageView = UIImageView()
    private let playerLayer = AVPlayerLayer()

    var player: AVPlayer? {
        didSet {
            playerLayer.player = player
            playerLayer.isHidden = player == nil
        }
    }

    init() {
        super.init(frame: .zero)
        delegate = self
        minimumZoomScale = 1
        maximumZoomScale = 5
        bouncesZoom = true
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        backgroundColor = .black

        imageView.contentMode = .scaleAspectFit
        imageView.clipsToBounds = true
        addSubview(imageView)

        playerLayer.videoGravity = .resizeAspect
        playerLayer.isHidden = true
        imageView.layer.addSublayer(playerLayer)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(toggleZoom(_:)))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        // Fit the photo to the screen whenever it is not zoomed in.
        if zoomScale == minimumZoomScale {
            imageView.frame = bounds
            contentSize = bounds.size
        }
        playerLayer.frame = imageView.bounds
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

    @objc private func toggleZoom(_ gesture: UITapGestureRecognizer) {
        if zoomScale > minimumZoomScale {
            setZoomScale(minimumZoomScale, animated: true)
        } else {
            let point = gesture.location(in: imageView)
            let w = bounds.width / 2.5
            let h = bounds.height / 2.5
            zoom(to: CGRect(x: point.x - w / 2, y: point.y - h / 2, width: w, height: h), animated: true)
        }
    }
}
