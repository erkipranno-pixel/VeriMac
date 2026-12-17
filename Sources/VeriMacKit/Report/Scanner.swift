import Foundation

public enum Scanner {
    public static let version = "0.4.0"

    /// Every check, in the order a buyer cares about them.
    public static var defaultChecks: [any Check] {
        [
            GenuineHardwareCheck(),
            IdentityCheck(),
            ActivationLockCheck(),
            MDMEnrollmentCheck(),
            OrganizationClaimCheck(),
            AppleIDCheck(),
            UserAccountsCheck(),
            ConfigurationProfilesCheck(),
            RemoteAccessCheck(),
            BackgroundItemsCheck(),
            SIPCheck(),
            SealedSystemCheck(),
            GatekeeperCheck(),
            FirmwarePasswordCheck(),
            BatteryCheck(),
        ]
    }

    /// The default checks with these ids, in the default order.
    public static func checks(withIDs ids: [String]) -> [any Check] {
        defaultChecks.filter { ids.contains($0.id) }
    }

    /// Runs the checks one after another. `progress` receives each check before it runs.
    public static func scan(
        _ context: CheckContext,
        checks: [any Check] = defaultChecks,
        now: Date = Date(),
        progress: (any Check) -> Void = { _ in }
    ) -> Report {
        var findings: [Finding] = []
        for check in checks {
            progress(check)
            if let finding = check.run(in: context) {
                findings.append(finding)
            }
        }

        let osVersion = context.run(Tool.swVers, ["-productVersion"])
        let model = context.hardwareValue("machine_name").map { name in
            context.hardwareValue("machine_model").map { "\(name) (\($0))" } ?? name
        }
        return Report(
            version: version,
            generatedAt: now,
            macOSVersion: osVersion.succeeded && !osVersion.output.isEmpty ? osVersion.output : nil,
            model: model,
            deepScan: context.isRoot,
            findings: findings,
            serialNumber: context.hardwareValue("serial_number").map { Mask.serial($0, redact: context.options.redact) })
    }
}
