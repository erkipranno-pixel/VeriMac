import Foundation

public struct SIPCheck: Check {
    public let id = "security.sip"
    public let title = "System Integrity Protection"

    public init() {}

    public func run(in context: CheckContext) -> Finding? {
        let result = context.run(Tool.csrutil, ["status"])
        let text = result.output.lowercased()
        guard result.succeeded, text.contains("system integrity protection status") else {
            return Finding(id: id, title: title, status: .unverified, summary: "Couldn't read the protection status.")
        }
        if text.contains("custom configuration") || text.contains("disabled") {
            return Finding(
                id: id, title: title, status: .problem,
                summary: "System Integrity Protection is turned off or weakened.",
                details: [result.output],
                advice: "This protection is often turned off on hacked or tampered Macs. Ask the seller to turn it back "
                    + "on (in Recovery, run: csrutil enable), then scan again.")
        }
        if text.contains("enabled") {
            return Finding(id: id, title: title, status: .good, summary: "On.")
        }
        return Finding(id: id, title: title, status: .unverified, summary: "Unfamiliar protection status.",
                       details: [result.output])
    }
}

/// macOS keeps its system files on a sealed, read-only volume. A broken seal means they may have been modified.
public struct SealedSystemCheck: Check {
    public let id = "security.sealedSystem"
    public let title = "Sealed system files"

    public init() {}

    public func run(in context: CheckContext) -> Finding? {
        let result = context.run(Tool.csrutil, ["authenticated-root", "status"])
        let text = result.output.lowercased()
        guard result.succeeded, text.contains("authenticated root status") else {
            return Finding(id: id, title: title, status: .unverified, summary: "Couldn't read the system seal status.")
        }
        if text.contains("disabled") {
            return Finding(
                id: id, title: title, status: .problem,
                summary: "The macOS system files are not sealed, so they may have been modified.",
                advice: "Have the seller erase the Mac and reinstall macOS, then scan again.")
        }
        if text.contains("enabled") {
            return Finding(id: id, title: title, status: .good, summary: "The macOS system files are sealed and unmodified.")
        }
        return Finding(id: id, title: title, status: .unverified, summary: "Unfamiliar seal status.",
                       details: [result.output])
    }
}

public struct GatekeeperCheck: Check {
    public let id = "security.gatekeeper"
    public let title = "Gatekeeper (app safety check)"

    public init() {}

    public func run(in context: CheckContext) -> Finding? {
        // spctl exits with an error code when Gatekeeper is off, so read the text either way.
        let text = context.run(Tool.spctl, ["--status"]).combinedOutput.lowercased()
        if text.contains("assessments enabled") {
            return Finding(id: id, title: title, status: .good, summary: "On.")
        }
        if text.contains("assessments disabled") {
            return Finding(
                id: id, title: title, status: .attention,
                summary: "Gatekeeper is off, so macOS doesn't check apps before opening them.",
                advice: "Not proof of anything bad, but unusual. After buying, turn it back on (in Terminal: "
                    + "sudo spctl --master-enable).")
        }
        return Finding(id: id, title: title, status: .unverified, summary: "Couldn't read the Gatekeeper status.")
    }
}

/// Intel Macs only: a firmware password blocks Recovery and reinstalling macOS.
public struct FirmwarePasswordCheck: Check {
    public let id = "security.firmwarePassword"
    public let title = "Firmware password"

    public init() {}

    public func run(in context: CheckContext) -> Finding? {
        guard !context.isAppleSilicon else { return nil }
        guard context.isRoot else {
            return Finding(id: id, title: title, status: .unverified,
                           summary: "Needs admin rights to check for a firmware password.",
                           advice: context.options.adminAdvice)
        }
        let text = context.run(Tool.firmwarepasswd, ["-check"]).combinedOutput.lowercased()
        if text.contains("password enabled: yes") {
            return Finding(
                id: id, title: title, status: .problem,
                summary: "A firmware password is set.",
                details: ["Without it you can't start from Recovery, erase the Mac or reinstall macOS."],
                advice: "The seller must remove it before you pay (in Recovery: Utilities › Startup Security Utility).")
        }
        if text.contains("password enabled: no") {
            return Finding(id: id, title: title, status: .good, summary: "No firmware password is set.")
        }
        return Finding(id: id, title: title, status: .unverified, summary: "Couldn't read the firmware password status.")
    }
}
