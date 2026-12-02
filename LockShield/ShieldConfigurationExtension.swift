import ManagedSettings
import ManagedSettingsUI
import UIKit

/// What a locked app shows instead of itself.
final class ShieldConfigurationExtension: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration {
        make(name: application.localizedDisplayName)
    }

    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration {
        make(name: application.localizedDisplayName)
    }

    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration {
        make(name: webDomain.domain)
    }

    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration {
        make(name: webDomain.domain)
    }

    private func make(name: String?) -> ShieldConfiguration {
        let ink = UIColor(red: 0x2F / 255, green: 0x30 / 255, blue: 0x2B / 255, alpha: 1)
        let muted = UIColor(red: 0x8B / 255, green: 0x8C / 255, blue: 0x84 / 255, alpha: 1)
        let green = UIColor(red: 0x5F / 255, green: 0x6B / 255, blue: 0x4E / 255, alpha: 1)
        let bg = UIColor(red: 0xF6 / 255, green: 0xF5 / 255, blue: 0xF0 / 255, alpha: 1)
        let subtitle = String(format: LockText.get("subtitle"), name ?? LockText.get("thisApp"), AppLock.unlockMinutes)
        return ShieldConfiguration(
            backgroundBlurStyle: .systemUltraThinMaterialLight,
            backgroundColor: bg,
            icon: UIImage(named: "ShieldMark"),
            title: .init(text: LockText.get("title"), color: ink),
            subtitle: .init(text: subtitle, color: muted),
            primaryButtonLabel: .init(text: LockText.get("open"), color: .white),
            primaryButtonBackgroundColor: green,
            secondaryButtonLabel: .init(text: LockText.get("close"), color: green))
    }
}
