import Foundation

/// The iCloud account signed in on the user account being scanned.
struct AppleIDAccount {
    let email: String
    let findMyEnabled: Bool
    let isManaged: Bool
}

enum AppleIDLookup {
    enum Result {
        case none
        case accounts([AppleIDAccount])
        case unreadable(String)
    }

    static func read(_ context: CheckContext) -> Result {
        let path = "\(context.userHomeDirectory)/Library/Preferences/MobileMeAccounts"
        let result = context.run(Tool.defaults, ["export", path, "-"])
        guard result.succeeded else {
            return result.combinedOutput.contains("does not exist") ? .none : .unreadable(result.combinedOutput)
        }
        guard let plist = try? PropertyListSerialization.propertyList(from: Data(result.stdout.utf8), format: nil)
                as? [String: Any] else {
            return .unreadable("The iCloud settings file has an unexpected format.")
        }
        let accounts = (plist["Accounts"] as? [[String: Any]] ?? []).compactMap { entry -> AppleIDAccount? in
            guard let email = entry["AccountID"] as? String else { return nil }
            let services = entry["Services"] as? [[String: Any]] ?? []
            let findMy = services.contains {
                ($0["Name"] as? String) == "FIND_MY_MAC" && (($0["Enabled"] as? Bool) ?? false)
            }
            return AppleIDAccount(email: email, findMyEnabled: findMy,
                                  isManaged: (entry["isManagedAppleID"] as? Bool) ?? false)
        }
        return accounts.isEmpty ? .none : .accounts(accounts)
    }
}

public struct ActivationLockCheck: Check {
    public let id = "ownership.activationLock"
    public let title = "Activation Lock (iCloud lock)"

    public init() {}

    public func run(in context: CheckContext) -> Finding? {
        guard context.hardware != nil else {
            return Finding(id: id, title: title, status: .unverified,
                           summary: "Couldn't read the Activation Lock status.", advice: "Run the scan again.")
        }
        guard let status = context.hardwareValue("activation_lock_status") else {
            return Finding(
                id: id, title: title, status: .unverified,
                summary: "This Mac doesn't report its Activation Lock status.",
                details: ["Older Macs without a T2 or Apple chip don't report it, but can still be locked "
                          + "remotely with a Find My passcode."],
                advice: "Ask the seller to turn off Find My Mac and sign out of iCloud before you pay.")
        }

        switch status {
        case "activation_lock_disabled":
            return Finding(id: id, title: title, status: .good, summary: "Activation Lock is off.")
        case "activation_lock_enabled":
            if case .accounts(let accounts) = AppleIDLookup.read(context),
               let owner = accounts.first(where: \.findMyEnabled) {
                let email = Mask.email(owner.email, redact: context.options.masksPeople)
                return Finding(
                    id: id, title: title, status: .attention,
                    summary: "Activation Lock is on, linked to the Apple ID signed in here (\(email)).",
                    details: ["While it's on, only that Apple ID can erase and reactivate this Mac."],
                    advice: "If this is the seller's Apple ID, they must turn off Find My and sign out before you "
                        + "pay. If it's your own Apple ID, you can ignore this.")
            }
            return Finding(
                id: id, title: title, status: .problem,
                summary: "Activation Lock is on, but no Apple ID with Find My is signed in on this user account.",
                details: ["The Mac is locked to an Apple ID: maybe another user account on this Mac, maybe a "
                          + "previous owner. After erasing, it will ask for that Apple ID and password."],
                advice: "Don't pay until the seller removes the Mac from their Apple ID (Find My › Devices › "
                    + "Remove This Device) and this check shows Activation Lock off.")
        default:
            return Finding(id: id, title: title, status: .unverified,
                           summary: "Unfamiliar Activation Lock status: \(status).")
        }
    }
}

/// Is a company or school managing this Mac right now?
public struct MDMEnrollmentCheck: Check {
    public let id = "ownership.mdm"
    public let title = "Company management (MDM)"

    public init() {}

    public func run(in context: CheckContext) -> Finding? {
        let result = context.run(Tool.profiles, ["status", "-type", "enrollment"])
        var values: [String: String] = [:]
        for line in result.stdout.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: ":", maxSplits: 1)
            guard parts.count == 2 else { continue }
            values[parts[0].trimmingCharacters(in: .whitespaces)] = parts[1].trimmingCharacters(in: .whitespaces)
        }
        guard result.succeeded, let automated = values["Enrolled via DEP"], let enrolled = values["MDM enrollment"] else {
            return Finding(id: id, title: title, status: .unverified,
                           summary: "Couldn't read the company-management status.",
                           details: result.combinedOutput.isEmpty ? [] : [result.combinedOutput])
        }

        let details = ["Enrolled via DEP: \(automated)", "MDM enrollment: \(enrolled)"]
        if automated.hasPrefix("Yes") {
            return Finding(
                id: id, title: title, status: .problem,
                summary: "This Mac is registered to an organization and managed by it.",
                details: details,
                advice: "Don't buy. A Mac registered through Apple Business or School Manager puts itself back "
                    + "under the organization's control after every erase. Only that organization can release it.")
        }
        if enrolled.hasPrefix("Yes") {
            return Finding(
                id: id, title: title, status: .problem,
                summary: "A company or school is managing this Mac right now (MDM).",
                details: details,
                advice: "Ask the seller to have the organization release it. After a fresh erase, this check must "
                    + "show No.")
        }
        return Finding(id: id, title: title, status: .good,
                       summary: "Not enrolled in company or school management.", details: details)
    }
}

/// Asks Apple whether an organization has claimed this Mac in Apple Business or School Manager.
/// Catches Macs that are claimed but not enrolled yet. Needs admin rights.
public struct OrganizationClaimCheck: Check {
    public let id = "ownership.organizationClaim"
    public let title = "Claimed by an organization"

    public init() {}

    public func run(in context: CheckContext) -> Finding? {
        guard context.isRoot else {
            return Finding(
                id: id, title: title, status: .unverified,
                summary: "Needs admin rights to ask Apple whether an organization has claimed this Mac.",
                advice: context.options.adminAdvice)
        }
        let result = context.run(Tool.profiles, ["show", "-type", "enrollment"])
        let text = result.combinedOutput

        if let match = text.firstMatch(of: /OrganizationName\s*=\s*"?([^";\n]+?)"?\s*;/) {
            let organization = String(match.1)
            return Finding(
                id: id, title: title, status: .problem,
                summary: "Apple says this Mac belongs to an organization: \(organization).",
                details: ["When it's set up or erased, it will put itself under \(organization)'s management."],
                advice: "Don't buy unless \(organization) confirms in writing that it has released this Mac from "
                    + "Apple Business or School Manager.")
        }
        if text.contains("Client is not DEP enabled") || text.contains("(null)") {
            return Finding(id: id, title: title, status: .good,
                           summary: "Apple has no organization registered for this Mac.")
        }
        return Finding(
            id: id, title: title, status: .unverified,
            summary: "Couldn't get an answer from Apple.",
            details: text.isEmpty ? [] : [String(text.prefix(200))],
            advice: "Make sure the Mac is online, then try again later (Apple limits how often it can be asked).")
    }
}

public struct AppleIDCheck: Check {
    public let id = "ownership.appleID"
    public let title = "Apple ID on this user account"

    public init() {}

    public func run(in context: CheckContext) -> Finding? {
        switch AppleIDLookup.read(context) {
        case .none:
            return Finding(id: id, title: title, status: .good,
                           summary: "No Apple ID is signed in on this user account.",
                           details: ["This only covers the user account you're logged into now."])
        case .unreadable(let reason):
            return Finding(id: id, title: title, status: .unverified,
                           summary: "Couldn't read the iCloud settings of this user account.",
                           details: reason.isEmpty ? [] : [reason])
        case .accounts(let accounts):
            let account = accounts[0]
            let email = Mask.email(account.email, redact: context.options.masksPeople)
            let findMy = account.findMyEnabled
                ? "Find My Mac is on for this Apple ID." : "Find My Mac is off for this Apple ID."
            if account.isManaged {
                return Finding(
                    id: id, title: title, status: .problem,
                    summary: "Signed in with a company-managed Apple ID (\(email)).",
                    details: ["Managed Apple IDs belong to an organization.", findMy],
                    advice: "This Mac is probably company property. Check the company-management results, and "
                        + "don't buy without proof that the organization released it.")
            }
            return Finding(
                id: id, title: title, status: .attention,
                summary: "Signed in to iCloud as \(email).",
                details: [findMy],
                advice: "If this is the seller's Apple ID, they must sign out before you pay. Best: have them erase "
                    + "the Mac and set it up fresh in front of you. If it's your own Apple ID, you can ignore this.")
        }
    }
}

/// Extra or hidden user accounts can give someone else a way in.
public struct UserAccountsCheck: Check {
    public let id = "ownership.accounts"
    public let title = "User accounts"

    private static let builtInAccounts: Set<String> = ["root", "daemon", "nobody", "Guest"]
    /// macOS gives people UIDs from 501 up. Lower non-system IDs are hidden from the login window.
    private static let firstRegularUID = 501

    public init() {}

    public func run(in context: CheckContext) -> Finding? {
        let result = context.run(Tool.dscl, [".", "-list", "/Users", "UniqueID"])
        guard result.succeeded else {
            return Finding(id: id, title: title, status: .unverified, summary: "Couldn't list the user accounts.")
        }

        let people: [(name: String, uid: Int)] = result.stdout.split(whereSeparator: \.isNewline).compactMap { line in
            let columns = line.split(whereSeparator: \.isWhitespace)
            guard columns.count >= 2, let uid = Int(columns[columns.count - 1]) else { return nil }
            let name = String(columns[0])
            guard !name.hasPrefix("_"), !Self.builtInAccounts.contains(name) else { return nil }
            return (name, uid)
        }
        guard !people.isEmpty else {
            return Finding(id: id, title: title, status: .unverified, summary: "Couldn't find any user accounts.")
        }

        let maskNames = context.options.masksPeople
        let regular = people.filter { $0.uid >= Self.firstRegularUID }
        let hidden = people.filter { $0.uid < Self.firstRegularUID }
        var details = hidden.map {
            "Hidden account: \(Mask.name($0.name, redact: maskNames)) (ID \($0.uid)). Hidden accounts are often "
                + "created by company management or for remote access."
        }
        if regular.count > 1 {
            details.append("Accounts: " + regular.map { Mask.name($0.name, redact: maskNames) }.joined(separator: ", "))
        }

        if !hidden.isEmpty {
            return Finding(id: id, title: title, status: .problem, summary: "Found a hidden user account.",
                           details: details,
                           advice: "Hidden accounts can give someone else a way in. Have the Mac erased and set up "
                               + "fresh before you pay.")
        }
        if regular.count > 1 {
            return Finding(id: id, title: title, status: .attention,
                           summary: "\(regular.count) user accounts on this Mac.", details: details,
                           advice: "A properly reset Mac only has the account you create. Ask the seller to erase it "
                               + "(Erase All Content and Settings) in front of you.")
        }
        return Finding(id: id, title: title, status: .good, summary: "Only one user account on this Mac.")
    }
}
