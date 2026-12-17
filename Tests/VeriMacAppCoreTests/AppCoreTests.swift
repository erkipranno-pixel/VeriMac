import AppKit
import Foundation
import VeriMacKit
import Testing
@testable import VeriMacAppCore
import VeriMacShared

private func finding(_ id: String, _ status: Status, advice: String? = nil) -> Finding {
    Finding(id: id, title: "Title \(id)", status: status, summary: "Summary \(id)", details: ["Detail \(id)"],
            advice: advice)
}

private let sampleReport = Report(
    version: "0.2.0", generatedAt: Date(timeIntervalSince1970: 1_800_000_000), macOSVersion: "26.6.2",
    model: "MacBook Pro (MacBookPro16,1)", deepScan: true,
    findings: [
        finding("hardware.genuine", .good),
        finding("ownership.activationLock", .problem, advice: "Ask the seller to turn off Find My."),
        finding("hardware.battery", .attention),
        finding("hardware.identity", .unverified),
    ],
    serialNumber: "C02ZK1ABMD6T")

@Suite("QR summary")
struct ReportCodeTests {
    @Test func roundTripsTheEssentials() throws {
        let code = ReportCode.encode(sampleReport, testedPorts: 3)
        let summary = try #require(ReportCode.decode(code))
        #expect(summary.format == 1)
        #expect(summary.model == "MacBook Pro (MacBookPro16,1)")
        #expect(summary.macOSVersion == "26.6.2")
        #expect(summary.serialNumber == "C02ZK1ABMD6T")
        #expect(summary.verdict == "redFlags")
        #expect(summary.testedPorts == 3)
        #expect(summary.checks["ownership.activationLock"] == "p")
        #expect(summary.checks["hardware.genuine"] == "g")
        #expect(summary.checks["hardware.battery"] == "a")
        #expect(summary.checks["hardware.identity"] == "u")
        #expect(summary.date == "2027-01-15T08:00:00Z")
    }

    @Test func staysSmallEnoughForAnEasyQRCode() {
        let allChecks = Scanner.defaultChecks.map { finding($0.id, .attention) }
        let report = Report(version: "0.2.0", generatedAt: Date(), macOSVersion: "26.6.2",
                            model: "MacBook Pro (MacBookPro18,3)", deepScan: true, findings: allChecks,
                            serialNumber: "C02ZK1ABMD6T")
        let code = ReportCode.encode(report, testedPorts: 4)
        #expect(code.hasPrefix("https://erkipranno-pixel.github.io/VeriMac/#r="))
        #expect(code.utf8.count < 500)
    }

    @Test func untestedPortsAreLeftOut() throws {
        let summary = try #require(ReportCode.decode(ReportCode.encode(sampleReport, testedPorts: nil)))
        #expect(summary.testedPorts == nil)
    }

    @Test func rejectsTextThatIsNotASummary() {
        #expect(ReportCode.decode("hello") == nil)
    }
}

@Suite("Full scan with an admin password")
struct AdminScanTests {
    @Test func onlyTheChecksThatNeedAdminRightsRunElevated() {
        #expect(AdminScan.checkIDs == ["ownership.organizationClaim", "security.firmwarePassword"])
        #expect(AdminScan.checkIDs.allSatisfy { id in Scanner.defaultChecks.contains { $0.id == id } })
    }

    @Test func shellCommandQuotesAwkwardPaths() {
        let command = AdminScan.shellCommand(toolPath: "/Volumes/My Stick/It's/verimac")
        #expect(command.hasPrefix("'/Volumes/My Stick/It'\\''s/verimac' --json --only "))
        // Exit code 1 only means "red flags found", so it must not count as a failure.
        #expect(command.hasSuffix(" || [ $? -eq 1 ]"))
    }

    @Test func appleScriptCompiles() throws {
        let script = AdminScan.appleScript(toolPath: "/Volumes/My \"Stick\"/It's/verimac")
        #expect(script.contains("with administrator privileges"))
        let output = FileManager.default.temporaryDirectory.appendingPathComponent("admin-scan-\(UUID()).scpt")
        defer { try? FileManager.default.removeItem(at: output) }
        let result = ProcessCommandRunner().run("/usr/bin/osacompile", ["-o", output.path, "-e", script])
        #expect(result.succeeded, "osacompile said: \(result.stderr)")
    }

    @Test func readsTheReport() throws {
        let json = String(decoding: try sampleReport.jsonData(), as: UTF8.self)
        guard case .report(let report) = AdminScan.interpret(.success(json)) else {
            Issue.record("expected a report")
            return
        }
        #expect(report.findings.count == 4)
    }

    @Test func noticesWhenThePasswordDialogIsCancelled() {
        let result = CommandResult(exitCode: 1, stdout: "", stderr: "0:180: execution error: User canceled. (-128)")
        guard case .cancelled = AdminScan.interpret(result) else {
            Issue.record("expected cancelled")
            return
        }
    }

    @Test func reportsOtherFailures() {
        guard case .failed(let message) = AdminScan.interpret(.failure("boom", code: 2)) else {
            Issue.record("expected failed")
            return
        }
        #expect(message.contains("boom"))
        guard case .failed = AdminScan.interpret(.success("not json")) else {
            Issue.record("expected failed for unreadable output")
            return
        }
    }
}

@Suite("PDF report text")
struct ReportDocumentTests {
    private let ports = [TestedPort(number: 1, macPort: 0x011, deviceName: "iPhone", speed: "USB 2 (480 Mb/s)")]

    @Test func listsWorstNewsFirst() throws {
        let text = ReportDocument.attributedString(for: sampleReport, ports: ports).string
        let problem = try #require(text.range(of: "Title ownership.activationLock"))
        let attention = try #require(text.range(of: "Title hardware.battery"))
        let unverified = try #require(text.range(of: "Title hardware.identity"))
        let good = try #require(text.range(of: "Title hardware.genuine"))
        #expect(problem.lowerBound < attention.lowerBound)
        #expect(attention.lowerBound < unverified.lowerBound)
        #expect(unverified.lowerBound < good.lowerBound)
    }

    @Test func includesVerdictAdviceSerialAndPorts() {
        let text = ReportDocument.attributedString(for: sampleReport, ports: ports).string
        #expect(text.contains(Verdict.redFlags.headline))
        #expect(text.contains("Ask the seller to turn off Find My."))
        #expect(text.contains("C02ZK1ABMD6T"))
        #expect(text.contains("Port 1: iPhone, USB 2 (480 Mb/s)"))
    }

    @Test func saysWhenPortsWereNotTested() {
        #expect(ReportDocument.attributedString(for: sampleReport, ports: nil).string.contains("not tested"))
    }

    @Test func makesAValidPDF() throws {
        let data = ReportDocument.pdfData(for: sampleReport, ports: ports)
        #expect(data.starts(with: Data("%PDF".utf8)))
        let provider = try #require(CGDataProvider(data: data as CFData))
        #expect(CGPDFDocument(provider)?.numberOfPages == 1)
    }

    @Test func longReportsFlowOntoMorePages() throws {
        let many = (1...60).map { finding("check.\($0)", .attention, advice: "Ask the seller about item \($0).") }
        let report = Report(version: "0.2.0", generatedAt: Date(), macOSVersion: nil, model: nil, deepScan: false,
                            findings: many)
        let provider = try #require(CGDataProvider(data: ReportDocument.pdfData(for: report, ports: nil) as CFData))
        #expect((CGPDFDocument(provider)?.numberOfPages ?? 0) > 1)
    }

    @Test func headingsAreBold() throws {
        let document = ReportDocument.attributedString(for: sampleReport, ports: nil)
        let range = (document.string as NSString).range(of: Status.problem.heading)
        let font = try #require(document.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont)
        #expect(font.fontDescriptor.symbolicTraits.contains(.bold))
    }
}
