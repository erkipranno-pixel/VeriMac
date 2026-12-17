import Foundation
import VeriMacKit

/// Runs the checks that need admin rights through macOS's own password dialog.
/// Only those two checks run elevated; everything else runs as the logged-in user.
public enum AdminScan {
    public static let checkIDs = ["ownership.organizationClaim", "security.firmwarePassword"]

    public static let prompt = "VeriMac needs an administrator password to ask Apple whether an organization "
        + "owns this Mac, and to check for a firmware password."

    public enum Outcome: Sendable {
        case report(Report)
        case cancelled
        case failed(String)
    }

    /// Exit code 1 only means "red flags found", so it's turned into success; real errors (2+) still fail.
    public static func shellCommand(toolPath: String) -> String {
        "\(shellQuoted(toolPath)) --json --only \(checkIDs.joined(separator: ",")) || [ $? -eq 1 ]"
    }

    public static func appleScript(toolPath: String) -> String {
        "do shell script \(appleScriptQuoted(shellCommand(toolPath: toolPath))) "
            + "with prompt \(appleScriptQuoted(prompt)) "
            + "with administrator privileges without altering line endings"
    }

    /// Blocks until the buyer answers the password dialog and the checks finish.
    public static func run(toolPath: String, runner: CommandRunning = ProcessCommandRunner(timeout: 300)) -> Outcome {
        interpret(runner.run("/usr/bin/osascript", ["-e", appleScript(toolPath: toolPath)]))
    }

    public static func interpret(_ result: CommandResult) -> Outcome {
        if result.succeeded {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            guard let report = try? decoder.decode(Report.self, from: Data(result.stdout.utf8)) else {
                return .failed("The full scan returned something unexpected.")
            }
            return .report(report)
        }
        let message = result.combinedOutput
        if message.contains("(-128)") || message.localizedCaseInsensitiveContains("user canceled") {
            return .cancelled
        }
        return .failed(message.isEmpty ? "The full scan stopped with error code \(result.exitCode)." : message)
    }

    static func shellQuoted(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    static func appleScriptQuoted(_ text: String) -> String {
        "\"" + text.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
}
