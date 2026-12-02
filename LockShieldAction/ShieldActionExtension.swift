import ManagedSettings
import UserNotifications

/// A shield can't open another app, so "Open SEELI" sends a notification that does.
final class ShieldActionExtension: ShieldActionDelegate {
    override func handle(action: ShieldAction, for application: ApplicationToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(action, completionHandler)
    }

    override func handle(action: ShieldAction, for webDomain: WebDomainToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(action, completionHandler)
    }

    override func handle(action: ShieldAction, for category: ActivityCategoryToken,
                         completionHandler: @escaping (ShieldActionResponse) -> Void) {
        respond(action, completionHandler)
    }

    private func respond(_ action: ShieldAction, _ done: @escaping (ShieldActionResponse) -> Void) {
        guard action == .primaryButtonPressed else { done(.close); return }
        let content = UNMutableNotificationContent()
        content.title = LockText.get("notif.title")
        content.body = LockText.get("notif.body")
        content.sound = .default
        content.userInfo = ["type": "app_lock"]
        let request = UNNotificationRequest(identifier: "seeli.lock.open", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request) { _ in done(.close) }
    }
}
