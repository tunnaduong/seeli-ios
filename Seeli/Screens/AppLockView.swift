import SwiftUI
import FamilyControls

/// Settings for the app lock: pick the apps (Instagram, Facebook…), turn it on,
/// choose how long one new photo opens them for.
struct AppLockView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var selection = AppLock.selection
    @State private var enabled = AppLock.isEnabled
    @State private var minutes = AppLock.unlockMinutes
    @State private var until = AppLock.unlockedUntil
    @State private var picking = false
    @State private var authError = false
    @State private var now = Date()

    private var pickedCount: Int {
        selection.applicationTokens.count + selection.categoryTokens.count + selection.webDomainTokens.count
    }

    private var unlocked: Bool { (until ?? .distantPast) > now }

    var body: some View {
        SeeliScreen(title: "LOCK", subtitle: t("lock.subtitle"), leading: .back) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 10) {
                        Image(systemName: unlocked || !enabled ? "lock.open" : "lock")
                            .font(.system(size: 26, weight: .light))
                            .foregroundStyle(Color.seeliGreen)
                        Text(t("lock.intro.title"))
                            .font(.system(size: 17, weight: .semibold)).foregroundStyle(Color.seeliInk)
                        Text(t("lock.intro.body"))
                            .font(.system(size: 13)).foregroundStyle(Color.seeliMuted).lineSpacing(3)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .seeliCard(.seeliCard, border: false)

                    group(t("lock.apps")) {
                        Button { pick() } label: {
                            HStack {
                                Text(pickedCount == 0 ? t("lock.apps.pick") : tf("lock.apps.count", pickedCount))
                                    .foregroundStyle(Color.seeliInk)
                                Spacer()
                                Image(systemName: "chevron.right").font(.system(size: 12)).foregroundStyle(Color.seeliMuted)
                            }
                            .padding(.vertical, 4)
                        }
                        if !selection.applicationTokens.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 10) {
                                    ForEach(Array(selection.applicationTokens), id: \.self) { token in
                                        Label(token).labelStyle(.iconOnly).scaleEffect(1.4).frame(width: 40, height: 40)
                                    }
                                }
                            }
                        }
                        Text(t("lock.apps.hint")).font(.system(size: 11)).foregroundStyle(Color.seeliMuted)
                    }

                    group(t("lock.duration")) {
                        Picker("", selection: $minutes) {
                            ForEach(AppLock.durations, id: \.self) { m in
                                Text(tf("lock.minutes", m)).tag(m)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: minutes) { _, m in AppLock.unlockMinutes = m }
                        Text(t("lock.duration.hint")).font(.system(size: 11)).foregroundStyle(Color.seeliMuted)
                    }

                    group(t("lock.title")) {
                        Toggle(t("lock.toggle"), isOn: Binding(get: { enabled }, set: { setEnabled($0) }))
                            .tint(.seeliGreen)
                            .disabled(pickedCount == 0 && !enabled)
                        if enabled {
                            Text(unlocked
                                 ? tf("lock.status.open", (until ?? now).formatted(date: .omitted, time: .shortened))
                                 : t("lock.status.locked"))
                                .font(.system(size: 12))
                                .foregroundStyle(unlocked ? Color.seeliGreen : Color.seeliMuted)
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }

            if enabled && !unlocked && pickedCount > 0 {
                Button {
                    store.path = [.camera]
                } label: {
                    Label(t("lock.takePhoto"), systemImage: "camera")
                }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
            }
        }
        .familyActivityPicker(isPresented: $picking, selection: $selection)
        .onChange(of: selection) { _, s in
            AppLock.selection = s
            if enabled { AppLock.refresh() }
            if s.applicationTokens.isEmpty && s.categoryTokens.isEmpty && s.webDomainTokens.isEmpty && enabled {
                setEnabled(false)
            }
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { reload() } }
        .onReceive(Timer.publish(every: 15, on: .main, in: .common).autoconnect()) { now = $0 }
        .alert(t("lock.auth.title"), isPresented: $authError) {
            Button(t("common.close"), role: .cancel) {}
        } message: {
            Text(t("lock.auth.body"))
        }
    }

    private func reload() {
        enabled = AppLock.isEnabled
        until = AppLock.unlockedUntil
        now = Date()
    }

    /// Screen Time permission first (Face ID / passcode), then the system app picker.
    private func pick() {
        Task {
            guard await authorize() else { return }
            picking = true
        }
    }

    private func authorize() async -> Bool {
        if AppLock.isAuthorized { return true }
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            return AppLock.isAuthorized
        } catch {
            authError = true
            return false
        }
    }

    private func setEnabled(_ on: Bool) {
        if !on {
            AppLock.disable()
            reload()
            return
        }
        Task {
            guard await authorize() else { return }
            AppLock.isEnabled = true
            AppLock.lock()
            // The shield's "Open SEELI" button reaches the app through a notification.
            _ = await NotificationService.requestPermission()
            reload()
        }
    }

    private func group<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.seeliMuted)
            VStack(alignment: .leading, spacing: 8) { content() }
                .font(.system(size: 15))
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .seeliCard()
        }
    }
}
