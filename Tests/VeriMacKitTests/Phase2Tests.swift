import Foundation
import Testing
@testable import VeriMacKit

@Suite("Command-line options")
struct CLIOptionsTests {
    private let known = ["a.one", "b.two"]

    @Test func defaultsToAColorTextScan() throws {
        let options = try CLIOptions.parse([], knownCheckIDs: known)
        #expect(options.action == .scan)
        #expect(!options.json && !options.redact && options.color)
        #expect(options.onlyCheckIDs == nil)
    }

    @Test func readsFlags() throws {
        let options = try CLIOptions.parse(["--json", "--redact", "--no-color"], knownCheckIDs: known)
        #expect(options.json && options.redact && !options.color)
    }

    @Test func readsChecksToRunInBothSpellings() throws {
        #expect(try CLIOptions.parse(["--only", "a.one,b.two"], knownCheckIDs: known).onlyCheckIDs == ["a.one", "b.two"])
        #expect(try CLIOptions.parse(["--only=b.two"], knownCheckIDs: known).onlyCheckIDs == ["b.two"])
    }

    @Test func helpAndVersion() throws {
        #expect(try CLIOptions.parse(["-h"], knownCheckIDs: known).action == .help)
        #expect(try CLIOptions.parse(["--version"], knownCheckIDs: known).action == .version)
    }

    @Test func rejectsMistakes() {
        #expect(throws: CLIError.missingValue("--only")) { try CLIOptions.parse(["--only"], knownCheckIDs: known) }
        #expect(throws: CLIError.unknownCheck("c.three")) {
            try CLIOptions.parse(["--only", "a.one,c.three"], knownCheckIDs: known)
        }
        #expect(throws: CLIError.unknownOption("--bogus")) { try CLIOptions.parse(["--bogus"], knownCheckIDs: known) }
    }

    @Test func errorsExplainThemselves() {
        #expect(CLIError.unknownCheck("x").description.contains("x"))
    }
}

@Suite("Scanner, Phase 2")
struct ScannerPhase2Tests {
    @Test func everyCheckHasATitle() {
        #expect(Scanner.defaultChecks.allSatisfy { !$0.title.isEmpty })
    }

    @Test func picksChecksByIDInTheUsualOrder() {
        let ids = Scanner.checks(withIDs: ["security.firmwarePassword", "ownership.organizationClaim"]).map(\.id)
        #expect(ids == ["ownership.organizationClaim", "security.firmwarePassword"])
    }

    @Test func reportCarriesTheSerialNumber() {
        let runner = FakeRunner()
        runner.stub(Tool.swVers, "-productVersion", output: "26.1\n")
        runner.stubHardware(Fixtures.intelHardware)
        #expect(Scanner.scan(makeContext(runner), checks: []).serialNumber == "C02ZK1ABMD6T")
        #expect(Scanner.scan(makeContext(runner, redact: true), checks: []).serialNumber == "•••••••••D6T")
    }

    @Test func adminAdviceCanBeChangedForTheApp() throws {
        var files = FakeFiles()
        files.isRoot = false
        let runner = FakeRunner()
        runner.stubAppleSilicon(false)
        let context = CheckContext(runner: runner, files: files,
                                   options: ScanOptions(adminAdvice: "Click Full Scan."))
        #expect(OrganizationClaimCheck().run(in: context)?.advice == "Click Full Scan.")
        #expect(FirmwarePasswordCheck().run(in: context)?.advice == "Click Full Scan.")
    }
}

@Suite("Merging a full scan into a report")
struct ReportMergeTests {
    private func finding(_ id: String, _ status: Status) -> Finding {
        Finding(id: id, title: id, status: status, summary: id)
    }

    @Test func replacesMatchingFindingsInPlace() {
        let standard = Report(version: "1", generatedAt: Date(), macOSVersion: "26.1", model: "MacBook Pro",
                              deepScan: false,
                              findings: [finding("a", .good), finding("claim", .unverified), finding("c", .good)],
                              serialNumber: "C02ZK1ABMD6T")
        let deep = Report(version: "1", generatedAt: Date(), macOSVersion: nil, model: nil, deepScan: true,
                          findings: [finding("claim", .problem)])

        let merged = standard.merging(deep)

        #expect(merged.findings.map(\.id) == ["a", "claim", "c"])
        #expect(merged.findings[1].status == .problem)
        #expect(merged.verdict == .redFlags)
        #expect(merged.deepScan)
        #expect(merged.model == "MacBook Pro")
        #expect(merged.serialNumber == "C02ZK1ABMD6T")
    }

    @Test func addsFindingsTheStandardScanDidNotHave() {
        let standard = Report(version: "1", generatedAt: Date(), macOSVersion: nil, model: nil, deepScan: false,
                              findings: [finding("a", .good)])
        let deep = Report(version: "1", generatedAt: Date(), macOSVersion: nil, model: nil, deepScan: true,
                          findings: [finding("firmware", .good)])
        #expect(standard.merging(deep).findings.map(\.id) == ["a", "firmware"])
    }
}

@Suite("Shared wording")
struct WordingTests {
    @Test func verdictHeadlinesNeverPromiseTooMuch() {
        #expect(Verdict.redFlags.headline.contains("RED FLAGS"))
        #expect(Verdict.noRedFlags.headline.lowercased().contains("not a guarantee"))
    }

    @Test func sectionHeadingsCoverEveryStatus() {
        #expect(Status.allCases.allSatisfy { !$0.heading.isEmpty })
        #expect(Status.displayOrder == [.problem, .attention, .unverified, .good])
    }
}
