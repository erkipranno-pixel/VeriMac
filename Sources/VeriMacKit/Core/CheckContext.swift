import Foundation

/// Read-only access to the file system, abstracted for tests.
public protocol FileInspecting {
    /// File names in a directory: empty if the directory doesn't exist, nil if it can't be read.
    func contentsOfDirectory(_ path: String) -> [String]?
    var isRoot: Bool { get }
    /// Home folder of the person running the scan (the real user, even under sudo).
    var userHomeDirectory: String { get }
}

public struct LocalFileInspector: FileInspecting {
    public init() {}

    public func contentsOfDirectory(_ path: String) -> [String]? {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) else { return [] }
        guard isDirectory.boolValue else { return nil }
        return try? FileManager.default.contentsOfDirectory(atPath: path)
    }

    public var isRoot: Bool { getuid() == 0 }

    public var userHomeDirectory: String {
        if isRoot,
           let sudoUser = ProcessInfo.processInfo.environment["SUDO_USER"],
           let home = FileManager.default.homeDirectory(forUser: sudoUser) {
            return home.path
        }
        return NSHomeDirectory()
    }
}

public struct ScanOptions: Sendable {
    public static let commandLineAdminAdvice = "Run the scan again with: sudo verimac"

    /// Hide serial numbers, account names and emails, e.g. before sharing a report online.
    public var redact: Bool
    /// Hide account names and emails but keep the serial number. The app always does this: it runs on the
    /// seller's Mac, and the buyer needs the serial, not the seller's names or Apple ID.
    public var hidePeople: Bool
    /// What checks that need admin rights tell the buyer to do. The app says "click Full Scan" instead.
    public var adminAdvice: String

    /// Whether names and emails are fully hidden.
    public var masksPeople: Bool { redact || hidePeople }

    public init(redact: Bool = false, hidePeople: Bool = false,
                adminAdvice: String = ScanOptions.commandLineAdminAdvice) {
        self.redact = redact
        self.hidePeople = hidePeople
        self.adminAdvice = adminAdvice
    }
}

/// Everything a check needs: cached command output, files and options.
/// Commands are cached so several checks can share one slow `system_profiler` call.
public final class CheckContext {
    public let options: ScanOptions
    private let runner: CommandRunning
    private let files: FileInspecting
    private var commandCache: [String: CommandResult] = [:]
    private var profilerCache: [String: [[String: Any]]?] = [:]

    public init(runner: CommandRunning, files: FileInspecting, options: ScanOptions = ScanOptions()) {
        self.runner = runner
        self.files = files
        self.options = options
    }

    public func run(_ executable: String, _ arguments: [String] = []) -> CommandResult {
        let key = ([executable] + arguments).joined(separator: " ")
        if let cached = commandCache[key] { return cached }
        let result = runner.run(executable, arguments)
        commandCache[key] = result
        return result
    }

    /// Items of `system_profiler -json <dataType>`, or nil when the report can't be read.
    public func profilerItems(_ dataType: String) -> [[String: Any]]? {
        if let cached = profilerCache[dataType] { return cached }
        let result = run(Tool.systemProfiler, ["-json", dataType])
        var items: [[String: Any]]?
        if result.succeeded,
           let object = try? JSONSerialization.jsonObject(with: Data(result.stdout.utf8)) as? [String: Any] {
            items = object[dataType] as? [[String: Any]]
        }
        profilerCache[dataType] = .some(items)
        return items
    }

    /// The "Hardware Overview" section of System Information.
    public var hardware: [String: Any]? { profilerItems("SPHardwareDataType")?.first }

    public func hardwareValue(_ key: String) -> String? {
        guard let value = hardware?[key] as? String else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// True on Macs with an Apple chip, even if this tool runs under Rosetta.
    public var isAppleSilicon: Bool {
        run(Tool.sysctl, ["-n", "hw.optional.arm64"]).output == "1"
    }

    public var isLaptop: Bool {
        hardwareValue("machine_name")?.contains("MacBook") ?? false
    }

    public var isRoot: Bool { files.isRoot }
    public var userHomeDirectory: String { files.userHomeDirectory }

    public func contentsOfDirectory(_ path: String) -> [String]? {
        files.contentsOfDirectory(path)
    }
}
