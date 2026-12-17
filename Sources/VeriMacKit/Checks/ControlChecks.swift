import Foundation

public struct ConfigurationProfilesCheck: Check {
    public let id = "control.profiles"
    public let title = "Configuration profiles"

    public init() {}

    public func run(in context: CheckContext) -> Finding? {
        guard let items = context.profilerItems("SPConfigurationProfileDataType") else {
            return Finding(id: id, title: title, status: .unverified,
                           summary: "Couldn't read the installed configuration profiles.")
        }

        // Profiles are usually grouped (device / user); fall back to treating each item as a profile.
        let profiles = items.flatMap { ($0["_items"] as? [[String: Any]]) ?? [$0] }
        guard !profiles.isEmpty else {
            return Finding(id: id, title: title, status: .good, summary: "No configuration profiles are installed.")
        }

        let details = profiles.map { profile -> String in
            let name = (profile["_name"] as? String) ?? "Unnamed profile"
            let organization = profile.first { $0.key.lowercased().contains("organization") }?.value as? String
            return organization.map { "\(name) (from \($0))" } ?? name
        }
        let advice = "Profiles can change settings, send traffic through a VPN or install certificates. A freshly "
            + "reset Mac has none. Ask the seller what they are, or have the Mac erased."

        if profiles.contains(where: Self.containsManagementPayload) {
            return Finding(id: id, title: title, status: .problem,
                           summary: "A device-management (MDM) profile is installed.", details: details, advice: advice)
        }
        let count = profiles.count
        return Finding(id: id, title: title, status: .attention,
                       summary: "\(count) configuration profile\(count == 1 ? " is" : "s are") installed.",
                       details: details, advice: advice)
    }

    private static func containsManagementPayload(_ value: Any) -> Bool {
        switch value {
        case let string as String: string == "com.apple.mdm"
        case let dictionary as [String: Any]: dictionary.values.contains(where: containsManagementPayload)
        case let array as [Any]: array.contains(where: containsManagementPayload)
        default: false
        }
    }
}

/// Remote-control apps, management agents and built-in sharing services.
public struct RemoteAccessCheck: Check {
    public let id = "control.remoteAccess"
    public let title = "Remote access"

    /// Built-in services that let someone log in or watch the screen over the network.
    private static let sharingPorts: [(port: Int, service: String)] = [
        (22, "Remote Login (SSH)"),
        (5900, "Screen Sharing or Remote Management"),
        (3283, "Remote Management (Apple Remote Desktop)"),
    ]

    public init() {}

    public func run(in context: CheckContext) -> Finding? {
        let network = context.run(Tool.netstat, ["-an", "-p", "tcp"])
        let processes = context.run(Tool.ps, ["-axo", "comm="])
        guard network.succeeded || processes.succeeded else {
            return Finding(id: id, title: title, status: .unverified,
                           summary: "Couldn't list running programs or network services.")
        }

        var redFlags: [String] = []
        var cautions: [String] = []
        var gaps: [String] = []
        var running = Set<String>()

        if processes.succeeded {
            for path in processes.stdout.split(whereSeparator: \.isNewline).map(String.init)
            where !KnownSoftware.isAppleSystemPath(path) {
                guard let tool = KnownSoftware.firstMatch(path), !running.contains(tool.name) else { continue }
                running.insert(tool.name)
                redFlags.append("Running: \(tool.name) (\(tool.kind.label)).")
            }
        } else {
            gaps.append("Couldn't list running programs.")
        }

        if network.succeeded {
            let open = Self.externallyListeningPorts(network.stdout)
            for (port, service) in Self.sharingPorts where open.contains(port) {
                cautions.append("\(service) is turned on.")
            }
        } else {
            gaps.append("Couldn't list network services.")
        }

        let appFolders = ["/Applications", "\(context.userHomeDirectory)/Applications"]
        let apps = appFolders.flatMap { context.contentsOfDirectory($0) ?? [] }.filter { $0.hasSuffix(".app") }
        var installed = Set<String>()
        for app in apps {
            guard let tool = KnownSoftware.firstMatch(app), !running.contains(tool.name),
                  !installed.contains(tool.name) else { continue }
            installed.insert(tool.name)
            cautions.append("Installed but not running: \(tool.name) (\(tool.kind.label)).")
        }

        if !redFlags.isEmpty {
            return Finding(
                id: id, title: title, status: .problem,
                summary: "Remote-control or device-management software is running.",
                details: redFlags + cautions + gaps,
                advice: "Someone else may be able to see or control this Mac. Have the seller erase it and set it up "
                    + "fresh in front of you, then scan again.")
        }
        if !cautions.isEmpty {
            return Finding(
                id: id, title: title, status: .attention,
                summary: "Remote access to this Mac is possible.",
                details: cautions + gaps,
                advice: "Turn off Remote Login, Screen Sharing and Remote Management in System Settings › General › "
                    + "Sharing, and remove remote-control apps you don't need.")
        }
        if !gaps.isEmpty {
            return Finding(id: id, title: title, status: .unverified,
                           summary: "Only part of the remote-access check could run.", details: gaps)
        }
        return Finding(id: id, title: title, status: .good,
                       summary: "No remote-control software or remote-access services found.")
    }

    /// Ports with a listener reachable from other computers (loopback and link-local are ignored).
    static func externallyListeningPorts(_ netstatOutput: String) -> Set<Int> {
        var ports = Set<Int>()
        for line in netstatOutput.split(whereSeparator: \.isNewline) where line.contains("LISTEN") {
            let columns = line.split(whereSeparator: \.isWhitespace)
            guard columns.count >= 4, let dot = columns[3].lastIndex(of: ".") else { continue }
            let local = columns[3]
            let host = local[..<dot]
            guard let port = Int(local[local.index(after: dot)...]) else { continue }
            if host.hasPrefix("127.") || host == "::1" || host.lowercased().hasPrefix("fe80") { continue }
            ports.insert(port)
        }
        return ports
    }
}

/// Programs set to start automatically in the background.
public struct BackgroundItemsCheck: Check {
    public let id = "control.backgroundItems"
    public let title = "Background services"
    private let maxListed = 15

    public init() {}

    public func run(in context: CheckContext) -> Finding? {
        let folders = ["/Library/LaunchDaemons", "/Library/LaunchAgents",
                       "\(context.userHomeDirectory)/Library/LaunchAgents"]
        let listings = folders.map { (folder: $0, names: context.contentsOfDirectory($0)) }
        guard listings.contains(where: { $0.names != nil }) else {
            return Finding(id: id, title: title, status: .unverified, summary: "Couldn't read the background-service folders.")
        }

        let items = listings.flatMap { $0.names ?? [] }
            .filter { $0.hasSuffix(".plist") && !$0.hasPrefix("com.apple.") }
            .map { String($0.dropLast(".plist".count)) }
            .sorted()
        let unreadable = listings.filter { $0.names == nil }.map { "Couldn't read \($0.folder)." }

        let known = items.compactMap { item in KnownSoftware.firstMatch(item).map { (item, $0) } }
        if !known.isEmpty {
            return Finding(
                id: id, title: title, status: .problem,
                summary: "Remote-control or device-management software starts automatically.",
                details: known.map { "\($0.0): \($0.1.name) (\($0.1.kind.label))" } + unreadable,
                advice: "Someone else may be able to control this Mac. Have it erased and set up fresh before you pay.")
        }
        if !items.isEmpty {
            var details = Array(items.prefix(maxListed))
            if items.count > maxListed { details.append("…and \(items.count - maxListed) more") }
            return Finding(
                id: id, title: title, status: .attention,
                summary: "\(items.count) third-party background service\(items.count == 1 ? "" : "s") start automatically.",
                details: details + unreadable,
                advice: "Not necessarily bad: many apps install these. But a freshly reset Mac has none, so ask the "
                    + "seller what they are, or have the Mac erased.")
        }
        if !unreadable.isEmpty {
            return Finding(id: id, title: title, status: .unverified,
                           summary: "Only some background-service folders could be read.", details: unreadable)
        }
        return Finding(id: id, title: title, status: .good, summary: "No third-party background services.")
    }
}
