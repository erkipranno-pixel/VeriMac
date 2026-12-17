import Foundation
import Testing
@testable import VeriMacKit

private struct FixedCheck: Check {
    let id: String
    var title: String { "Fixed \(id)" }
    let finding: Finding?
    func run(in context: CheckContext) -> Finding? { finding }
}

private func finding(_ id: String, _ status: Status, advice: String? = nil) -> Finding {
    Finding(id: id, title: "Title \(id)", status: status, summary: "Summary \(id)",
            details: ["Detail \(id)"], advice: advice)
}

@Suite("Report and verdict")
struct ReportTests {
    @Test func anyProblemMeansRedFlags() {
        let verdict = Verdict.from([finding("a", .good), finding("b", .attention), finding("c", .problem)])
        #expect(verdict == .redFlags)
    }

    @Test func attentionWithoutProblemsMeansCheckItems() {
        #expect(Verdict.from([finding("a", .good), finding("b", .attention)]) == .checkItems)
    }

    @Test func onlyGoodOrUnverifiedMeansNoRedFlags() {
        #expect(Verdict.from([finding("a", .good), finding("b", .unverified)]) == .noRedFlags)
    }

    @Test func jsonContainsVerdictAndFindings() throws {
        let report = Report(version: "0.1.0", generatedAt: Date(timeIntervalSince1970: 0), macOSVersion: "26.1",
                            model: "MacBook Air (Mac14,2)", deepScan: false, findings: [finding("a", .problem)])
        let json = String(decoding: try report.jsonData(), as: UTF8.self)
        #expect(json.contains("\"verdict\" : \"redFlags\""))
        #expect(json.contains("\"status\" : \"problem\""))
        #expect(json.contains("1970-01-01T00:00:00Z"))
    }
}

@Suite("Scanner")
struct ScannerTests {
    @Test func collectsFindingsAndSkipsChecksThatDoNotApply() {
        let runner = FakeRunner()
        runner.stub(Tool.swVers, "-productVersion", output: "26.1\n")
        runner.stubHardware(Fixtures.appleSiliconHardware)
        var files = FakeFiles()
        files.isRoot = true
        var progress: [String] = []

        let report = Scanner.scan(
            makeContext(runner, files: files),
            checks: [FixedCheck(id: "a", finding: finding("a", .good)), FixedCheck(id: "b", finding: nil)],
            progress: { progress.append($0.id) })

        #expect(report.findings.map(\.id) == ["a"])
        #expect(report.macOSVersion == "26.1")
        #expect(report.model == "MacBook Air (Mac14,2)")
        #expect(report.deepScan)
        #expect(progress == ["a", "b"])
    }

    @Test func defaultChecksHaveUniqueIDs() {
        let ids = Scanner.defaultChecks.map(\.id)
        #expect(ids.count >= 15)
        #expect(Set(ids).count == ids.count)
    }
}

@Suite("Text report")
struct TextRendererTests {
    private let report = Report(
        version: "0.1.0", generatedAt: Date(timeIntervalSince1970: 0), macOSVersion: "26.1",
        model: "MacBook Air (Mac14,2)", deepScan: false,
        findings: [
            finding("good", .good),
            finding("problem", .problem, advice: "Ask the seller to fix it."),
            finding("attention", .attention),
            finding("unverified", .unverified),
        ])

    @Test func problemsComeFirstAndGoodLast() throws {
        let text = TextRenderer(useColor: false).render(report)
        let problem = try #require(text.range(of: "Title problem"))
        let attention = try #require(text.range(of: "Title attention"))
        let unverified = try #require(text.range(of: "Title unverified"))
        let good = try #require(text.range(of: "Title good"))
        #expect(problem.lowerBound < attention.lowerBound)
        #expect(attention.lowerBound < unverified.lowerBound)
        #expect(unverified.lowerBound < good.lowerBound)
    }

    @Test func showsVerdictModelAndAdvice() {
        let text = TextRenderer(useColor: false).render(report)
        #expect(text.contains("RED FLAGS FOUND"))
        #expect(text.contains("MacBook Air (Mac14,2)"))
        #expect(text.contains("Ask the seller to fix it."))
        #expect(text.contains("Detail problem"))
    }

    @Test func mentionsDeepScanWhenNotRunAsAdmin() {
        #expect(TextRenderer(useColor: false).render(report).contains("sudo"))
    }

    @Test func plainOutputHasNoColorCodes() {
        #expect(!TextRenderer(useColor: false).render(report).contains("\u{1B}["))
        #expect(TextRenderer(useColor: true).render(report).contains("\u{1B}["))
    }

    @Test func cleanReportNeverClaimsAGuarantee() {
        let clean = Report(version: "0.1.0", generatedAt: Date(), macOSVersion: nil, model: nil, deepScan: true,
                           findings: [finding("good", .good)])
        let text = TextRenderer(useColor: false).render(clean)
        #expect(text.contains("No red flags found"))
        #expect(text.lowercased().contains("not a guarantee"))
    }
}

@Suite("Masking")
struct MaskTests {
    @Test func serialIsKeptUnlessRedacting() {
        #expect(Mask.serial("C02ZK1ABMD6T", redact: false) == "C02ZK1ABMD6T")
        #expect(Mask.serial("C02ZK1ABMD6T", redact: true) == "•••••••••D6T")
    }

    @Test func emailIsAlwaysPartlyHidden() {
        #expect(Mask.email("jane.doe@example.com", redact: false) == "ja•••@example.com")
        #expect(Mask.email("a@x.com", redact: false) == "a•••@x.com")
        #expect(Mask.email("jane.doe@example.com", redact: true) == "•••@•••")
        #expect(Mask.email("not-an-email", redact: false) == "no•••")
    }

    @Test func namesAreHiddenOnlyWhenRedacting() {
        #expect(Mask.name("seller", redact: false) == "seller")
        #expect(Mask.name("seller", redact: true) == "s•••")
    }
}
