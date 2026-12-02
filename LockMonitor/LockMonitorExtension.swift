import DeviceActivity

/// Puts the shield back when the time a photo bought runs out, even if SEELI isn't open.
final class LockMonitorExtension: DeviceActivityMonitor {
    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        guard activity == AppLock.activity else { return }
        AppLock.unlockedUntil = nil
        AppLock.lock()
    }
}
