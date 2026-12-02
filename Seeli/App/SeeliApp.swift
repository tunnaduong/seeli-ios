import SwiftUI

@main
struct SeeliApp: App {
    @UIApplicationDelegateAdaptor(SeeliAppDelegate.self) private var appDelegate
    @State private var store = AppStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(\.locale, L10n.shared.language.locale)
                .tint(.seeliGreen)
                .preferredColorScheme(store.colorScheme)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        AppLock.refresh()
                        store.refreshClock()
                        Task { await store.refresh() }
                    }
                    if phase == .background { store.updateWidgets(); store.forgetOncePhotos() }
                }
        }
    }
}

struct RootView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        Group {
            if store.isLoggedIn && !store.welcomePending {
                MainFlow()
                    .transition(.opacity)
            } else {
                AuthFlow()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: store.isLoggedIn)
    }
}

struct MainFlow: View {
    @Environment(AppStore.self) private var store
    @State private var showWhatsNew = false
    @State private var survey: SurveyPayload?
    /// Milestones already offered in this session, so dismissing one does not bring it back on every return.
    @State private var askedMilestones: Set<Int> = []
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var store = store
        NavigationStack(path: $store.path) {
            HomeView()
                .navigationDestination(for: Route.self) { route in
                    destination(route)
                }
        }
        .sheet(item: $store.pendingInvite) { invite in
            AddFriendView(invite: invite)
                .presentationDetents([.medium, .large])
        }
        .onOpenURL { url in store.handle(url) }
        .overlay(alignment: .bottom) {
            if let notice = store.notice {
                Text(notice)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.seeliInk)
                    .padding(.horizontal, 18).padding(.vertical, 12)
                    .background(Capsule().fill(Color.seeliCard).shadow(radius: 8, y: 2))
                    .padding(.bottom, 40)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .animation(.easeOut(duration: 0.25), value: store.notice)
        .onChange(of: store.notice) { _, notice in
            guard notice != nil else { return }
            Task {
                try? await Task.sleep(for: .seconds(2.5))
                store.notice = nil
            }
        }
        .sheet(isPresented: $showWhatsNew, onDismiss: { Task { await loadSurvey() } }) { WhatsNewView() }
        .sheet(item: $survey) { SurveyView(payload: $0) }
        .onChange(of: scenePhase) { _, phase in
            // Back from the background: a milestone may have come due while the app was away.
            if phase == .active, !showWhatsNew { Task { await loadSurvey() } }
        }
        .task {
            // Once per new version, a moment after opening (not over a pending invite).
            if WhatsNew.isPending {
                try? await Task.sleep(for: .milliseconds(600))
                if store.pendingInvite == nil { showWhatsNew = true }
            }
            // Experiment survey at day 3 / 14 / 30. Asked after the What's new sheet closes if it is open.
            if !showWhatsNew { await loadSurvey() }
        }
    }

    private func loadSurvey() async {
        guard let due = try? await APIClient.shared.request("GET", "survey/due", as: SurveyDue.self),
              let milestone = due.milestone, let questions = due.questions else { return }
        // Checked after the await: a concurrent check may have already offered it or a sheet may be open.
        guard survey == nil, !showWhatsNew, !askedMilestones.contains(milestone) else { return }
        askedMilestones.insert(milestone)
        survey = SurveyPayload(id: milestone, questions: questions)
    }

    @ViewBuilder
    private func destination(_ route: Route) -> some View {
        switch route {
        case .camera: CameraView()
        case .post: PostView()
        case .audience: AudienceView()
        case .posted: PostedView()
        case .connect: ConnectView()
        case .memories: MemoriesView()
        case .profile: ProfileView()
        case .friends: FriendsView()
        case .friend(let id): FriendProfileView(friendID: id)
        case .privacy: PrivacyView()
        case .settings: SettingsView()
        case .appLock: AppLockView()
        case .verified: VerifiedView()
        case .requests: FriendRequestsView()
        case .scan: QRScanView()
        case .myQR: MyQRView()
        case .reunion(let id): ReunionView(momentID: id)
        case .moment(let id): ReunionView(momentID: id)
        }
    }
}
