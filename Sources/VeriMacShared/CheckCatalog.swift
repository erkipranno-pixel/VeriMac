import Foundation

public struct CheckInfo: Equatable, Sendable {
    public let id: String
    /// The same title the Mac app shows (a test keeps them in step).
    public let title: String
    /// What the check looks at.
    public let about: String
    /// What to do when it isn't Good.
    public let action: String
}

/// What each of the Mac's checks means, for the iPhone (the QR code only carries ids and results).
public enum CheckCatalog {
    public static let checkCoverageURL = URL(string: "https://checkcoverage.apple.com")!

    /// In the order the Mac runs them.
    public static let all: [CheckInfo] = [
        CheckInfo(id: "hardware.genuine", title: "Real Apple hardware",
                  about: "Signs of a PC made to look like a Mac (a \"Hackintosh\") or of a virtual machine.",
                  action: "A problem here means it isn't a genuine Mac: walk away. If it couldn't be verified, "
                      + "check the model and serial at checkcoverage.apple.com."),
        CheckInfo(id: "hardware.identity", title: "Model and serial number",
                  about: "The model and serial number the Mac reports.",
                  action: "Compare the serial with the sticker under the case and on the box, then check it at "
                      + "checkcoverage.apple.com: the model must match."),
        CheckInfo(id: "ownership.activationLock", title: "Activation Lock (iCloud lock)",
                  about: "Whether the Mac is locked to someone's Apple ID through Find My.",
                  action: "The seller must turn off Find My and sign out before you pay. A locked Mac can't be "
                      + "erased and set up as yours."),
        CheckInfo(id: "ownership.mdm", title: "Company management (MDM)",
                  about: "Whether a company or school manages the Mac.",
                  action: "A managed Mac can be locked or wiped by its organization. Don't buy it unless the "
                      + "organization releases it."),
        CheckInfo(id: "ownership.organizationClaim", title: "Claimed by an organization",
                  about: "Whether Apple says an organization owns the Mac, even if it isn't managed yet.",
                  action: "If an organization is named, it can take control the next time the Mac is set up: "
                      + "walk away. If it couldn't be checked, click Full scan on the Mac."),
        CheckInfo(id: "ownership.appleID", title: "Apple ID on this user account",
                  about: "Which Apple ID is signed in on the Mac's user account.",
                  action: "If it's the seller's, they must sign out. Best: have them erase the Mac and set it up "
                      + "in front of you."),
        CheckInfo(id: "ownership.accounts", title: "User accounts",
                  about: "Hidden or extra user accounts.",
                  action: "Ask the seller about extra accounts. A hidden account is a red flag: have the Mac "
                      + "erased before you pay."),
        CheckInfo(id: "control.profiles", title: "Configuration profiles",
                  about: "Profiles that can control settings or hand the Mac to an organization.",
                  action: "Ask the seller to remove them, or erase the Mac. A management (MDM) profile is a "
                      + "red flag."),
        CheckInfo(id: "control.remoteAccess", title: "Remote access",
                  about: "Remote-control and management software running, and sharing turned on.",
                  action: "Someone else may be able to see or control the Mac. Have it erased and set up in "
                      + "front of you."),
        CheckInfo(id: "control.backgroundItems", title: "Background services",
                  about: "Software set to start automatically in the background.",
                  action: "Often harmless, but a freshly erased Mac has none. Ask what they are, or have the Mac "
                      + "erased."),
        CheckInfo(id: "security.sip", title: "System Integrity Protection",
                  about: "The protection that stops changes to macOS itself.",
                  action: "If it's off, macOS may have been tampered with. Have the Mac erased and macOS "
                      + "reinstalled."),
        CheckInfo(id: "security.sealedSystem", title: "Sealed system files",
                  about: "Whether macOS's system files are sealed and unmodified.",
                  action: "Unsealed system files mean macOS was modified. Have macOS reinstalled before you pay."),
        CheckInfo(id: "security.gatekeeper", title: "Gatekeeper (app safety check)",
                  about: "The check that blocks apps from unknown developers.",
                  action: "Turning it off is risky but not a sign of fraud. Ask why, or have the Mac erased."),
        CheckInfo(id: "security.firmwarePassword", title: "Firmware password",
                  about: "A password on Intel Macs that blocks erasing and reinstalling.",
                  action: "The seller must remove it before you pay, or you can't reinstall macOS. If it couldn't "
                      + "be checked, click Full scan on the Mac."),
        CheckInfo(id: "hardware.battery", title: "Battery",
                  about: "Battery wear: charge cycles, capacity and condition.",
                  action: "A worn battery isn't fraud, but replacing it costs money: allow for it in the price."),
    ]

    public static func info(for id: String) -> CheckInfo {
        all.first { $0.id == id }
            ?? CheckInfo(id: id, title: id, about: "A check this version of the iPhone app doesn't know yet.",
                         action: "See the report on the Mac for details.")
    }
}
