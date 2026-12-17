import Foundation
import VeriMacKit

let usage = """
    verimac \(Scanner.version): checks a used Mac for signs that it's fake, locked or controlled by someone else.

    Usage: verimac [options]
           sudo verimac [options]    full scan (asks Apple about organization ownership,
                                          checks the firmware password on Intel Macs)

    Options:
      --json             Print the report as JSON
      --redact           Hide serial number, account names and emails (for sharing the report)
      --no-color         Plain text without colors
      --only ID[,ID…]    Run only these checks (ids as in the JSON report)
      --version          Print the version
      -h, --help         Show this help

    Exit status: 0 = no red flags, 1 = red flags found, 2 = usage error.
    """

func printError(_ message: String) {
    FileHandle.standardError.write(Data((message + "\n").utf8))
}

let options: CLIOptions
do {
    options = try CLIOptions.parse(Array(CommandLine.arguments.dropFirst()))
} catch {
    printError("\(error)\n\n\(usage)")
    exit(2)
}

switch options.action {
case .help:
    print(usage)
    exit(0)
case .version:
    print(Scanner.version)
    exit(0)
case .scan:
    break
}

let useColor = options.color && isatty(STDOUT_FILENO) == 1 && ProcessInfo.processInfo.environment["NO_COLOR"] == nil
let showProgress = isatty(STDERR_FILENO) == 1

let context = CheckContext(
    runner: ProcessCommandRunner(),
    files: LocalFileInspector(),
    options: ScanOptions(redact: options.redact))
let checks = options.onlyCheckIDs.map(Scanner.checks(withIDs:)) ?? Scanner.defaultChecks

let report = Scanner.scan(context, checks: checks, progress: { check in
    if showProgress {
        FileHandle.standardError.write(Data("\r\u{1B}[2KChecking \(check.title)…".utf8))
    }
})
if showProgress {
    FileHandle.standardError.write(Data("\r\u{1B}[2K".utf8))
}

if options.json {
    do {
        FileHandle.standardOutput.write(try report.jsonData())
        print()
    } catch {
        printError("Couldn't encode the report: \(error.localizedDescription)")
        exit(2)
    }
} else {
    print(TextRenderer(useColor: useColor).render(report))
}

exit(report.verdict == .redFlags ? 1 : 0)
