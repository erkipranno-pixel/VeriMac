import Foundation

public struct CommandResult: Equatable, Sendable {
    public let exitCode: Int32
    public let stdout: String
    public let stderr: String

    public init(exitCode: Int32, stdout: String, stderr: String) {
        self.exitCode = exitCode
        self.stdout = stdout
        self.stderr = stderr
    }

    public var succeeded: Bool { exitCode == 0 }

    /// stdout with surrounding whitespace removed.
    public var output: String { stdout.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// stdout and stderr together, for tools that print answers on either stream.
    public var combinedOutput: String {
        (stdout + "\n" + stderr).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func success(_ stdout: String) -> CommandResult {
        CommandResult(exitCode: 0, stdout: stdout, stderr: "")
    }

    public static func failure(_ stderr: String = "", code: Int32 = 1) -> CommandResult {
        CommandResult(exitCode: code, stdout: "", stderr: stderr)
    }
}

/// Runs a system tool. Abstracted so checks can be tested with recorded output.
public protocol CommandRunning {
    func run(_ executable: String, _ arguments: [String]) -> CommandResult
}

/// Absolute paths of every tool the scanner uses. Absolute paths mean a seller can't
/// shadow a tool with a fake one earlier in PATH.
public enum Tool {
    public static let systemProfiler = "/usr/sbin/system_profiler"
    public static let profiles = "/usr/bin/profiles"
    public static let csrutil = "/usr/bin/csrutil"
    public static let spctl = "/usr/sbin/spctl"
    public static let nvram = "/usr/sbin/nvram"
    public static let sysctl = "/usr/sbin/sysctl"
    public static let kmutil = "/usr/bin/kmutil"
    public static let netstat = "/usr/sbin/netstat"
    public static let ps = "/bin/ps"
    public static let dscl = "/usr/bin/dscl"
    public static let defaults = "/usr/bin/defaults"
    public static let firmwarepasswd = "/usr/sbin/firmwarepasswd"
    public static let swVers = "/usr/bin/sw_vers"
}

/// Runs real processes, with a timeout so one hanging tool can't stall the whole scan.
public struct ProcessCommandRunner: CommandRunning {
    public var timeout: TimeInterval

    public init(timeout: TimeInterval = 60) {
        self.timeout = timeout
    }

    public func run(_ executable: String, _ arguments: [String]) -> CommandResult {
        guard FileManager.default.isExecutableFile(atPath: executable) else {
            return .failure("\(executable) not found", code: 127)
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        // Same wording on every Mac, whatever language the seller uses.
        var environment = ProcessInfo.processInfo.environment
        environment["LC_ALL"] = "C"
        process.environment = environment

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }

        do {
            try process.run()
        } catch {
            return .failure("could not start \(executable): \(error.localizedDescription)", code: 126)
        }

        // Read both pipes in the background so a chatty tool can't fill a pipe and block.
        let collector = OutputCollector()
        let readers = DispatchGroup()
        let stdoutHandle = stdoutPipe.fileHandleForReading
        let stderrHandle = stderrPipe.fileHandleForReading
        DispatchQueue.global().async(group: readers) {
            collector.setStdout(stdoutHandle.readDataToEndOfFile())
        }
        DispatchQueue.global().async(group: readers) {
            collector.setStderr(stderrHandle.readDataToEndOfFile())
        }

        if finished.wait(timeout: .now() + timeout) == .timedOut {
            process.terminate()
            _ = finished.wait(timeout: .now() + 2)
            _ = readers.wait(timeout: .now() + 2)
            return .failure("\(executable) timed out after \(Int(timeout))s", code: 124)
        }
        readers.wait()

        return CommandResult(
            exitCode: process.terminationStatus,
            stdout: String(decoding: collector.stdout, as: UTF8.self),
            stderr: String(decoding: collector.stderr, as: UTF8.self)
        )
    }
}

private final class OutputCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var out = Data()
    private var err = Data()

    var stdout: Data { lock.withLock { out } }
    var stderr: Data { lock.withLock { err } }

    func setStdout(_ data: Data) { lock.withLock { out = data } }
    func setStderr(_ data: Data) { lock.withLock { err = data } }
}
