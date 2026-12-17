public enum CLIError: Error, Equatable, CustomStringConvertible {
    case unknownOption(String)
    case missingValue(String)
    case unknownCheck(String)

    public var description: String {
        switch self {
        case .unknownOption(let option): "Unknown option: \(option)"
        case .missingValue(let option): "\(option) needs a value"
        case .unknownCheck(let id): "Unknown check: \(id)"
        }
    }
}

/// Command-line options of `verimac`.
public struct CLIOptions: Equatable, Sendable {
    public enum Action: Equatable, Sendable {
        case scan
        case help
        case version
    }

    public var action: Action = .scan
    public var json = false
    public var redact = false
    public var color = true
    /// Run only these checks (used by the app for its full scan).
    public var onlyCheckIDs: [String]?

    public init() {}

    public static func parse(
        _ arguments: [String],
        knownCheckIDs: [String] = Scanner.defaultChecks.map(\.id)
    ) throws -> CLIOptions {
        var options = CLIOptions()
        var remaining = arguments[...]
        while let argument = remaining.popFirst() {
            switch argument {
            case "--json": options.json = true
            case "--redact": options.redact = true
            case "--no-color": options.color = false
            case "--version": options.action = .version
            case "-h", "--help": options.action = .help
            case "--only":
                guard let value = remaining.popFirst() else { throw CLIError.missingValue("--only") }
                options.onlyCheckIDs = try checkIDs(value, known: knownCheckIDs)
            case let flag where flag.hasPrefix("--only="):
                options.onlyCheckIDs = try checkIDs(String(flag.dropFirst("--only=".count)), known: knownCheckIDs)
            default:
                throw CLIError.unknownOption(argument)
            }
        }
        return options
    }

    private static func checkIDs(_ value: String, known: [String]) throws -> [String] {
        let ids = value.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !ids.isEmpty else { throw CLIError.missingValue("--only") }
        if let unknown = ids.first(where: { !known.contains($0) }) { throw CLIError.unknownCheck(unknown) }
        return ids
    }
}
