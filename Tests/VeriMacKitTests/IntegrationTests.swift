import Foundation
import Testing
@testable import VeriMacKit

/// These run real (harmless) system programs to prove the process layer works.
@Suite("Running real programs")
struct ProcessCommandRunnerTests {
    private let runner = ProcessCommandRunner(timeout: 10)

    @Test func capturesStandardOutput() {
        let result = runner.run("/bin/echo", ["hello"])
        #expect(result.succeeded)
        #expect(result.output == "hello")
    }

    @Test func capturesErrorsAndExitCode() {
        let result = runner.run("/bin/ls", ["/definitely/not/here"])
        #expect(!result.succeeded)
        #expect(result.stderr.contains("No such file"))
    }

    @Test func missingProgramIsReportedNotCrashed() {
        let result = runner.run("/usr/bin/not-a-real-tool", [])
        #expect(result.exitCode == 127)
    }

    @Test func largeOutputDoesNotDeadlock() {
        // Far more than a pipe's 64 KB buffer.
        let result = runner.run("/usr/bin/seq", ["1", "200000"])
        #expect(result.succeeded)
        #expect(result.stdout.hasSuffix("200000\n"))
    }

    @Test func hangingProgramIsStoppedByTheTimeout() {
        let start = Date()
        let result = ProcessCommandRunner(timeout: 0.5).run("/bin/sleep", ["30"])
        #expect(result.exitCode == 124)
        #expect(Date().timeIntervalSince(start) < 10)
    }

    @Test func outputIsInEnglishWhateverTheUsersLanguage() {
        let result = runner.run("/usr/bin/env", [])
        #expect(result.stdout.contains("LC_ALL=C"))
    }
}

@Suite("Reading folders")
struct LocalFileInspectorTests {
    private let files = LocalFileInspector()

    @Test func missingFolderIsEmpty() {
        #expect(files.contentsOfDirectory("/definitely/not/here") == [])
    }

    @Test func fileInsteadOfFolderIsUnreadable() {
        #expect(files.contentsOfDirectory("/etc/hosts") == nil)
    }

    @Test func realFolderIsListed() {
        #expect(files.contentsOfDirectory("/System")?.contains("Library") == true)
    }

    @Test func homeFolderIsKnown() {
        #expect(!files.userHomeDirectory.isEmpty)
    }
}

@Suite("Check context")
struct CheckContextTests {
    @Test func eachCommandRunsOnlyOnce() {
        let runner = FakeRunner()
        runner.stub(Tool.csrutil, "status", output: "x")
        let context = makeContext(runner)
        _ = context.run(Tool.csrutil, ["status"])
        _ = context.run(Tool.csrutil, ["status"])
        #expect(runner.calls.count == 1)
    }

    @Test func brokenSystemInformationIsTreatedAsUnreadable() {
        let runner = FakeRunner()
        runner.stub(Tool.systemProfiler, "-json", "SPHardwareDataType", output: "{ not json")
        let context = makeContext(runner)
        #expect(context.profilerItems("SPHardwareDataType") == nil)
        #expect(context.hardware == nil)
        _ = context.profilerItems("SPHardwareDataType")
        #expect(runner.calls.count == 1)
    }

    @Test func blankHardwareValuesCountAsMissing() {
        let runner = FakeRunner()
        runner.stubHardware(Fixtures.hardware(Fixtures.intelHardware, set: ["serial_number": "  "]))
        #expect(makeContext(runner).hardwareValue("serial_number") == nil)
    }
}
