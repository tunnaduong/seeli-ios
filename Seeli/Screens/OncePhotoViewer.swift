import SwiftUI
import UIKit

/// Renders its content inside the canvas of a secure text field. iOS leaves that layer
/// blank in screenshots, screen recordings and AirPlay mirroring, so a friend's photo
/// can be seen on the screen but not captured.
struct ScreenshotShield<Content: View>: UIViewRepresentable {
    var content: Content

    init(@ViewBuilder content: () -> Content) { self.content = content() }

    func makeUIView(context: Context) -> ShieldView {
        ShieldView(root: AnyView(content))
    }

    func updateUIView(_ view: ShieldView, context: Context) {
        view.host.rootView = AnyView(content)
    }

    final class ShieldView: UIView {
        let host: UIHostingController<AnyView>
        private let field = UITextField()

        init(root: AnyView) {
            host = UIHostingController(rootView: root)
            super.init(frame: .zero)
            backgroundColor = .clear
            host.view.backgroundColor = .clear
            host.view.translatesAutoresizingMaskIntoConstraints = false

            field.isSecureTextEntry = true
            // The secure field's first subview is the canvas iOS hides from captures.
            let canvas = field.subviews.first ?? UIView()
            canvas.subviews.forEach { $0.removeFromSuperview() }
            canvas.isUserInteractionEnabled = true
            canvas.translatesAutoresizingMaskIntoConstraints = false
            addSubview(canvas)
            canvas.addSubview(host.view)
            NSLayoutConstraint.activate([
                canvas.leadingAnchor.constraint(equalTo: leadingAnchor),
                canvas.trailingAnchor.constraint(equalTo: trailingAnchor),
                canvas.topAnchor.constraint(equalTo: topAnchor),
                canvas.bottomAnchor.constraint(equalTo: bottomAnchor),
                host.view.leadingAnchor.constraint(equalTo: canvas.leadingAnchor),
                host.view.trailingAnchor.constraint(equalTo: canvas.trailingAnchor),
                host.view.topAnchor.constraint(equalTo: canvas.topAnchor),
                host.view.bottomAnchor.constraint(equalTo: canvas.bottomAnchor),
            ])
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    }
}

/// Full-screen look at a friend's photo: pinch to zoom, drag to pan, double-tap to toggle.
/// It lives only as long as the in-memory image, so backgrounding the app closes it.
struct OncePhotoViewer: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    var post: FriendPost

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            // Hidden while inactive so the app-switcher snapshot never holds the photo.
            if let image = store.onceImages[post.id], scenePhase == .active {
                ScreenshotShield { FullscreenPhoto(image: image, video: store.onceLive[post.id], onDismiss: { dismiss() }) }
                    .ignoresSafeArea()
            }
            VStack {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(post.author.name).font(.system(size: 15, weight: .semibold))
                        Text(t("connect.once.protected")).font(.system(size: 11)).opacity(0.75)
                    }
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .semibold))
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(.white.opacity(0.15)))
                    }
                    .accessibilityLabel(t("common.close"))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .padding(.top, 8)
                Spacer()
            }
        }
        .statusBarHidden()
        .onChange(of: store.onceImages[post.id] == nil) { _, gone in if gone { dismiss() } }
    }
}

