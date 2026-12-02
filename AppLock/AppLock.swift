import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity

/// App lock: the apps I pick (Instagram, Facebook…) stay shielded until I take a new photo
/// on SEELI. A photo opens them for a while, then the shield comes back by itself.
///
/// Shared by the app and its Screen Time extensions (shield, shield action, activity monitor),
/// so every piece of state lives in the App Group.
enum AppLock {
    static let appGroup = "group.com.tunnaduong.seeli"
    static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }

    private static let selectionKey = "seeli.lock.selection"
    private static let enabledKey = "seeli.lock.enabled"
    private static let minutesKey = "seeli.lock.minutes"
    private static let untilKey = "seeli.lock.until"

    /// Screen Time won't run a schedule shorter than 15 minutes, so that is the shortest unlock.
    static let durations = [15, 30, 60]

    static let store = ManagedSettingsStore(named: .init("seeli.lock"))
    static let activity = DeviceActivityName("seeli.lock.unlocked")

    // MARK: Settings

    static var selection: FamilyActivitySelection {
        get {
            guard let data = defaults.data(forKey: selectionKey),
                  let s = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) else {
                return FamilyActivitySelection()
            }
            return s
        }
        set {
            defaults.set(try? JSONEncoder().encode(newValue), forKey: selectionKey)
        }
    }

    static var hasSelection: Bool {
        let s = selection
        return !s.applicationTokens.isEmpty || !s.categoryTokens.isEmpty || !s.webDomainTokens.isEmpty
    }

    static var isEnabled: Bool {
        get { defaults.bool(forKey: enabledKey) }
        set { defaults.set(newValue, forKey: enabledKey) }
    }

    /// How long one photo opens the locked apps for.
    static var unlockMinutes: Int {
        get { let m = defaults.integer(forKey: minutesKey); return durations.contains(m) ? m : 30 }
        set { defaults.set(newValue, forKey: minutesKey) }
    }

    static var unlockedUntil: Date? {
        get { defaults.object(forKey: untilKey) as? Date }
        set { defaults.set(newValue, forKey: untilKey) }
    }

    static var isUnlocked: Bool {
        guard let until = unlockedUntil else { return false }
        return until > Date()
    }

    static var isAuthorized: Bool {
        AuthorizationCenter.shared.authorizationStatus == .approved
    }

    // MARK: Shield

    /// Put the shield up (if the lock is on and something is picked).
    static func lock() {
        guard isEnabled, hasSelection else { clearShield(); return }
        unlockedUntil = nil
        let s = selection
        store.shield.applications = s.applicationTokens.isEmpty ? nil : s.applicationTokens
        store.shield.applicationCategories = s.categoryTokens.isEmpty ? nil : .specific(s.categoryTokens)
        store.shield.webDomains = s.webDomainTokens.isEmpty ? nil : s.webDomainTokens
        store.shield.webDomainCategories = s.categoryTokens.isEmpty ? nil : .specific(s.categoryTokens)
    }

    static func clearShield() {
        store.clearAllSettings()
    }

    /// A new photo was taken: open the apps for `unlockMinutes`, then lock again.
    /// Returns the time the lock comes back, or nil if the lock is off.
    @discardableResult
    static func unlockForNewPhoto(now: Date = Date()) -> Date? {
        guard isEnabled, hasSelection, isAuthorized else { return nil }
        let until = now.addingTimeInterval(TimeInterval(unlockMinutes * 60))
        unlockedUntil = until
        clearShield()
        scheduleRelock(from: now, until: until)
        return until
    }

    /// The monitor extension puts the shield back when this interval ends,
    /// even if SEELI is never opened again.
    private static func scheduleRelock(from start: Date, until end: Date) {
        let center = DeviceActivityCenter()
        center.stopMonitoring([activity])
        let parts: Set<Calendar.Component> = [.era, .year, .month, .day, .hour, .minute, .second]
        let cal = Calendar.current
        let schedule = DeviceActivitySchedule(
            intervalStart: cal.dateComponents(parts, from: start),
            intervalEnd: cal.dateComponents(parts, from: end),
            repeats: false)
        try? center.startMonitoring(activity, during: schedule)
    }

    /// Called whenever the app comes back: catch up if the relock was missed.
    static func refresh() {
        guard isEnabled else { clearShield(); return }
        if !isUnlocked { lock() }
    }

    /// Turn the lock off: shield down, no relock pending.
    static func disable() {
        isEnabled = false
        unlockedUntil = nil
        clearShield()
        DeviceActivityCenter().stopMonitoring([activity])
    }
}

/// The few words the extensions show, in the language the app saved.
enum LockText {
    static var language: String {
        let raw = AppLock.defaults.string(forKey: "seeli.language")
            ?? Locale.preferredLanguages.first.map { String($0.prefix(2)) } ?? "en"
        return ["vi", "ja", "en", "ru", "zh"].contains(raw) ? raw : "en"
    }

    static func get(_ key: String) -> String {
        let table: [String: [String: String]] = [
            "title": [
                "vi": "Đã khóa bởi SEELI",
                "en": "Locked by SEELI",
                "ja": "SEELIでロック中",
                "ru": "Заблокировано SEELI",
                "zh": "已被 SEELI 锁定",
            ],
            "subtitle": [
                "vi": "Chụp một bức ảnh mới trên SEELI để mở lại %@ trong %d phút.",
                "en": "Take a new photo on SEELI to open %@ for %d minutes.",
                "ja": "SEELIで新しい写真を撮ると、%@を%d分間使えます。",
                "ru": "Сделайте новое фото в SEELI, чтобы открыть %@ на %d мин.",
                "zh": "在 SEELI 拍一张新照片，即可使用 %@ %d 分钟。",
            ],
            "thisApp": [
                "vi": "ứng dụng này", "en": "this app", "ja": "このアプリ", "ru": "это приложение", "zh": "此应用",
            ],
            "open": [
                "vi": "Mở SEELI để chụp", "en": "Open SEELI camera", "ja": "SEELIで撮る",
                "ru": "Открыть камеру SEELI", "zh": "打开 SEELI 拍照",
            ],
            "close": [
                "vi": "Để sau", "en": "Not now", "ja": "あとで", "ru": "Не сейчас", "zh": "稍后",
            ],
            "notif.title": [
                "vi": "Chụp một bức ảnh", "en": "Take a photo", "ja": "写真を撮ろう",
                "ru": "Сделайте фото", "zh": "拍一张照片",
            ],
            "notif.body": [
                "vi": "Chạm để mở camera SEELI. Ảnh mới sẽ mở khóa ứng dụng.",
                "en": "Tap to open the SEELI camera. A new photo unlocks your apps.",
                "ja": "タップしてSEELIのカメラを開く。新しい写真でアプリのロックが解除されます。",
                "ru": "Нажмите, чтобы открыть камеру SEELI. Новое фото разблокирует приложения.",
                "zh": "点按打开 SEELI 相机。拍一张新照片即可解锁应用。",
            ],
        ]
        return table[key]?[language] ?? table[key]?["en"] ?? key
    }
}
